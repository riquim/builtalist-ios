package com.builtalist.app

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Log
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import com.getcapacitor.Bridge
import com.getcapacitor.BridgeActivity
import com.getcapacitor.BridgeWebViewClient

/**
 * La vista de la app: la web de builtalist.com en el WebView de Capacitor, con el puente de la app
 * (BuiltalistPlugin y app-nativa.js), una página propia para cuando no hay red y no hay nada guardado y los
 * enlaces que abren la app. Lo mismo que ViewController.swift en la de iPhone.
 */
class MainActivity : BridgeActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        registerPlugin(BuiltalistPlugin::class.java)
        super.onCreate(savedInstanceState)   // carga https://builtalist.com/
        val b = bridge ?: return
        b.webView?.let { PuenteJS.instalar(it) }
        b.setWebViewClient(Navegacion(b))
        // Y, si se abrió desde un enlace, esa página en su lugar.
        if (savedInstanceState == null) abrir(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        abrir(intent)
    }

    private fun abrir(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val url = Enlaces.direccion(intent.data ?: return) ?: return
        bridge?.webView?.loadUrl(url.toString())
    }
}

/** app-nativa.js, el puente entre la web y la app, con la configuración de esta compilación delante. */
object PuenteJS {
    private const val WEB = "https://builtalist.com"

    fun codigo(web: WebView): String? = try {
        val js = web.context.assets.open("app-nativa.js").bufferedReader(Charsets.UTF_8).use { it.readText() }
        val config = "window.__BT_APP_CONFIG = {plataforma: \"android\", version: \"${BuildConfig.VERSION_NAME}\", " +
            "compilacion: \"${BuildConfig.VERSION_CODE}\", mandosNativos: true};\n"
        config + js
    } catch (e: Exception) {
        Log.e("Builtalist", "Sin app-nativa.js", e)
        null
    }

    /** Al empezar cada página de builtalist.com, antes que la web (como el WKUserScript de iOS). */
    fun instalar(web: WebView) {
        val js = codigo(web) ?: return
        if (WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            WebViewCompat.addDocumentStartJavaScript(web, js, setOf(WEB))
        } else {
            Log.w("Builtalist", "Este WebView no deja poner guiones al empezar la página: sin app-nativa.js")
        }
    }
}

/**
 * El cliente de Capacitor con una cosa más: si la página principal no llega por falta de red (y el service worker
 * no tenía copia), enseña sin-red.html, que se sirve de los assets como https://localhost/. No se usa
 * server.errorPath por lo mismo que en iOS (salta también cuando una carga cancela a otra) y porque Capacitor, con
 * server.url, no sirve los archivos locales que pide esa página (sin-red.js, la fuente).
 */
class Navegacion(bridge: Bridge) : BridgeWebViewClient(bridge) {
    override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
        val u = request.url
        if (u.scheme == "https" && u.host == "localhost") return local(view, u.path ?: "/")
        return super.shouldInterceptRequest(view, request)
    }

    override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
        super.onReceivedError(view, request, error)
        val host = request.url.host ?: ""
        if (request.isForMainFrame && (host == Enlaces.WEB || host == "www." + Enlaces.WEB) && esFaltaDeRed(error)) {
            view.loadUrl(SIN_RED)
        }
    }

    private fun esFaltaDeRed(e: WebResourceError): Boolean = when (e.errorCode) {
        WebViewClient.ERROR_HOST_LOOKUP, WebViewClient.ERROR_CONNECT, WebViewClient.ERROR_TIMEOUT,
        WebViewClient.ERROR_IO, WebViewClient.ERROR_FAILED_SSL_HANDSHAKE -> true
        WebViewClient.ERROR_UNKNOWN -> Regex("INTERNET_DISCONNECTED|NAME_NOT_RESOLVED|NETWORK_CHANGED|ADDRESS_UNREACHABLE")
            .containsMatchIn(e.description?.toString() ?: "")
        else -> false
    }

    private fun local(view: WebView, ruta: String): WebResourceResponse {
        val limpia = ruta.trimStart('/').ifEmpty { "index.html" }
        if (limpia.contains("..")) return WebResourceResponse("text/plain", "utf-8", 404, "Not Found", null, null)
        val tipo = when (limpia.substringAfterLast('.', "")) {
            "html" -> "text/html"
            "js" -> "application/javascript"
            "css" -> "text/css"
            "woff2" -> "font/woff2"
            "png" -> "image/png"
            "svg" -> "image/svg+xml"
            else -> "application/octet-stream"
        }
        return try {
            WebResourceResponse(tipo, "utf-8", view.context.assets.open("public/$limpia"))
        } catch (e: Exception) {
            WebResourceResponse("text/plain", "utf-8", 404, "Not Found", null, null)
        }
    }

    companion object {
        const val SIN_RED = "https://localhost/sin-red.html"
    }
}

/**
 * Qué enlaces abre la app, y dónde: los de builtalist.com tal cual y los de builtalist:// como su página de
 * builtalist.com (builtalist://?obra=bt-x es https://builtalist.com/?obra=bt-x). Como Enlaces en iOS.
 */
object Enlaces {
    const val WEB = "builtalist.com"

    fun direccion(url: Uri): Uri? {
        val esquema = url.scheme?.lowercase() ?: return null
        if (esquema == "https" || esquema == "http") {
            val host = url.host?.lowercase() ?: return null
            if (host != WEB && host != "www.$WEB") return null
            return url.buildUpon().scheme("https").encodedAuthority(WEB).build()
        }
        if (esquema == "builtalist") {
            val resto = ((url.host ?: "") + (url.path ?: "")).trim('/')
            return Uri.Builder().scheme("https").encodedAuthority(WEB).path("/$resto")
                .encodedQuery(url.encodedQuery).build()
        }
        return null
    }
}
