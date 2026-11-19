import AVFoundation
import MediaPlayer
import UIKit

/// La sesión de audio de la app y, si la compilación lleva BTMandosNativos, los mandos de la pantalla
/// de bloqueo hechos a mano. Por defecto los mandos los pone WebKit con la Media Session de la web.
enum Sonido {
    struct Info {
        let titulo: String
        let album: String?
        let artista: String
        let duracion: Double?
        let posicion: Double?
        let sonando: Bool
    }

    /// .playback: las guías siguen con la pantalla apagada y no las calla el interruptor de silencio.
    /// .spokenAudio: es voz; si entra una llamada o un aviso, se pausa en vez de mezclarse.
    static func prepararSesion() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [])
        } catch {
            NSLog("Builtalist · no se pudo preparar la sesión de audio: \(error.localizedDescription)")
        }
    }

    static func actualizar(_ info: Info) {
        var datos: [String: Any] = [
            MPMediaItemPropertyTitle: info.titulo,
            MPMediaItemPropertyArtist: info.artista,
            MPNowPlayingInfoPropertyPlaybackRate: info.sonando ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let album = info.album, !album.isEmpty { datos[MPMediaItemPropertyAlbumTitle] = album }
        if let d = info.duracion, d.isFinite, d > 0 { datos[MPMediaItemPropertyPlaybackDuration] = d }
        if let p = info.posicion, p.isFinite { datos[MPNowPlayingInfoPropertyElapsedPlaybackTime] = p }
        if let imagen = UIImage(named: "Caratula") {
            datos[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: imagen.size) { _ in imagen }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = datos
    }

    private static var objetivos: [(MPRemoteCommand, Any)] = []

    static func mandos(_ acciones: [String], aviso: @escaping (String) -> Void) {
        let centro = MPRemoteCommandCenter.shared()
        for (mando, objetivo) in objetivos { mando.removeTarget(objetivo) }
        objetivos.removeAll()
        let mapa: [(String, MPRemoteCommand)] = [
            ("play", centro.playCommand),
            ("pause", centro.pauseCommand),
            ("nexttrack", centro.nextTrackCommand),
            ("previoustrack", centro.previousTrackCommand)
        ]
        for (accion, mando) in mapa {
            let quiere = acciones.contains(accion)
            mando.isEnabled = quiere
            guard quiere else { continue }
            let objetivo = mando.addTarget { _ in
                aviso(accion)
                return .success
            }
            objetivos.append((mando, objetivo))
        }
        // El botón de los cascos (play/pausa a la vez) manda lo que toque.
        let doble = centro.togglePlayPauseCommand
        doble.isEnabled = acciones.contains("play") || acciones.contains("pause")
        if doble.isEnabled {
            let objetivo = doble.addTarget { _ in
                let sonando = (MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double ?? 0) > 0
                aviso(sonando ? "pause" : "play")
                return .success
            }
            objetivos.append((doble, objetivo))
        }
    }
}
