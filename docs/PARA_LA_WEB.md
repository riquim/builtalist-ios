# Lo que necesitaba la web para pasar la revisión de Apple

Lo hizo la sesión de lo que piden las tiendas dentro de la web y está publicado desde el 14/11/2026 (Worker
d407c6fc, commit b6ae0149 de `_interno`; borrar la cuenta, el permiso de la IA y denunciar o bloquear, en vivo desde
las 22:37). Falta verlo dentro de la app en la próxima vuelta por el simulador.

Cómo sabe la web que está en la app de iPhone (vale cualquiera de las tres):
- en JS, `window.BuiltalistApp` (con `plataforma: "ios"`);
- la clase `bt-app` (y `bt-app-ios`) en `<html>`;
- en la puerta, el user agent lleva `BuiltalistApp/1 (iOS)`.

## Para que Apple la acepte

1. **Borrar la cuenta desde la app** (norma 5.1.1(v)): hecho, en el menú de la cuenta.
2. **Permiso expreso antes de mandar nada a la IA** (5.1.2(i)): hecho, antes de la primera pregunta del chat ✦ y
   de las rutas con IA.
3. **Denunciar y bloquear** (1.2): hecho, en lo que escribe o sube la gente.
4. **Ko-fi fuera de la app** (3.1.1): hecho. En la app no salen el botón de `about.html` ni el "Invítame a un café"
   de `landing.html`; en `aviso-legal.html` y `privacidad.html` el nombre queda como texto, sin enlace.
5. **Cuenta de revisión** (2.1): una cuenta con contraseña que crea Ricardo (pasos en `_interno/android/GOOGLE_PLAY.md`);
   la misma vale para las dos tiendas.

## Para que no quede raro en la app

6. **"Instalar en el móvil"**: hecho; `BTMap.instalable()` da false en la app, sin aviso ni opción de menú.
7. **El aviso de la posición nada más entrar** (`ubicarAlEntrar` de `ui2/app.js`): se queda así, decidido por
   Ricardo el 14/11 («en ppio lo suyo es que te pregunte al entrar, y luego al tocar ◎ o al empezar una guía»). El
   texto del permiso de iOS ya dice para qué la quiere el mapa.
8. **Textos de la guía** (`ui2/guias.js`): hecho. La entradilla dice que sigue aunque bloquees el móvil, el error del
   GPS manda a Ajustes › Builtalist y la voz grabada ya no pide dejar la pantalla encendida.
9. **La guía sigue sonando fuera de su página** (`ui2/guias.js`, DISENO §25f, 18/11/2026): con una guía en marcha,
   cerrar su ficha ya no la para y sale una burbuja arriba para volver a ella. La web llama ahora a
   `BuiltalistApp.guia(true)` al empezar y a `guia(false)` al acabar o cerrarla, además del cerrojo de la pantalla
   de siempre: la posición sigue con la pantalla apagada mientras dure. Para los mandos de la pantalla de bloqueo
   la web deja en pausa un audio mudo de 10 s desde el primer ▶ (sin él, Chrome quita los mandos entre capítulos);
   con `mandosNativos`, `app-nativa.js` lo verá como el último audio que sonó hasta que empiece el capítulo.
