import Foundation

/// Identificadores compartidos entre la app de iPhone, el teclado y la app de Mac.
/// Si cambias el bundle ID en project.yml, cambia también el App Group aquí.
enum AppConstants {
    static let appGroup = "group.com.miguelsuarez.dicta"
    static let urlScheme = "dicta"
    static let keychainService = "com.miguelsuarez.dicta"

    /// URL que abre el teclado para iniciar una sesión de micrófono en la app.
    static let startSessionURL = URL(string: "\(urlScheme)://start")!

    /// Nombre del parámetro con el bundle ID de la app en la que escribías (`dicta://start?host=…`).
    static let hostQueryItem = "host"
    /// Cómo lo averiguó el teclado (para el diagnóstico que se ve en la app).
    static let hostSourceQueryItem = "source"

    /// `dicta://start`, con la app en la que escribías si el teclado la sabe.
    static func startSessionURL(hostBundleID: String?, source: String) -> URL {
        guard var components = URLComponents(url: startSessionURL, resolvingAgainstBaseURL: false)
        else { return startSessionURL }
        var items = [URLQueryItem(name: hostSourceQueryItem, value: source)]
        if let hostBundleID, isPlausibleBundleID(hostBundleID) {
            items.append(URLQueryItem(name: hostQueryItem, value: hostBundleID))
        }
        components.queryItems = items
        return components.url ?? startSessionURL
    }

    /// Solo letras, números, puntos y guiones, con al menos un punto (p. ej. `net.whatsapp.WhatsApp`).
    static func isPlausibleBundleID(_ id: String) -> Bool {
        guard id.count <= 155, id.contains("."), !id.hasPrefix(".") else { return false }
        return id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }
    }
}
