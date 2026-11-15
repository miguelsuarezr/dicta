import SwiftUI

/// Se muestra cuando el teclado abre Dicta. iOS no deja que una app vuelva sola a la anterior
/// (y desde un teclado no siempre aparece el «◀» de arriba), así que enseñamos el gesto:
/// deslizar hacia la derecha sobre la barra inferior vuelve a la app anterior.
struct ReturnHintView: View {
    let isReady: Bool
    let autoRecord: Bool
    let onDismiss: () -> Void

    @State private var animate = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer()

                micBadge

                Text(isReady ? "Micrófono listo" : "Activando micrófono…")
                    .font(.title2.bold())
                    .padding(.top, 8)
                    .contentTransition(.opacity)
                    .animation(.easeInOut, value: isReady)

                Text(autoRecord
                     ? "Desliza hacia la derecha sobre la barra de abajo para volver a tu app. Empezará a grabar sola."
                     : "Desliza hacia la derecha sobre la barra de abajo para volver a tu app y toca 🎤 en el teclado.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 32)

                Spacer()

                Button("Quedarme en Dicta", action: onDismiss)
                    .font(.callout)
                    .tint(DictaTheme.accent)
                    .padding(.bottom, 24)

                swipeDemo
                    .padding(.bottom, 4)
            }
        }
        .onAppear { animate = true }
        .onChange(of: isReady) { _, ready in
            if ready { Haptics.textInserted() }
        }
    }

    /// Círculo azul del micrófono con una onda que late cuando la sesión está lista.
    private var micBadge: some View {
        ZStack {
            Circle()
                .fill(DictaTheme.accent)
                .frame(width: 104, height: 104)
                .scaleEffect(animate && isReady ? 1.8 : 1)
                .opacity(animate && isReady ? 0 : 0.35)
                .animation(isReady ? .easeOut(duration: 1.6).repeatForever(autoreverses: false) : .default,
                           value: animate && isReady)

            Circle()
                .fill(isReady ? DictaTheme.accent : DictaTheme.inactive)
                .overlay {
                    Circle().strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                       startPoint: .top, endPoint: .center),
                        lineWidth: 1
                    )
                }
                .shadow(color: DictaTheme.accent.opacity(isReady ? 0.3 : 0), radius: 14, x: 0, y: 6)
                .frame(width: 104, height: 104)

            Image(systemName: isReady ? "mic.fill" : "mic")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
        }
        .animation(DictaTheme.morph, value: isReady)
    }

    /// Una "barra de inicio" con un dedo que se desliza hacia la derecha, en bucle.
    private var swipeDemo: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: 30))
                    .offset(x: animate ? 70 : -70)
                    .opacity(animate ? 0.2 : 1)
                    .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: false), value: animate)
            }
            .frame(height: 36)

            ZStack {
                Capsule()
                    .fill(Color.primary.opacity(0.25))
                    .frame(width: 150, height: 6)
                Image(systemName: "arrow.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .offset(y: -16)
            }
        }
    }
}
