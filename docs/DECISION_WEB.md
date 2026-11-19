# La web en la app: cargada desde builtalist.com

Decidido el 14/11/2026: la app carga `https://builtalist.com/` (`server.url` de Capacitor). Dentro solo va lo que no
puede venir de la web: el puente con lo nativo (`app-nativa.js`), la página de "no hay conexión" de la primera vez y
el código de Swift.

Lo miré con la documentación de hoy (Capacitor 8.6.2 del 12/11/2026, el código de WebKit, las normas de Apple del
16/10/2026). Punto por punto:

## Sin conexión

- **Cargada.** El `sw.js` de la web funciona dentro de la app solo si sus dominios son "de la app" (App-Bound
  Domains): `WKAppBoundDomains` en Info.plist con `builtalist.com` y `localhost`, y
  `ios.limitsNavigationsToAppBoundDomains: true`. Sin eso WebKit deja `navigator.serviceWorker` sin definir. Está
  puesto. A cambio, la vista no puede navegar a otros dominios: los enlaces de fuera ya se abren en Safari.
- **La primera vez sin red** no hay nada guardado: sale `www/sin-red.html` con "Probar otra vez". La pone
  `Navegacion` (ViewController.swift) solo cuando falla por red. No se usa `server.errorPath` porque Capacitor lo
  carga ante cualquier fallo, también cuando una carga cancela a otra al abrir un enlace.
- **Lo guardado no es para siempre.** WebKit borra el almacenamiento de un sitio tras 30 días sin tocarlo (7 si se
  llegó desde un enlace con rastreo). En la app cada toque cuenta, así que solo afecta a quien no la abre en un mes.
- **Empaquetada** el armazón estaría siempre, pero el catálogo, las fotos y el mapa vienen de builtalist.com tras la
  galleta de la puerta. Desde una página local esa galleta sería de otro sitio y WebKit la bloquea. Habría que rehacer
  la puerta con otra forma de entrar.

## La sesión

- **Cargada.** La galleta `bt_acceso` es de builtalist.com, como en Safari. La app guarda la suya, aparte de Safari:
  se entra una vez con correo y código. El campo del código lleva `one-time-code`, así que iOS ofrece el código del
  correo encima del teclado.
- **Empaquetada**, la misma pega de arriba: galleta de terceros.

## La CSP con nonce de la puerta

- **Cargada**, sigue igual: la puerta pone un nonce en cada respuesta y el HTMLRewriter lo mete en cada `<script>`.
  El puente de Capacitor y `app-nativa.js` entran como WKUserScript, que la CSP no frena, y no hacen falta cambios
  en la puerta. El modo sin conexión guarda la página con su cabecera, como en el navegador.
- **Empaquetada**, el HTML sería un fichero fijo dentro de la app, sin nonce por petición: otra CSP y otro index.

## Las actualizaciones

- **Cargada.** Lo que se publica con `subir_web.ps1`, varias veces al día, llega a la app en el momento, sin
  tienda. Solo pasa por Apple lo nativo (este proyecto), que cambiará poco.
- **Empaquetada**, cada publicación sería una versión nueva en la tienda (uno o dos días de revisión) o un sistema
  de actualización en caliente aparte (Capgo; Ionic Appflow no admite clientes nuevos y cierra en 2027).

## Lo que dice Capacitor

Su documentación avisa de que `server.url` "is not intended for use in production". Es un aviso de soporte, no una
norma de Apple. Lo que mira Apple es que la app no sea solo una web (norma 4.2), y eso lo cubre lo propio de app:
`docs/REVISION_APPLE.md`.
