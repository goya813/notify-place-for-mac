import SwiftUI

struct PositionPickerView: View {
    @Binding var selected: NotificationPosition

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                cornerButton(.topLeft)
                cornerButton(.topRight)
            }
            HStack(spacing: 4) {
                cornerButton(.bottomLeft)
                cornerButton(.bottomRight)
            }
        }
    }

    private func cornerButton(_ position: NotificationPosition) -> some View {
        Button(action: { selected = position }) {
            VStack(spacing: 4) {
                Image(systemName: position.systemImage)
                    .font(.system(size: 16, weight: .medium))
                Text(position.label)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected == position ? Color.accentColor.opacity(0.2) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selected == position ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}
