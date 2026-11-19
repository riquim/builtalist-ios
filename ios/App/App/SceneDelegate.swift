import UIKit
import Capacitor

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        // Si la app se abre desde un enlace (de builtalist.com o builtalist://), arranca en esa página.
        var inicial: URL?
        if let actividad = connectionOptions.userActivities.first(where: { $0.activityType == NSUserActivityTypeBrowsingWeb }),
           let url = actividad.webpageURL {
            inicial = Enlaces.direccion(de: url)
        }
        if inicial == nil, let contexto = connectionOptions.urlContexts.first {
            inicial = Enlaces.direccion(de: contexto.url)
        }

        let vista = ViewController()
        vista.direccionInicial = inicial
        window = UIWindow(windowScene: windowScene)
        window?.rootViewController = vista
        window?.makeKeyAndVisible()

        SceneDelegateProxy.shared.scene(scene, willConnectTo: session, options: connectionOptions)
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        if let contexto = URLContexts.first, let url = Enlaces.direccion(de: contexto.url) {
            vista?.abrir(url)
            return
        }
        SceneDelegateProxy.shared.scene(scene, openURLContexts: URLContexts)
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
           let enlace = userActivity.webpageURL, let url = Enlaces.direccion(de: enlace) {
            vista?.abrir(url)
            return
        }
        SceneDelegateProxy.shared.scene(scene, continue: userActivity)
    }

    private var vista: ViewController? { window?.rootViewController as? ViewController }
}
