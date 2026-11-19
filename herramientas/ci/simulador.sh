#!/usr/bin/env bash
# Prepara el simulador de la prueba: el iPhone más nuevo que haya, en español de España, con la hora
# de las fotos de Apple (9:41) en la barra, y la posición en el Paseo del Prado.
# Deja su identificador en $GITHUB_OUTPUT (udid) y en el fichero .simulador.
set -euo pipefail
QUIERO="${BT_SIMULADOR:-iPhone 17 Pro}"
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys, re
quiero = sys.argv[1]
d = json.load(sys.stdin)["devices"]
def version(rt):
    m = re.search(r"iOS-(\d+)-(\d+)", rt)
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)
candidatos = []
for rt, lista in d.items():
    if "iOS" not in rt: continue
    for x in lista:
        if x["name"].startswith("iPhone"):
            candidatos.append((x["name"] == quiero, version(rt), x["name"], x["udid"]))
candidatos.sort(reverse=True)
print(candidatos[0][3])
' "$QUIERO")
echo "Simulador: $UDID"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl spawn "$UDID" defaults write "Apple Global Domain" AppleLanguages -array es-ES
xcrun simctl spawn "$UDID" defaults write "Apple Global Domain" AppleLocale -string es_ES
xcrun simctl shutdown "$UDID"
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl location "$UDID" set 40.4138,-3.6921
echo "$UDID" > .simulador
if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "udid=$UDID" >> "$GITHUB_OUTPUT"; fi
xcrun simctl list devices | grep "$UDID"
