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
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer()

                Image(systemName: isReady ? "mic.circle.fill" : "mic.circle")
                    .font(.system(size: 72))
                    .foregroundStyle(isReady ? .green : .secondary)
                    .symbolEffect(.pulse, isActive: isReady)

                Text(isReady ? "Micrófono listo" : "Activando micrófono…")
                    .font(.title2.bold())

                Text(autoRecord
                     ? "Desliza hacia la derecha sobre la barra de abajo para volver a tu app. Empezará a grabar sola."
                     : "Desliza hacia la derecha sobre la barra de abajo para volver a tu app y toca 🎤 en el teclado.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 32)

                Spacer()

                Button("Quedarme en Dicta", action: onDismiss)
                    .font(.callout)
                    .padding(.bottom, 24)

                swipeDemo
                    .padding(.bottom, 4)
            }
        }
        .onAppear { animate = true }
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
