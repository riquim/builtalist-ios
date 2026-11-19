#!/usr/bin/env python3
"""Antes de subir los artefactos de una vuelta: fuera lo que enseña la cuenta con la que entra la prueba.

    CORREO=… CLAVE=… python3 herramientas/ci/tapar.py capturas fichero.log ...

El repo es público (19/11/2026) y sus artefactos los puede bajar cualquiera. Si la vuelta entró con una cuenta:
  · se quitan las capturas de la pantalla de entrar (02-…, salen el correo o la contraseña escrita), el vídeo de
    la pantalla y los volcados de lo que había en ella cuando algo falló (detalles/);
  · en los registros de texto se cambian por «[oculto]» el correo (también escrito como URL), la contraseña y el
    código que se usó (lo deja herramientas/ci/control.py en /tmp/bt-codigo-usado.txt).
No escribe nunca lo que tapa. Si algo falla, termina con error y el paso de subir no se hace.
"""
import os
import pathlib
import shutil
import sys
from urllib.parse import quote

correo = os.environ.get("CORREO", "").strip()
clave = os.environ.get("CLAVE", "")
usado = pathlib.Path("/tmp/bt-codigo-usado.txt")
codigo = usado.read_text().strip() if usado.exists() else ""

capturas = pathlib.Path(sys.argv[1])
ficheros = [pathlib.Path(f) for f in sys.argv[2:]]
fuera = 0
if capturas.is_dir():
    for f in sorted(capturas.iterdir()):
        if f.is_dir() and f.name == "detalles":
            shutil.rmtree(f)
            fuera += 1
        elif f.is_file() and (f.name.startswith("02-") or f.name.startswith("video-")):
            f.unlink()
            fuera += 1

secretos = [s for s in {correo, quote(correo, safe=""), quote(correo), clave, codigo} if len(s) >= 6]
cambios = 0
for f in ficheros:
    if not f.is_file():
        continue
    texto = f.read_text(encoding="utf-8", errors="replace")
    for s in sorted(secretos, key=len, reverse=True):
        cambios += texto.count(s)
        texto = texto.replace(s, "[oculto]")
        if "@" in s:
            baja = s.lower()
            i = texto.lower().find(baja)
            while i >= 0:
                texto = texto[:i] + "[oculto]" + texto[i + len(s):]
                cambios += 1
                i = texto.lower().find(baja)
    f.write_text(texto, encoding="utf-8")
print(f"tapado: {fuera} capturas o carpetas fuera y {cambios} apariciones cambiadas en {len(ficheros)} registros")
