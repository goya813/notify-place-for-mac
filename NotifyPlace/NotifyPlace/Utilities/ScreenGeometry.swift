import Cocoa

struct ScreenGeometry {
    /// macOS default notification padding from screen edges (matches system default of 16px).
    private static let padding: CGFloat = 16

    /// Compute the target position in AX screen coordinates (origin at top-left of primary display).
    /// Returns nil if the notification cannot fit on screen, so the caller can skip repositioning.
    static func targetPosition(
        for position: NotificationPosition,
        notificationSize: CGSize,
        screen: NSScreen? = nil
    ) -> CGPoint? {
        guard !NSScreen.screens.isEmpty else { return nil }
        let screen = screen ?? NSScreen.main ?? NSScreen.screens[0]
        let primaryHeight = NSScreen.screens[0].frame.height

        // visibleFrame is in AppKit coords (origin bottom-left of primary screen)
        let visible = screen.visibleFrame

        // Sanity check: notification must fit within the visible area
        guard notificationSize.width > 0,
              notificationSize.height > 0,
              notificationSize.width <= visible.width,
              notificationSize.height <= visible.height else {
            return nil
        }

        // Convert visibleFrame to AX coords (origin top-left of primary screen)
        let axTop = primaryHeight - visible.maxY
        let axBottom = primaryHeight - visible.minY
        let axLeft = visible.minX
        let axRight = visible.maxX
        let axCenterX = (axLeft + axRight - notificationSize.width) / 2
        let axCenterY = (axTop + axBottom - notificationSize.height) / 2

        var point: CGPoint
        switch position {
        case .topLeft:
            point = CGPoint(x: axLeft + padding, y: axTop + padding)
        case .topCenter:
            point = CGPoint(x: axCenterX, y: axTop + padding)
        case .topRight:
            point = CGPoint(x: axRight - notificationSize.width - padding, y: axTop + padding)
        case .middleLeft:
            point = CGPoint(x: axLeft + padding, y: axCenterY)
        case .middleCenter:
            point = CGPoint(x: axCenterX, y: axCenterY)
        case .middleRight:
            point = CGPoint(x: axRight - notificationSize.width - padding, y: axCenterY)
        case .bottomLeft:
            point = CGPoint(x: axLeft + padding, y: axBottom - notificationSize.height - padding)
        case .bottomCenter:
            point = CGPoint(x: axCenterX, y: axBottom - notificationSize.height - padding)
        case .bottomRight:
            point = CGPoint(x: axRight - notificationSize.width - padding, y: axBottom - notificationSize.height - padding)
        }

        // Clamp to visible screen bounds so notifications never go off-screen
        point.x = max(axLeft, min(point.x, axRight - notificationSize.width))
        point.y = max(axTop, min(point.y, axBottom - notificationSize.height))

        return point
    }

    /// Compute the expected default banner position (top-right) for the given screen.
    /// This is used instead of reading the banner's AX position, which may be mid-animation.
    static func defaultBannerPosition(
        notificationSize: CGSize,
        screen: NSScreen? = nil
    ) -> CGPoint? {
        return targetPosition(for: .topRight, notificationSize: notificationSize, screen: screen)
    }
}
