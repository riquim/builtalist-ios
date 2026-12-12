# Builtalist para iPhone

La app de iPhone de builtalist.com. Es la web de siempre dentro de Capacitor 8, con lo que una web no puede hacer:
la guía sigue sonando con el iPhone bloqueado y con sus mandos en la pantalla de bloqueo, la posición con un solo
permiso (y durante una guía, también con la pantalla apagada), la hoja de compartir del sistema y los enlaces de
builtalist.com que abren la app.

Vive fuera de Synology Drive (node_modules y lo que se compila no deben sincronizarse) y con su propio git, porque
es lo único que sube a GitHub para compilarse en un Mac de allí. El repo es público desde el 19/11/2026: en los
repos públicos los Mac de GitHub no gastan minutos. Por eso aquí no entra nada privado: ni claves, ni correos, ni
capturas con la cuenta. La de Android también va aquí, en `android/`, desde el 13/12/2026 (`docs/ANDROID.md`):
hasta que salga, en Google Play sigue la TWA de la carpeta de la web.

## Qué hay

| Dónde | Qué |
|---|---|
| `capacitor.config.json` | Carga `https://builtalist.com/`; dominios propios de la app para el modo sin conexión |
| `www/` | Lo único local: la página de "no hay conexión" de la primera vez |
| `ios/App/App/ViewController.swift` | La vista de Capacitor con el puente, la página sin red y los enlaces |
| `ios/App/App/app-nativa.js` | El puente con la web: posición, guía en marcha, compartir. Lo inyecta la app; no está en la web |
| `ios/App/App/BuiltalistPlugin.swift` | La posición nativa (y en segundo plano durante una guía) y los mandos a mano si hicieran falta |
| `ios/App/App/Sonido.swift` | La sesión de audio de las guías |
| `ios/App/App/Info.plist`, `*.lproj/InfoPlist.strings` | Permisos con su texto en español e inglés, modos de fondo, dominios de la app |
| `ios/App/AppUITests/` | Los recorridos con capturas en el simulador |
| `.github/workflows/iphone.yml` | Compilar y probar en un Mac de GitHub; subir a TestFlight |
| `herramientas/` | Iconos (`iconos.py`), comprobaciones en Windows (`npm run comprobar`) y lo del Mac de GitHub (`ci/`) |
| `android/` | La app de Android: el mismo Capacitor con un plugin en Kotlin (posición, guía con la pantalla apagada y mandos). Ver `docs/ANDROID.md` |
| `docs/` | Por qué se hizo así y lo que falta |

## Probado en el simulador (14/11/2026)

En un Mac de GitHub (`macos-26`, Xcode 26.6, iPhone 17 Pro con iOS 26, en español): la vuelta del 14/11 pasa
entera, con estas capturas (`docs/recorridos-2026-11-14.jpg`):

- sin red la primera vez sale la página propia, y con "Probar otra vez" la puerta;
- se entra con correo y código (la cuenta de Ricardo tiene contraseña: la prueba pide el código con "Mándame un
  código al correo");
- al entrar sale el aviso de iOS de la posición, con el texto de la app; el mapa con el punto azul en el Paseo
  del Prado; "cerca de mí"; la ficha del Prado; compartir abre la hoja del sistema;
- la guía de la Alhambra suena, sigue sonando con la app detrás y con el iPhone bloqueado (el tiempo avanza), y su
  capítulo sale en la pantalla de bloqueo;
- sin cobertura vuelve a abrir el mapa y la ficha con lo ya visto (el service worker funciona dentro de la app);
- `builtalist://?obra=bt-2va5mpk` abre la app en el Palacio de Cristal.

La vuelta del 15/11 a las 0:15, con una cuenta sin contraseña (la prueba entra sin ponerla), repite todo y mira
además que dentro de la app no sale Ko-fi. Sus 15 capturas son las de `docs/recorridos-2026-11-14.jpg`.

Pendiente, para el iPhone de Ricardo con TestFlight:
- **Los botones de la pantalla de bloqueo** (pausa, siguiente). En el simulador sale el capítulo con su tiempo,
  pero no los botones, ni con los de WebKit (`BTMandosNativos` false, lo que queda puesto) ni con los de la app
  (true): parece cosa del simulador. Si en el iPhone no salen, probar con `BTMandosNativos` true; si tampoco,
  que la app suene la guía por su cuenta (AVPlayer en el plugin), que es más trabajo.
- **Los enlaces https://builtalist.com/…**: solo con el Team ID puesto y en un iPhone.

La prueba entra con el correo del secreto `BT_CORREO`. Con `BT_CLAVE` (la contraseña de una cuenta de revisión)
entra sola. Sin ella, cada vuelta gasta un código de entrada: la puerta deja 3 por hora y 5 al día por correo, y
luego frena y avisa a Ricardo. Al pedirlo, la prueba deja en la incidencia de los códigos una clave pública de un
solo uso. El código se le pasa cifrado, desde esta carpeta: `python herramientas/ci/cifrar_codigo.py <cifras>`.
Nunca en claro, porque el repo es público y cualquiera entraría con él.

## Lo de cada día

- **Un cambio en la web** no toca la app: llega solo, como en el navegador.
- **Un cambio aquí**: `npm run comprobar` (en Windows, un segundo), commit, `git push` y en GitHub
  Actions › iPhone › Run workflow. Con "Subir también a TestFlight", sale una compilación nueva para el iPhone.
- **Capacitor nuevo**: cambiar las versiones en `package.json`, `npm install`, `npx cap sync ios`, comprobar y
  pasar el flujo.

## Más

- `docs/DECISION_WEB.md`: cargar builtalist.com o empaquetar la web, y por qué.
- `docs/COMPILAR.md`: dónde se compila sin Mac y cuánto cuesta.
- `docs/FIRMA.md`: lo que hay que crear en la cuenta de Apple, dónde se guarda y cómo lo usa GitHub.
- `docs/REVISION_APPLE.md`: las normas de Apple que tocan a esta app, cómo se cumplen y las notas para quien revisa.
- `docs/PARA_LA_WEB.md`: lo que le falta a la web para pasar la revisión.
- `docs/ANDROID.md`: la app de Android, cómo se compila y se prueba, lo comprobado y lo que falta.
