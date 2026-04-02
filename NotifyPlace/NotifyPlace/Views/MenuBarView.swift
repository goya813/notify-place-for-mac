import SwiftUI

struct MenuBarView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            if !appState.isAccessibilityGranted {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Accessibility permission required")
                        .font(.caption)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Button("Open System Settings") {
                    PermissionManager.requestAccess()
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

                Divider()
            }

            Text("Notification Position")
                .font(.headline)
                .padding(.top, 12)
                .padding(.bottom, 2)

            Text("Current: \(appState.position.label)")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.bottom, 8)

            PositionPickerView(selected: $appState.position)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)

            Divider()

            Button("Quit NotifyPlace") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
            .padding(8)
        }
        .frame(width: 220)
    }
}
