import Cocoa

struct ScreenGeometry {
    private static let padding: CGFloat = 10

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

        var point: CGPoint
        switch position {
        case .topLeft:
            point = CGPoint(
                x: axLeft + padding,
                y: axTop + padding
            )
        case .topRight:
            point = CGPoint(
                x: axRight - notificationSize.width - padding,
                y: axTop + padding
            )
        case .bottomLeft:
            point = CGPoint(
                x: axLeft + padding,
                y: axBottom - notificationSize.height - padding
            )
        case .bottomRight:
            point = CGPoint(
                x: axRight - notificationSize.width - padding,
                y: axBottom - notificationSize.height - padding
            )
        }

        // Clamp to visible screen bounds so notifications never go off-screen
        point.x = max(axLeft, min(point.x, axRight - notificationSize.width))
        point.y = max(axTop, min(point.y, axBottom - notificationSize.height))

        return point
    }
}
