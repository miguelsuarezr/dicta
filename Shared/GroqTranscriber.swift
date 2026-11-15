import Foundation

/// Transcribe audio con Whisper en Groq (API compatible con OpenAI).
struct GroqTranscriber {
    let apiKey: String
    var model = "whisper-large-v3-turbo"

    private static let endpoint = URL(string: "https://api.groq.com/openai/v1/audio/transcriptions")!

    func transcribe(fileURL: URL, language: String?, vocabulary: [String]) async throws -> String {
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func addField(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\n")
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
            body.append("\(value)\r\n")
        }

        addField("model", model)
        // verbose_json trae, por segmento, la probabilidad de que no haya voz.
        addField("response_format", "verbose_json")
        addField("temperature", "0")
        if let language { addField("language", language) }
        // El "prompt" de Whisper sesga la ortografía de nombres propios y términos técnicos.
        if !vocabulary.isEmpty { addField("prompt", vocabulary.joined(separator: ", ")) }

        let audio = try Data(contentsOf: fileURL)
        body.append("--\(boundary)\r\n")
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileURL.lastPathComponent)\"\r\n")
        body.append("Content-Type: audio/mp4\r\n\r\n")
        body.append(audio)
        body.append("\r\n--\(boundary)--\r\n")
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            throw DictationError.fromHTTP(service: "Groq", status: status, data: data)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = json["text"] as? String
        else { throw DictationError.invalidResponse(service: "Groq") }

        guard let segments = json["segments"] as? [[String: Any]], !segments.isEmpty else {
            return text
        }
        return segments
            .filter { !Self.isLikelySilence($0) }
            .compactMap { $0["text"] as? String }
            .joined()
    }

    /// Mismo criterio que usa Whisper internamente para descartar segmentos sin voz,
    /// un poco más estricto porque aquí el silencio es el caso común (dejar el botón presionado).
    private static func isLikelySilence(_ segment: [String: Any]) -> Bool {
        let noSpeech = (segment["no_speech_prob"] as? NSNumber)?.doubleValue ?? 0
        let avgLogProb = (segment["avg_logprob"] as? NSNumber)?.doubleValue ?? 0
        return noSpeech > 0.85 || (noSpeech > 0.5 && avgLogProb < -0.7)
    }
}

extension Data {
    mutating func append(_ string: String) {
        append(Data(string.utf8))
    }
}
