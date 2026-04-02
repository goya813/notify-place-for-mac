import Cocoa
import ApplicationServices

struct AccessibilityService {
    static func findNotificationCenterPID() -> pid_t? {
        NSWorkspace.shared.runningApplications
            .first { $0.bundleIdentifier == "com.apple.notificationcenterui" }?
            .processIdentifier
    }

    static func getWindows(for pid: pid_t) -> [AXUIElement] {
        let appElement = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
        guard result == .success, let windows = windowsRef as? [AXUIElement] else {
            return []
        }
        return windows
    }

    static func getWindowSize(_ window: AXUIElement) -> CGSize? {
        var sizeRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef)
        guard result == .success, let sizeValue = sizeRef, CFGetTypeID(sizeValue) == AXValueGetTypeID() else { return nil }

        var size = CGSize.zero
        if AXValueGetValue(sizeValue as! AXValue, .cgSize, &size) {
            return size
        }
        return nil
    }

    static func getWindowPosition(_ window: AXUIElement) -> CGPoint? {
        var posRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posRef)
        guard result == .success, let posValue = posRef, CFGetTypeID(posValue) == AXValueGetTypeID() else { return nil }

        var point = CGPoint.zero
        if AXValueGetValue(posValue as! AXValue, .cgPoint, &point) {
            return point
        }
        return nil
    }

    static func getSubrole(_ window: AXUIElement) -> String? {
        var subroleRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subroleRef)
        guard result == .success, let subrole = subroleRef as? String else { return nil }
        return subrole
    }

    static func setWindowPosition(_ window: AXUIElement, to point: CGPoint) {
        var mutablePoint = point
        guard let value = AXValueCreate(.cgPoint, &mutablePoint) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
    }

    static func isNotificationBanner(_ window: AXUIElement) -> Bool {
        let subrole = getSubrole(window)
        // Notification Center panel has subrole AXSystemDialog; skip it
        if subrole == "AXSystemDialog" {
            return false
        }

        guard let size = getWindowSize(window) else { return false }
        // Notification banners are typically ~350-390pt wide and 60-200pt tall
        let isBannerSized = size.width > 300 && size.width < 450 && size.height > 40 && size.height < 250
        return isBannerSized
    }
}
