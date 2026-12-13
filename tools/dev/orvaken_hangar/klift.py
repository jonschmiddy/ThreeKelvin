"""Graevor's ship-select lift recoloured for Orvaken's Hook line, as the mock's r4/klift_orvaken.py does it.

    uv run --with pillow --with numpy python tools/dev/orvaken_hangar/klift.py

Jon, Dec 1: "are these the same lifts as the other manufacturers ship selection rooms?" Every lift in the Hook line
is Graevor's (shiprooms/graevor/atlas.png, piece "lift", 227,0,44,50; ShipRoomGraevorFront._lift), recoloured the way
r4/post_orvaken.py recoloured Graevor's post (the stand Jon approved): every pixel keeps its alpha; Graevor's yellow
(the warm pixels, r - b > 60) goes to the post's saddle-pad bronze ramp at gain 1.2, everything else to its rust ramp
at gain 1.15. Writes shiprooms/orvaken/klift.png. Graevor's own yellow is the atlas piece itself
(ShipRoomOrvakenLift.LOOK switches between them).
"""
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parents[3]
ROOMS = REPO / "tkg" / "art" / "sprites" / "station" / "shiprooms"
RECT = (227, 0, 271, 50)
BRONZE = [(14, 10, 6), (38, 26, 14), (74, 50, 26), (122, 84, 42), (174, 128, 66), (222, 178, 104)]
RUST = [(12, 10, 9), (32, 24, 19), (60, 38, 27), (98, 58, 36), (138, 84, 50), (176, 126, 88)]


def ramp(lum, r, gain):
    r = np.array(r, float)
    t = np.clip(lum * gain, 0, 0.999) * (len(r) - 1)
    i = t.astype(int)
    f = (t - i)[..., None]
    return r[i] * (1 - f) + r[np.minimum(i + 1, len(r) - 1)] * f


def recolour(a):
    lum = a[..., :3].mean(-1) / 255.0
    warm = (a[..., 0] - a[..., 2]) > 60
    out = ramp(lum, RUST, 1.15)
    out[warm] = ramp(lum[warm], BRONZE, 1.2)
    return out


def main():
    src = Image.open(ROOMS / "graevor" / "atlas.png").convert("RGBA").crop(RECT)
    a = np.asarray(src).astype(float)
    res = np.concatenate([recolour(a), a[..., 3:4]], -1)
    res = res.astype(np.uint8)  # truncated, as the mock's script does
    assert (res[..., 3] == a[..., 3].astype(np.uint8)).all(), "the alpha must be untouched"
    out = ROOMS / "orvaken" / "klift.png"
    Image.fromarray(res, "RGBA").save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
