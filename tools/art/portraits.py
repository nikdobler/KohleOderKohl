"""Portraets auf Spielgroesse bringen: portraits.py <ordner mit id.png> <assets>

Die Vorlagen (1024 px) stammen aus einem Bildgenerator; hier werden sie auf ein
gemeinsames Raster und eine begrenzte Farbzahl gebracht, damit sie zur Welt passen.
"""
import sys
from pathlib import Path

from PIL import Image

SIZE = 192

for src in sorted(Path(sys.argv[1]).glob("*.png")):
    img = Image.open(src).convert("RGB").resize((SIZE, SIZE), Image.BOX)
    img = img.quantize(48, Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
    img.save(Path(sys.argv[2]) / f"npc_{src.stem}.png", optimize=True)
