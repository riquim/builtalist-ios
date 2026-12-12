# La app de Android

La misma app que la de iPhone, ahora también para Android: Capacitor 8.6.2 que carga https://builtalist.com/, con lo
propio de app en `android/`. Sustituye a la TWA de Bubblewrap (`_interno/android/` en la carpeta de la web), que es
Chrome por dentro y por eso no puede seguir la guía con el móvil bloqueado: Chrome no le da la posición a una página
oculta. Lleva el mismo paquete, `com.builtalist.app`, así que irá como actualización de la misma ficha de Google Play
(HQ #442).

## Comprobado en el emulador (13/12/2026)

Emulador `builtalist` (Android 16, API 36, con Google Play, x86_64), sin ventana, con el APK de depuración. Empezó
con el WebView 133 de la imagen; a media prueba Google Play lo puso al día (158.0.8127.92, el de cualquier móvil hoy) y
las pruebas que cuentan son con ese. La guía `?guia=madrid-de-los-austrias`, recorrido corto, empezada con
«Empezar», y la posición puesta con `adb emu geo fix`. Lo de dentro se ha medido con un registro metido en la página
por DevTools antes de apagar la pantalla (cada posición que llega, cada `play()` y evento de los audios, los eventos
`freeze` y `resume` de la página y un latido cada 15 s), que Capacitor saca por logcat (`Capacitor/Console`), y con
`dumpsys power`, `dumpsys audio` y `dumpsys activity services`. Con la pantalla apagada no se ha tocado la página.

**Lo primero que había que saber: el WebView sí duerme la página.** Con la pantalla apagada la da por oculta y, al
rato de no sonar nada, la congela (le llega el evento `freeze`): se paran sus temporizadores y sus descargas. Las
posiciones le siguen llegando desde el plugin, pero guias.js pide el MP3 del capítulo con `fetch` y eso ya no
avanza, así que el capítulo no empieza. Con el WebView 158 la congela a los 90 s de quedarse oculta y callada (93 y
89 s en dos pruebas); con el 133, a los 5 min. Por eso en una prueba corta parecía que funcionaba.

**Arreglo: VistaWeb.** Es el WebView de Capacitor con `onWindowVisibilityChanged`: mientras hay guía, a Chrome le dice
que la página sigue a la vista aunque la pantalla esté apagada o la app detrás. Así no se congela y el capítulo empieza
solo. No hace falta que la app ponga los capítulos por su cuenta. Como la página se cree a la vista, al llegar hace lo
mismo que con la pantalla encendida: suena el aviso de llegada y el capítulo empieza a los 5 s (con la página oculta
empezaba en el acto).

| # | WebView | Con la pantalla apagada | Qué pasó |
|---|---|---|---|
| 1 | 133 | 1 min 24 s y llegada a la plaza de la Villa | Empieza solo. Posición en la página a los 2 s, `play()` a los 4,3 s, suena a los 4,7 s, entero (46 s) |
| 2 | 133 | 6 min, con Doze ligero forzado, y llegada a San Pedro | El latido pasa de cada 15 s a cada minuto a los 5 min y luego se para. Llega la posición y en 47 s no empieza nada. Luego Google Play actualizó el WebView y cerró la app |
| 3 | 158 | 6 min sin Doze | `freeze` a los 93 s (00:25:51 → 00:27:24) y ningún latido más. Las posiciones sí llegan. (La llegada fue a una parada que no tocaba) |
| 4 | 158 con VistaWeb | 3 min 44 s sin sonar nada y llegada a San Andrés | Ni `freeze` ni frenos: latido cada 15 s todo el rato. Al llegar, aviso al instante y capítulo («La capilla de San Isidro», 35 s) a los 5,3 s, entero, y luego el aviso del camino al siguiente |
| 5 | 158 sin VistaWeb (control) | 2 min 31 s y llegada a la parada que espera («Aquí empezó Madrid») | `freeze` a los 89 s (00:41:15 → 00:42:44). La posición de la llegada entra en la página (00:43:47) y en 45 s no empieza nada: ni `play()` ni descarga |

Además:
- El servicio de la guía estaba en primer plano: `isForeground=true`, `types=0x00000008` (location), con su
  notificación (categoría transport, tres botones), y las posiciones llegaban a la página cada uno o dos segundos con
  la pantalla apagada (GPS, precisión 5 m).
- Mientras suena un capítulo con la pantalla apagada, Android da el audio de la app como `started` (`dumpsys audio`) y
  la sesión de los mandos lleva título, duración y posición (MediaSessionService en logcat, con las acciones 567:
  play, pausa, anterior, siguiente, parar y play/pausa de los cascos).
- Los mandos: con los botones de los cascos (`input keyevent` 127, 126 y 87) la guía se pausó, siguió y pasó al
  capítulo siguiente («El palacio que falta»). Llegan a la web como el evento `mando`. La pantalla de bloqueo no se ha
  podido ver (la captura sale negra con el bloqueo puesto); la notificación de la guía sí está, con tres botones.
- El permiso, sin `pm grant`: la primera vez que la web pide la posición sale el aviso de Android (precisa o
  aproximada; mientras se usa la app, solo esta vez o no permitir). Con «mientras se usa la app», `permissions.query`
  dice `granted` y la posición llega por el plugin.
- Sin red y sin nada guardado (`pm clear`, wifi y datos apagados) sale sin-red.html con su letra; con la red de vuelta,
  «Probar otra vez» abre la web.
- `builtalist://?obra=bt-2va5mpk` con la app abierta lleva a la ficha del Palacio de Cristal.
- Dentro de la app la guía dice «Sigue sonando aunque bloquees el móvil»: la web reconoce la app por
  `window.BuiltalistApp` (`plataforma: "android"`), la clase `bt-app bt-app-android` y el user agent
  `BuiltalistApp/1 (Android)`.

Lo que el emulador no puede probar: que un móvil de verdad duerma el procesador (el emulador no lo hace nunca). Por eso
el plugin, con guía, tiene el móvil despierto 10 s cada vez que llega una posición (`GuiaServicio.despertar`), lo justo
para que la web la reciba y pida el MP3; mientras suena, el audio lo mantiene despierto. Hay que mirarlo en un móvil de
verdad (ver «Lo que falta»).

## Cómo se compila

En este PC, sin Android Studio:

```
cd C:\Users\trama\apps\builtalist-ios\android
set JAVA_HOME=C:\Users\trama\apps\builtalist-ios\.herramientas-android\jdk-21.0.13.1+2
set GRADLE_USER_HOME=C:\Users\trama\apps\builtalist-ios\.herramientas-android\gradle
gradlew assembleDebug
```

- Capacitor 8 pide el JDK 21 (el 17 de Bubblewrap no vale y el 25 del PC tampoco, con Gradle 8.14). Está en
  `.herramientas-android/`, que git no guarda, con la caché de Gradle (Temurin 21, zip de adoptium.net).
- El SDK es el de Bubblewrap: `android/local.properties` (no va a git) dice `sdk.dir=C\:\\Users\\trama\\.bubblewrap\\android_sdk`.
- Sale `android/app/build/outputs/apk/debug/app-debug.apk`. La primera vez tarda unos 2 min (baja Gradle y lo demás).
- `app-nativa.js` es uno solo: vive en `ios/App/App/` y Gradle lo copia a los assets al compilar (`copiarPuente`).
- Iconos y pantalla de arranque: `python -I herramientas/iconos_android.py`, desde los de iPhone.
- `npm run comprobar` mira también lo básico de Android (permisos, servicio, enlaces, versión).
- Un cambio en `capacitor.config.json`: `npx cap sync android` (o `npx cap copy android`).

## Qué hace cada pieza

| Dónde | Qué |
|---|---|
| `capacitor.config.json` › `android` | User agent `BuiltalistApp/1 (Android)`, fondo #f2f3f0 |
| `android/app/src/main/java/com/builtalist/app/MainActivity.kt` | La vista: registra el plugin, mete `app-nativa.js` al empezar cada página de builtalist.com (`WebViewCompat.addDocumentStartJavaScript`), la página sin red (`Navegacion`) y los enlaces que abren la app (`Enlaces`) |
| `.../BuiltalistPlugin.kt` | Lo de `BuiltalistPlugin.swift`, con los mismos métodos y datos: `estado`, `posicionPermiso`, `posicionUna`, `posicionVigilar`, `posicionParar`, `guia`, `sonido` y `mandos`. La posición sale de LocationManager (GPS y red, sin Google Play Services); con «precisa» o con guía, GPS cada segundo, si no, red cada 5 s |
| `.../VistaWeb.kt` y `res/layout/capacitor_bridge_layout_main.xml` | El WebView de Capacitor que, con guía, no deja que Chrome dé la página por oculta (si no, la congela y el capítulo no empieza). `gradlew assembleDebug -PsinVistaWeb` compila sin él, para repetir la prueba de control |
| `.../GuiaServicio.kt` | El servicio en primer plano de tipo location: con guía y la posición puesta (lo que en iOS es `allowsBackgroundLocationUpdates`). Lo arranca el plugin con la app delante, así basta el permiso «mientras se usa la app» |
| `.../Sonido.kt` | Los mandos (⏮ ⏯ ⏭ y quitar para parar) con una MediaSession hecha a mano y su notificación, que es la misma del servicio. El WebView no tiene Media Session: `app-nativa.js` le pone uno que solo recoge lo que dice la web y lo manda por `sonido` y `mandos`, y cada botón vuelve como el evento `mando`, como con `BTMandosNativos` en iOS |
| `android/app/src/main/AndroidManifest.xml` | Permisos: posición fina y aproximada, servicio en primer plano y de tipo location, avisos y despertar. Sin `ACCESS_BACKGROUND_LOCATION` |
| `herramientas/iconos_android.py` | Iconos (normal, redondo y adaptable) y pantalla de arranque |

Capacitor no pausa el WebView al irse la app (`KeepRunning` true, ni `onPause` ni `pauseTimers`) y pone
`mediaPlaybackRequiresUserGesture` a false. Eso no basta: Chrome, por su cuenta, congela la página oculta, y para eso
está VistaWeb. Los enlaces de fuera se abren en el navegador.

## Cómo se prueba en el emulador

Con el PC quieto (el emulador se come más de 4 GB), uno solo a la vez y cerrado al acabar:

```
set ANDROID_SDK_ROOT=C:\Users\trama\.bubblewrap\android_sdk
%ANDROID_SDK_ROOT%\emulator\emulator -avd builtalist -port 5556 -no-window -gpu swiftshader_indirect -no-snapshot-save -no-boot-anim
adb -s emulator-5556 install -r android\app\build\outputs\apk\debug\app-debug.apk
adb -s emulator-5556 shell pm grant com.builtalist.app android.permission.ACCESS_FINE_LOCATION
adb -s emulator-5556 shell cmd audio set-volume 3 0          (que no suene por los altavoces del PC)
adb -s emulator-5556 emu geo fix -3.70738 40.41536            (plaza Mayor; ojo: primero la longitud)
```

- Si el emulador tiene la TWA instalada, hay que quitarla antes (`adb uninstall com.builtalist.app`): la firma es otra.
- `bash herramientas/android/prueba_guia.sh <apk> <segundos>` hace la prueba entera (la 4 y la 5 de arriba): instala,
  empieza la guía, apaga la pantalla, espera y llega a la parada que toca; al final, lo que hizo la página. Para la de
  control, el APK de `gradlew assembleDebug -PsinVistaWeb`.
- La página se maneja por DevTools (`herramientas/android/cdp.mjs`): `adb forward tcp:9333 localabstract:webview_devtools_remote_<pid>` y
  `Runtime.evaluate` con `userGesture: true` (el APK de depuración lo deja). Con el emulador en inglés, poner
  `localStorage.builtalist_lang = "es"`.
- Apagar la pantalla: `adb -s emulator-5556 shell input keyevent 26`. Mandos: `input keyevent` 127 (pausa),
  126 (play), 87 (siguiente). Doze: `dumpsys deviceidle force-idle light` y `dumpsys deviceidle unforce`.
- Paradas del recorrido corto: plaza Mayor (40.41536, -3.70738), plaza de la Villa (40.4153, -3.7105), San Pedro
  (40.41322, -3.71046), la Paja (40.41268, -3.7114).
- Al acabar: `adb -s emulator-5556 emu kill`.

## Lo que falta, en orden

1. **Probarla en un Android de verdad**, andando una guía con la pantalla apagada y más de dos minutos entre
   paradas (lo que tarda Chrome en congelar la página sin VistaWeb). Es lo que el emulador no puede decir: si el procesador dormido frena algo. Si un capítulo tarda en empezar
   o no empieza, el siguiente paso es tener el móvil despierto (cerrojo parcial) toda la guía, no solo 10 s por
   posición. Para instalar el APK de depuración hay que quitar antes la TWA (otra firma, y se pierden sus datos); mejor
   la prueba interna de Google Play con el .aab firmado (punto 8), que actualiza la TWA sin quitarla.
2. **El permiso de la posición**: probado «mientras se usa la app». Falta «solo esta vez», «aproximada» (la guía
   necesita la precisa para llegar a 25 m: ver qué hace la web con 1 km de precisión) y negarlo.
3. **El aviso de la guía sin el permiso de avisos** (Android 13 o más): no se pide. La notificación es de una sesión
   de audio (MediaStyle con la sesión), que Android enseña sin ese permiso; en el emulador estaba dado. Comprobarlo.
4. **Guía sin la posición puesta y la app detrás**: el servicio en primer plano solo va con la posición (como en
   iOS). Si alguien escucha sin GPS y se va a otra app, Android 14 o más puede congelar la app al rato y callar la
   guía. Si pasa, el servicio tendría que ser también de tipo mediaPlayback (otra declaración en Google Play).
5. **Lo que está hecho y sin probar**: los enlaces de builtalist.com (se verifican con el assetlinks.json de la TWA,
   que vale para la llave de Google Play, no para la de depuración), la pantalla de bloqueo con los mandos, compartir
   (el WebView no tiene `navigator.share`: va por `@capacitor/share`), descargar la audioguía, subir fotos y
   «Escuchar juntos».
6. **VistaWeb y la batería**: con guía, la página corre como si estuviera a la vista (sus temporizadores de 250 ms
   también con la pantalla apagada). Es lo que hace Chrome con la pantalla encendida, pero en un móvil de verdad hay
   que mirar cuánto gasta una guía de una hora.
7. **La sesión**: el WebView no comparte la de Chrome, así que quien tenía la TWA tendrá que entrar otra vez con su
   correo (en iPhone pasa igual con Safari).
8. **La firma y el .aab**: un `signingConfig` de release con la llave de subida de la TWA
   (`_comun/claves/builtalist-android.keystore`, ver `_interno/android/LEEME.md`), con la ruta y las contraseñas fuera
   del repo (en `android/local.properties` o en variables de entorno, nunca en git), y `gradlew bundleRelease`. No se
   ha hecho a propósito: esta noche no se firma con esa llave.
9. **Google Play** (Ricardo): subir a prueba interna; declarar el permiso de ubicación y el servicio en primer plano
   de tipo ubicación (pide un vídeo corto de la guía siguiendo con la pantalla apagada) y poner la ubicación en la
   sección de seguridad de los datos. Luego, producción: llega como actualización de la TWA.
10. Si hace falta compilar sin este PC: un flujo de GitHub Actions en Ubuntu (gratis en un repo público), aparte de
   `iphone.yml`, que no se toca.
