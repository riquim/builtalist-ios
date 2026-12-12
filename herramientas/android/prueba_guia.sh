#!/usr/bin/env bash
# La prueba de la guía con la pantalla apagada, en el emulador (docs/ANDROID.md). Con el emulador ya encendido en el
# puerto 5556: instala el APK, abre la guía de Madrid de los Austrias, la empieza (recorrido corto), espera a que diga
# qué capítulo viene, apaga la pantalla, espera ESPERA segundos y pone el móvil en esa parada. Al final, lo que hizo
# la página (lo saca registro.js por logcat): latidos, «CONGELADA» si Chrome la congeló y cada play() de los audios.
#   bash herramientas/android/prueba_guia.sh android/app/build/outputs/apk/debug/app-debug.apk 150
APK=${1:?Falta el APK}; ESPERA=${2:-150}
AQUI=$(cd "$(dirname "$0")" && pwd)
SDK=${ANDROID_SDK_ROOT:-/c/Users/trama/.bubblewrap/android_sdk}
E="$SDK/platform-tools/adb -s emulator-5556"
GUIA=$(mktemp)
log() { echo "$(date +%H:%M:%S) $*"; }
curl -s -o "$GUIA" "https://builtalist.com/data/guias/madrid-de-los-austrias.json"
$E install -r "$APK" | tail -1
for p in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION POST_NOTIFICATIONS; do $E shell pm grant com.builtalist.app android.permission.$p; done
$E shell cmd audio set-volume 3 0 >/dev/null
$E shell input keyevent 224; $E shell wm dismiss-keyguard
$E logcat -c
$E shell am start -n com.builtalist.app/.MainActivity >/dev/null
sleep 12
PID=$($E shell pidof com.builtalist.app); log "pid $PID"
$E forward --remove-all; $E forward tcp:9333 localabstract:webview_devtools_remote_$PID >/dev/null
sleep 3
node "$AQUI/cdp.mjs" 9333 'localStorage.setItem("builtalist_lang","es"); location.href = "https://builtalist.com/?guia=madrid-de-los-austrias"; 1' >/dev/null
sleep 12
node "$AQUI/cdp.mjs" 9333 "$(cat "$AQUI/registro.js")"
node "$AQUI/cdp.mjs" 9333 '(() => { const b=[...document.querySelectorAll("button")].find(x=>x.offsetParent && /^Corta/.test(x.textContent.trim())); b && b.click(); setTimeout(()=>{ const e=[...document.querySelectorAll("button.esc-b-empezar")].find(x=>x.offsetParent); e && e.click(); }, 1500); return !!b; })()' >/dev/null
log "guía empezada"
# El capítulo pendiente suena al empezar; luego el aviso del camino, y la guía dice cuál viene («Siguiente: …»).
T=""; for i in $(seq 1 60); do
  L=$($E logcat -d | grep -E "methodName: sonido, methodData" | tail -1)
  if echo "$L" | grep -q '"titulo":"Siguiente: ' && echo "$L" | grep -q '"sonando":false'; then
    T=$(echo "$L" | grep -o '"titulo":"Siguiente: [^"]*"' | sed 's/"titulo":"Siguiente: //; s/"$//'); break; fi
  sleep 3; done
COORD=$(node -e 'const g=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")); const e=Object.entries(g.caps).find(([k,c])=>c.titulo===process.argv[2]); const s=e&&g.sitios[e[1].sitio]; console.log(s? s.lng+" "+s.lat : "");' "$GUIA" "$T")
log "espera «$T» en $COORD"
$E shell input keyevent 26; sleep 2
log "pantalla apagada: $($E shell dumpsys power | grep -o 'mWakefulness=[A-Za-z]*')"
sleep "$ESPERA"
log "llegada"; $E emu geo fix $COORD >/dev/null
sleep 45
log "fin, pantalla: $($E shell dumpsys power | grep -o 'mWakefulness=[A-Za-z]*')"
$E logcat -d | grep BTPRUEBA | grep -v posicion | cut -c7-19,95-170 | tail -20
rm -f "$GUIA"
