#!/usr/bin/env python3
"""El mando de la prueba, del lado del Mac de GitHub (lo arranca .github/workflows/iphone.yml).

La prueba de la app (ios/App/AppUITests) le pide por http://127.0.0.1:8765:
  /cortar   corta la red del simulador hacia builtalist.com, el fondo del mapa y Supabase
  /volver   la devuelve
  /nota?t=  apunta algo en el registro; con t=esperando-codigo avisa en la incidencia de los
            códigos y se pone a esperar el código que se escriba allí. El repo es público (19/11/2026):
            el aviso lleva una clave pública de un solo uso y el código llega cifrado con ella
            (herramientas/ci/cifrar_codigo.py); unas cifras en claro no valen y no se usan.
  /codigo   el código de entrada, cuando lo hay (204 mientras no)

El simulador usa la red del Mac, así que cortar es: los nombres a 127.0.0.1 en /etc/hosts, sus IP
bloqueadas con pf (con «return», para que falle en el acto y no a los 60 s) y las conexiones
abiertas cerradas. Necesita sudo (los Mac de GitHub lo dan sin contraseña).
"""
import json, os, re, socket, subprocess, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

PUERTO = int(os.environ.get("BT_CONTROL_PUERTO", "8765"))
NOMBRES = ["builtalist.com", "www.builtalist.com", "tiles.openfreemap.org",
           os.environ.get("BT_SUPABASE", "oeyxihliyxhhlvkusnjw.supabase.co")]
INCIDENCIA = os.environ.get("BT_ISSUE", "")
REPO = os.environ.get("GITHUB_REPOSITORY", "")
DUENO = os.environ.get("BT_DUENO", REPO.split("/")[0] if REPO else "")
MARCA_HOSTS = "# bt-sin-red"

estado = {"codigo": None, "esperando_desde": None, "cortado": False}
cerrojo = threading.Lock()


def registro(*partes):
    print(time.strftime("%H:%M:%S"), "·", *partes, flush=True)


def sh(orden, entrada=None):
    r = subprocess.run(orden, input=entrada, capture_output=True, text=True)
    if r.returncode != 0:
        registro("falló:", " ".join(orden), r.stderr.strip()[:300])
    return r


def ips():
    todas = set()
    for n in NOMBRES:
        for familia in (socket.AF_INET, socket.AF_INET6):
            try:
                for info in socket.getaddrinfo(n, 443, familia, socket.SOCK_STREAM):
                    todas.add(info[4][0])
            except OSError:
                pass
    return sorted(todas)


def cortar():
    with cerrojo:
        if estado["cortado"]:
            return
        lista = ips()
        reglas = "".join(f"block return out quick proto {{tcp udp}} to {ip}\n" for ip in lista)
        sh(["sudo", "pfctl", "-a", "com.apple/bt-sin-red", "-f", "-"], entrada=reglas)
        sh(["sudo", "pfctl", "-E"])
        for ip in lista:
            sh(["sudo", "pfctl", "-k", "0.0.0.0/0", "-k", ip]) if ":" not in ip else sh(["sudo", "pfctl", "-k", "::/0", "-k", ip])
        lineas = "".join(f"127.0.0.1 {n} {MARCA_HOSTS}\n" for n in NOMBRES)
        sh(["sudo", "sh", "-c", f"printf '%s' '{lineas}' >> /etc/hosts"])
        sh(["sudo", "dscacheutil", "-flushcache"])
        sh(["sudo", "killall", "-HUP", "mDNSResponder"])
        estado["cortado"] = True
        registro("red cortada:", ", ".join(lista))


def volver():
    with cerrojo:
        sh(["sudo", "pfctl", "-a", "com.apple/bt-sin-red", "-F", "all"])
        sh(["sudo", "sed", "-i", "", f"/{MARCA_HOSTS}/d", "/etc/hosts"])
        sh(["sudo", "dscacheutil", "-flushcache"])
        sh(["sudo", "killall", "-HUP", "mDNSResponder"])
        estado["cortado"] = False
        registro("red de vuelta")


def gh(*args):
    return subprocess.run(["gh", *args], capture_output=True, text=True)


USADO = "/tmp/bt-codigo-usado.txt"   # lo lee el paso que tapa lo privado antes de subir los artefactos


def clave_de_un_uso():
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import rsa
    privada = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    publica = privada.public_key().public_bytes(serialization.Encoding.PEM,
                                                serialization.PublicFormat.SubjectPublicKeyInfo).decode()
    return privada, publica


def descifrar(privada, cuerpo):
    """El código, si el comentario lo trae cifrado con nuestra clave (RSA-OAEP con SHA-256, en base64)."""
    import base64
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.asymmetric import padding
    m = re.search(r"```\s*([A-Za-z0-9+/=\s]{100,}?)\s*```", cuerpo)
    try:
        datos = base64.b64decode("".join((m.group(1) if m else cuerpo).split()), validate=True)
        claro = privada.decrypt(datos, padding.OAEP(mgf=padding.MGF1(algorithm=hashes.SHA256()),
                                                    algorithm=hashes.SHA256(), label=None)).decode()
    except Exception:
        return None
    return claro if re.fullmatch(r"\d{6,10}", claro) else None


def esperar_codigo():
    """Avisa en la incidencia con una clave pública de un solo uso y espera un comentario del dueño con el
    código cifrado con ella. El repo es público: nadie más puede leerlo, y unas cifras en claro se ignoran."""
    desde = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    estado["esperando_desde"] = desde
    privada, publica = clave_de_un_uso()
    if INCIDENCIA and REPO:
        gh("issue", "comment", INCIDENCIA, "--repo", REPO, "--body",
           f"La prueba espera el código de entrada (pedido a las {desde}). El repo es público: las cifras no se "
           f"escriben aquí. Desde la copia del repo, `python herramientas/ci/cifrar_codigo.py <cifras>` las cifra "
           f"con esta clave y deja el resultado en esta incidencia.\n\n```\n{publica}```")
    registro("esperando el código cifrado en la incidencia", INCIDENCIA)
    vistos = set()
    while estado["codigo"] is None:
        if INCIDENCIA and REPO:
            r = gh("api", f"repos/{REPO}/issues/{INCIDENCIA}/comments?since={desde}&per_page=100")
            try:
                for c in json.loads(r.stdout or "[]"):
                    if c.get("id") in vistos:
                        continue
                    vistos.add(c.get("id"))
                    if c.get("created_at", "") < desde or (DUENO and c.get("user", {}).get("login") != DUENO):
                        continue
                    cuerpo = c.get("body", "")
                    if re.fullmatch(r"\s*\d{6,10}\s*", cuerpo):
                        registro("unas cifras sin cifrar en la incidencia: en un repo público no valen; se ignoran")
                        continue
                    numero = descifrar(privada, cuerpo)
                    if numero:
                        with open(USADO, "w") as f:
                            f.write(numero)
                        estado["codigo"] = numero
                        registro("código recibido (cifrado)")
                        break
            except ValueError:
                pass
        codigo_fichero = "/tmp/bt-codigo.txt"
        if estado["codigo"] is None and os.path.exists(codigo_fichero):
            estado["codigo"] = open(codigo_fichero).read().strip() or None
        time.sleep(5)


class Mando(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def responder(self, codigo, cuerpo=""):
        datos = cuerpo.encode()
        self.send_response(codigo)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(datos)))
        self.end_headers()
        self.wfile.write(datos)

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/cortar":
            cortar(); return self.responder(200, "ok")
        if u.path == "/volver":
            volver(); return self.responder(200, "ok")
        if u.path == "/codigo":
            c = estado["codigo"]
            return self.responder(200, c) if c else self.responder(204)
        if u.path == "/nota":
            t = (parse_qs(u.query).get("t") or [""])[0]
            registro("nota de la prueba:", t)
            if t == "esperando-codigo" and estado["esperando_desde"] is None:
                threading.Thread(target=esperar_codigo, daemon=True).start()
            return self.responder(200, "ok")
        if u.path == "/salud":
            return self.responder(200, "ok")
        return self.responder(404, "no")


CARPETA = "/tmp/bt-control"


def atender(orden):
    """La misma orden que por http, para cuando el simulador no deja hablar por la red."""
    ruta, _, consulta = orden.partition("?")
    if ruta == "cortar":
        cortar(); return "ok"
    if ruta == "volver":
        volver(); return "ok"
    if ruta == "codigo":
        return estado["codigo"] or ""
    if ruta == "nota":
        t = (parse_qs(consulta).get("t") or [""])[0]
        registro("nota de la prueba (fichero):", t)
        if t == "esperando-codigo" and estado["esperando_desde"] is None:
            threading.Thread(target=esperar_codigo, daemon=True).start()
        return "ok"
    return ""


def vigilar_ficheros():
    ordenes, respuestas = os.path.join(CARPETA, "ordenes"), os.path.join(CARPETA, "respuestas")
    os.makedirs(ordenes, exist_ok=True)
    os.makedirs(respuestas, exist_ok=True)
    os.chmod(CARPETA, 0o777); os.chmod(ordenes, 0o777); os.chmod(respuestas, 0o777)
    while True:
        for nombre in sorted(os.listdir(ordenes)):
            ruta = os.path.join(ordenes, nombre)
            try:
                orden = open(ruta, encoding="utf-8").read().strip()
                os.remove(ruta)
            except OSError:
                continue
            with open(os.path.join(respuestas, nombre), "w", encoding="utf-8") as f:
                f.write(atender(orden))
        time.sleep(0.3)


if __name__ == "__main__":
    if "--volver" in sys.argv:
        volver(); sys.exit(0)
    threading.Thread(target=vigilar_ficheros, daemon=True).start()
    registro("mando en el puerto", PUERTO, "y en", CARPETA)
    ThreadingHTTPServer(("127.0.0.1", PUERTO), Mando).serve_forever()
