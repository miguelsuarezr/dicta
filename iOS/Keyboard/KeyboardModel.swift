import SwiftUI
import UIKit

enum KeyboardStatus {
    case noSession, ready, recording, processing
}

final class KeyboardModel: ObservableObject {
    @Published private(set) var status: KeyboardStatus = .noSession
    @Published private(set) var errorMessage: String?
    @Published private(set) var hasFullAccess = true
    @Published var showsGlobeKey = true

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
        refresh()
        // Respaldo por si se pierde alguna notificación Darwin.
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    func becameHidden() {
        pollTimer?.invalidate()
        pollTimer = nil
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

        if let text = SharedState.takePendingResult() {
            insertDictation(text)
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
            status = .processing
            optimisticUntil = Date().addingTimeInterval(1)
            DarwinNotifier.shared.post(.stopRecording)
        case .processing:
            break
        }
    }

    private func startRecording() {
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

    func nextKeyboard() {
        controller?.advanceToNextInputMode()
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
            return SharedState.autoRecordOnReturn
                ? "Toca el micrófono: se abre Dicta y, al volver, empieza a grabar."
                : "Toca el micrófono para abrir Dicta y activar la sesión."
        case .ready: return "Toca para dictar"
        case .recording: return "Escuchando… toca para terminar"
        case .processing: return "Transcribiendo…"
        }
    }

    var micColor: Color {
        switch status {
        case .noSession: .gray
        case .ready: .accentColor
        case .recording: .red
        case .processing: .orange
        }
    }

    var micIcon: String {
        switch status {
        case .noSession: "mic.slash"
        case .ready: "mic.fill"
        case .recording: "stop.fill"
        case .processing: "ellipsis"
        }
    }
}
