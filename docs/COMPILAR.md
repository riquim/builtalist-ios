# Compilar sin Mac

Precios mirados el 14/11/2026 en las páginas de cada uno.

| | GitHub Actions | Codemagic | Xcode Cloud |
|---|---|---|---|
| Gratis | repo privado: 12 $ de máquina al mes, unos 190 min de Mac; repo público: sin límite | 500 min al mes en Mac mini M2 | 25 h al mes con la cuenta de Apple |
| Después | 0,062 $/min el Mac normal | 0,095 $/min | 49,99 $/mes por 100 h |
| Cuenta nueva | no: ya está la de GitHub (riquim) | sí, otra cuenta y otro sitio con acceso al código y a la clave de Apple | no, pero hace falta la cuenta de Apple de pago antes de la primera compilación |
| Sin Mac | sí | sí | no: el alta se hace desde Xcode en un Mac, al menos una vez |
| Simulador hoy, sin cuenta de Apple | sí | sí | no |
| Mac y Xcode | `xcode-27`, el Xcode 27 más nuevo (desde el 27/11/2026; antes `macos-26` con Xcode 26.6, SDK de iOS 26.5) | M2 y M4 | los de Apple |

Fuentes: docs.github.com/en/billing/reference/actions-runner-pricing, github.com/actions/runner-images,
codemagic.io/pricing, developer.apple.com/xcode-cloud.

## La recomendación: GitHub Actions, en un repo privado

- No hay que abrir otra cuenta: la de GitHub ya existe (el repo de apaxas está allí desde el 11/11).
- Las pruebas en el simulador funcionan desde hoy, sin la cuenta de Apple.
- Un paso por el simulador con todos los recorridos son unos 20 o 25 minutos de Mac: caben unos ocho al mes gratis,
  de sobra para lo que va a cambiar la app. Sin tarjeta en GitHub no se cobra nada: al acabarse los minutos, espera
  al mes siguiente.
- Para firmar y subir a TestFlight se usan las herramientas de Codemagic (`codemagic-cli-tools`, de código
  abierto), dentro del mismo Mac de GitHub, sin cuenta en Codemagic.
- Si un día faltan minutos: hacer público el repo (no lleva nada secreto: las claves van en los secretos de GitHub)
  o pasar a Codemagic, que usa el mismo repo.

Xcode Cloud queda fuera mientras no haya un Mac a mano para darlo de alta, y Apple avisa de que los proyectos que
se rehacen solos (como `cap sync`) le dan problemas.

## Cómo va el flujo (`.github/workflows/iphone.yml`)

- **simulador**: instala Capacitor, compila para el simulador del iPhone más nuevo (en español, a las 9:41 y con la
  posición en el Paseo del Prado) y pasa `RecorridosUITests`. Las capturas salen en el artefacto `recorridos`.
  Para entrar, la prueba escribe el correo (secreto `BT_CORREO`). Con `BT_CLAVE` pone la contraseña y entra sola.
  Sin ella pide el código y lo espera en una incidencia del repo (variable `BT_ISSUE`), con una clave pública de
  un solo uso. El código se deja allí cifrado con `herramientas/ci/cifrar_codigo.py` y el mando
  (`herramientas/ci/control.py`) lo descifra y se lo pasa a la prueba. Unas cifras en claro no valen: el repo
  es público. Antes de subir los artefactos, `herramientas/ci/tapar.py` quita lo que enseña la cuenta. El mando también corta y devuelve la red del simulador
  para probar sin cobertura.
- **testflight**: solo a mano y con las claves de Apple en los secretos (`docs/FIRMA.md`). Compila firmado y lo
  sube a App Store Connect. No lo manda a revisión: queda para las pruebas internas de TestFlight.
