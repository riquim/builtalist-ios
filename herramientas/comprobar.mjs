// Comprobaciones rápidas en Windows antes de gastar minutos de Mac:  npm run comprobar
// Mira que el proyecto de Xcode nombra todo lo que hay, que el Info.plist lleva lo que hace falta y que el
// puente en JS se lee. No compila Swift (eso solo en el Mac de GitHub).
import { readFileSync, existsSync, readdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

const RAIZ = new URL('..', import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1');
const leer = (r) => readFileSync(join(RAIZ, r), 'utf8');
let fallos = 0;
const bien = (cond, que) => { console.log((cond ? 'bien  ' : 'MAL   ') + que); if (!cond) fallos++; };

const pbx = leer('ios/App/App.xcodeproj/project.pbxproj');
for (const dir of ['ios/App/App', 'ios/App/AppUITests']) {
  for (const f of readdirSync(join(RAIZ, dir)).filter((n) => n.endsWith('.swift'))) {
    bien(pbx.includes(`/* ${f} in Sources */`), `${f} está en el proyecto y se compila`);
  }
}
for (const f of ['app-nativa.js', 'PrivacyInfo.xcprivacy', 'InfoPlist.strings', 'LaunchScreen.storyboard', 'Assets.xcassets']) {
  bien(pbx.includes(`/* ${f} in Resources */`), `${f} va en la app`);
}
bien(!pbx.includes('Main.storyboard'), 'sin Main.storyboard (la ventana la hace SceneDelegate)');
bien(pbx.includes('CODE_SIGN_ENTITLEMENTS = App/App.entitlements;'), 'la app lleva sus entitlements');
// iPhone y iPad desde el 27/11/2026: solo iPhone, en el iPad salía ampliada y borrosa.
bien((pbx.match(/TARGETED_DEVICE_FAMILY = "1,2";/g) || []).length === 2, 'iPhone y iPad (la app, en Debug y Release)');

const plist = leer('ios/App/App/Info.plist');
for (const k of ['NSLocationWhenInUseUsageDescription', 'UIBackgroundModes', 'WKAppBoundDomains', 'ITSAppUsesNonExemptEncryption', 'CFBundleURLTypes', 'UISupportedInterfaceOrientations~ipad']) {
  bien(plist.includes(`<key>${k}</key>`), `Info.plist: ${k}`);
}
bien(!plist.includes('NSLocationAlwaysAndWhenInUseUsageDescription'), 'no pide la posición «siempre»');
bien(/<string>builtalist\.com<\/string>\s*<string>localhost<\/string>/.test(plist), 'dominios de la app: builtalist.com y localhost');
for (const idioma of ['es', 'en']) {
  bien(leer(`ios/App/App/${idioma}.lproj/InfoPlist.strings`).includes('NSLocationWhenInUseUsageDescription'), `texto del permiso en ${idioma}`);
}
// Inglés primero: a quien no tiene el iPhone en español le sale en inglés, también si lo tiene en francés o en alemán. iOS usa
// este idioma cuando ninguno de los del usuario está en la app, y es el que da navigator.language dentro del WebView.
bien(/<key>CFBundleDevelopmentRegion<\/key>\s*<string>en<\/string>/.test(plist) && pbx.includes('developmentRegion = en;'), 'el idioma de base es el inglés');
bien(/<html lang="en">/.test(leer('www/sin-red.html')), 'la página sin red sale en inglés, y en español con el móvil en español');
bien(leer('ios/App/App/App.entitlements').includes('applinks:builtalist.com'), 'enlaces de builtalist.com (associated domains)');

const cfg = JSON.parse(leer('capacitor.config.json'));
bien(cfg.server && cfg.server.url === 'https://builtalist.com/', 'carga https://builtalist.com/');
bien(cfg.ios && cfg.ios.limitsNavigationsToAppBoundDomains === true, 'limitsNavigationsToAppBoundDomains (service worker sin conexión)');
bien(!(cfg.server && cfg.server.errorPath), 'sin server.errorPath (la página sin red la pone Navegacion)');

try { execFileSync(process.execPath, ['--check', join(RAIZ, 'ios/App/App/app-nativa.js')]); bien(true, 'app-nativa.js se lee'); }
catch (e) { bien(false, 'app-nativa.js se lee: ' + e.message); }
bien(existsSync(join(RAIZ, 'www/sin-red.html')), 'www/sin-red.html');
const icono = readFileSync(join(RAIZ, 'ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png'));
bien(icono.readUInt32BE(16) === 1024 && icono.readUInt32BE(20) === 1024 && icono[25] === 2, 'icono de 1024 sin transparencia');

console.log(fallos ? `\n${fallos} cosas mal` : '\ntodo bien');
process.exit(fallos ? 1 : 0);
