"""Genera los íconos de la app a partir de los PNG maestros de branding/.

Los maestros (1024 px) salen de los SVG con flutter_svg; ver branding/README.md.
Uso, desde la raíz del repo:  python branding/generate_icons.py   (requiere Pillow)
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BRANDING = ROOT / "branding"
MINT = (0xA7, 0xF3, 0xD0)

legacy = Image.open(BRANDING / "icon_legacy.png").convert("RGBA")
foreground = Image.open(BRANDING / "icon_foreground.png").convert("RGBA")
ios = Image.open(BRANDING / "icon_ios.png").convert("RGB")


def save(img: Image.Image, size: int, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def on_mint(img: Image.Image) -> Image.Image:
    base = Image.new("RGBA", img.size, MINT + (255,))
    return Image.alpha_composite(base, img)


# Android: ícono clásico (antes de Android 8) y capa frontal del adaptativo (108 dp).
res = ROOT / "android/app/src/main/res"
for density, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
    save(legacy, round(48 * scale), res / f"mipmap-{density}/ic_launcher.png")
    save(foreground, round(108 * scale), res / f"mipmap-{density}/ic_launcher_foreground.png")

# iOS: sin transparencia (App Store la rechaza); iOS pone sus propias esquinas.
iconset = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
for image in json.loads((iconset / "Contents.json").read_text())["images"]:
    points = float(image["size"].split("x")[0])
    px = round(points * int(image["scale"].rstrip("x")))
    save(ios, px, iconset / image["filename"])

# Web: íconos normales y "maskable" (el navegador recorta hasta un círculo del 80 %).
save(legacy, 16, ROOT / "web/favicon.png")
save(legacy, 192, ROOT / "web/icons/Icon-192.png")
save(legacy, 512, ROOT / "web/icons/Icon-512.png")
save(on_mint(foreground), 192, ROOT / "web/icons/Icon-maskable-192.png")
save(on_mint(foreground), 512, ROOT / "web/icons/Icon-maskable-512.png")

print("Íconos generados.")
