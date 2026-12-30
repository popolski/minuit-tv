"""Catalogue d'images de l'application, à partir des fichiers validés de la direction
artistique « Éclipse » (design/eclipse, dessinés par `dessin.py`) : les images sont seulement
mises aux tailles demandées par tvOS.

Usage : python scripts/make_assets.py [App/Resources/Assets.xcassets]
"""
import json, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "design", "eclipse")
root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "App", "Resources", "Assets.xcassets")
INFO = {"author": "xcode", "version": 1}
BRAND = "App Icon & Top Shelf Image.brandassets"


def dump(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        json.dump(obj, f, indent=2)


def load(name):
    return Image.open(os.path.join(SRC, name)).convert("RGBA")


def sized(image, size, opaque):
    out = image if image.size == size else image.resize(size, Image.LANCZOS)
    return out.convert("RGB") if opaque else out


def imageset(path, stem, versions, idiom):
    os.makedirs(path, exist_ok=True)
    images = []
    for scale, image in versions:
        name = f"{stem}{'' if scale == '1x' else '@' + scale}.png"
        image.save(os.path.join(path, name), optimize=True)
        images.append({"idiom": idiom, "scale": scale, "filename": name})
    dump(os.path.join(path, "Contents.json"), {"images": images, "info": INFO})


def stack(name, sizes):
    """Icône à deux calques : l'emblème glisse devant le fond (parallaxe du système)."""
    base = os.path.join(root, BRAND, name + ".imagestack")
    dump(os.path.join(base, "Contents.json"),
         {"info": INFO, "layers": [{"filename": "Front.imagestacklayer"}, {"filename": "Back.imagestacklayer"}]})
    for layer, source in (("Front", "icone-embleme.png"), ("Back", "icone-fond.png")):
        folder = os.path.join(base, layer + ".imagestacklayer")
        dump(os.path.join(folder, "Contents.json"), {"info": INFO})
        versions = [(scale, sized(load(source), size, opaque=layer == "Back")) for scale, size in sizes]
        imageset(os.path.join(folder, "Content.imageset"), layer.lower(), versions, "tv")


def color(name, rgb):
    dump(os.path.join(root, name + ".colorset", "Contents.json"), {"colors": [{"idiom": "universal", "color": {
        "color-space": "srgb", "components": {k: f"{v / 255:.3f}" for k, v in zip(("red", "green", "blue"), rgb)}
        | {"alpha": "1.000"}}}], "info": INFO})


dump(os.path.join(root, "Contents.json"), {"info": INFO})
dump(os.path.join(root, BRAND, "Contents.json"), {"assets": [
    {"filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
    {"filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
    {"filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
    {"filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"},
], "info": INFO})
stack("App Icon", [("1x", (400, 240)), ("2x", (800, 480))])
stack("App Icon - App Store", [("1x", (1280, 768))])

wide = load("banniere.png")                                   # 4640 × 1440
narrow = wide.crop((400, 0, 4240, 1440))                      # 3840 × 1440, centrée
imageset(os.path.join(root, BRAND, "Top Shelf Image Wide.imageset"), "topshelf",
         [("1x", sized(wide, (2320, 720), True)), ("2x", sized(wide, (4640, 1440), True))], "tv")
imageset(os.path.join(root, BRAND, "Top Shelf Image.imageset"), "topshelf",
         [("1x", sized(narrow, (1920, 720), True)), ("2x", sized(narrow, (3840, 1440), True))], "tv")

imageset(os.path.join(root, "Eclipse.imageset"), "eclipse", [("1x", load("embleme.png"))], "universal")
color("AccentColor", (255, 255, 255))      # onglet courant du menu
color("LaunchBackground", (7, 10, 22))     # bleu nuit
print("ok")
