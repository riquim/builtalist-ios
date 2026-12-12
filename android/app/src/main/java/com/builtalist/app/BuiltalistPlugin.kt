package com.builtalist.app

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import androidx.core.location.LocationListenerCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.location.LocationRequestCompat
import com.getcapacitor.JSObject
import com.getcapacitor.PermissionState
import com.getcapacitor.Plugin
import com.getcapacitor.PluginCall
import com.getcapacitor.PluginMethod
import com.getcapacitor.annotation.CapacitorPlugin
import com.getcapacitor.annotation.Permission
import com.getcapacitor.annotation.PermissionCallback

/**
 * Lo nativo que usa app-nativa.js, como BuiltalistPlugin.swift en la de iPhone: la posición (con el permiso de la
 * app y, durante una guía, también con la pantalla apagada) y los mandos de la pantalla de bloqueo.
 *
 * Desde JS: Capacitor.nativePromise("Builtalist", <método>, {...}) y
 * Capacitor.addListener("Builtalist", "posicion" | "posicionError" | "mando", fn).
 *
 * La posición sale de LocationManager (GPS y red), sin Google Play Services. Durante una guía con la posición
 * puesta, GuiaServicio (servicio en primer plano de tipo location) mantiene viva la app con la pantalla apagada y
 * las posiciones siguen llegando a la web, que empieza sola el capítulo al llegar.
 */
@CapacitorPlugin(
    name = "Builtalist",
    permissions = [
        Permission(alias = "posicion", strings = [Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION])
    ]
)
class BuiltalistPlugin : Plugin() {

    private class Una(val call: PluginCall, val reloj: Runnable?, val precisa: Boolean)

    // Todo lo de la posición, en el hilo principal.
    private val principal = Handler(Looper.getMainLooper())
    private lateinit var gestor: LocationManager
    private val esperanPermiso = mutableListOf<() -> Unit>()
    private var preguntando = false
    private val unas = mutableListOf<Una>()
    private var vigilando = false
    private var vigilarPrecisa = false
    private var guiaActiva = false
    private var oyendo = false
    private var oyendoPreciso = false
    private var ultima: Location? = null

    private val oyente = LocationListenerCompat { l -> alLlegar(l) }

    override fun load() {
        gestor = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        Sonido.aviso = { accion -> notifyListeners("mando", JSObject().put("accion", accion)) }
    }

    override fun handleOnDestroy() {
        // Sin la vista no hay web a la que dar la posición ni guía que siga: se apaga todo.
        principal.post {
            guiaActiva = false
            vigilando = false
            ajustar()
            (bridge?.webView as? VistaWeb)?.mantenerALaVista(false)
            Sonido.soltar(context)
        }
        super.handleOnDestroy()
    }

    // MARK: Estado

    @PluginMethod
    fun estado(call: PluginCall) {
        principal.post {
            call.resolve(JSObject()
                .put("permiso", permisoTexto())
                .put("vigilando", vigilando)
                .put("guia", guiaActiva)
                .put("fondo", GuiaServicio.pedido))
        }
    }

    @PluginMethod
    fun posicionPermiso(call: PluginCall) {
        principal.post { call.resolve(JSObject().put("estado", permisoTexto())) }
    }

    private fun concedido(permiso: String) =
        ContextCompat.checkSelfPermission(context, permiso) == PackageManager.PERMISSION_GRANTED

    /** Con «aproximada» también vale: la web recibe lo que haya (como en iOS con la precisión reducida). */
    private fun hayPermiso() =
        concedido(Manifest.permission.ACCESS_FINE_LOCATION) || concedido(Manifest.permission.ACCESS_COARSE_LOCATION)

    private fun permisoTexto(): String {
        if (hayPermiso()) return "granted"
        return if (getPermissionState("posicion") == PermissionState.DENIED) "denied" else "prompt"
    }

    // MARK: Posición

    @PluginMethod
    fun posicionUna(call: PluginCall) {
        val precisa = call.getBoolean("precisa", false) ?: false
        val edadMax = call.getDouble("edadMax", 0.0) ?: 0.0
        val plazo = call.getDouble("plazo")
        principal.post {
            conPermiso(call) {
                val u = ultimaConocida()
                if (edadMax > 0 && u != null && edadMs(u) <= edadMax) {
                    call.resolve(datos(u))
                    return@conPermiso
                }
                var reloj: Runnable? = null
                if (plazo != null && plazo >= 0) {
                    val r = Runnable { vencer(call) }
                    reloj = r
                    principal.postDelayed(r, plazo.toLong())
                }
                unas.add(Una(call, reloj, precisa))
                ajustar()
            }
        }
    }

    @PluginMethod
    fun posicionVigilar(call: PluginCall) {
        val precisa = call.getBoolean("precisa", false) ?: false
        principal.post {
            conPermiso(call) {
                vigilando = true
                vigilarPrecisa = precisa
                ajustar()
                // La última conocida, si es reciente, para no esperar al primer fijo.
                ultimaConocida()?.let { if (edadMs(it) < 30_000) notifyListeners("posicion", datos(it)) }
                call.resolve()
            }
        }
    }

    @PluginMethod
    fun posicionParar(call: PluginCall) {
        principal.post {
            vigilando = false
            ajustar()
            call.resolve()
        }
    }

    /**
     * Mientras hay una guía en marcha, la posición sigue llegando con la pantalla apagada, para que cada capítulo
     * empiece al llegar a su sitio. Fuera de las guías, solo con la app delante.
     */
    @PluginMethod
    fun guia(call: PluginCall) {
        val activa = call.getBoolean("activa", false) ?: false
        principal.post {
            guiaActiva = activa
            ajustar()
            // Con guía, la página no se congela con la pantalla apagada (VistaWeb).
            (bridge?.webView as? VistaWeb)?.mantenerALaVista(activa)
            if (!activa) Sonido.soltar(context) else Sonido.pintar(context)
            call.resolve(JSObject().put("fondo", GuiaServicio.pedido))
        }
    }

    /** Abre o cierra lo que haga falta: los oyentes de LocationManager y el servicio de la guía. */
    @SuppressLint("MissingPermission")
    private fun ajustar() {
        val quiere = vigilando || unas.isNotEmpty()
        val precisa = vigilarPrecisa || guiaActiva || unas.any { it.precisa }
        if (!quiere || !hayPermiso()) {
            quitarOyentes()
        } else if (!oyendo || oyendoPreciso != precisa) {
            quitarOyentes()
            val intervalo = if (precisa) 1_000L else 5_000L
            val peticion = LocationRequestCompat.Builder(intervalo)
                .setQuality(if (precisa) LocationRequestCompat.QUALITY_HIGH_ACCURACY else LocationRequestCompat.QUALITY_BALANCED_POWER_ACCURACY)
                .setMinUpdateIntervalMillis(intervalo)
                .build()
            val fina = concedido(Manifest.permission.ACCESS_FINE_LOCATION)
            val proveedores = mutableListOf<String>()
            if (fina && (precisa || !activo(LocationManager.NETWORK_PROVIDER)) && activo(LocationManager.GPS_PROVIDER)) {
                proveedores.add(LocationManager.GPS_PROVIDER)
            }
            if (activo(LocationManager.NETWORK_PROVIDER)) proveedores.add(LocationManager.NETWORK_PROVIDER)
            if (proveedores.isEmpty()) {
                fallar(2, "Position unavailable")
            }
            for (p in proveedores) {
                try {
                    LocationManagerCompat.requestLocationUpdates(gestor, p, peticion, oyente, Looper.getMainLooper())
                } catch (e: Exception) {
                    Log.w(TAG, "Sin posición de $p", e)
                }
            }
            oyendo = proveedores.isNotEmpty()
            oyendoPreciso = precisa
        }
        // Como allowsBackgroundLocationUpdates en iOS: solo con guía y con la posición puesta.
        val fondo = guiaActiva && vigilando && hayPermiso()
        if (fondo) GuiaServicio.arrancar(context) else GuiaServicio.parar(context)
    }

    private fun activo(p: String) = try { gestor.isProviderEnabled(p) } catch (e: Exception) { false }

    private fun quitarOyentes() {
        if (!oyendo) return
        LocationManagerCompat.removeUpdates(gestor, oyente)
        oyendo = false
    }

    private fun conPermiso(call: PluginCall, seguir: () -> Unit) {
        when (permisoTexto()) {
            "granted" -> seguir()
            "denied" -> call.reject("User denied Geolocation", "1")
            else -> {
                esperanPermiso.add { if (hayPermiso()) seguir() else call.reject("User denied Geolocation", "1") }
                if (!preguntando) {
                    preguntando = true
                    requestPermissionForAlias("posicion", call, "trasPermiso")
                }
            }
        }
    }

    @PermissionCallback
    private fun trasPermiso(call: PluginCall) {
        principal.post {
            preguntando = false
            val pendientes = esperanPermiso.toList()
            esperanPermiso.clear()
            pendientes.forEach { it() }
            if (!hayPermiso()) {
                notifyListeners("posicionError", JSObject().put("codigo", 1).put("mensaje", "User denied Geolocation"))
            }
        }
    }

    private fun vencer(call: PluginCall) {
        val i = unas.indexOfFirst { it.call === call }
        if (i < 0) return
        unas.removeAt(i)
        call.reject("Timeout expired", "3")
        ajustar()
    }

    private fun fallar(codigo: Int, mensaje: String) {
        val esperando = unas.toList()
        unas.clear()
        esperando.forEach { it.reloj?.let(principal::removeCallbacks); it.call.reject(mensaje, codigo.toString()) }
        if (vigilando) notifyListeners("posicionError", JSObject().put("codigo", codigo).put("mensaje", mensaje))
    }

    @SuppressLint("MissingPermission")
    private fun ultimaConocida(): Location? {
        var mejor = ultima
        if (!hayPermiso()) return mejor
        for (p in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            val l = try { gestor.getLastKnownLocation(p) } catch (e: Exception) { null } ?: continue
            if (mejor == null || l.elapsedRealtimeNanos > mejor.elapsedRealtimeNanos) mejor = l
        }
        return mejor
    }

    private fun edadMs(l: Location) = (SystemClock.elapsedRealtimeNanos() - l.elapsedRealtimeNanos) / 1_000_000.0

    /** Con GPS y red a la vez, la de red no pisa a una del GPS más precisa de hace menos de 10 s. */
    private fun mejorQueLaUltima(n: Location): Boolean {
        val v = ultima ?: return true
        val dt = n.elapsedRealtimeNanos - v.elapsedRealtimeNanos
        if (dt > 10_000_000_000L) return true
        if (dt < 0) return false
        return n.provider == v.provider || !v.hasAccuracy() || (n.hasAccuracy() && n.accuracy <= v.accuracy)
    }

    private fun alLlegar(l: Location) {
        if (!mejorQueLaUltima(l)) return
        ultima = l
        val d = datos(l)
        val esperando = unas.toList()
        unas.clear()
        for (u in esperando) {
            u.reloj?.let(principal::removeCallbacks)
            u.call.resolve(d)
        }
        if (vigilando) {
            notifyListeners("posicion", d)
            // Con la pantalla apagada, un momento despierto para que la web la reciba y, si ha llegado, empiece el capítulo.
            if (guiaActiva) GuiaServicio.despertar(context)
        } else {
            vigilarPrecisa = false
            if (esperando.isNotEmpty()) ajustar()
        }
    }

    private fun datos(l: Location): JSObject {
        val d = JSObject()
            .put("lat", l.latitude)
            .put("lng", l.longitude)
            .put("precision", if (l.hasAccuracy()) l.accuracy.toDouble() else 100.0)
            .put("t", l.time.toDouble())
        if (l.hasAltitude() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && l.hasVerticalAccuracy()) {
            d.put("altitud", l.altitude)
            d.put("precisionAltitud", l.verticalAccuracyMeters.toDouble())
        }
        if (l.hasBearing()) d.put("rumbo", l.bearing.toDouble())
        if (l.hasSpeed()) d.put("velocidad", l.speed.toDouble())
        return d
    }

    // MARK: Mandos de la pantalla de bloqueo

    @PluginMethod
    fun sonido(call: PluginCall) {
        val info = Sonido.Info(
            titulo = call.getString("titulo") ?: "Builtalist",
            album = call.getString("album"),
            artista = call.getString("artista") ?: "Builtalist",
            duracion = call.getDouble("duracion"),
            posicion = call.getDouble("posicion"),
            sonando = call.getBoolean("sonando", false) ?: false
        )
        principal.post {
            Sonido.actualizar(context, info)
            call.resolve()
        }
    }

    @PluginMethod
    fun mandos(call: PluginCall) {
        val acciones = try { call.getArray("acciones")?.toList<String>() ?: emptyList() } catch (e: Exception) { emptyList() }
        principal.post {
            Sonido.mandos(context, acciones)
            call.resolve()
        }
    }

    companion object {
        private const val TAG = "Builtalist"
    }
}
