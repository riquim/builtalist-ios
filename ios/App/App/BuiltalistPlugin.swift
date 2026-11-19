import Foundation
import Capacitor
import CoreLocation

/// Lo nativo que usa app-nativa.js: la posición (con permiso de la app y, durante una guía, también
/// con la pantalla apagada) y los mandos de la pantalla de bloqueo.
///
/// Desde JS: Capacitor.nativePromise("Builtalist", <método>, {...}) y
/// Capacitor.addListener("Builtalist", "posicion" | "posicionError" | "mando", fn).
@objc(BuiltalistPlugin)
public class BuiltalistPlugin: CAPPlugin, CAPBridgedPlugin, CLLocationManagerDelegate {
    public let identifier = "BuiltalistPlugin"
    public let jsName = "Builtalist"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "estado", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "posicionPermiso", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "posicionUna", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "posicionVigilar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "posicionParar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "guia", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "sonido", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "mandos", returnType: CAPPluginReturnPromise)
    ]

    private struct Una {
        let call: CAPPluginCall
        let reloj: DispatchWorkItem?
    }

    // Todo lo de CoreLocation, en el hilo principal.
    private var gestor: CLLocationManager?
    private var trasPermiso: [() -> Void] = []
    private var unas: [Una] = []
    private var vigilando = false
    private var vigilarPrecisa = false
    private var guiaActiva = false

    override public func load() {
        DispatchQueue.main.async {
            let g = CLLocationManager()
            g.delegate = self
            g.desiredAccuracy = kCLLocationAccuracyHundredMeters
            self.gestor = g
        }
    }

    // MARK: - Estado

    @objc func estado(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            call.resolve([
                "permiso": self.permisoTexto(),
                "vigilando": self.vigilando,
                "guia": self.guiaActiva,
                "fondo": self.gestor?.allowsBackgroundLocationUpdates ?? false
            ])
        }
    }

    @objc func posicionPermiso(_ call: CAPPluginCall) {
        DispatchQueue.main.async { call.resolve(["estado": self.permisoTexto()]) }
    }

    private func permisoTexto() -> String {
        switch gestor?.authorizationStatus ?? .notDetermined {
        case .authorizedAlways, .authorizedWhenInUse: return "granted"
        case .denied, .restricted: return "denied"
        default: return "prompt"
        }
    }

    // MARK: - Posición

    @objc func posicionUna(_ call: CAPPluginCall) {
        let precisa = call.getBool("precisa") ?? false
        let edadMax = call.getDouble("edadMax") ?? 0
        let plazo = call.getDouble("plazo")
        DispatchQueue.main.async {
            self.conPermiso(call) {
                guard let g = self.gestor else { call.reject("Position unavailable", "2"); return }
                if edadMax > 0, let ultima = g.location, -ultima.timestamp.timeIntervalSinceNow * 1000 <= edadMax {
                    call.resolve(self.datos(ultima))
                    return
                }
                var reloj: DispatchWorkItem?
                if let ms = plazo, ms >= 0 {
                    let w = DispatchWorkItem { [weak self] in self?.vencer(call) }
                    reloj = w
                    DispatchQueue.main.asyncAfter(deadline: .now() + ms / 1000, execute: w)
                }
                self.unas.append(Una(call: call, reloj: reloj))
                if precisa { self.vigilarPrecisa = self.vigilarPrecisa || precisa }
                self.ajustar()
                if !self.vigilando { g.requestLocation() }
            }
        }
    }

    @objc func posicionVigilar(_ call: CAPPluginCall) {
        let precisa = call.getBool("precisa") ?? false
        DispatchQueue.main.async {
            self.conPermiso(call) {
                self.vigilando = true
                self.vigilarPrecisa = precisa
                self.ajustar()
                self.gestor?.startUpdatingLocation()
                call.resolve()
            }
        }
    }

    @objc func posicionParar(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            self.vigilando = false
            self.gestor?.stopUpdatingLocation()
            self.ajustar()
            call.resolve()
        }
    }

    /// Mientras hay una guía en marcha, la posición sigue llegando con la pantalla apagada, para que
    /// cada capítulo empiece al llegar a su sitio. Fuera de las guías, solo con la app delante.
    @objc func guia(_ call: CAPPluginCall) {
        let activa = call.getBool("activa") ?? false
        DispatchQueue.main.async {
            self.guiaActiva = activa
            self.ajustar()
            call.resolve(["fondo": self.gestor?.allowsBackgroundLocationUpdates ?? false])
        }
    }

    private func ajustar() {
        guard let g = gestor else { return }
        g.desiredAccuracy = (vigilarPrecisa || guiaActiva) ? kCLLocationAccuracyBest : kCLLocationAccuracyHundredMeters
        let fondo = guiaActiva && vigilando
        if g.allowsBackgroundLocationUpdates != fondo {
            g.allowsBackgroundLocationUpdates = fondo
        }
        g.showsBackgroundLocationIndicator = fondo
        g.pausesLocationUpdatesAutomatically = !fondo
        g.activityType = fondo ? .fitness : .other
    }

    private func conPermiso(_ call: CAPPluginCall, _ seguir: @escaping () -> Void) {
        guard let g = gestor else { call.reject("Position unavailable", "2"); return }
        switch g.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            seguir()
        case .denied, .restricted:
            call.reject("User denied Geolocation", "1")
        default:
            trasPermiso.append { [weak self] in
                guard let self = self, let g = self.gestor else { return }
                switch g.authorizationStatus {
                case .authorizedAlways, .authorizedWhenInUse: seguir()
                default: call.reject("User denied Geolocation", "1")
                }
            }
            g.requestWhenInUseAuthorization()
        }
    }

    private func vencer(_ call: CAPPluginCall) {
        guard let i = unas.firstIndex(where: { $0.call === call }) else { return }
        unas.remove(at: i)
        call.reject("Timeout expired", "3")
    }

    private func datos(_ l: CLLocation) -> [String: Any] {
        var d: [String: Any] = [
            "lat": l.coordinate.latitude,
            "lng": l.coordinate.longitude,
            "precision": l.horizontalAccuracy,
            "t": l.timestamp.timeIntervalSince1970 * 1000
        ]
        if l.verticalAccuracy >= 0 {
            d["altitud"] = l.altitude
            d["precisionAltitud"] = l.verticalAccuracy
        }
        if l.course >= 0 { d["rumbo"] = l.course }
        if l.speed >= 0 { d["velocidad"] = l.speed }
        return d
    }

    // MARK: - CLLocationManagerDelegate

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != .notDetermined else { return }
        let pendientes = trasPermiso
        trasPermiso.removeAll()
        pendientes.forEach { $0() }
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            notifyListeners("posicionError", data: ["codigo": 1, "mensaje": "User denied Geolocation"])
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        let d = datos(l)
        let esperando = unas
        unas.removeAll()
        for u in esperando {
            u.reloj?.cancel()
            u.call.resolve(d)
        }
        if vigilando {
            notifyListeners("posicion", data: d)
        } else if !guiaActiva {
            vigilarPrecisa = false
        }
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let codigo = (error as? CLError)?.code
        if codigo == .denied {
            let esperando = unas
            unas.removeAll()
            esperando.forEach { $0.reloj?.cancel(); $0.call.reject("User denied Geolocation", "1") }
            notifyListeners("posicionError", data: ["codigo": 1, "mensaje": "User denied Geolocation"])
            return
        }
        // locationUnknown es pasajero mientras se vigila; a una petición suelta sí se le contesta.
        if codigo == .locationUnknown && vigilando && unas.isEmpty { return }
        let esperando = unas
        unas.removeAll()
        esperando.forEach { $0.reloj?.cancel(); $0.call.reject("Position unavailable", "2") }
        if vigilando {
            notifyListeners("posicionError", data: ["codigo": 2, "mensaje": "Position unavailable"])
        }
    }

    // MARK: - Mandos de la pantalla de bloqueo

    @objc func sonido(_ call: CAPPluginCall) {
        let info = Sonido.Info(
            titulo: call.getString("titulo") ?? "Builtalist",
            album: call.getString("album"),
            artista: call.getString("artista") ?? "Builtalist",
            duracion: call.getDouble("duracion"),
            posicion: call.getDouble("posicion"),
            sonando: call.getBool("sonando") ?? false
        )
        DispatchQueue.main.async {
            Sonido.actualizar(info)
            call.resolve()
        }
    }

    @objc func mandos(_ call: CAPPluginCall) {
        let acciones = call.getArray("acciones", String.self) ?? []
        DispatchQueue.main.async {
            Sonido.mandos(acciones) { [weak self] accion in
                self?.notifyListeners("mando", data: ["accion": accion])
            }
            call.resolve()
        }
    }
}
