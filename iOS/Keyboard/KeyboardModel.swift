import SwiftUI
import UIKit

enum KeyboardStatus {
    case noSession, ready, recording, processing
}

final class KeyboardModel: ObservableObject {
    @Published private(set) var status: KeyboardStatus = .noSession {
        didSet { if status != oldValue { statusChanged(from: oldValue) } }
    }
    /// Check verde breve después de insertar un dictado.
    @Published private(set) var justFinished = false
    /// Volumen de la voz que publica la app mientras graba, para las ondas del botón.
    let meter = LevelMeter()
    private var levelTimer: Timer?
    private var finishedReset: DispatchWorkItem?
    @Published private(set) var errorMessage: String?
    @Published private(set) var hasFullAccess = true
    /// Pantalla casi cuadrada = iPhone Duo abierto: se muestra el historial al lado.
    @Published var isUnfolded = false
    /// El panel «Recientes» empieza oculto cada vez que aparece el teclado; se abre con su botón.
    @Published var isHistoryVisible = false
    @Published private(set) var history: [SharedState.HistoryEntry] = []
    @Published var style: DictationStyle = SharedState.dictationStyle {
        didSet { SharedState.dictationStyle = style }
    }

    private var isDeletingAll = false

    private weak var controller: KeyboardViewController?
    private var pollTimer: Timer?
    private var observing = false
    private var optimisticUntil: Date?

    private var hostObservers: [NSObjectProtocol] = []

    init(controller: KeyboardViewController) {
        self.controller = controller

        // Al volver a la app anfitriona, iOS no siempre vuelve a llamar viewWillAppear del
        // teclado. Estas notificaciones sí llegan cuando la app anfitriona se reactiva.
        let center = NotificationCenter.default
        for name in [Notification.Name.NSExtensionHostDidBecomeActive, .NSExtensionHostWillEnterForeground] {
            hostObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.hostBecameActive()
            })
        }
    }

    deinit {
        hostObservers.forEach(NotificationCenter.default.removeObserver)
    }

    private var isOnScreen: Bool { controller?.view.window != nil }

    private func hostBecameActive() {
        guard isOnScreen else { return }
        becameVisible()
        // La app tarda un instante en publicar el estado al pasar a segundo plano: reintentamos.
        for delay in [0.3, 0.8, 1.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.refresh() }
        }
    }

    // MARK: Ciclo de vida

    func becameVisible() {
        hasFullAccess = controller?.hasFullAccess ?? false
        if !observing {
            observing = true
            DarwinNotifier.shared.observe(.stateChanged, owner: self) { [weak self] in self?.refresh() }
        }
        style = SharedState.dictationStyle
        reloadHistory()
        refresh()
        // Respaldo por si se pierde alguna notificación Darwin.
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    func becameHidden() {
        isHistoryVisible = false
        pollTimer?.invalidate()
        pollTimer = nil
        stopLevelTimer()
        // Si el usuario cambia de teclado a mitad de una grabación, la cancelamos.
        if status == .recording { DarwinNotifier.shared.post(.cancelRecording) }
    }

    func refresh() {
        hasFullAccess = controller?.hasFullAccess ?? false
        guard hasFullAccess else {
            status = .noSession
            return
        }

        if let optimisticUntil, Date() < optimisticUntil {
            // Acabamos de pedir start/stop: esperamos a que la app confirme antes de redibujar.
        } else if SharedState.isSessionAlive {
            switch SharedState.status {
            case .idle: status = .noSession
            case .listening: status = .ready
            case .recording: status = .recording
            case .processing: status = .processing
            }
        } else {
            status = .noSession
        }
        errorMessage = SharedState.lastError

        // Volvimos de abrir Dicta: empezamos a grabar sin que el usuario toque nada.
        if status == .ready, isOnScreen, SharedState.autoRecordOnReturn, SharedState.takeAutoRecordRequest() {
            startRecording()
        }

        // iOS (sobre todo Mensajes) mantiene varias copias del teclado vivas a la vez, algunas
        // ocultas. Solo la que está en pantalla puede tomar el resultado; si no, una copia oculta
        // lo marcaba como usado y lo «insertaba» en un campo que ya no existe.
        if isOnScreen, !isInsertingResult, let text = SharedState.takePendingResult() {
            isInsertingResult = true
            insertDictationVerified(text, attempt: 0)
            reloadHistory()
            Haptics.textInserted()
            flashFinished()
        }
    }

    private var isInsertingResult = false

    /// Inserta el dictado y comprueba que la app lo recibió. Justo al volver a la app anfitriona,
    /// el campo de texto a veces todavía no está conectado e iOS descarta el texto en silencio.
    private func insertDictationVerified(_ text: String, attempt: Int) {
        guard controller != nil else {
            isInsertingResult = false
            return
        }
        insertDictation(text)

        let marker = String(text.trimmingCharacters(in: .whitespacesAndNewlines).suffix(12))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, let proxy = self.controller?.textDocumentProxy else {
                self?.isInsertingResult = false
                return
            }
            let landed: Bool
            if let after = proxy.documentContextBeforeInput {
                landed = marker.isEmpty
                    || after.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix(marker)
            } else {
                // La app no deja leer el texto: si el campo tiene algo, damos por bueno que llegó.
                landed = proxy.hasText
            }
            if landed || attempt >= 3 || !self.isOnScreen {
                self.isInsertingResult = false
            } else {
                self.insertDictationVerified(text, attempt: attempt + 1)
            }
        }
    }

    // MARK: Acciones

    func micTapped() {
        guard hasFullAccess else { return }
        switch status {
        case .noSession:
            controller?.openContainingApp()
        case .ready:
            startRecording()
        case .recording:
            Haptics.stopRecording()
            status = .processing
            optimisticUntil = Date().addingTimeInterval(1)
            DarwinNotifier.shared.post(.stopRecording)
        case .processing:
            break
        }
    }

    private func startRecording() {
        Haptics.startRecording()
        errorMessage = nil
        status = .recording
        optimisticUntil = Date().addingTimeInterval(1)
        DarwinNotifier.shared.post(.startRecording)
    }

    func insert(_ text: String) {
        controller?.textDocumentProxy.insertText(text)
    }

    func deleteBackward() {
        controller?.textDocumentProxy.deleteBackward()
    }

    /// Borra la palabra anterior al cursor (y los espacios que la siguen), como ⌥⌫ en la Mac.
    func deleteWordBackward() {
        guard let proxy = controller?.textDocumentProxy else { return }
        let before = proxy.documentContextBeforeInput ?? ""
        guard !before.isEmpty else {
            proxy.deleteBackward()
            return
        }
        var chars = Array(before)
        var count = 0
        while let last = chars.last, last.isWhitespace { chars.removeLast(); count += 1 }
        while let last = chars.last, !last.isWhitespace { chars.removeLast(); count += 1 }
        for _ in 0..<max(count, 1) { proxy.deleteBackward() }
    }

    /// Borra todo el texto del campo. iOS solo deja ver el texto cercano al cursor,
    /// así que se borra por tramos hasta que no quede nada.
    func deleteAll() {
        guard !isDeletingAll, controller != nil else { return }
        isDeletingAll = true
        deleteAllStep(iteration: 0)
    }

    private func deleteAllStep(iteration: Int) {
        guard let proxy = controller?.textDocumentProxy, iteration < 60 else {
            isDeletingAll = false
            return
        }
        let after = proxy.documentContextAfterInput ?? ""
        let before = proxy.documentContextBeforeInput ?? ""

        if !after.isEmpty {
            // Primero llevamos el cursor al final para poder borrar hacia atrás.
            proxy.adjustTextPosition(byCharacterOffset: after.utf16.count)
        } else if !before.isEmpty {
            for _ in before { proxy.deleteBackward() }
        } else {
            isDeletingAll = false
            return
        }
        // Damos tiempo a que la app anfitriona actualice el contexto antes del siguiente tramo.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.deleteAllStep(iteration: iteration + 1)
        }
    }

    // MARK: Historial

    /// Controlador del teclado, para conectar la tecla del globo al selector de teclados de iOS.
    var inputController: UIInputViewController? { controller }

    func reloadHistory() {
        let entries = SharedState.history
        if entries != history { history = entries }
    }

    func insertFromHistory(_ entry: SharedState.HistoryEntry) {
        insertDictation(entry.text)
    }


    /// Inserta el dictado agregando un espacio si el texto anterior no termina en espacio.
    private func insertDictation(_ text: String) {
        guard let proxy = controller?.textDocumentProxy else { return }
        var output = text
        if let last = proxy.documentContextBeforeInput?.last, !last.isWhitespace {
            output = " " + output
        }
        proxy.insertText(output)
    }

    // MARK: Ondas y check

    private func statusChanged(from old: KeyboardStatus) {
        if status == .recording {
            meter.reset()
            startLevelTimer()
        } else {
            stopLevelTimer()
        }
    }

    /// Lee el volumen que deja la app en el App Group ~15 veces por segundo.
    private func startLevelTimer() {
        guard levelTimer == nil else { return }
        levelTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 15, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.meter.push(SharedState.audioLevel)
        }
    }

    private func stopLevelTimer() {
        levelTimer?.invalidate()
        levelTimer = nil
    }

    private func flashFinished() {
        justFinished = true
        finishedReset?.cancel()
        let reset = DispatchWorkItem { [weak self] in self?.justFinished = false }
        finishedReset = reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: reset)
    }

    var micPhase: MicPillButton.Phase {
        if !hasFullAccess { return .unavailable }
        if justFinished, status == .ready { return .done }
        switch status {
        case .noSession: return .unavailable
        case .ready: return .ready
        case .recording: return .recording
        case .processing: return .processing
        }
    }

    // MARK: Presentación

    var statusText: String {
        if !hasFullAccess {
            return "Activa «Permitir acceso total» para Dicta en Ajustes › General › Teclado."
        }
        if let errorMessage, status != .recording {
            return errorMessage
        }
        switch status {
        case .noSession:
            return "" // se sobreentiende: tocar el micrófono abre Dicta
        case .ready: return "Toca para dictar"
        case .recording: return "Escuchando… toca para terminar"
        case .processing: return "Transcribiendo…"
        }
    }
}
