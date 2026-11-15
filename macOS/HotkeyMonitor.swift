import AppKit

/// Detecta cuándo se presiona y se suelta la tecla elegida (Fn, ⌥ derecha o ⌘ derecha) en
/// cualquier app. Necesita el permiso de Accesibilidad.
final class HotkeyMonitor {
    var choice: HotkeyChoice = .fn {
        didSet { isDown = false }
    }
    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var isDown = false

    func start() {
        stop()
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handle(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handle(event)
            return event
        }
    }

    func stop() {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
    }

    private func handle(_ event: NSEvent) {
        guard event.keyCode == choice.keyCode else { return }
        let flag: NSEvent.ModifierFlags
        switch choice {
        case .fn: flag = .function
        case .rightOption: flag = .option
        case .rightCommand: flag = .command
        }
        let pressed = event.modifierFlags.contains(flag)
        if pressed, !isDown {
            isDown = true
            onPress?()
        } else if !pressed, isDown {
            isDown = false
            onRelease?()
        }
    }
}
