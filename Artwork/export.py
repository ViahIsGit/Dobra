"""Requer cairosvg e Pillow. Execute na raiz do projeto."""
from pathlib import Path
from io import BytesIO
import json
import cairosvg
from PIL import Image

folder = Path("App/Assets.xcassets/AppIcon.appiconset")
folder.mkdir(parents=True, exist_ok=True)
info = {"author": "xcode", "version": 1}
(folder.parent / "Contents.json").write_text(json.dumps({"info": info}, indent=2))
source = Path("Artwork/Dobra.svg").read_text()
images = []
for suffix, colors in [
    ("", []),
    ("dark", ["20142F","F7A777","DAC4FF","9167C4"]),
    ("tinted", ["242424","A3A3A3","FFFFFF","777777"])
]:
    svg = source
    for old, new in zip(["6737B8","FFB68B","FFF8FF","B599ED"], colors):
        svg = svg.replace(old,new)
    filename = "Dobra" + suffix + ".png"
    image = Image.open(BytesIO(cairosvg.svg2png(bytestring=svg.encode()))).convert("RGB")
    image.save(folder / filename)
    entry = dict(idiom="universal", platform="ios", size="1024x1024", filename=filename)
    if suffix:
        entry["appearances"] = [dict(appearance="luminosity",value=suffix)]
    images.append(entry)
(folder / "Contents.json").write_text(json.dumps(dict(info=info,images=images),indent=2))
