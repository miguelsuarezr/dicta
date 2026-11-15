import SwiftUI

/// Guarda los últimos volúmenes de la voz para dibujar las barras (la más nueva a la derecha).
/// Es un objeto aparte para que solo se redibujen las barras, no toda la pantalla.
final class LevelMeter: ObservableObject {
    static let barCount = 24

    @Published private(set) var levels: [CGFloat] = Array(repeating: 0, count: LevelMeter.barCount)

    private var smoothed: CGFloat = 0

    func push(_ level: Float) {
        // Sube rápido y baja más suave, para que las barras no tiemblen.
        let target = CGFloat(level)
        smoothed += (target - smoothed) * (target > smoothed ? 0.7 : 0.35)
        var next = levels
        next.removeFirst()
        next.append(smoothed)
        levels = next
    }

    func reset() {
        smoothed = 0
        levels = Array(repeating: 0, count: Self.barCount)
    }
}
