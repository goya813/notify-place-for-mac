import Cocoa
import ApplicationServices

class NotificationObserver {
    private var observer: AXObserver?
    private var pid: pid_t?
    private weak var appState: AppState?

    /// Original overlay position to restore when the banner disappears.
    private var originalDialogPosition: CGPoint?
    /// Timer to detect when the banner disappears and restore position.
    private var restoreTimer: Timer?
    /// Whether we are currently repositioning (to avoid duplicate handling).
    private var isRepositioning = false

    init(appState: AppState) {
        self.appState = appState
    }

    func start() {
        guard let ncPID = AccessibilityService.findNotificationCenterPID() else {
            NSLog("NotifyPlace: NotificationCenter process not found")
            return
        }
        self.pid = ncPID

        var obs: AXObserver?
        let result = AXObserverCreate(ncPID, notificationCallback, &obs)
        guard result == .success, let obs else {
            NSLog("NotifyPlace: Failed to create AXObserver: \(result.rawValue)")
            return
        }
        self.observer = obs

        let appElement = AXUIElementCreateApplication(ncPID)
        let refcon = UnsafeMutableRawPointer(Unmanaged.passRetained(self).toOpaque())

        AXObserverAddNotification(obs, appElement, kAXWindowCreatedNotification as CFString, refcon)
        AXObserverAddNotification(obs, appElement, kAXCreatedNotification as CFString, refcon)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .commonModes)

        NSLog("NotifyPlace: Observer started for PID \(ncPID)")
    }

    func stop() {
        guard let observer, let pid else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXObserverRemoveNotification(observer, appElement, kAXWindowCreatedNotification as CFString)
        AXObserverRemoveNotification(observer, appElement, kAXCreatedNotification as CFString)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        Unmanaged.passUnretained(self).release()
        restoreTimer?.invalidate()
        restoreTimer = nil
        self.observer = nil
        self.pid = nil
        NSLog("NotifyPlace: Observer stopped")
    }

    func handleEvent(_ element: AXUIElement) {
        guard let pid, let appState else { return }
        guard !isRepositioning else { return }

        let subrole = AccessibilityService.getSubrole(element)
        guard subrole == "AXSystemDialog" else { return }

        NSLog("NotifyPlace: AXSystemDialog detected")
        isRepositioning = true
        attemptRepositionBanner(dialog: element, position: appState.position, attempts: 10)
    }

    private func attemptRepositionBanner(dialog: AXUIElement, position: NotificationPosition, attempts: Int) {
        guard attempts > 0 else {
            NSLog("NotifyPlace: Banner not found after retries")
            isRepositioning = false
            return
        }

        if let banner = AccessibilityService.findBanner(in: dialog) {
            NSLog("NotifyPlace: Banner found, repositioning to \(position.rawValue)")
            repositionOverlay(dialog: dialog, banner: banner, position: position)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.attemptRepositionBanner(dialog: dialog, position: position, attempts: attempts - 1)
            }
        }
    }

    private func repositionOverlay(dialog: AXUIElement, banner: AXUIElement, position: NotificationPosition) {
        guard let dialogPos = AccessibilityService.getWindowPosition(dialog),
              let bannerSize = AccessibilityService.getWindowSize(banner) else {
            isRepositioning = false
            return
        }

        // Save original position for restoration (only once per notification cycle)
        if originalDialogPosition == nil {
            originalDialogPosition = dialogPos
        }

        guard let targetBannerPos = ScreenGeometry.targetPosition(for: position, notificationSize: bannerSize),
              let defaultBannerPos = ScreenGeometry.defaultBannerPosition(notificationSize: bannerSize) else {
            isRepositioning = false
            return
        }

        // Use the calculated default banner position (top-right) instead of the AX position,
        // because the AX position may be mid-animation and give an incorrect offset.
        let offsetX = defaultBannerPos.x - dialogPos.x
        let offsetY = defaultBannerPos.y - dialogPos.y

        let newDialogPos = CGPoint(
            x: targetBannerPos.x - offsetX,
            y: targetBannerPos.y - offsetY
        )

        NSLog("NotifyPlace: Moving overlay from (\(Int(dialogPos.x)),\(Int(dialogPos.y))) to (\(Int(newDialogPos.x)),\(Int(newDialogPos.y)))")

        AccessibilityService.setWindowPosition(dialog, to: newDialogPos)

        // Fight slide-in animation
        for i in 1...5 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.05) {
                AccessibilityService.setWindowPosition(dialog, to: newDialogPos)
            }
        }

        // Monitor overlay visibility to know when to restore.
        // Use CGWindowList instead of AX tree traversal (which fails after the overlay is moved).
        startRestoreMonitoring(dialog: dialog)
    }

    private func startRestoreMonitoring(dialog: AXUIElement) {
        restoreTimer?.invalidate()
        guard let pid else { return }

        restoreTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }

            // Check if the overlay is still on-screen via CGWindowList
            let overlayVisible = self.isOverlayOnScreen(pid: pid)

            if !overlayVisible {
                NSLog("NotifyPlace: Overlay no longer visible, restoring position")
                if let original = self.originalDialogPosition {
                    AccessibilityService.setWindowPosition(dialog, to: original)
                    self.originalDialogPosition = nil
                }
                self.isRepositioning = false
                timer.invalidate()
                self.restoreTimer = nil
            }
        }
    }

    /// Check if the NC overlay (layer 21, full-screen) is still on-screen using CGWindowList.
    private func isOverlayOnScreen(pid: pid_t) -> Bool {
        guard let windowList = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for win in windowList {
            guard let ownerPID = win[kCGWindowOwnerPID as String] as? Int32, ownerPID == pid,
                  let layer = win[kCGWindowLayer as String] as? Int, layer == 21,
                  let onscreen = win[kCGWindowIsOnscreen as String] as? Bool else { continue }
            return onscreen
        }
        return false
    }
}

private func notificationCallback(
    observer: AXObserver,
    element: AXUIElement,
    notification: CFString,
    refcon: UnsafeMutableRawPointer?
) {
    guard let refcon else { return }
    let this = Unmanaged<NotificationObserver>.fromOpaque(refcon).takeUnretainedValue()
    this.handleEvent(element)
}
