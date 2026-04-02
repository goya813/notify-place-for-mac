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
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)

        NSLog("NotifyPlace: Observer started for PID \(ncPID)")
    }

    func stop() {
        guard let observer, let pid else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXObserverRemoveNotification(observer, appElement, kAXWindowCreatedNotification as CFString)
        AXObserverRemoveNotification(observer, appElement, kAXCreatedNotification as CFString)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        Unmanaged.passUnretained(self).release()
        restoreTimer?.invalidate()
        restoreTimer = nil
        self.observer = nil
        self.pid = nil
        NSLog("NotifyPlace: Observer stopped")
    }

    func handleEvent(_ element: AXUIElement) {
        guard let pid, let appState else { return }

        // Check if the event is related to AXSystemDialog (notification overlay)
        let subrole = AccessibilityService.getSubrole(element)
        if subrole != "AXSystemDialog" {
            // Also check if a banner appeared in an existing dialog
            if let dialog = AccessibilityService.findOverlayDialog(for: pid) {
                attemptRepositionBanner(dialog: dialog, position: appState.position, attempts: 5)
            }
            return
        }

        // AXSystemDialog appeared — try to find and reposition the banner
        attemptRepositionBanner(dialog: element, position: appState.position, attempts: 10)
    }

    private func attemptRepositionBanner(dialog: AXUIElement, position: NotificationPosition, attempts: Int) {
        guard attempts > 0 else { return }

        if let banner = AccessibilityService.findBanner(in: dialog) {
            repositionOverlay(dialog: dialog, banner: banner, position: position)
        } else {
            // Banner not yet in the AX tree — retry
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.attemptRepositionBanner(dialog: dialog, position: position, attempts: attempts - 1)
            }
        }
    }

    private func repositionOverlay(dialog: AXUIElement, banner: AXUIElement, position: NotificationPosition) {
        guard let dialogPos = AccessibilityService.getWindowPosition(dialog),
              let bannerPos = AccessibilityService.getWindowPosition(banner),
              let bannerSize = AccessibilityService.getWindowSize(banner) else { return }

        // Save original position for restoration
        if originalDialogPosition == nil {
            originalDialogPosition = dialogPos
        }

        guard let targetBannerPos = ScreenGeometry.targetPosition(for: position, notificationSize: bannerSize) else { return }

        // Calculate overlay offset: banner is at a fixed offset within the dialog
        let offsetX = bannerPos.x - dialogPos.x
        let offsetY = bannerPos.y - dialogPos.y

        // Move dialog so that the banner lands at the target position
        let newDialogPos = CGPoint(
            x: targetBannerPos.x - offsetX,
            y: targetBannerPos.y - offsetY
        )

        AccessibilityService.setWindowPosition(dialog, to: newDialogPos)

        // Fight the animation — reapply position a few times
        for i in 1...5 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.05) { [weak self] in
                guard self != nil else { return }
                AccessibilityService.setWindowPosition(dialog, to: newDialogPos)
            }
        }

        // Start monitoring for banner disappearance to restore dialog position
        startRestoreMonitoring(dialog: dialog)
    }

    private func startRestoreMonitoring(dialog: AXUIElement) {
        restoreTimer?.invalidate()
        restoreTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }

            // Check if the banner is still present
            if AccessibilityService.findBanner(in: dialog) == nil {
                // Banner gone — restore overlay position
                if let original = self.originalDialogPosition {
                    AccessibilityService.setWindowPosition(dialog, to: original)
                    self.originalDialogPosition = nil
                }
                timer.invalidate()
                self.restoreTimer = nil
            }
        }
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
