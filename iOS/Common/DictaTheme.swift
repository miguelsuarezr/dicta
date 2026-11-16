import SwiftUI
import UIKit

/// Paleta de Dicta. La app se ve siempre en modo claro; el teclado sigue el modo del iPhone
/// con los colores del teclado de Apple en iOS 27 (medidos de una captura en modo oscuro).
enum DictaTheme {
    /// Azul, rojo y verde del sistema (claro / oscuro).
    static let accent = Color(light: 0x007AFF, dark: 0x0A84FF)
    static let recording = Color(light: 0xFF3B30, dark: 0xFF453A)
    static let success = Color(light: 0x34C759, dark: 0x30D158)
    static let inactive = Color(light: 0x8E8E93, dark: 0x8E8E93)

    /// Fondo y teclas del teclado de iOS 27: todas las teclas del mismo color y sin sombra.
    static let keyboardBackground = Color(light: 0xE3E4E9, dark: 0x292929)
    static let key = Color(light: 0xFFFFFF, dark: 0x555555)
    static let specialKey = key
    static let keyText = Color(light: 0x000000, dark: 0xFFFFFF)
    static let secondaryText = Color(light: 0x6E6E73, dark: 0x98989F)
    /// Esquinas de las teclas de iOS 27.
    static let keyCornerRadius: CGFloat = 12

    /// Animación con un poco de rebote para el botón que se estira.
    static let morph = Animation.spring(response: 0.42, dampingFraction: 0.68)
}

/// Tecla como las de iOS 27: color plano, sin sombra.
struct KeyBackground: ViewModifier {
    var color: Color = DictaTheme.key
    var cornerRadius: CGFloat = DictaTheme.keyCornerRadius

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(color)
            )
            .foregroundStyle(DictaTheme.keyText)
    }
}

extension View {
    func keyBackground(_ color: Color = DictaTheme.key, cornerRadius: CGFloat = DictaTheme.keyCornerRadius) -> some View {
        modifier(KeyBackground(color: color, cornerRadius: cornerRadius))
    }
}

extension Color {
    /// Color que cambia solo entre modo claro y oscuro (valores hexadecimales RGB).
    init(light: UInt32, dark: UInt32) {
        func make(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                    green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? make(dark) : make(light) })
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
