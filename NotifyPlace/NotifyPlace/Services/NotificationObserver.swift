import Cocoa
import ApplicationServices

class NotificationObserver {
    private var observer: AXObserver?
    private var pid: pid_t?
    private weak var appState: AppState?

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
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)

        NSLog("NotifyPlace: Observer started for PID \(ncPID)")
    }

    func stop() {
        guard let observer, let pid else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXObserverRemoveNotification(observer, appElement, kAXWindowCreatedNotification as CFString)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        // Balance the passRetained in start()
        Unmanaged.passUnretained(self).release()
        self.observer = nil
        self.pid = nil
        NSLog("NotifyPlace: Observer stopped")
    }

    func handleWindowCreated(_ window: AXUIElement) {
        // AX attributes may not be available immediately after window creation.
        // Retry the banner check with a short delay before giving up.
        detectAndReposition(window: window, detectAttempts: 5, detectInterval: 0.05)
    }

    private func detectAndReposition(window: AXUIElement, detectAttempts: Int, detectInterval: TimeInterval) {
        guard detectAttempts > 0 else { return }
        guard let appState else { return }

        if AccessibilityService.isNotificationBanner(window) {
            // Banner confirmed — start repositioning loop to fight the slide-in animation
            repositionWithRetries(window: window, position: appState.position, attempts: 10, interval: 0.05)
        } else if AccessibilityService.getWindowSize(window) == nil {
            // AX attributes not ready yet — retry after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + detectInterval) { [weak self] in
                self?.detectAndReposition(window: window, detectAttempts: detectAttempts - 1, detectInterval: detectInterval)
            }
        }
        // If size is readable but doesn't match banner heuristics, it's not a banner — skip.
    }

    private func repositionWithRetries(window: AXUIElement, position: NotificationPosition, attempts: Int, interval: TimeInterval) {
        guard attempts > 0 else { return }

        guard let size = AccessibilityService.getWindowSize(window),
              let targetPoint = ScreenGeometry.targetPosition(for: position, notificationSize: size) else { return }
        AccessibilityService.setWindowPosition(window, to: targetPoint)

        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
            self?.repositionWithRetries(window: window, position: position, attempts: attempts - 1, interval: interval)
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
    this.handleWindowCreated(element)
}
