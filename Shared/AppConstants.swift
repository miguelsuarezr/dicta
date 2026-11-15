import Foundation

/// Identificadores compartidos entre la app de iPhone, el teclado y la app de Mac.
/// Si cambias el bundle ID en project.yml, cambia también el App Group aquí.
enum AppConstants {
    static let appGroup = "group.com.miguelsuarez.dicta"
    static let urlScheme = "dicta"
    static let keychainService = "com.miguelsuarez.dicta"

    /// URL que abre el teclado para iniciar una sesión de micrófono en la app.
    static let startSessionURL = URL(string: "\(urlScheme)://start")!
}
