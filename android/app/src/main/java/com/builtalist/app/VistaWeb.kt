package com.builtalist.app

import android.content.Context
import android.util.AttributeSet
import android.view.View
import com.getcapacitor.CapacitorWebView

/**
 * El WebView de Capacitor, con una cosa más: mientras hay guía, la página sigue «a la vista» aunque se apague la
 * pantalla o la app se vaya detrás. Si no, Chrome la da por oculta y, a los cinco minutos sin sonar nada, la congela
 * (sin temporizadores ni descargas): la posición le llega, pero el capítulo siguiente no empieza. Comprobado en el
 * emulador con el WebView 158 (docs/ANDROID.md). Lo enciende y lo apaga BuiltalistPlugin.guia.
 */
class VistaWeb(context: Context, attrs: AttributeSet?) : CapacitorWebView(context, attrs) {
    private var real = View.VISIBLE
    private var mantener = false

    override fun onWindowVisibilityChanged(visibility: Int) {
        real = visibility
        super.onWindowVisibilityChanged(if (mantener) View.VISIBLE else visibility)
    }

    /** En el hilo principal. */
    fun mantenerALaVista(quiere: Boolean) {
        val si = quiere && BuildConfig.MANTENER_VISTA
        if (mantener == si) return
        mantener = si
        super.onWindowVisibilityChanged(if (si) View.VISIBLE else real)
    }
}
