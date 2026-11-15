import SwiftUI
import UIKit

/// Paleta clara de Dicta (estilo iOS). La app y el teclado fuerzan el modo claro,
/// así que estos colores se ven igual aunque el iPhone esté en modo oscuro.
enum DictaTheme {
    /// Azul y rojo del sistema en modo claro (#007AFF, #FF3B30).
    static let accent = Color(red: 0 / 255, green: 122 / 255, blue: 255 / 255)
    static let recording = Color(red: 255 / 255, green: 59 / 255, blue: 48 / 255)
    static let success = Color(red: 52 / 255, green: 199 / 255, blue: 89 / 255)
    static let inactive = Color(red: 142 / 255, green: 142 / 255, blue: 147 / 255)

    /// Fondo del teclado y teclas, como el teclado de Apple en modo claro.
    static let keyboardBackground = Color(red: 209 / 255, green: 212 / 255, blue: 219 / 255)
    static let key = Color.white
    static let specialKey = Color(red: 172 / 255, green: 177 / 255, blue: 187 / 255)
    static let keyShadow = Color.black.opacity(0.3)
    static let keyText = Color.black
    static let secondaryText = Color(red: 110 / 255, green: 110 / 255, blue: 115 / 255)

    /// Animación con un poco de rebote para el botón que se estira.
    static let morph = Animation.spring(response: 0.42, dampingFraction: 0.68)
}

/// Tecla blanca con la sombrita de abajo de las teclas de iOS.
struct KeyBackground: ViewModifier {
    var color: Color = DictaTheme.key
    var cornerRadius: CGFloat = 7

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(color)
                    .shadow(color: DictaTheme.keyShadow, radius: 0, x: 0, y: 1)
            )
            .foregroundStyle(DictaTheme.keyText)
    }
}

extension View {
    func keyBackground(_ color: Color = DictaTheme.key, cornerRadius: CGFloat = 7) -> some View {
        modifier(KeyBackground(color: color, cornerRadius: cornerRadius))
    }
}

/// Se hunde un poco al presionar, con rebote al soltar (sin cambiar de color).
struct PressableStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.92

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Vibraciones cortas. En el teclado solo funcionan con «Permitir acceso total».
enum Haptics {
    static func startRecording() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func stopRecording() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func textInserted() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func tap() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
    }
}
