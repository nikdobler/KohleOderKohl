"""App-Symbol aus Titelbild (Kohlkopf) und Kronen-Symbol: python tools/art/icon.py"""
from PIL import Image, ImageDraw

SIZE = 256  # Zeichenraster, am Ende verdoppelt
art = Image.open("assets/ui_title.jpg").convert("RGBA").crop((1322, 806, 1594, 1078)).resize((SIZE, SIZE), Image.NEAREST)
crown = Image.open("assets/ui_policy.png")
crown = crown.crop(crown.getbbox())
crown = crown.resize((crown.width * 2, crown.height * 2), Image.NEAREST)
art.alpha_composite(crown, ((SIZE - crown.width) // 2, 36))
mask = Image.new("L", (SIZE, SIZE), 0)
ImageDraw.Draw(mask).rounded_rectangle((12, 12, SIZE - 13, SIZE - 13), 44, fill=255)
icon = Image.new("RGBA", (SIZE, SIZE))
icon.paste(art, (0, 0), mask)
draw = ImageDraw.Draw(icon)
for inset, color in ((12, "#3a2614"), (15, "#865a32"), (19, "#c8902c")):
    draw.rounded_rectangle((inset, inset, SIZE - 1 - inset, SIZE - 1 - inset), 44 - inset + 12, outline=color, width=4)
icon.resize((SIZE * 2, SIZE * 2), Image.NEAREST).save("icon.png")
