import SwiftUI

/// Botón del micrófono: un círculo que, al grabar, se estira en una píldora con las ondas
/// de la voz adentro, y vuelve a ser círculo al terminar.
struct MicPillButton: View {
    enum Phase: Equatable {
        case unavailable   // sin sesión: gris, abre la app
        case ready
        case recording
        case processing
        case done          // check breve tras insertar el texto
    }

    let phase: Phase
    @ObservedObject var meter: LevelMeter
    /// Diámetro del círculo en reposo.
    var diameter: CGFloat = 76
    /// Ancho de la píldora mientras graba.
    var recordingWidth: CGFloat = 230
    let action: () -> Void

    private var isRecording: Bool { phase == .recording }

    private var fill: Color {
        switch phase {
        case .unavailable: DictaTheme.inactive
        case .recording: DictaTheme.recording
        case .done: DictaTheme.success
        default: DictaTheme.accent
        }
    }

    private var symbol: String {
        switch phase {
        case .unavailable: "mic.slash.fill"
        case .ready: "mic.fill"
        case .recording: "stop.fill"
        case .processing: "ellipsis"
        case .done: "checkmark"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: isRecording ? 14 : 0) {
                Image(systemName: symbol)
                    .font(.system(size: diameter * 0.36, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.variableColor.iterative, isActive: phase == .processing)
                    .frame(width: diameter * 0.42)

                if isRecording {
                    WaveformBars(meter: meter, maxHeight: diameter * 0.55)
                        .transition(.opacity.combined(with: .scale(scale: 0.4, anchor: .leading)))
                }
            }
            .foregroundStyle(.white)
            .frame(width: isRecording ? recordingWidth : diameter, height: diameter)
            .background {
                Capsule(style: .continuous)
                    .fill(fill)
                    .overlay {
                        // Brillo sutil arriba: efecto cristal, pero opaco.
                        Capsule(style: .continuous)
                            .strokeBorder(
                                LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                               startPoint: .top, endPoint: .center),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: fill.opacity(0.3), radius: 10, x: 0, y: 4)
            }
            .clipShape(Capsule(style: .continuous))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .animation(DictaTheme.morph, value: phase)
        .disabled(phase == .processing)
    }
}

/// Barras que siguen el volumen de la voz.
struct WaveformBars: View {
    @ObservedObject var meter: LevelMeter
    var maxHeight: CGFloat = 40

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(meter.levels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .frame(width: 3.5, height: 4 + level * (maxHeight - 4))
            }
        }
        .frame(height: maxHeight)
        .animation(.linear(duration: 0.09), value: meter.levels)
        .accessibilityHidden(true)
    }
}
