#!/usr/bin/env python3
"""Cifra el código de entrada que espera la prueba del simulador y lo deja en la incidencia de los códigos.

    python herramientas/ci/cifrar_codigo.py <cifras> [--repo riquim/builtalist-ios] [--incidencia N]

El repo es público (19/11/2026), así que el código no puede ir en claro en la incidencia: cualquiera entraría
con él. La prueba, al pedirlo, deja en la incidencia una clave pública de un solo uso (herramientas/ci/control.py);
esto la coge del último aviso, cifra las cifras con ella (RSA-OAEP con SHA-256) y comenta el resultado. Solo el
Mac de esa vuelta, que tiene la clave privada, puede leerlo. Necesita gh con sesión y el paquete cryptography.
"""
import argparse
import base64
import json
import re
import subprocess
import sys

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding


def gh(*args):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, encoding="utf-8")
    if r.returncode != 0:
        sys.exit(r.stderr.strip() or "gh falló")
    return r.stdout


def main():
    p = argparse.ArgumentParser()
    p.add_argument("cifras")
    p.add_argument("--repo", default="riquim/builtalist-ios")
    p.add_argument("--incidencia")
    a = p.parse_args()
    if not re.fullmatch(r"\d{6,10}", a.cifras):
        sys.exit("El código son de 6 a 10 cifras.")
    n = a.incidencia or gh("variable", "get", "BT_ISSUE", "--repo", a.repo).strip()
    salida = gh("api", "--paginate", f"repos/{a.repo}/issues/{n}/comments?per_page=100",
                "--jq", '.[] | select(.user.type == "Bot") | .body | @json')
    pem = None
    for linea in reversed([l for l in salida.splitlines() if l.strip()]):
        m = re.search(r"-----BEGIN PUBLIC KEY-----.+?-----END PUBLIC KEY-----", json.loads(linea), re.S)
        if m:
            pem = m.group(0)
            break
    if not pem:
        sys.exit("No hay ningún aviso de la prueba con su clave: ¿está esperando el código?")
    clave = serialization.load_pem_public_key(pem.encode())
    cifrado = clave.encrypt(a.cifras.encode(), padding.OAEP(mgf=padding.MGF1(algorithm=hashes.SHA256()),
                                                            algorithm=hashes.SHA256(), label=None))
    texto = base64.b64encode(cifrado).decode()
    gh("issue", "comment", n, "--repo", a.repo, "--body",
       "Código cifrado para la vuelta en marcha:\n\n```\n" + texto + "\n```")
    print("Hecho: la prueba lo leerá en unos segundos.")


if __name__ == "__main__":
    main()
