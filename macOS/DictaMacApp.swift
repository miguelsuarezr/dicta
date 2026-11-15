import SwiftUI

@main
struct DictaMacApp: App {
    @StateObject private var controller = MacDictationController.shared
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: controller)
        } label: {
            Image(systemName: controller.menuBarIcon)
        }

        Settings {
            MacSettingsView(settings: settings, controller: controller)
        }
    }
}

private struct MenuContent: View {
    @ObservedObject var controller: MacDictationController

    var body: some View {
        Text(controller.statusLine)
        if let error = controller.lastError {
            Text("⚠️ \(error)")
        }
        if !controller.accessibilityGranted {
            Button("Dar permiso de Accesibilidad…") { controller.requestAccessibility() }
        }

        Divider()

        if !controller.lastTranscript.isEmpty {
            Button("Copiar último dictado") { controller.copyLastTranscript() }
        }
        SettingsLink {
            Text("Ajustes…")
        }
        .keyboardShortcut(",")

        Divider()

        Button("Salir de Dicta") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
