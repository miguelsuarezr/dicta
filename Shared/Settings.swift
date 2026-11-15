import Foundation
import SwiftUI

enum DictationLanguage: String, CaseIterable, Identifiable {
    case auto, es, en

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: "Automático"
        case .es: "Español"
        case .en: "Inglés"
        }
    }

    /// Código ISO que se le pasa a Whisper (nil = detección automática).
    var whisperCode: String? { self == .auto ? nil : rawValue }
}

enum CleanupProvider: String, CaseIterable, Identifiable {
    case none, groq, claude

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: "Sin limpieza (texto literal)"
        case .groq: "Groq (gratis)"
        case .claude: "Claude Haiku"
        }
    }
}

#if os(macOS)
/// Tecla que se mantiene presionada para dictar en la Mac.
enum HotkeyChoice: String, CaseIterable, Identifiable {
    case fn, rightOption, rightCommand

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fn: "Fn / 🌐"
        case .rightOption: "Opción derecha (⌥)"
        case .rightCommand: "Comando derecho (⌘)"
        }
    }

    var keyCode: UInt16 {
        switch self {
        case .fn: 63
        case .rightOption: 61
        case .rightCommand: 54
        }
    }
}
#endif

/// Ajustes del usuario. En iPhone viven en el App Group para que el teclado también los vea.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    static let defaultGroqCleanupModel = "llama-3.3-70b-versatile"
    static let defaultClaudeModel = "claude-haiku-5-5"

    private let defaults: UserDefaults

    private enum Key {
        static let language = "settings.language"
        static let cleanup = "settings.cleanup"
        static let groqCleanupModel = "settings.groqCleanupModel"
        static let claudeModel = "settings.claudeModel"
        static let vocabulary = "settings.vocabulary"
        static let hotkey = "settings.hotkey"
        static let groqKey = "groq-api-key"
        static let anthropicKey = "anthropic-api-key"
    }

    @Published var language: DictationLanguage {
        didSet { defaults.set(language.rawValue, forKey: Key.language) }
    }

    @Published var cleanup: CleanupProvider {
        didSet { defaults.set(cleanup.rawValue, forKey: Key.cleanup) }
    }

    @Published var groqCleanupModel: String {
        didSet { defaults.set(groqCleanupModel, forKey: Key.groqCleanupModel) }
    }

    @Published var claudeModel: String {
        didSet { defaults.set(claudeModel, forKey: Key.claudeModel) }
    }

    /// Palabras o nombres separados por comas o saltos de línea.
    @Published var vocabulary: String {
        didSet { defaults.set(vocabulary, forKey: Key.vocabulary) }
    }

    @Published var groqAPIKey: String {
        didSet { KeychainStore.set(groqAPIKey.trimmed, for: Key.groqKey) }
    }

    @Published var anthropicAPIKey: String {
        didSet { KeychainStore.set(anthropicAPIKey.trimmed, for: Key.anthropicKey) }
    }

    #if os(macOS)
    @Published var hotkey: HotkeyChoice {
        didSet { defaults.set(hotkey.rawValue, forKey: Key.hotkey) }
    }
    #endif

    private init() {
        #if os(iOS)
        defaults = UserDefaults(suiteName: AppConstants.appGroup) ?? .standard
        #else
        defaults = .standard
        #endif

        language = DictationLanguage(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .auto
        cleanup = CleanupProvider(rawValue: defaults.string(forKey: Key.cleanup) ?? "") ?? .groq
        groqCleanupModel = defaults.string(forKey: Key.groqCleanupModel) ?? Self.defaultGroqCleanupModel
        claudeModel = defaults.string(forKey: Key.claudeModel) ?? Self.defaultClaudeModel
        vocabulary = defaults.string(forKey: Key.vocabulary) ?? ""
        groqAPIKey = KeychainStore.get(Key.groqKey) ?? ""
        anthropicAPIKey = KeychainStore.get(Key.anthropicKey) ?? ""
        #if os(macOS)
        hotkey = HotkeyChoice(rawValue: defaults.string(forKey: Key.hotkey) ?? "") ?? .fn
        #endif
    }

    var vocabularyTerms: [String] {
        vocabulary
            .split(whereSeparator: { $0 == "," || $0.isNewline })
            .map { String($0).trimmed }
            .filter { !$0.isEmpty }
    }

    /// Copia inmutable de los ajustes para usar fuera del hilo principal.
    var config: DictationConfig {
        DictationConfig(
            language: language,
            cleanup: cleanup,
            groqAPIKey: groqAPIKey.trimmed,
            anthropicAPIKey: anthropicAPIKey.trimmed,
            groqCleanupModel: groqCleanupModel.trimmed.isEmpty ? Self.defaultGroqCleanupModel : groqCleanupModel.trimmed,
            claudeModel: claudeModel.trimmed.isEmpty ? Self.defaultClaudeModel : claudeModel.trimmed,
            vocabulary: vocabularyTerms
        )
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
