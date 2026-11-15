import SwiftUI

/// Secciones de ajustes comunes a iPhone y Mac. Úsalo dentro de un `Form`.
struct SettingsForm: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Section {
            SecureField("Clave de API de Groq", text: $settings.groqAPIKey)
                .keyFieldStyle()
            Link("Conseguir una clave gratis en console.groq.com",
                 destination: URL(string: "https://console.groq.com/keys")!)
            Picker("Idioma", selection: $settings.language) {
                ForEach(DictationLanguage.allCases) { Text($0.label).tag($0) }
            }
        } header: {
            Text("Transcripción")
        }

        Section {
            Picker("Limpieza", selection: $settings.cleanup) {
                ForEach(CleanupProvider.allCases) { Text($0.label).tag($0) }
            }
            switch settings.cleanup {
            case .none:
                EmptyView()
            case .groq:
                TextField("Modelo de Groq", text: $settings.groqCleanupModel)
                    .keyFieldStyle()
            case .claude:
                SecureField("Clave de API de Anthropic", text: $settings.anthropicAPIKey)
                    .keyFieldStyle()
                Link("Conseguir una clave en platform.claude.com",
                     destination: URL(string: "https://platform.claude.com/settings/keys")!)
                TextField("Modelo de Claude", text: $settings.claudeModel)
                    .keyFieldStyle()
            }
        } header: {
            Text("Limpieza del texto")
        } footer: {
            Text("Quita muletillas, corrige la puntuación y aplica tus autocorrecciones. Si falla, se pega el texto literal.")
        }

        Section {
            TextField("Ej.: Remotion, Claude, LATAM", text: $settings.vocabulary, axis: .vertical)
                .lineLimit(2...5)
        } header: {
            Text("Vocabulario personal")
        } footer: {
            Text("Nombres o palabras que quieres que se escriban siempre así. Sepáralos con comas.")
        }
    }
}

private extension View {
    func keyFieldStyle() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never).autocorrectionDisabled()
        #else
        self.autocorrectionDisabled()
        #endif
    }
}
