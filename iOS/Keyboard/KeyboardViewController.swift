import KeyboardHostBundleID
import SwiftUI
import UIKit

/// Extensión de teclado. Los teclados de iOS no pueden usar el micrófono, así que este
/// teclado solo controla la app Dicta (que sí graba) e inserta el texto que ella devuelve.
final class KeyboardViewController: UIInputViewController {
    private lazy var model = KeyboardModel(controller: self)
    private var heightConstraint: NSLayoutConstraint?
    /// App en la que se abrió el teclado esta vez (se averigua al aparecer).
    private var hostOnAppear: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        // El teclado sigue el modo claro/oscuro del iPhone, como el de Apple.
        let host = UIHostingController(rootView: KeyboardView(model: model))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)

        let height = view.heightAnchor.constraint(equalToConstant: 250)
        height.priority = .defaultHigh
        height.isActive = true
        heightConstraint = height
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateFoldState()
    }

    /// Un iPhone normal (o el Duo cerrado) mide ~0.46 de ancho por alto; el Duo abierto, ~0.69.
    /// Se mira la pantalla completa: la ventana del teclado es solo la franja del teclado, y
    /// el ancho solo no distingue el Duo abierto de un Pro Max.
    private func updateFoldState() {
        let bounds = view.window?.windowScene?.screen.bounds ?? UIScreen.main.bounds
        guard bounds.width > 0, bounds.height > 0 else { return }
        let ratio = min(bounds.width, bounds.height) / max(bounds.width, bounds.height)
        let unfolded = ratio >= 0.6
        if model.isUnfolded != unfolded { model.isUnfolded = unfolded }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // No se consulta needsInputModeSwitchKey: en iOS 27.2.1 se cae dentro de UIKit al
        // aparecer el teclado. La tecla del globo se muestra siempre.
        model.becameVisible()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hostOnAppear = KeyboardHost.resolve(from: self, runloopWaitSeconds: 0.1)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        model.becameHidden()
        hostOnAppear = nil
        KeyboardHost.invalidateCache()
    }

    // MARK: Abrir la app contenedora

    /// Las extensiones no pueden llamar a `UIApplication.shared.open`. Recorremos la cadena de
    /// responders hasta el objeto UIApplication y le enviamos `openURL:options:completionHandler:`.
    func openContainingApp() {
        // Le decimos a Dicta en qué app estabas para que te devuelva sola en cuanto el micrófono
        // esté listo. Usa una API privada de iOS: si falla (nil), Dicta muestra cómo volver a mano.
        // Primero se pregunta en el momento; si no responde, vale lo que se vio al aparecer.
        let host: String?
        let source: String
        if let fresh = KeyboardHost.resolve(from: self, runloopWaitSeconds: 0.1) {
            (host, source) = (fresh, "al tocar")
        } else if let appeared = hostOnAppear {
            (host, source) = (appeared, "al aparecer")
        } else if let last = KeyboardHost.lastCapturedHostBundleId {
            (host, source) = (last, "último visto")
        } else {
            (host, source) = (nil, "no se pudo")
        }
        let url = AppConstants.startSessionURL(hostBundleID: host, source: source) as NSURL
        let selector = sel_registerName("openURL:options:completionHandler:")
        typealias OpenURL = @convention(c) (
            AnyObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?
        ) -> Void

        var responder: UIResponder? = self
        while let current = responder {
            if current is UIApplication, current.responds(to: selector) {
                let function = unsafeBitCast(current.method(for: selector), to: OpenURL.self)
                function(current, selector, url, NSDictionary(), nil)
                return
            }
            responder = current.next
        }
        extensionContext?.open(url as URL)
    }
}
