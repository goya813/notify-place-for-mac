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

    static func getChildren(_ element: AXUIElement) -> [AXUIElement] {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &ref) == .success,
              let children = ref as? [AXUIElement] else { return [] }
        return children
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

    static func getSubrole(_ element: AXUIElement) -> String? {
        var subroleRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleRef)
        guard result == .success, let subrole = subroleRef as? String else { return nil }
        return subrole
    }

    static func setWindowPosition(_ window: AXUIElement, to point: CGPoint) {
        var mutablePoint = point
        guard let value = AXValueCreate(.cgPoint, &mutablePoint) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
    }

    /// Find the AXSystemDialog (notification overlay window) from the NC process.
    static func findOverlayDialog(for pid: pid_t) -> AXUIElement? {
        getWindows(for: pid).first { getSubrole($0) == "AXSystemDialog" }
    }

    /// Search AX tree for an AXNotificationCenterBanner within the overlay dialog.
    /// Path: AXSystemDialog > AXHostingView > AXGroup > AXScrollArea > AXNotificationCenterBanner
    static func findBanner(in dialog: AXUIElement) -> AXUIElement? {
        guard let hostingView = getChildren(dialog).first,
              let group = getChildren(hostingView).first,
              let scrollArea = getChildren(group).first else { return nil }

        return getChildren(scrollArea).first { getSubrole($0) == "AXNotificationCenterBanner" }
    }
}
