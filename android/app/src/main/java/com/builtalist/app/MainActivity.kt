package com.builtalist.app

import android.os.Bundle
import android.util.Log
import android.webkit.WebView
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import com.getcapacitor.BridgeActivity

/**
 * La vista de la app: la web de builtalist.com en el WebView de Capacitor, con el puente de la app
 * (BuiltalistPlugin y app-nativa.js). Lo mismo que ViewController.swift en la de iPhone.
 */
class MainActivity : BridgeActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        registerPlugin(BuiltalistPlugin::class.java)
        super.onCreate(savedInstanceState)
        bridge?.webView?.let { PuenteJS.instalar(it) }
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
