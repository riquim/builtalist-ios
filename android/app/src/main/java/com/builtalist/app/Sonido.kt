package com.builtalist.app

import android.app.Notification
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * Los mandos de la guía en la pantalla de bloqueo, en la notificación y en los cascos, hechos a mano: el WebView de
 * Android no tiene Media Session (en Chrome los pone la web con navigator.mediaSession). Lo que suena y los botones
 * que quiere la web llegan por BuiltalistPlugin.sonido y .mandos, como en Sonido.swift con BTMandosNativos, y cada
 * botón vuelve a la web como el evento «mando».
 */
object Sonido {
    const val AVISO_ID = 4242
    private const val CANAL = "guia"

    data class Info(
        val titulo: String,
        val album: String?,
        val artista: String,
        val duracion: Double?,
        val posicion: Double?,
        val sonando: Boolean
    )

    /** Lo pone BuiltalistPlugin: manda el botón pulsado a la web. */
    var aviso: ((String) -> Unit)? = null
    private var sesion: MediaSessionCompat? = null
    private var info: Info? = null
    private var acciones: List<String> = emptyList()

    private fun sesion(ctx: Context): MediaSessionCompat = sesion ?: MediaSessionCompat(ctx.applicationContext, "Builtalist").also { s ->
        s.setCallback(object : MediaSessionCompat.Callback() {
            override fun onPlay() { aviso?.invoke("play") }
            override fun onPause() { aviso?.invoke("pause") }
            override fun onSkipToNext() { aviso?.invoke("nexttrack") }
            override fun onSkipToPrevious() { aviso?.invoke("previoustrack") }
            override fun onStop() { aviso?.invoke("stop") }
        })
        sesion = s
    }

    fun actualizar(ctx: Context, i: Info) {
        info = i
        val s = sesion(ctx)
        val meta = MediaMetadataCompat.Builder()
            .putString(MediaMetadataCompat.METADATA_KEY_TITLE, i.titulo)
            .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, i.artista)
        i.album?.takeIf { it.isNotEmpty() }?.let { meta.putString(MediaMetadataCompat.METADATA_KEY_ALBUM, it) }
        i.duracion?.takeIf { it.isFinite() && it > 0 }?.let { meta.putLong(MediaMetadataCompat.METADATA_KEY_DURATION, (it * 1000).toLong()) }
        s.setMetadata(meta.build())
        estadoSesion()
        s.isActive = true
        pintar(ctx)
    }

    fun mandos(ctx: Context, a: List<String>) {
        acciones = a
        sesion(ctx)
        estadoSesion()
        pintar(ctx)
    }

    private fun estadoSesion() {
        val s = sesion ?: return
        val i = info
        var a = 0L
        if ("play" in acciones) a = a or PlaybackStateCompat.ACTION_PLAY
        if ("pause" in acciones) a = a or PlaybackStateCompat.ACTION_PAUSE
        if ("play" in acciones || "pause" in acciones) a = a or PlaybackStateCompat.ACTION_PLAY_PAUSE
        if ("nexttrack" in acciones) a = a or PlaybackStateCompat.ACTION_SKIP_TO_NEXT
        if ("previoustrack" in acciones) a = a or PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS
        if ("stop" in acciones) a = a or PlaybackStateCompat.ACTION_STOP
        val sonando = i?.sonando == true
        val pos = (i?.posicion?.takeIf { it.isFinite() && it >= 0 } ?: 0.0) * 1000
        s.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(a)
                .setState(
                    if (sonando) PlaybackStateCompat.STATE_PLAYING else PlaybackStateCompat.STATE_PAUSED,
                    pos.toLong(), if (sonando) 1f else 0f, SystemClock.elapsedRealtime()
                )
                .build()
        )
    }

    /** La notificación de la guía (y del servicio en primer plano, que lleva el mismo número). */
    fun pintar(ctx: Context) {
        try {
            NotificationManagerCompat.from(ctx).notify(AVISO_ID, notificacion(ctx))
        } catch (e: SecurityException) {
            // Sin permiso de avisos: la de los mandos no lo necesita (es de una sesión de audio), el resto no sale.
        }
    }

    fun soltar(ctx: Context) {
        info = null
        acciones = emptyList()
        sesion?.let { it.isActive = false; it.release() }
        sesion = null
        NotificationManagerCompat.from(ctx).cancel(AVISO_ID)
    }

    fun notificacion(ctx: Context): Notification {
        NotificationManagerCompat.from(ctx).createNotificationChannel(
            NotificationChannelCompat.Builder(CANAL, NotificationManagerCompat.IMPORTANCE_LOW)
                .setName(ctx.getString(R.string.canal_guia))
                .setShowBadge(false)
                .build()
        )
        val i = info
        val abrir = PendingIntent.getActivity(
            ctx, 0,
            Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = NotificationCompat.Builder(ctx, CANAL)
            .setSmallIcon(R.drawable.ic_guia)
            .setContentTitle(i?.titulo ?: ctx.getString(R.string.guia_en_marcha))
            .setContentText(i?.artista ?: ctx.getString(R.string.guia_en_marcha_texto))
            .setContentIntent(abrir)
            .setOngoing(true)
            .setSilent(true)
            .setShowWhen(false)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
        // Quitar la notificación para la guía, como en Chrome.
        if ("stop" in acciones) b.setDeleteIntent(Botones.intento(ctx, "stop"))
        // Los botones de la notificación cuentan en Android 12 o menos; desde el 13 los pinta el sistema con la sesión.
        val compactos = mutableListOf<Int>()
        fun boton(accion: String, icono: Int, texto: Int) {
            b.addAction(icono, ctx.getString(texto), Botones.intento(ctx, accion))
            compactos.add(compactos.size)
        }
        if ("previoustrack" in acciones) boton("previoustrack", android.R.drawable.ic_media_previous, R.string.mando_anterior)
        if (i?.sonando == true && "pause" in acciones) boton("pause", android.R.drawable.ic_media_pause, R.string.mando_pausa)
        else if ("play" in acciones) boton("play", android.R.drawable.ic_media_play, R.string.mando_play)
        if ("nexttrack" in acciones) boton("nexttrack", android.R.drawable.ic_media_next, R.string.mando_siguiente)
        val estilo = androidx.media.app.NotificationCompat.MediaStyle().setMediaSession(sesion(ctx).sessionToken)
        if (compactos.isNotEmpty()) estilo.setShowActionsInCompactView(*compactos.take(3).toIntArray())
        b.setStyle(estilo)
        return b.build()
    }

    /** Los botones de la notificación. */
    class Botones : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            i.getStringExtra("accion")?.let { a -> aviso?.invoke(a) }
        }

        companion object {
            fun intento(ctx: Context, accion: String): PendingIntent = PendingIntent.getBroadcast(
                ctx, accion.hashCode(),
                Intent(ctx, Botones::class.java).putExtra("accion", accion),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        }
    }
}
