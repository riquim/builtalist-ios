# Las normas de Apple que tocan a esta app

Texto vigente de las App Review Guidelines (última revisión de Apple: 16/10/2026). Lo que falta en la web está
también en `docs/PARA_LA_WEB.md`.

| Norma | Qué pide | Cómo se cumple | Falta |
|---|---|---|---|
| **4.2** y 4.2.2 | Más que una web metida en una app; ni marketing, ni recortes de web, ni una lista de enlaces | Guías que siguen sonando con el iPhone bloqueado, con sus mandos en la pantalla de bloqueo; la posición nativa, también con la pantalla apagada durante una guía; la hoja de compartir; los enlaces de builtalist.com abren la app; sin cobertura abre con lo ya visto y con los viajes guardados. Es un catálogo propio de 32.000 obras con guías y listas, no un agregador de enlaces | Nada en la app. Ayuda que las notas lo cuenten (abajo) |
| **2.5.4** | Los modos de fondo, solo para lo suyo | Audio: las guías. Ubicación: solo mientras hay una guía en marcha, con el indicador azul de iOS | Contarlo en las notas |
| **5.1.1(i)** y **5.1.5** | Pedir solo los permisos necesarios, con su porqué | Solo la posición "al usar la app", con su texto en español e inglés que dice para qué (también con la pantalla apagada). Sin "siempre", sin cámara, sin micrófono, sin avisos | Nada |
| **5.1.1(v)** | Si se puede crear cuenta, se puede borrar desde la app | "Borrar mi cuenta" en el menú de la cuenta de la web, que es el mismo en la app (en vivo desde el 14/11, 22:37) | Verlo dentro de la app en la próxima vuelta |
| **5.1.2(i)** | Decir a quién van los datos, también a una IA de fuera, y pedir permiso expreso antes | El chat y las rutas con IA van a Anthropic (Claude) por nuestro servidor, y piden el sí antes de la primera pregunta (en vivo desde el 14/11) | Nombrarlo en las notas (abajo) y en la política de privacidad |
| **1.2** | Contenido de la gente: filtro, denunciar, bloquear y un contacto | Todo lo que escribe o sube la gente pasa por Moderar antes de verse; denunciar y bloquear (en vivo desde el 14/11); contacto en la puerta y en las páginas legales | Nada |
| **3.1.1** | Propinas al desarrollador: con compra dentro de la app; nada de enlaces a otros pagos (fuera de EE. UU.) | En la app no sale Ko-fi: fuera el botón de `about.html` y el de `landing.html`, y en `aviso-legal.html` y `privacidad.html` queda como texto sin enlace (commit b6ae0149) | Verlo dentro de la app en la próxima vuelta |
| **4.8** | Sign in with Apple si hay login con Google, Facebook... | No hace falta: solo hay cuentas propias con correo y código | Si algún día se añade Google, sí |
| **2.1** | Una cuenta de prueba que no caduque, y el servidor encendido | La puerta ya admite correo y contraseña: una cuenta de revisión con contraseña, la misma para las dos tiendas | Que Ricardo la cree (abajo) |
| Privacidad | Etiquetas de privacidad en App Store Connect y manifiesto | Las etiquetas están en `_interno/tiendas/app-store/formularios.md` (sesión de legales); `PrivacyInfo.xcprivacy` dice lo mismo: sin rastreo, nueve tipos de datos | Pegarlas en App Store Connect con la ficha |
| UE | Estado de comerciante (DSA) para publicar en la UE | | Lo declara Ricardo en App Store Connect |

## Cómo entra quien revisa mientras la web siga con invitación

Apple pide una cuenta que funcione sin llamar a nadie. Un código fijo sería una puerta trasera en la entrada; no
hace falta, porque la puerta ya admite correo y contraseña. Ricardo crea una vez una cuenta de revisión con un
correo suyo que pueda leer: entra con el código, se pone una contraseña larga en la pantalla siguiente y pega el
correo y la contraseña en App Store Connect › App Review Information. Si la web sigue con invitación, ese correo
tiene que estar invitado. Los pasos están en `_interno/android/GOOGLE_PLAY.md` y la misma cuenta vale para las dos
tiendas. Las credenciales no van en git ni en ningún informe.

Aunque la puerta ya esté abierta el día del envío, la cuenta sigue haciendo falta para probar lo de la cuenta
(listas, comentarios y borrarla).

## Notas para quien revisa (en inglés, para pegar en App Store Connect › App Review Information)

> Builtalist is a map of more than 32,000 architecture works, with audio guides, lists and offline trips. The app
> shows our own web service, builtalist.com, and adds what a website cannot do on iPhone:
>
> - Audio guides keep playing with the screen locked, with play, pause and next/previous chapter on the lock
>   screen. To try one: search "Alhambra", open it and tap "Guía para escuchar" (or open builtalist.com/?guia=alhambra).
> - Location shows where you are and the works around you. While an audio guide is playing, location keeps
>   running in the background (with the blue indicator) so each chapter starts when you reach its spot. It is not
>   used in the background at any other time.
> - Sharing uses the iOS share sheet, and builtalist.com links open in the app.
> - What you have already seen, and any trip you save with "Llevar la lista encima", also opens offline.
>
> Sign in with the email and password above: the Builtalist welcome screen asks for the email and then lets you
> type the password instead of asking for a code. Signing in with an email alone sends a one-time code to that
> address, so please use the password.
>
> Third-party AI: the "Pregúntale a la IA" chat and the AI routes send your question, and the work you are looking
> at, to Anthropic (Claude) through our server, only after you agree to it in the app.
>
> User content: comments and photo proposals are reviewed by us before anyone else can see them. Any comment or
> photo can be reported from its menu, and you can block the person who sent it. Contact: the email at the bottom
> of the sign-in page.
>
> There are no payments, tips or subscriptions in the app.

(Las tres últimas frases ya valen: el permiso del chat, denunciar y bloquear, y Ko-fi fuera de la app están en vivo
desde el 14/11. Antes de pegarlas, mirar en la app que las palabras de los botones son las de la web de ese día.)
