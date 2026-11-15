import Foundation

enum SessionStatus: String {
    case idle        // no hay sesión de micrófono
    case listening   // sesión activa, esperando que el teclado pida grabar
    case recording   // grabando
    case processing  // transcribiendo / limpiando
}

/// Estado que comparten la app de iPhone y el teclado a través del App Group.
enum SharedState {
    private static let defaults = UserDefaults(suiteName: AppConstants.appGroup) ?? .standard

    private enum Key {
        static let status = "session.status"
        static let heartbeat = "session.heartbeat"
        static let resultID = "result.id"
        static let resultText = "result.text"
        static let resultDate = "result.date"
        static let consumedResultID = "result.consumedID"
        static let lastError = "session.lastError"
        static let autoRecordOnReturn = "settings.autoRecordOnReturn"
        static let autoRecordRequest = "session.autoRecordRequest"
        static let dictationStyle = "settings.dictationStyle"
        static let history = "history.entries"
        static let audioLevel = "session.audioLevel"
    }

    // MARK: Estilo del dictado

    /// Lo elige el teclado; la app lo lee al limpiar cada dictado.
    static var dictationStyle: DictationStyle {
        get { DictationStyle(rawValue: defaults.string(forKey: Key.dictationStyle) ?? "") ?? .normal }
        set { defaults.set(newValue.rawValue, forKey: Key.dictationStyle) }
    }

    // MARK: Historial de transcripciones

    struct HistoryEntry: Codable, Identifiable, Equatable {
        let id: UUID
        let text: String
        let date: Date
    }

    static let historyLimit = 10

    /// Últimas transcripciones, la más reciente primero.
    static var history: [HistoryEntry] {
        guard let data = defaults.data(forKey: Key.history) else { return [] }
        let entries = (try? JSONDecoder().decode([HistoryEntry].self, from: data)) ?? []
        return Array(entries.prefix(historyLimit))
    }

    static func appendToHistory(_ text: String) {
        var entries = history
        entries.insert(HistoryEntry(id: UUID(), text: text, date: Date()), at: 0)
        if entries.count > historyLimit { entries.removeLast(entries.count - historyLimit) }
        defaults.set(try? JSONEncoder().encode(entries), forKey: Key.history)
    }

    static func clearHistory() {
        defaults.removeObject(forKey: Key.history)
    }

    // MARK: Volumen de la voz

    /// Último volumen medido por la app mientras graba (0…1). El teclado lo lee para animar las ondas.
    static var audioLevel: Float {
        get { defaults.float(forKey: Key.audioLevel) }
        set { defaults.set(newValue, forKey: Key.audioLevel) }
    }

    // MARK: Grabar automáticamente al volver

    /// Si está activo, al volver a tu app después de abrir Dicta, el teclado empieza a grabar solo.
    static var autoRecordOnReturn: Bool {
        get { defaults.object(forKey: Key.autoRecordOnReturn) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.autoRecordOnReturn) }
    }

    /// La app la marca cuando el usuario sale de ella después de que el teclado la abrió.
    /// (Si la marcara el teclado al abrir la app, podría consumirse mientras Dicta sigue en pantalla.)
    static func armAutoRecord() {
        defaults.set(Date().timeIntervalSince1970, forKey: Key.autoRecordRequest)
    }

    /// Consume la petición (una sola vez) si tiene menos de `maxAge` segundos.
    static func takeAutoRecordRequest(maxAge: TimeInterval = 30) -> Bool {
        let requested = defaults.double(forKey: Key.autoRecordRequest)
        guard requested > 0 else { return false }
        defaults.removeObject(forKey: Key.autoRecordRequest)
        return Date().timeIntervalSince1970 - requested <= maxAge
    }

    /// Segundos sin latido tras los cuales el teclado da la sesión por muerta.
    static let heartbeatTolerance: TimeInterval = 3

    static var status: SessionStatus {
        get { SessionStatus(rawValue: defaults.string(forKey: Key.status) ?? "") ?? .idle }
        set { defaults.set(newValue.rawValue, forKey: Key.status) }
    }

    static func beat() {
        defaults.set(Date().timeIntervalSince1970, forKey: Key.heartbeat)
    }

    static func clearHeartbeat() {
        defaults.removeObject(forKey: Key.heartbeat)
    }

    static var isSessionAlive: Bool {
        let last = defaults.double(forKey: Key.heartbeat)
        guard last > 0 else { return false }
        return Date().timeIntervalSince1970 - last < heartbeatTolerance && status != .idle
    }

    static var lastError: String? {
        get { defaults.string(forKey: Key.lastError) }
        set { defaults.set(newValue, forKey: Key.lastError) }
    }

    // MARK: Resultado del dictado

    static func publishResult(_ text: String) {
        defaults.set(text, forKey: Key.resultText)
        defaults.set(Date().timeIntervalSince1970, forKey: Key.resultDate)
        defaults.set(UUID().uuidString, forKey: Key.resultID)
        appendToHistory(text)
    }

    /// Devuelve el resultado pendiente (una sola vez) si tiene menos de `maxAge` segundos.
    static func takePendingResult(maxAge: TimeInterval = 60) -> String? {
        guard
            let id = defaults.string(forKey: Key.resultID),
            id != defaults.string(forKey: Key.consumedResultID),
            let text = defaults.string(forKey: Key.resultText)
        else { return nil }

        defaults.set(id, forKey: Key.consumedResultID)
        let age = Date().timeIntervalSince1970 - defaults.double(forKey: Key.resultDate)
        return age <= maxAge ? text : nil
    }
}
