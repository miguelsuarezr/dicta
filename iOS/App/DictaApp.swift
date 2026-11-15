import SwiftUI

@main
struct DictaApp: App {
    @StateObject private var session = SessionManager.shared
    @StateObject private var settings = AppSettings.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(session: session, settings: settings)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .background else { return }
                    // El usuario volvió a su app tras abrir Dicta desde el teclado:
                    // dejamos marcado que el teclado empiece a grabar en cuanto aparezca.
                    if session.openedFromKeyboard, session.isSessionActive, SharedState.autoRecordOnReturn {
                        SharedState.armAutoRecord()
                    }
                    session.openedFromKeyboard = false
                }
                .onOpenURL { url in
                    guard url.scheme == AppConstants.urlScheme, url.host == "start" else { return }
                    session.openedFromKeyboard = true
                    Task { await session.startSession() }
                }
        }
    }
}
