# La firma para TestFlight y la App Store

Sin Mac, la firma la hace el flujo `testflight` de GitHub con una clave de la API de App Store Connect y una clave
privada propia para el certificado. No hay que hacer CSR, ni .p12, ni nada en un Mac.

## Lo que crea Ricardo (una vez, con la cuenta de desarrollador ya activa)

1. **La ficha de la app** en App Store Connect › Apps › "+" › Nueva app:
   plataforma iOS, nombre `Builtalist`, idioma principal inglés (EE. UU.; hasta la 1.0 fue español de España), ID de paquete `com.builtalist.app`
   (si no sale en la lista, elegir "Registrar un nuevo ID de paquete" en developer.apple.com › Identifiers con ese
   mismo ID y la capacidad "Associated Domains"), SKU `builtalist-ios`, acceso completo.
   Apple no deja crear la ficha por la API: tiene que ser en la web.
2. **La clave de la API**: App Store Connect › Usuarios y acceso › Integraciones › App Store Connect API ›
   Claves de equipo. La primera vez pide "Solicitar acceso" a la API. Luego "+": nombre `GitHub Builtalist`,
   acceso **App Manager**. Bajar el `.p8` (solo se puede bajar una vez) y apuntar el **Key ID** y el **Issuer ID**
   que salen en esa página.
3. **El Team ID**: developer.apple.com › Account › Membership details. Son 10 letras y cifras. No es secreto: va
   también en el fichero de los enlaces.

## Dónde se guarda

- En la carpeta de claves del PC, fuera de este repo: `AuthKey_<KEYID>.p8`, la clave de la API, tal como se baja.
- Allí mismo, `builtalist-ios-certificado.key`: la clave privada del certificado de distribución. La genera
  Claude con OpenSSL el día que haya cuenta; cada compilación reutiliza el mismo certificado en vez de crear uno
  nuevo (Apple deja tres).
- Allí, en el fichero de claves, el Key ID, el Issuer ID y el Team ID.
- Nunca en git: el `.gitignore` de este repo deja fuera `*.p8`, `*.p12`, `*.key` y los perfiles.

## Cómo lo usa GitHub

Secretos del repo (Settings › Secrets and variables › Actions), que pone Claude con `gh secret set` leyendo los
ficheros de arriba, sin copiarlos a ningún otro sitio:

| Secreto | Qué lleva |
|---|---|
| `APP_STORE_CONNECT_KEY_IDENTIFIER` | el Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | el Issuer ID |
| `APP_STORE_CONNECT_PRIVATE_KEY` | el contenido del `.p8` |
| `CERTIFICATE_PRIVATE_KEY` | el contenido de `builtalist-ios-certificado.key` |

El paso "Firma" del flujo, con `codemagic-cli-tools`:

1. busca el ID de paquete `com.builtalist.app` (o lo crea) y le pone "Associated Domains";
2. `fetch-signing-files --type IOS_APP_STORE --create`: el certificado Apple Distribution (de la clave de arriba) y
   el perfil de la App Store;
3. `keychain initialize` y `add-certificates` en un llavero de esa máquina, que se borra al acabar;
4. `xcode-project use-profiles` y `build-ipa`: el `.ipa` firmado;
5. `app-store-connect publish`: lo sube. Sin `--testflight` ni `--app-store`, no se manda a ninguna revisión.

El número de compilación es 1000 más el número de la ejecución en GitHub, para que nunca se repita.

Si Apple rechaza crear el certificado con el rol App Manager, la clave se rehace con rol Admin.
