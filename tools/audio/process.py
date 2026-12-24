"""Bereitet rohe Klangdateien fuer das Spiel auf: python tools/audio/process.py <roh_dir> assets/audio

Musik (music_*) und Umgebung (amb_*) werden nahtlose Schleifen (Ende in den Anfang
ueberblendet), Geraeusche (sfx_*) werden auf den ersten Klang zugeschnitten.
Alles wird auf eine einheitliche Lautheit gebracht und als OGG abgelegt.
Braucht numpy und soundfile; m4a wird mit dem macOS-Werkzeug afconvert gelesen.
"""
import pathlib
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf

RMS = {"music": 0.10, "amb": 0.06, "sfx": 0.16}
LOOP_FADE = 3.0  # Sekunden
# Laengste sinnvolle Dauer je Geraeusch in Sekunden (Rest wird ausgeblendet)
MAX_LENGTH = {"sfx_click": 0.25, "sfx_error": 0.6, "sfx_arrow": 0.9, "sfx_swords": 1.2, "sfx_page": 1.0,
              "sfx_build": 1.6, "sfx_coins": 1.8, "sfx_demolish": 2.5, "sfx_cannon": 2.5}


def read(path):
    if path.suffix != ".m4a":
        return sf.read(path, always_2d=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = pathlib.Path(tmp) / "x.wav"
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16", str(path), str(wav)], check=True)
        return sf.read(wav, always_2d=True)


def trim(data, rate, tail):
    """Stille am Anfang und Ende weg (unter 2 % der Spitze)."""
    loud = np.flatnonzero(np.abs(data).max(axis=1) > 0.02 * np.abs(data).max())
    return data[max(0, loud[0] - int(0.005 * rate)):loud[-1] + int(tail * rate)]


def loop(data, rate):
    n = int(LOOP_FADE * rate)
    t = np.linspace(0, np.pi / 2, n)[:, None]
    head = data[:n] * np.sin(t) + data[-n:] * np.cos(t)
    return np.concatenate([head, data[n:-n]])


def main(raw, out):
    for path in sorted(p for p in raw.iterdir() if p.suffix in (".wav", ".m4a", ".mp3")):
        name, kind = path.stem, path.stem.split("_")[0]
        data, rate = read(path)
        data = trim(data, rate, 0.05)
        if kind == "sfx":
            data = data[:int(MAX_LENGTH.get(name, 7.0) * rate)]
            n = min(len(data) // 3, int(0.3 * rate))
            data[-n:] *= np.linspace(1, 0, n)[:, None]
        else:
            data = loop(data, rate)
        active = data[np.abs(data).max(axis=1) > 0.05 * np.abs(data).max()]
        data = data * RMS[kind] / np.sqrt((active ** 2).mean())
        peak = np.abs(data).max()
        if peak > 0.95:  # nur die Spitzen weich begrenzen
            data = np.where(np.abs(data) > 0.6, np.sign(data) * (0.6 + 0.35 * np.tanh((np.abs(data) - 0.6) / 0.35)), data)
        with sf.SoundFile(out / f"{name}.ogg", "w", rate, data.shape[1], format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(data), rate):  # in Stuecken: libsndfile stuerzt bei langen Bloecken ab
                f.write(data[i:i + rate])
        print(f"{name:18s} {len(data) / rate:6.1f} s  {rate} Hz  Spitze vorher {peak:.2f}")


main(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]))
