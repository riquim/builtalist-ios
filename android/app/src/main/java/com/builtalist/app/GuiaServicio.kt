package com.builtalist.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * La guía en marcha con la pantalla apagada: un servicio en primer plano de tipo location, con su notificación
 * (la de los mandos, Sonido.notificacion). Mientras está, Android no duerme ni congela la app, LocationManager sigue
 * dando la posición (con el permiso «mientras se usa la app», porque el servicio se arranca con la app delante) y
 * la web la recibe y empieza sola el capítulo al llegar. Lo arranca y lo para BuiltalistPlugin.ajustar().
 */
class GuiaServicio : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val tipo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION else 0
        try {
            ServiceCompat.startForeground(this, Sonido.AVISO_ID, Sonido.notificacion(this), tipo)
            enMarcha = true
        } catch (e: Exception) {
            // Sin permiso de posición, o arrancado con la app detrás (Android 12 o más): sin fondo, como antes.
            Log.w("Builtalist", "La guía no ha podido quedarse en primer plano", e)
            pedido = false
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        enMarcha = false
        try { cerrojo?.let { if (it.isHeld) it.release() } } catch (e: Exception) {}
        super.onDestroy()
    }

    companion object {
        /** El servicio está en primer plano. */
        @Volatile var enMarcha = false
            private set
        /** Se ha pedido (arranca un momento después). Es lo que vale como «fondo» para la web. */
        @Volatile var pedido = false
            private set
        private var cerrojo: PowerManager.WakeLock? = null

        fun arrancar(ctx: Context) {
            if (pedido) return
            pedido = true
            try {
                ContextCompat.startForegroundService(ctx, Intent(ctx, GuiaServicio::class.java))
            } catch (e: Exception) {
                Log.w("Builtalist", "No se ha podido arrancar la guía en primer plano", e)
                pedido = false
            }
        }

        fun parar(ctx: Context) {
            if (!pedido && !enMarcha) return
            pedido = false
            ctx.stopService(Intent(ctx, GuiaServicio::class.java))
        }

        /**
         * Con la pantalla apagada el móvil puede dormir el procesador nada más entregar la posición. Diez segundos
         * despierto bastan para que la web la reciba y, si ha llegado, pida el MP3 del capítulo; mientras suena, el
         * propio audio lo mantiene despierto.
         */
        fun despertar(ctx: Context) {
            try {
                val c = cerrojo ?: (ctx.getSystemService(Context.POWER_SERVICE) as PowerManager)
                    .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Builtalist:guia")
                    .also { it.setReferenceCounted(false); cerrojo = it }
                c.acquire(10_000L)
            } catch (e: Exception) {
                Log.w("Builtalist", "Sin cerrojo", e)
            }
        }
    }
}
