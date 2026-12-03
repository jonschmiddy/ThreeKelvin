"""Probate's hanging lamps, cut from the Old hangar's two dome pendants (Jon, Dec 3: reuse them, one kind of lamp
throughout the room, every light on a cord from the ceiling).

    uv run --with pillow --with numpy python tools/dev/probate_hangar/pendants.py

From shiprooms/old/albedo.png (and its emissive.png for the glowing rims) it writes into shiprooms/probate/:

- flood.png and flood_glow.png: the SMALL pendant (Old x 106-128, rows 0-28), for the four floods
  (`ShipRoomProbateLife.FLOOD_ART`).
- pendant.png and pendant_glow.png: the BIG pendant (Old x 460-504, rows 0-28), for the three cone lamps
  (`ShipRoomProbateLife.PENDANT_ART`).

Each picture's bottom-centre pixel (floor(w / 2), h - 1) is its glowing rim's bottom centre: the game puts it on
the lamp's lens point, where its beam or cone starts. The cut keeps only the lamp: each row grows out from the
lamp's centre column until the dark gap that separates it from the wall, the cord is kept whole, and the light
the Old hangar painted on its wall under the big lamp is left out. *_glow.png is the rim alone (the emissive's
pixels inside the cut, or the albedo's own bright rim where the emissive has none), drawn added over the lit lamp
so the rim stays bright.
"""
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parents[3]
ROOMS = REPO / "tkg" / "art" / "sprites" / "station" / "shiprooms"
# name: (left, right inclusive, last row, centre column, cord columns, rows the cord runs, rows the shade grows)
LAMPS = {
    "flood": (106, 128, 28, 117, (116, 117), range(0, 19), range(19, 29)),
    "pendant": (460, 504, 28, 482, (482, 483), range(0, 12), range(8, 29)),
}
WALL_GAP = 14          # a pixel this dark (mean of r, g, b) between the lamp and the wall ends a row
GLOW = 60              # an emissive pixel brighter than this (sum of r, g, b) is the rim's glow


def cut(alb, emi, spec):
    x0, x1, y1, cx, cord, cord_rows, shade_rows = spec
    lum = alb[..., :3].astype(int).sum(2) / 3
    glow = (emi[..., 3] > 0) & (emi[..., :3].astype(int).sum(2) > GLOW)
    shine = emi
    if not glow[:y1 + 1, x0:x1 + 1].any():
        # the small pendant has no emissive: its rim is painted bright in the albedo itself
        glow = (alb[..., 0].astype(int) > 150) & (alb[..., 1].astype(int) > 100)
        shine = alb
    mask = np.zeros(alb.shape[:2], bool)
    for y in cord_rows:
        for x in cord:
            mask[y, x] = True
    for y in shade_rows:
        if y == y1 and glow[y, x0:x1 + 1].any():
            mask[y, x0:x1 + 1] |= glow[y, x0:x1 + 1]       # the last row: the glow only (the wall's cone below)
            continue
        for step in (-1, 1):
            x = cx
            while x0 <= x <= x1 and (lum[y, x] >= WALL_GAP or glow[y, x] or x in cord):
                mask[y, x] = True
                x += step
    w, h = x1 - x0 + 1, y1 + 1
    pic = np.zeros((h, w, 4), np.uint8)
    rim = np.zeros((h, w, 4), np.uint8)
    sub = mask[:h, x0:x1 + 1]
    pic[sub, :3] = alb[:h, x0:x1 + 1, :3][sub]
    pic[sub, 3] = 255
    g = sub & glow[:h, x0:x1 + 1]
    rim[g, :3] = shine[:h, x0:x1 + 1, :3][g]
    rim[g, 3] = 255
    return pic, rim


def main():
    alb = np.asarray(Image.open(ROOMS / "old" / "albedo.png").convert("RGBA"))
    emi = np.asarray(Image.open(ROOMS / "old" / "emissive.png").convert("RGBA"))
    for name, spec in LAMPS.items():
        pic, rim = cut(alb, emi, spec)
        Image.fromarray(pic, "RGBA").save(ROOMS / "probate" / (name + ".png"))
        Image.fromarray(rim, "RGBA").save(ROOMS / "probate" / (name + "_glow.png"))
        h, w = pic.shape[:2]
        print(name, "%dx%d, anchor (%d, %d), cord colour %s" % (w, h, w // 2, h - 1, tuple(alb[2, spec[4][0], :3])))


if __name__ == "__main__":
    main()
