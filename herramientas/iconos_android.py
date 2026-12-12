# Iconos y pantalla de arranque de la app de Android a partir de los de iPhone (la b de Young Serif sobre el
# amarillo de la marca, que hace herramientas/iconos.py). Sustituyen a los de Capacitor que trae `cap add android`.
#   python -I herramientas/iconos_android.py
# Deja en android/app/src/main/res los ic_launcher (cuadrado redondeado y redondo, para Android 7), el primer plano
# del icono adaptable (Android 8 o más, sobre el amarillo) y los splash.png (el logo sobre el fondo #f2f3f0).
import pathlib
from PIL import Image, ImageDraw

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ICONO = RAIZ / 'ios' / 'App' / 'App' / 'Assets.xcassets' / 'AppIcon.appiconset' / 'AppIcon-1024.png'
LOGO = RAIZ / 'ios' / 'App' / 'App' / 'Assets.xcassets' / 'Logo.imageset' / 'logo@3x.png'
RES = RAIZ / 'android' / 'app' / 'src' / 'main' / 'res'
AMARILLO = (255, 213, 0)
FONDO = (242, 243, 240)   # #f2f3f0, el de la web y el de iOS
DENSIDADES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def mascara(lado, redondo):
    """Esquinas redondeadas (o círculo), dibujadas a 4x y reducidas para que no salgan dientes."""
    m = Image.new('L', (lado * 4, lado * 4), 0)
    d = ImageDraw.Draw(m)
    if redondo:
        d.ellipse((0, 0, lado * 4 - 1, lado * 4 - 1), fill=255)
    else:
        d.rounded_rectangle((0, 0, lado * 4 - 1, lado * 4 - 1), radius=int(lado * 4 * 0.18), fill=255)
    return m.resize((lado, lado), Image.LANCZOS)


def main():
    icono = Image.open(ICONO).convert('RGB')
    for nombre, f in DENSIDADES.items():
        carpeta = RES / f'mipmap-{nombre}'
        lado = round(48 * f)
        im = icono.resize((lado, lado), Image.LANCZOS)
        for redondo, archivo in ((False, 'ic_launcher.png'), (True, 'ic_launcher_round.png')):
            out = Image.new('RGBA', (lado, lado), (0, 0, 0, 0))
            out.paste(im, (0, 0), mascara(lado, redondo))
            out.save(carpeta / archivo, optimize=True)
        # Icono adaptable: lienzo de 108 dp; lo que se ve seguro son los 72 dp del centro. El icono entero va en
        # esos 72 dp, sobre el mismo amarillo (ic_launcher_background), así la b nunca queda cortada.
        lienzo = round(108 * f)
        dentro = round(72 * f)
        fg = Image.new('RGBA', (lienzo, lienzo), AMARILLO + (255,))
        fg.paste(icono.resize((dentro, dentro), Image.LANCZOS), ((lienzo - dentro) // 2, (lienzo - dentro) // 2))
        fg.save(carpeta / 'ic_launcher_foreground.png', optimize=True)

    # Pantalla de arranque: el logo de la de iPhone en el centro, sobre el fondo de la web.
    logo = Image.open(LOGO).convert('RGBA')
    for splash in RES.glob('drawable*/splash.png'):
        ancho, alto = Image.open(splash).size
        out = Image.new('RGB', (ancho, alto), FONDO)
        lado = round(min(ancho, alto) * 0.28)
        l = logo.copy()
        l.thumbnail((lado, lado), Image.LANCZOS)
        out.paste(l, ((ancho - l.width) // 2, (alto - l.height) // 2), l)
        out.save(splash, optimize=True)

    (RES / 'values' / 'ic_launcher_background.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#FFD500</color>\n</resources>\n', encoding='utf-8')
    print('iconos y arranque de Android, hechos')


if __name__ == '__main__':
    main()
