"""Rohbilder (4x) -> Pixelart: verkleinern, Farben buendeln, Kontur, zuschneiden.

Aufruf: python pixelate.py <rohordner> <assets-ordner> <sprite_feet.json> [id ...]
Schreibt zudem die Fusspunkte (Pixel ueber Bildunterkante) je Asset.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

SS = 4
SHADOW_ROOM = 72
OUTLINE = np.array([44, 30, 36])
SHADOW = np.array([34, 32, 58, 92])


def quantize(rgb, levels=22):
    """Helligkeit stufen, Farbton erhalten -> Farbflaechen statt Verlaeufe."""
    lum = rgb @ np.array([.3, .59, .11])
    step = 255 / levels
    k = (np.round(lum / step) * step + 1) / (lum + 1)
    out = np.clip(rgb * k[..., None], 0, 255)
    return np.round(out / 6) * 6


def grade(rgb):
    """Etwas mehr Kontrast und Saettigung fuer Lesbarkeit im Kleinen."""
    x = rgb / 255
    x = np.clip((x - .5) * 1.12 + .515, 0, 1)
    g = x.mean(-1, keepdims=True)
    return np.clip(g + (x - g) * 1.0, 0, 1) * 255


def pixelate(img, outline=True):
    a = np.asarray(img.convert("RGBA")).astype(float)
    h, w = a.shape[0] // SS, a.shape[1] // SS
    b = a[:h * SS, :w * SS].reshape(h, SS, w, SS, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, SS * SS, 4)
    alpha = b[..., 3] / 255
    lum = b[..., :3].max(-1)
    solid = alpha > .9                      # Koerper; Schattenfaenger ist halbtransparent
    cover = solid.mean(-1)
    body = cover >= .5
    wsum = np.maximum(solid.sum(-1), 1)[..., None]
    rgb = (b[..., :3] * solid[..., None]).sum(2) / wsum
    # Leichte Schaerfung gegen den Mittelwert der Nachbarn haelt Kanten lesbar
    pad = np.pad(np.where(body[..., None], rgb, 0), ((1, 1), (1, 1), (0, 0)))
    pm = np.pad(body.astype(float), 1)
    nb = sum(pad[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)))
    nn = sum(pm[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)))
    mean = nb / np.maximum(nn, 1)[..., None]
    rgb = np.clip(rgb + .45 * (rgb - mean) * (nn > 0)[..., None], 0, 255)
    rgb = quantize(grade(rgb))
    out = np.zeros((h, w, 4), np.uint8)
    shadow = ~body & (alpha.mean(-1) > .16)
    out[shadow] = SHADOW
    if outline:                             # Randpixel des Koerpers abdunkeln (Farbkontur)
        edge = body & ((pm[:-2, 1:-1] == 0) | (pm[2:, 1:-1] == 0) | (pm[1:-1, :-2] == 0) | (pm[1:-1, 2:] == 0))
        rgb = np.where(edge[..., None], rgb * .42 + OUTLINE * .30, rgb)
    out[body, :3], out[body, 3] = rgb[body], 255
    return out


def add_blob_shadow(img, foot):
    """Runder Schatten je Einzelbild: Figuren werden gespiegelt, ein Schlagschatten kippte mit."""
    h = img.shape[0]
    y, x = np.mgrid[:h, :img.shape[1]]
    blob = ((x % h - h / 2 + .5) / (h * .15)) ** 2 + ((y - (h - foot)) / (h * .07)) ** 2 <= 1
    img[blob & (img[..., 3] == 0)] = SHADOW


def trim(img, foot):
    """Schneidet symmetrisch zur Mitte und unten knapp; liefert neuen Fusspunkt."""
    ys, xs = np.nonzero(img[..., 3])
    h, w = img.shape[:2]
    half = int(max(w / 2 - xs.min(), xs.max() + 1 - w / 2)) + 1
    half = min(half, w // 2)
    top, bot = max(0, ys.min() - 1), min(h, ys.max() + 2)
    return img[top:bot, w // 2 - half:w // 2 + half], int(foot - (h - bot))


if __name__ == "__main__":
    raw, dst, feet_path = sys.argv[1:4]
    meta = json.load(open(os.path.join(raw, "meta.json")))
    feet = json.load(open(feet_path))
    for name in sys.argv[4:] or sorted(meta):
        m = meta[name]
        if m["frames"] > 1:  # Laufband: quadratische Einzelbilder nebeneinander
            img = np.concatenate([pixelate(Image.open(os.path.join(raw, "%s.%d.png" % (name, i))), m["outline"]) for i in range(m["frames"])], 1)
            foot = m["foot"]
        else:
            img, foot = pixelate(Image.open(os.path.join(raw, name + ".png")), m["outline"]), m["foot"]
            if m["fixed"]:
                img = img[:, SHADOW_ROOM:-SHADOW_ROOM]  # Schattenreserve aus render.py entfernen
            else:
                img, foot = trim(img, foot)
        if m["fixed"] and m["blob"]:
            add_blob_shadow(img, m["foot"])
        Image.fromarray(img).save(os.path.join(dst, name + ".png"))
        feet[meta[name]["base"]] = foot
    json.dump(dict(sorted(feet.items())), open(feet_path, "w"), indent="\t")
