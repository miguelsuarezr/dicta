import Foundation

/// Mensajes entre procesos (teclado ⇄ app). Las notificaciones Darwin no llevan datos:
/// solo avisan "pasó algo"; los datos viajan por `SharedState` (App Group).
enum DarwinMessage: String, CaseIterable {
    case startRecording = "com.miguelsuarez.dicta.start"
    case stopRecording = "com.miguelsuarez.dicta.stop"
    case cancelRecording = "com.miguelsuarez.dicta.cancel"
    case stateChanged = "com.miguelsuarez.dicta.state"
}

/// Envoltorio mínimo sobre CFNotificationCenterGetDarwinNotifyCenter.
/// Usar siempre desde el hilo principal.
final class DarwinNotifier {
    static let shared = DarwinNotifier()

    private struct Entry {
        weak var owner: AnyObject?
        let handler: () -> Void
    }

    private var entries: [String: [Entry]] = [:]
    private let center = CFNotificationCenterGetDarwinNotifyCenter()

    private init() {}

    func post(_ message: DarwinMessage) {
        CFNotificationCenterPostNotification(
            center, CFNotificationName(message.rawValue as CFString), nil, nil, true
        )
    }

    /// El handler deja de llamarse cuando `owner` se libera.
    func observe(_ message: DarwinMessage, owner: AnyObject, handler: @escaping () -> Void) {
        let name = message.rawValue
        if entries[name] == nil {
            entries[name] = []
            let observer = Unmanaged.passUnretained(self).toOpaque()
            CFNotificationCenterAddObserver(
                center,
                observer,
                { _, observer, name, _, _ in
                    guard let observer, let name else { return }
                    let notifier = Unmanaged<DarwinNotifier>.fromOpaque(observer).takeUnretainedValue()
                    let key = name.rawValue as String
                    DispatchQueue.main.async { notifier.fire(key) }
                },
                name as CFString,
                nil,
                .deliverImmediately
            )
        }
        entries[name]?.append(Entry(owner: owner, handler: handler))
    }

    private func fire(_ name: String) {
        entries[name]?.removeAll { $0.owner == nil }
        entries[name]?.forEach { $0.handler() }
    }
}
