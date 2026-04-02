import SwiftUI

struct PositionPickerView: View {
    @Binding var selected: NotificationPosition

    var body: some View {
        VStack(spacing: 4) {
            ForEach(NotificationPosition.grid, id: \.first!) { row in
                HStack(spacing: 4) {
                    ForEach(row, id: \.self) { position in
                        positionButton(position)
                    }
                }
            }
        }
    }

    private func positionButton(_ position: NotificationPosition) -> some View {
        let isSelected = selected == position
        return Button(action: { selected = position }) {
            ZStack {
                Image(systemName: position.systemImage)
                    .font(.system(size: 14, weight: .medium))
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(.accentColor)
                        .offset(x: 12, y: -10)
                }
            }
            .foregroundColor(isSelected ? .accentColor : .primary)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
