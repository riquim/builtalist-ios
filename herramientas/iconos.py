# Iconos de la app de iPhone a partir de herramientas/icono.svg (la b de Young Serif sobre el amarillo
# de la marca, la misma de la web desde el 9/11/2026; sale de _interno/local/logo_bocetos/r4-ys-amarillo.svg).
#   python -I herramientas/iconos.py
# Deja en ios/App/App/Assets.xcassets el icono de 1024 (sin transparencia, como pide Apple), la
# carátula de los mandos de la pantalla de bloqueo y el logo de la pantalla de arranque.
import pathlib, sys
from PIL import Image
from playwright.sync_api import sync_playwright

RAIZ = pathlib.Path(__file__).resolve().parent.parent
SVG = RAIZ / 'herramientas' / 'icono.svg'
ASSETS = RAIZ / 'ios' / 'App' / 'App' / 'Assets.xcassets'


def rasterizar(lado):
    marca = SVG.read_text(encoding='utf-8').replace(
        '<svg ', f'<svg style="display:block;width:{lado}px;height:{lado}px" ', 1)
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page(viewport={'width': lado, 'height': lado}, device_scale_factor=1)
        pg.set_content(f'<body style="margin:0">{marca}</body>')
        pg.wait_for_timeout(300)
        datos = pg.screenshot(clip={'x': 0, 'y': 0, 'width': lado, 'height': lado})
        b.close()
    from io import BytesIO
    return Image.open(BytesIO(datos)).convert('RGB')


def redondeado(im, lado, radio=0.2237):
    """El cuadrado con las esquinas de un icono de iOS, sobre transparente (se dibuja a 4x y se reduce)."""
    from PIL import ImageDraw
    g = lado * 4
    m = Image.new('L', (g, g), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, g - 1, g - 1), radius=int(g * radio), fill=255)
    out = im.resize((lado, lado), Image.LANCZOS).convert('RGBA')
    out.putalpha(m.resize((lado, lado), Image.LANCZOS))
    return out


def guardar(im, carpeta, nombre):
    carpeta.mkdir(parents=True, exist_ok=True)
    im.save(carpeta / nombre, optimize=True)


if __name__ == '__main__':
    grande = rasterizar(1024)
    guardar(grande, ASSETS / 'AppIcon.appiconset', 'AppIcon-1024.png')
    guardar(grande.resize((600, 600), Image.LANCZOS), ASSETS / 'Caratula.imageset', 'caratula.png')
    # El logo de la pantalla de arranque, con las esquinas ya redondeadas: el storyboard de arranque no admite
    # atributos como cornerRadius.
    for escala, lado in ((1, 96), (2, 192), (3, 288)):
        guardar(redondeado(grande, lado), ASSETS / 'Logo.imageset', f'logo@{escala}x.png')
    print('ok')
