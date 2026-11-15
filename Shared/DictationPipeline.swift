import Foundation

struct DictationConfig {
    var language: DictationLanguage
    var cleanup: CleanupProvider
    var groqAPIKey: String
    var anthropicAPIKey: String
    var groqCleanupModel: String
    var claudeModel: String
    var vocabulary: [String]
    var style: DictationStyle = .normal
}

/// Audio → transcripción (Groq Whisper) → limpieza (Groq o Claude) → texto final.
struct DictationPipeline {
    let config: DictationConfig

    /// Grabaciones más cortas que esto se descartan (toques accidentales).
    static let minimumDuration: TimeInterval = 0.4
    /// Si hubo menos voz que esto, era silencio: no se envía nada a Groq (ahí es donde Whisper
    /// "alucina" frases como «Thank you» o «Bye»).
    static let minimumVoicedDuration: TimeInterval = 0.25

    func run(recording: AudioRecorder.Recording) async throws -> String {
        let text = try await transcribeAndClean(recording: recording)
        return text.isEmpty ? text : config.style.apply(to: text)
    }

    private func transcribeAndClean(recording: AudioRecorder.Recording) async throws -> String {
        guard recording.duration >= Self.minimumDuration,
              recording.voicedDuration >= Self.minimumVoicedDuration
        else { return "" }
        guard !config.groqAPIKey.isEmpty else { throw DictationError.missingGroqKey }

        let raw = try await GroqTranscriber(apiKey: config.groqAPIKey)
            .transcribe(fileURL: recording.url, language: config.language.whisperCode, vocabulary: config.vocabulary)
            .trimmed

        guard !raw.isEmpty, !Self.isLikelyHallucination(raw) else { return "" }

        do {
            switch config.cleanup {
            case .none:
                return raw
            case .groq:
                return try await TextCleaner.cleanWithGroq(
                    raw, apiKey: config.groqAPIKey, model: config.groqCleanupModel, vocabulary: config.vocabulary, style: config.style
                ).trimmed
            case .claude:
                guard !config.anthropicAPIKey.isEmpty else { throw DictationError.missingAnthropicKey }
                return try await TextCleaner.cleanWithClaude(
                    raw, apiKey: config.anthropicAPIKey, model: config.claudeModel, vocabulary: config.vocabulary, style: config.style
                ).trimmed
            }
        } catch DictationError.missingAnthropicKey {
            throw DictationError.missingAnthropicKey
        } catch {
            // Si falla la limpieza, mejor entregar el texto literal que nada.
            return raw
        }
    }

    /// Whisper a veces "inventa" estas frases cuando el audio es silencio o ruido.
    static func isLikelyHallucination(_ text: String) -> Bool {
        let normalized = text
            .lowercased()
            .trimmingCharacters(in: .punctuationCharacters.union(.whitespacesAndNewlines))
        if normalized.contains("amara.org") { return true }
        let known: Set<String> = [
            "gracias por ver", "gracias por ver el video", "gracias por ver el vídeo",
            "suscríbete", "subtítulos por la comunidad", "thank you for watching",
            "thanks for watching", "you",
        ]
        return known.contains(normalized)
    }
}
