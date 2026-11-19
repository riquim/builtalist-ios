#!/usr/bin/env python3
"""Saca lo que deja la prueba en el .xcresult: las capturas con su nombre (00-..., 01-...), el vídeo de la
pantalla que graba Xcode y, aparte, los volcados de lo que había en pantalla cuando algo falló.

    python3 herramientas/ci/capturas.py recorridos.xcresult capturas
"""
import json, pathlib, re, shutil, subprocess, sys, tempfile

resultado, destino = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
destino.mkdir(parents=True, exist_ok=True)
(destino / "detalles").mkdir(exist_ok=True)
crudas = pathlib.Path(tempfile.mkdtemp(prefix="bt-adjuntos-"))
subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", str(resultado),
                "--output-path", str(crudas)], check=True)
manifiesto = json.loads((crudas / "manifest.json").read_text())
cuentas = {"capturas": 0, "videos": 0, "detalles": 0}
for prueba in manifiesto:
    for a in prueba.get("attachments", []):
        fichero = a["exportedFileName"]
        sufijo = pathlib.Path(fichero).suffix.lower()
        nombre = a.get("suggestedHumanReadableName") or fichero
        m = re.match(r"(\d\d-[A-Za-z0-9-]+)", nombre)
        if m and sufijo in (".png", ".jpg", ".jpeg", ".heic"):
            final, clase = destino / (m.group(1) + sufijo), "capturas"
        elif sufijo in (".mp4", ".mov"):
            cuentas["videos"] += 1
            final, clase = destino / f"video-{cuentas['videos']}{sufijo}", None
        else:
            final, clase = destino / "detalles" / fichero, "detalles"
        shutil.copyfile(crudas / fichero, final)
        if clase:
            cuentas[clase] += 1
print(f"{cuentas['capturas']} capturas, {cuentas['videos']} vídeos y {cuentas['detalles']} detalles en {destino}")
