import UIKit
import WebKit
import Capacitor

/// La vista de la app: la web de builtalist.com en el WKWebView de Capacitor, con el puente de la app
/// (BuiltalistPlugin y app-nativa.js) y una página propia para cuando no hay red y no hay nada guardado.
class ViewController: CAPBridgeViewController {
    /// El enlace con el que se ha abierto la app en frío, si lo hay.
    var direccionInicial: URL?
    private var navegacion: Navegacion?

    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(BuiltalistPlugin())

        if let webView = webView {
            if let codigo = PuenteJS.codigo() {
                let guion = WKUserScript(source: codigo, injectionTime: .atDocumentStart, forMainFrameOnly: true)
                webView.configuration.userContentController.addUserScript(guion)
            }
            // Capacitor deja su delegado de navegación; se envuelve para decidir cuándo sale «sin red».
            let envoltura = Navegacion(original: webView.navigationDelegate)
            navegacion = envoltura
            webView.navigationDelegate = envoltura
            // Compilada con el SDK de iOS 27, el sistema difumina lo que queda bajo la barra de estado (el logo de
            // la puerta, el buscador del mapa). La web ya cuenta con esa barra, como en iOS 26: sin difuminado.
            if #available(iOS 26.0, *) {
                webView.scrollView.topEdgeEffect.isHidden = true
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()   // carga https://builtalist.com/
        if let url = direccionInicial {
            direccionInicial = nil
            abrir(url)        // y, si se abrió desde un enlace, esa página en su lugar
        }
    }

    func abrir(_ url: URL) {
        webView?.load(URLRequest(url: url))
    }
}

/// Envuelve el delegado de navegación de Capacitor: le pasa todo y solo añade una cosa. Si la página
/// principal no llega por falta de red (y el service worker no tenía copia), enseña `sin-red.html`.
/// No se usa `server.errorPath` de Capacitor porque salta también cuando una carga cancela a otra
/// (abrir un enlace mientras arranca), y entonces taparía el enlace con la página de error.
final class Navegacion: NSObject, WKNavigationDelegate {
    private weak var original: WKNavigationDelegate?

    init(original: WKNavigationDelegate?) {
        self.original = original
        super.init()
    }

    override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) { return true }
        return original?.responds(to: aSelector) ?? false
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original = original, original.responds(to: aSelector) { return original }
        return super.forwardingTarget(for: aSelector)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        original?.webView?(webView, didFailProvisionalNavigation: navigation, withError: error)
        if Navegacion.esFaltaDeRed(error) { Navegacion.ensenarSinRed(en: webView) }
    }

    static func esFaltaDeRed(_ error: Error) -> Bool {
        let e = error as NSError
        guard e.domain == NSURLErrorDomain else { return false }
        let codigos: Set<Int> = [
            NSURLErrorNotConnectedToInternet, NSURLErrorTimedOut, NSURLErrorCannotFindHost,
            NSURLErrorCannotConnectToHost, NSURLErrorNetworkConnectionLost, NSURLErrorDNSLookupFailed,
            NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff, NSURLErrorSecureConnectionFailed
        ]
        return codigos.contains(e.code)
    }

    static func ensenarSinRed(en webView: WKWebView) {
        guard let local = URL(string: "capacitor://localhost/sin-red.html") else { return }
        if webView.url?.absoluteString == local.absoluteString { return }
        webView.load(URLRequest(url: local))
    }
}

/// app-nativa.js, el puente entre la web y la app, con la configuración de esta compilación delante.
enum PuenteJS {
    static func codigo() -> String? {
        guard let ruta = Bundle.main.url(forResource: "app-nativa", withExtension: "js"),
              let js = try? String(contentsOf: ruta, encoding: .utf8) else { return nil }
        let info = Bundle.main.infoDictionary ?? [:]
        let version = (info["CFBundleShortVersionString"] as? String) ?? "1"
        let compilacion = (info["CFBundleVersion"] as? String) ?? "1"
        let mandos = (info["BTMandosNativos"] as? Bool) ?? false
        let config = "window.__BT_APP_CONFIG = {plataforma: \"ios\", version: \"\(version)\", compilacion: \"\(compilacion)\", mandosNativos: \(mandos)};\n"
        return config + js
    }
}

/// Qué enlaces abre la app, y dónde: los de builtalist.com tal cual y los de builtalist:// como su
/// página de builtalist.com (builtalist://?obra=bt-x es https://builtalist.com/?obra=bt-x).
enum Enlaces {
    static let web = "builtalist.com"

    static func direccion(de url: URL) -> URL? {
        let esquema = url.scheme?.lowercased() ?? ""
        if esquema == "https" || esquema == "http" {
            let host = url.host?.lowercased() ?? ""
            guard host == web || host == "www." + web else { return nil }
            var partes = URLComponents(url: url, resolvingAgainstBaseURL: false)
            partes?.scheme = "https"
            partes?.host = web
            return partes?.url
        }
        if esquema == "builtalist" {
            var partes = URLComponents()
            partes.scheme = "https"
            partes.host = web
            let resto = ((url.host ?? "") + url.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            partes.path = "/" + resto
            partes.percentEncodedQuery = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery
            return partes.url
        }
        return nil
    }
}
