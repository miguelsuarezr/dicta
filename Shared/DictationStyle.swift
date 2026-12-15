import Foundation

/// Cómo se formatea el texto dictado. Se elige desde el teclado y lo aplica la app al limpiar.
/// (Los valores internos `normal`/`whatsapp` se guardan así por compatibilidad; en pantalla
/// se llaman «Formal» y «Casual».)
enum DictationStyle: String, CaseIterable, Identifiable, Codable {
    /// Puntuación completa, párrafos y listas (el comportamiento de siempre).
    case normal
    /// Mensaje casual: puntuación normal, pero el mensaje no termina en punto.
    case whatsapp

    var id: String { rawValue }

    var label: String {
        switch self {
        case .normal: "Formal"
        case .whatsapp: "Casual"
        }
    }

    var systemImage: String {
        switch self {
        case .normal: "text.alignleft"
        case .whatsapp: "bubble.left"
        }
    }

    /// Reglas extra para el modelo que limpia el texto (nil = sin cambios).
    var promptRules: String? {
        switch self {
        case .normal:
            return nil
        case .whatsapp:
            return """
            ESTILO CASUAL (tiene prioridad sobre las reglas anteriores):
            - Es un mensaje de chat casual. Empieza con mayúscula.
            - Puntúa normal: las oraciones terminan en punto, con comas donde corresponda.
            - La ÚNICA excepción: la última oración del mensaje completo no lleva punto final. Si termina en pregunta o exclamación, sí lleva su signo.
            - NUNCA uses los signos de apertura ¿ ni ¡; solo los de cierre ? y !.
            - Sin punto y coma ni listas con guiones.
            """
        }
    }

    /// Ajuste final determinista: así el estilo se respeta aunque la limpieza esté
    /// desactivada o el modelo no haga caso.
    func apply(to text: String) -> String {
        switch self {
        case .normal:
            return text
        case .whatsapp:
            // Solo la última oración pierde el punto; las de en medio lo conservan.
            // Nunca ¿ ni ¡ en casual, aunque el modelo los ponga.
            let text = text
                .replacingOccurrences(of: "¿", with: "")
                .replacingOccurrences(of: "¡", with: "")
                .components(separatedBy: "\n")
                .map(Self.capitalizeFirstLetter)
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return Self.stripTrailingPeriod(text)
        }
    }

    /// «¿vienes?» → «¿Vienes?»: salta los signos de apertura y pone mayúscula a la primera letra.
    private static func capitalizeFirstLetter(_ line: String) -> String {
        guard let index = line.firstIndex(where: { $0.isLetter }), line[index].isLowercase else { return line }
        let prefix = line[..<index]
        guard prefix.allSatisfy({ $0.isWhitespace || "¿¡\"«(".contains($0) }) else { return line }
        // Marcas como «iPhone» o «eBay» ya traen sus mayúsculas: no las tocamos.
        let word = line[index...].prefix(while: { $0.isLetter })
        guard !word.contains(where: { $0.isUppercase }) else { return line }
        return prefix + line[index].uppercased() + line[line.index(after: index)...]
    }

    /// Quita el punto final del mensaje («hola.» → «hola»), pero respeta los puntos suspensivos.
    private static func stripTrailingPeriod(_ line: String) -> String {
        var line = line
        while let last = line.last, last.isWhitespace { line.removeLast() }
        if line.hasSuffix(".") && !line.hasSuffix("..") {
            line.removeLast()
        }
        return line
    }
}
