import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        VStack(spacing: 10) {
            Text(model.statusText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 32)
                .padding(.horizontal, 12)

            Button(action: model.micTapped) {
                ZStack {
                    Circle()
                        .fill(model.micColor)
                        .frame(width: 86, height: 86)
                        .shadow(radius: model.status == .recording ? 8 : 2)
                    if model.status == .processing {
                        ProgressView().tint(.white).scaleEffect(1.4)
                    } else {
                        Image(systemName: model.micIcon)
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(model.status == .processing)
            .accessibilityLabel(model.statusText)

            HStack(spacing: 6) {
                if model.showsGlobeKey {
                    KeyButton(systemImage: "globe", action: model.nextKeyboard)
                }
                KeyButton(label: ",") { model.insert(",") }
                KeyButton(label: ".") { model.insert(".") }
                KeyButton(label: "?") { model.insert("?") }
                KeyButton(label: "espacio", isWide: true) { model.insert(" ") }
                KeyButton(systemImage: "delete.left", action: model.deleteBackward)
                KeyButton(systemImage: "return") { model.insert("\n") }
            }
            .padding(.horizontal, 4)
        }
        .padding(.vertical, 8)
    }
}

private struct KeyButton: View {
    var label: String?
    var systemImage: String?
    var isWide = false
    let action: () -> Void

    init(label: String, isWide: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.isWide = isWide
        self.action = action
    }

    init(systemImage: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Image(systemName: systemImage)
                } else if let label {
                    Text(label)
                }
            }
            .font(.system(size: 17))
            .frame(maxWidth: isWide ? .infinity : 44, minHeight: 44)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 6))
            .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
    }
}
