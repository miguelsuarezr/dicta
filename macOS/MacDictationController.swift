import AppKit
import ApplicationServices
import AVFoundation
import Combine
import ServiceManagement

/// Mantén presionada la tecla elegida → graba; suelta → transcribe y pega en la app activa.
/// Doble toque → graba "manos libres" hasta que vuelvas a presionar la tecla.
@MainActor
final class MacDictationController: ObservableObject {
    static let shared = MacDictationController()

    enum State { case idle, recording, processing }

    @Published private(set) var state: State = .idle
    @Published private(set) var lastTranscript = ""
    @Published private(set) var lastError: String?
    @Published private(set) var accessibilityGranted = AXIsProcessTrusted()

    /// Toques más cortos que esto se ignoran (evita dictados accidentales).
    private let minimumHold: TimeInterval = 0.3
    /// Tiempo máximo entre dos toques para contar como doble toque.
    private let doubleTapWindow: TimeInterval = 0.4

    /// true mientras se graba en modo manos libres (activado con doble toque).
    @Published private(set) var isHandsFree = false
    /// Cuándo terminó el último toque corto, para detectar el doble toque.
    private var lastTapEnd: Date?
    /// La tecla que detuvo el modo manos libres se suelta después: ese "soltar" se ignora.
    private var ignoreNextRelease = false

    private let recorder = AudioRecorder()
    private let hotkey = HotkeyMonitor()
    private var pressStart: Date?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        hotkey.choice = AppSettings.shared.hotkey
        hotkey.onPress = { [weak self] in self?.keyPressed() }
        hotkey.onRelease = { [weak self] in self?.keyReleased() }
        hotkey.onOtherKey = { [weak self] in self?.lastTapEnd = nil }
        hotkey.start()

        AppSettings.shared.$hotkey
            .sink { [weak self] choice in self?.hotkey.choice = choice }
            .store(in: &cancellables)

        // Revisa periódicamente si ya se concedió Accesibilidad (no hay notificación del sistema).
        Timer.publish(every: 2, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.accessibilityGranted = AXIsProcessTrusted() }
            .store(in: &cancellables)

        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        if !accessibilityGranted { requestAccessibility() }
        enableLaunchAtLoginOnFirstRun()
    }

    // MARK: Abrir al iniciar sesión

    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    private static let didSetupLoginItemKey = "didSetupLoginItem"

    /// La primera vez que Dicta se abre desde /Applications, se registra para arrancar con la Mac.
    /// (Desde la carpeta build no, para no registrar una copia de desarrollo.)
    private func enableLaunchAtLoginOnFirstRun() {
        let defaults = UserDefaults.standard
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"),
              !defaults.bool(forKey: Self.didSetupLoginItemKey)
        else { return }
        defaults.set(true, forKey: Self.didSetupLoginItemKey)
        setLaunchAtLogin(true)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            lastError = "No se pudo cambiar el inicio automático: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    var menuBarIcon: String {
        switch state {
        case .idle: "mic"
        case .recording: "mic.fill"
        case .processing: "ellipsis.circle"
        }
    }

    var statusLine: String {
        switch state {
        case .idle: "Mantén \(AppSettings.shared.hotkey.label) para dictar, o tócala dos veces"
        case .recording: isHandsFree
            ? "Escuchando… presiona \(AppSettings.shared.hotkey.label) para terminar"
            : "Escuchando…"
        case .processing: "Transcribiendo…"
        }
    }

    func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        accessibilityGranted = AXIsProcessTrustedWithOptions(options)
    }

    // MARK: Tecla

    private func keyPressed() {
        if state == .recording, isHandsFree {
            // Segunda vez en manos libres: terminamos.
            ignoreNextRelease = true
            end()
            return
        }
        guard state == .idle else { return }
        if let lastTapEnd, Date().timeIntervalSince(lastTapEnd) <= doubleTapWindow {
            self.lastTapEnd = nil
            begin()
            isHandsFree = state == .recording
        } else {
            begin()
        }
    }

    private func keyReleased() {
        if ignoreNextRelease {
            ignoreNextRelease = false
            return
        }
        guard state == .recording, !isHandsFree else { return }
        let held = Date().timeIntervalSince(pressStart ?? Date())
        if held < minimumHold {
            // Toque corto: puede ser el primero de un doble toque.
            lastTapEnd = Date()
        }
        end()
    }

    // MARK: Dictado

    private func begin() {
        guard state == .idle else { return }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            lastError = DictationError.microphonePermissionDenied.localizedDescription
            AVCaptureDevice.requestAccess(for: .audio) { _ in }
            return
        }
        do {
            try recorder.startEngine()
            try recorder.beginRecording()
            pressStart = Date()
            lastError = nil
            state = .recording
            NSSound(named: "Tink")?.play()
        } catch {
            recorder.stopEngine()
            lastError = error.localizedDescription
        }
    }

    private func end() {
        guard state == .recording else { return }
        let wasHandsFree = isHandsFree
        isHandsFree = false
        let held = Date().timeIntervalSince(pressStart ?? Date())
        let recording = recorder.endRecording()
        recorder.stopEngine()

        guard let recording else {
            state = .idle
            return
        }
        guard wasHandsFree || held >= minimumHold else {
            try? FileManager.default.removeItem(at: recording.url)
            state = .idle
            return
        }

        state = .processing
        NSSound(named: "Pop")?.play()
        let config = AppSettings.shared.config

        Task {
            do {
                let text = try await DictationPipeline(config: config)
                    .run(recording: recording)
                if !text.isEmpty {
                    lastTranscript = text
                    TextInserter.insert(text)
                }
            } catch {
                lastError = error.localizedDescription
                NSSound(named: "Basso")?.play()
            }
            try? FileManager.default.removeItem(at: recording.url)
            state = .idle
        }
    }

    func copyLastTranscript() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lastTranscript, forType: .string)
    }
}
