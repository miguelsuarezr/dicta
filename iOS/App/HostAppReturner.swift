import UIKit

/// Vuelve a abrir la app en la que estabas escribiendo, para no tener que deslizar hacia atrás.
///
/// iOS no tiene una forma pública de hacerlo. Primero se usa `LSApplicationWorkspace`, una clase
/// privada de iOS (Dicta no va a la App Store, así que no pasa por revisión). Si iOS no la deja,
/// se prueba el esquema de URL conocido de esa app (WhatsApp, Notas…). Si nada funciona, Dicta
/// sigue mostrando cómo volver a mano.
@MainActor
enum HostAppReturner {
    /// Esquemas de URL que abren la app sin hacer nada más. Solo apps que conocemos.
    private static let knownSchemes: [String: String] = [
        "net.whatsapp.WhatsApp": "whatsapp://",
        "com.apple.mobilenotes": "mobilenotes://",
        "com.apple.mobilemail": "message://",
        "ph.telegra.Telegraph": "tg://",
        "com.burbn.instagram": "instagram://",
        "com.tinyspeck.chatlyio": "slack://",
        "com.google.Gmail": "googlegmail://",
        "notion.id": "notion://",
    ]

    /// Intenta abrir la app. Devuelve una línea corta de diagnóstico con lo que pasó.
    static func open(bundleID: String) async -> String {
        guard AppConstants.isPlausibleBundleID(bundleID),
              bundleID != Bundle.main.bundleIdentifier
        else { return "app no válida" }

        let workspace = openWithWorkspace(bundleID)
        if workspace == .opened { return "abierta con LSApplicationWorkspace" }

        if let scheme = knownSchemes[bundleID], let url = URL(string: scheme) {
            let opened = await UIApplication.shared.open(url)
            return "LSApplicationWorkspace: \(workspace.rawValue) · esquema \(scheme): \(opened ? "sí" : "no")"
        }
        return "LSApplicationWorkspace: \(workspace.rawValue) · sin esquema conocido"
    }

    private enum WorkspaceResult: String {
        case opened = "sí"
        case refused = "iOS dijo que no"
        case unavailable = "no existe en este iOS"
    }

    private static func openWithWorkspace(_ bundleID: String) -> WorkspaceResult {
        guard let workspaceClass = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type
        else { return .unavailable }

        let defaultSelector = NSSelectorFromString("defaultWorkspace")
        guard workspaceClass.responds(to: defaultSelector),
              let workspace = workspaceClass.perform(defaultSelector)?.takeUnretainedValue() as? NSObject
        else { return .unavailable }

        let openSelector = NSSelectorFromString("openApplicationWithBundleID:")
        guard workspace.responds(to: openSelector) else { return .unavailable }

        typealias OpenApp = @convention(c) (AnyObject, Selector, NSString) -> Bool
        let function = unsafeBitCast(workspace.method(for: openSelector), to: OpenApp.self)
        return function(workspace, openSelector, bundleID as NSString) ? .opened : .refused
    }
}
