import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        GeometryReader { proxy in
            Group {
                if model.isUnfolded {
                    HStack(spacing: 0) {
                        if model.isHistoryVisible {
                            HStack(spacing: 0) {
                                HistoryPanel(model: model)
                                Rectangle()
                                    .fill(Color.primary.opacity(0.12))
                                    .frame(width: 0.5)
                            }
                            .frame(width: proxy.size.width * 0.38)
                            .transition(.asymmetric(
                                insertion: .move(edge: .leading).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                        }
                        DictationPanel(model: model, isWide: true)
                    }
                    .clipped()
                } else {
                    DictationPanel(model: model, isWide: false)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(DictaTheme.keyboardBackground)
    }
}

// MARK: - Panel principal (pantalla cerrada y lado derecho en la abierta)

private struct DictationPanel: View {
    @ObservedObject var model: KeyboardModel
    let isWide: Bool

    private var isRecording: Bool { model.status == .recording }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                // Con la pantalla abierta, un botón muestra u oculta «Recientes».
                if isWide {
                    HistoryToggle(isOn: model.isHistoryVisible) {
                        Haptics.tap()
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                            model.isHistoryVisible.toggle()
                        }
                    }
                }
                StylePicker(selection: $model.style)
            }
            .padding(.horizontal, 8)

            Text(model.statusText)
                .font(.footnote)
                .foregroundStyle(DictaTheme.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 30)
                .padding(.horizontal, 12)

            // Mientras graba, las teclas de los lados se apartan y el micrófono se estira.
            ZStack {
                HStack {
                    SideKey(systemImage: "trash", label: "Borrar todo", action: model.deleteAll)
                        .frame(maxWidth: .infinity)
                    Color.clear.frame(width: 80)
                    SideKey(systemImage: "delete.left.fill", label: "Palabra", action: model.deleteWordBackward)
                        .frame(maxWidth: .infinity)
                }
                .opacity(isRecording ? 0 : 1)
                .scaleEffect(isRecording ? 0.9 : 1)
                .allowsHitTesting(!isRecording)

                MicPillButton(
                    phase: model.micPhase,
                    meter: model.meter,
                    diameter: 76,
                    recordingWidth: isWide ? 300 : 240,
                    action: model.micTapped
                )
                .accessibilityLabel(model.statusText.isEmpty ? "Abrir Dicta para dictar" : model.statusText)
            }
            .animation(DictaTheme.morph, value: isRecording)

            HStack(spacing: 6) {
                GlobeKey(controller: model.inputController)
                KeyButton(label: ",") { model.insert(",") }
                KeyButton(label: ".") { model.insert(".") }
                KeyButton(label: "?") { model.insert("?") }
                KeyButton(label: "espacio", isWide: true) { model.insert(" ") }
                    .layoutPriority(1)
                KeyButton(systemImage: "delete.left", isSpecial: true, action: model.deleteBackward)
                KeyButton(systemImage: "return", isSpecial: true) { model.insert("\n") }
            }
            .padding(.horizontal, 4)
        }
        .padding(.vertical, 8)
    }
}

/// Selector Formal / Casual con una pastilla blanca que se desliza, como los controles segmentados de iOS.
private struct StylePicker: View {
    @Binding var selection: DictationStyle
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(DictationStyle.allCases) { style in
                let isSelected = selection == style
                Button {
                    guard !isSelected else { return }
                    Haptics.tap()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selection = style }
                } label: {
                    Label(style.label, systemImage: style.systemImage)
                        .font(.footnote.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? DictaTheme.accent : DictaTheme.keyText)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(DictaTheme.key)
                                    .matchedGeometryEffect(id: "selection", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Capsule().fill(Color.primary.opacity(0.08)))
    }
}

/// Botón redondo del reloj que abre y cierra «Recientes». Se pinta de azul mientras está abierto.
private struct HistoryToggle: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isOn ? "sidebar.left" : "clock.arrow.circlepath")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isOn ? Color.white : DictaTheme.keyText)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 34, height: 34)
                .background(Circle().fill(isOn ? DictaTheme.accent : Color.primary.opacity(0.08)))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.9))
        .accessibilityLabel(isOn ? "Ocultar recientes" : "Mostrar recientes")
    }
}

// MARK: - Historial (solo con la pantalla abierta)

private struct HistoryPanel: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Recientes", systemImage: "clock.arrow.circlepath")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(DictaTheme.secondaryText)
                .padding(.horizontal, 10)
                .padding(.top, 8)

            if model.history.isEmpty {
                Text("Aquí aparecerán tus dictados. Toca uno para volver a insertarlo.")
                    .font(.footnote)
                    .foregroundStyle(DictaTheme.secondaryText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(model.history) { entry in
                            Button {
                                Haptics.tap()
                                model.insertFromHistory(entry)
                            } label: {
                                Text(entry.text)
                                    .font(.subheadline)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                                    .keyBackground()
                            }
                            .buttonStyle(PressableStyle(pressedScale: 0.97))
                            .accessibilityHint("Inserta este texto")
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
            }
        }
    }
}

// MARK: - Teclas

/// Tecla con ícono y texto pequeño, a los lados del micrófono.
private struct SideKey: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 18))
                Text(label)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 78, height: 52)
            .keyBackground(DictaTheme.specialKey)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.95))
        .accessibilityLabel(label)
    }
}

private struct KeyButton: View {
    var label: String?
    var systemImage: String?
    var isWide = false
    var isSpecial = false
    let action: () -> Void

    init(label: String, isWide: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.isWide = isWide
        self.action = action
    }

    init(systemImage: String, isSpecial: Bool = false, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.isSpecial = isSpecial
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Image(systemName: systemImage)
                } else if let label, isWide {
                    // Si no cabe la palabra (pantalla abierta, con el historial al lado), va el ícono.
                    ViewThatFits(in: .horizontal) {
                        Text(label).fixedSize()
                        Image(systemName: "space")
                    }
                } else if let label {
                    Text(label)
                }
            }
            .font(.system(size: 18))
            .frame(minWidth: 30, maxWidth: isWide ? .infinity : 44, minHeight: 44)
            .keyBackground(isSpecial ? DictaTheme.specialKey : DictaTheme.key)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.94))
    }
}

/// Tecla del globo. Usa `handleInputModeList(from:with:)`, la forma que Apple recomienda:
/// un toque pasa al siguiente teclado y mantener presionado muestra la lista.
/// Ojo: en iOS 27.2.1 pasar al siguiente teclado puede cerrar la app anfitriona (error de iOS,
/// NSRangeException en -[UIKeyboardLayoutStar activationIndicatorView]); reportado a Apple.
private struct GlobeKey: View {
    let controller: UIInputViewController?

    var body: some View {
        Image(systemName: "globe")
            .font(.system(size: 18))
            .frame(minWidth: 30, maxWidth: 44, minHeight: 44)
            .keyBackground(DictaTheme.specialKey)
            .overlay { InputModeListButton(controller: controller) }
            .accessibilityElement()
            .accessibilityLabel("Siguiente teclado")
            .accessibilityAddTraits(.isButton)
    }
}

private struct InputModeListButton: UIViewRepresentable {
    let controller: UIInputViewController?

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .custom)
        connect(button)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        button.removeTarget(nil, action: nil, for: .allEvents)
        connect(button)
    }

    private func connect(_ button: UIButton) {
        guard let controller else { return }
        button.addTarget(controller, action: #selector(UIInputViewController.handleInputModeList(from:with:)), for: .allTouchEvents)
    }
}
