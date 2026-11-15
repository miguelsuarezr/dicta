import SwiftUI
import UIKit

/// Extensión de teclado. Los teclados de iOS no pueden usar el micrófono, así que este
/// teclado solo controla la app Dicta (que sí graba) e inserta el texto que ella devuelve.
final class KeyboardViewController: UIInputViewController {
    private lazy var model = KeyboardModel(controller: self)
    private var heightConstraint: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()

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

        let height = view.heightAnchor.constraint(equalToConstant: 230)
        height.priority = .defaultHigh
        height.isActive = true
        heightConstraint = height
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.showsGlobeKey = needsInputModeSwitchKey
        model.becameVisible()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        model.becameHidden()
    }

    // MARK: Abrir la app contenedora

    /// Las extensiones no pueden llamar a `UIApplication.shared.open`. Recorremos la cadena de
    /// responders hasta el objeto UIApplication y le enviamos `openURL:options:completionHandler:`.
    func openContainingApp() {
        let url = AppConstants.startSessionURL as NSURL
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
