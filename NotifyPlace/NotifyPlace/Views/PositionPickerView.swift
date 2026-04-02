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
        let isSelected = selected == position
        return Button(action: { selected = position }) {
            VStack(spacing: 4) {
                ZStack {
                    Image(systemName: position.systemImage)
                        .font(.system(size: 16, weight: .medium))
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.accentColor)
                            .offset(x: 14, y: -10)
                    }
                }
                Text(position.label)
                    .font(.caption2)
                    .fontWeight(isSelected ? .bold : .regular)
            }
            .foregroundColor(isSelected ? .accentColor : .primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
