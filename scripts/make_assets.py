"""Régénère les déclinaisons tvOS à partir des masters Le Seuil du catalogue."""
from pathlib import Path
import sys
from PIL import Image, ImageOps

root = Path(sys.argv[1]) / "App Icon & Top Shelf Image.brandassets"
for layer in ("Front", "Back"):
    relative = Path(layer + ".imagestacklayer") / "Content.imageset"
    master = root / "App Icon - App Store.imagestack" / relative / (layer.lower() + ".png")
    with Image.open(master) as image:
        for scale, suffix in [(1, ""), (2, "@2x")]:
            small = image.resize((400 * scale, 240 * scale), Image.Resampling.LANCZOS)
            small.save(root / "App Icon.imagestack" / relative / (layer.lower() + suffix + ".png"))

with Image.open(root / "Top Shelf Image Wide.imageset/topshelf.png") as banner:
    for variant, width in [("", 1920), (" Wide", 2320)]:
        for scale, suffix in [(1, ""), (2, "@2x")]:
            if variant and scale == 1:
                continue
            image = ImageOps.fit(banner, (width * scale, 720 * scale), Image.Resampling.LANCZOS)
            image.save(root / ("Top Shelf Image" + variant + ".imageset") / ("topshelf" + suffix + ".png"))
