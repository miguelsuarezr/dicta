import Foundation

enum DictationError: LocalizedError {
    case missingGroqKey
    case missingAnthropicKey
    case microphonePermissionDenied
    case microphoneUnavailable
    case http(service: String, status: Int, message: String)
    case invalidResponse(service: String)

    var errorDescription: String? {
        switch self {
        case .missingGroqKey:
            "Falta tu clave de API de Groq. Agrégala en Ajustes."
        case .missingAnthropicKey:
            "Falta tu clave de API de Anthropic (o cambia la limpieza a Groq)."
        case .microphonePermissionDenied:
            "Dicta no tiene permiso para usar el micrófono. Actívalo en Ajustes del sistema."
        case .microphoneUnavailable:
            "No se pudo acceder al micrófono."
        case let .http(service, status, message):
            switch status {
            case 401, 403: "\(service): la clave de API no es válida."
            case 429: "\(service): límite de uso alcanzado. Espera un momento."
            default: "\(service) respondió con error \(status): \(message)"
            }
        case let .invalidResponse(service):
            "\(service) devolvió una respuesta inesperada."
        }
    }

    /// Lee `{"error": {"message": "..."}}`, el formato que usan Groq y Anthropic.
    static func fromHTTP(service: String, status: Int, data: Data) -> DictationError {
        var message = String(data: data, encoding: .utf8) ?? ""
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? [String: Any],
           let text = error["message"] as? String {
            message = text
        }
        return .http(service: service, status: status, message: String(message.prefix(300)))
    }
}
