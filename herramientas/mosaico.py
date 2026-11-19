# Una hoja con las capturas de los recorridos, en orden y con su nombre, para verlas de un vistazo.
#   python -I herramientas/mosaico.py <carpeta de capturas> [<otra carpeta> ...] <salida.jpg>
# Si una captura está en varias carpetas, vale la de la última.
import pathlib, sys
from PIL import Image, ImageDraw, ImageFont

NOMBRES = {
    "00-primera-vez-sin-red": "La primera vez, sin red",
    "01-arranque-puerta": "Arranque: la puerta",
    "02-codigo-pedido": "Entrar: el código",
    "03-mapa": "El mapa",
    "04-permiso-posicion": "Permiso de la posición",
    "05-cerca-de-mi": "Cerca de mí",
    "06-ficha": "Una ficha",
    "07-compartir": "Compartir",
    "08-guia-sonando": "Guía sonando",
    "09-pantalla-de-bloqueo": "Mandos con la app detrás",
    "10-bloqueado": "iPhone bloqueado",
    "11-guia-al-volver": "Sigue sonando al volver",
    "12-sin-cobertura": "Sin cobertura",
    "13-enlace": "Un enlace abre la app",
    "14-sin-kofi": "Sin Ko-fi en la app",
}

*carpetas, salida = sys.argv[1:]
capturas = {}
for c in carpetas:
    for f in sorted(pathlib.Path(c).glob("*.png")):
        if f.stem in NOMBRES:
            capturas[f.stem] = f
orden = [k for k in NOMBRES if k in capturas]
ANCHO, COLS, MARGEN, PIE = 300, 5, 24, 46
alto = None
miniaturas = []
for k in orden:
    im = Image.open(capturas[k]).convert("RGB")
    h = round(im.height * ANCHO / im.width)
    alto = h if alto is None else alto
    miniaturas.append((k, im.resize((ANCHO, h), Image.LANCZOS)))
filas = (len(miniaturas) + COLS - 1) // COLS
hoja = Image.new("RGB", (COLS * (ANCHO + MARGEN) + MARGEN, filas * (alto + PIE + MARGEN) + MARGEN), "#f2f3f0")
dibujo = ImageDraw.Draw(hoja)
try:
    letra = ImageFont.truetype("segoeuib.ttf", 20)
except OSError:
    letra = ImageFont.load_default()
for i, (k, im) in enumerate(miniaturas):
    x = MARGEN + (i % COLS) * (ANCHO + MARGEN)
    y = MARGEN + (i // COLS) * (alto + PIE + MARGEN)
    hoja.paste(im, (x, y))
    dibujo.rectangle((x - 1, y - 1, x + ANCHO, y + im.height), outline="#c9c6bd")
    dibujo.text((x, y + im.height + 10), NOMBRES[k], fill="#1f1b13", font=letra)
hoja.save(salida, quality=86, optimize=True)
print(f"{len(miniaturas)} capturas en {salida}")
