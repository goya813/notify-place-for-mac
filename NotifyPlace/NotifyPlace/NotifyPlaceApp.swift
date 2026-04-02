import SwiftUI

@main
struct NotifyPlaceApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("NotifyPlace", systemImage: "bell.badge") {
            MenuBarView(appState: appState)
        }
    }
}

class AppState: ObservableObject {
    @AppStorage("notificationPosition") var position: NotificationPosition = .topRight
    @Published var isAccessibilityGranted = false

    private var notificationObserver: NotificationObserver?
    private var permissionTimer: Timer?
    private var relaunchObserver: NSObjectProtocol?

    init() {
        isAccessibilityGranted = PermissionManager.isTrusted
        NSLog("NotifyPlace: init — accessibilityGranted=\(isAccessibilityGranted)")
        if isAccessibilityGranted {
            startObserver()
        } else {
            NSLog("NotifyPlace: Requesting accessibility permission...")
            PermissionManager.requestAccess()
            startPermissionPolling()
        }
    }

    func startPermissionPolling() {
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if PermissionManager.isTrusted {
                DispatchQueue.main.async {
                    self.isAccessibilityGranted = true
                    self.permissionTimer?.invalidate()
                    self.permissionTimer = nil
                    self.startObserver()
                }
            }
        }
    }

    func startObserver() {
        notificationObserver = NotificationObserver(appState: self)
        notificationObserver?.start()

        // Register relaunch observer only once
        if relaunchObserver == nil {
            relaunchObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                      app.bundleIdentifier == "com.apple.notificationcenterui" else { return }
                self?.notificationObserver?.stop()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    self?.notificationObserver?.start()
                }
            }
        }
    }
}
