import AVFoundation
import SwiftUI

/// Mantiene la "sesión de micrófono" de la app en segundo plano y atiende al teclado.
///
/// Flujo: el teclado abre `dicta://start` → la app activa el micrófono y queda viva en
/// segundo plano (modo audio) → el teclado envía start/stop por notificaciones Darwin →
/// la app transcribe y deja el texto en el App Group → el teclado lo inserta.
@MainActor
final class SessionManager: ObservableObject {
    static let shared = SessionManager()

    @Published private(set) var status: SessionStatus = .idle
    @Published private(set) var lastTranscript = ""
    @Published private(set) var lastError: String?
    /// true cuando la sesión se abrió desde el teclado (para mostrar "vuelve a tu app").
    @Published var openedFromKeyboard = false

    /// Minutos sin dictar tras los que se cierra la sesión para ahorrar batería.
    @Published var timeoutMinutes: Int {
        didSet { UserDefaults.standard.set(timeoutMinutes, forKey: Self.timeoutKey) }
    }
    private static let timeoutKey = "session.timeoutMinutes"

    private let recorder = AudioRecorder()
    /// Volumen reciente de la voz, para las ondas del botón «Probar aquí».
    let meter = LevelMeter()
    private var heartbeatTimer: Timer?
    private var lastActivity = Date()
    private var interruptionObserver: NSObjectProtocol?

    var isSessionActive: Bool { status != .idle }

    private init() {
        let savedTimeout = UserDefaults.standard.integer(forKey: Self.timeoutKey)
        timeoutMinutes = savedTimeout > 0 ? savedTimeout : 10

        SharedState.status = .idle
        SharedState.clearHeartbeat()

        recorder.onLevel = { [weak self] level in
            DispatchQueue.main.async { self?.handleLevel(level) }
        }

        let notifier = DarwinNotifier.shared
        notifier.observe(.startRecording, owner: self) { [weak self] in self?.startRecording() }
        notifier.observe(.stopRecording, owner: self) { [weak self] in self?.stopRecording() }
        notifier.observe(.cancelRecording, owner: self) { [weak self] in self?.cancelRecording() }

        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            // Una llamada u otra app tomó el micrófono: cerramos la sesión limpiamente.
            Task { @MainActor in self?.endSession() }
        }
    }

    // MARK: Sesión

    func startSession() async {
        if isSessionActive { return }
        lastError = nil

        guard await AVAudioApplication.requestRecordPermission() else {
            report(DictationError.microphonePermissionDenied)
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker])
            try audioSession.setActive(true)
            try recorder.startEngine()
        } catch {
            report(error)
            return
        }

        lastActivity = Date()
        setStatus(.listening)
        SharedState.beat()
        heartbeatTimer?.invalidate()
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func endSession() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        if let recording = recorder.endRecording() {
            try? FileManager.default.removeItem(at: recording.url)
        }
        recorder.stopEngine()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        openedFromKeyboard = false
        SharedState.clearHeartbeat()
        setStatus(.idle)
    }

    private func tick() {
        guard isSessionActive else { return }
        SharedState.beat()
        let idle = Date().timeIntervalSince(lastActivity)
        if status == .listening, idle > TimeInterval(timeoutMinutes * 60) {
            endSession()
        }
    }

    // MARK: Grabación

    func toggleRecording() {
        switch status {
        case .listening: startRecording()
        case .recording: stopRecording()
        default: break
        }
    }

    func startRecording() {
        guard status == .listening else { return }
        do {
            try recorder.beginRecording()
            lastError = nil
            SharedState.lastError = nil
            lastActivity = Date()
            setStatus(.recording)
        } catch {
            report(error)
        }
    }

    func stopRecording() {
        guard status == .recording else { return }
        lastActivity = Date()
        guard let recording = recorder.endRecording() else {
            setStatus(.listening)
            return
        }
        setStatus(.processing)

        var config = AppSettings.shared.config
        config.style = SharedState.dictationStyle
        Task {
            do {
                let text = try await DictationPipeline(config: config)
                    .run(recording: recording)
                if !text.isEmpty {
                    lastTranscript = text
                    SharedState.publishResult(text)
                }
            } catch {
                report(error)
            }
            try? FileManager.default.removeItem(at: recording.url)
            lastActivity = Date()
            setStatus(isSessionActive ? .listening : .idle)
        }
    }

    func cancelRecording() {
        guard status == .recording else { return }
        if let recording = recorder.endRecording() {
            try? FileManager.default.removeItem(at: recording.url)
        }
        setStatus(.listening)
    }

    private func handleLevel(_ level: Float) {
        guard status == .recording else { return }
        meter.push(level)
        SharedState.audioLevel = level
    }

    // MARK: Utilidades

    private func setStatus(_ newStatus: SessionStatus) {
        if newStatus == .recording, status != .recording { meter.reset() }
        if newStatus != .recording { SharedState.audioLevel = 0 }
        status = newStatus
        SharedState.status = newStatus
        DarwinNotifier.shared.post(.stateChanged)
    }

    private func report(_ error: Error) {
        let message = error.localizedDescription
        lastError = message
        SharedState.lastError = message
        DarwinNotifier.shared.post(.stateChanged)
    }
}
