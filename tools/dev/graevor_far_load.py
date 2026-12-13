"""Graevor's crane load set farther back in the depot, and the shadow it throws on the back wall.

    uv run --with pillow --with numpy python tools/dev/graevor_far_load.py

Jon, Dec 2: "can we have the ship on the rail further back? it should also cast shadows on the back wall
probably. Kinda like the Orvaken." The crane's load (the atlas's part1_half and part3_half, wrecked half-ships)
is baked the way Orvaken's hung wrecks were made to read far (the hangar mock's bake): scaled to FAR_K with
smoothing, alpha under 110 cut (hard pixel edges), colour times DIM and FOG of the way toward the hall's own back
wall (its albedo, which the room lights as it lights the load). Its shadow is the far load's silhouette: SHADE
inside, white outside (drawn with a multiply), its rim dithered on the 4x4 Bayer grid so it ends softly.

Writes shiprooms/graevor/far_part1.png, far_part3.png, far_part1_sh.png, far_part3_sh.png and far.json (sizes and
the scale, read by ShipRoomGraevorFilm.crane).
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parents[2]
ROOM = REPO / "tkg" / "art" / "sprites" / "station" / "shiprooms" / "graevor"
FAR_K = 0.75
DIM = 0.78
FOG = 0.22
SHADE = 0.45
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def main():
    atlas = Image.open(ROOM / "atlas.png").convert("RGBA")
    rects = json.loads((ROOM / "atlas.json").read_text(encoding="utf-8"))
    alb = np.asarray(Image.open(ROOM / "albedo.png").convert("RGB")).astype(float)
    wall = alb[100:140, 100:860].reshape(-1, 3).mean(0)
    out = {"k": FAR_K, "parts": {}}
    for part in (1, 3):
        x, y, w, h = rects["part%d_half" % part]
        src = atlas.crop((x, y, x + w, y + h))
        fw, fh = max(1, round(w * FAR_K)), max(1, round(h * FAR_K))
        im = src.resize((fw, fh), Image.LANCZOS)
        a = np.asarray(im).astype(float)
        on = a[..., 3] >= 110
        rgb = a[..., :3] * DIM
        rgb = rgb * (1 - FOG) + wall * FOG
        res = np.zeros((fh, fw, 4), np.uint8)
        res[on, :3] = np.clip(rgb[on], 0, 255).astype(np.uint8)
        res[on, 3] = 255
        Image.fromarray(res, "RGBA").save(ROOM / ("far_part%d.png" % part))
        # the shadow: SHADE inside, the rim (an inside pixel with an outside 4-neighbour) half on the Bayer grid
        sh = np.full((fh, fw, 4), 255, np.uint8)
        pad = np.pad(on, 1)
        rim = on & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        for yy in range(fh):
            for xx in range(fw):
                if not on[yy, xx]:
                    continue
                if rim[yy, xx] and BAYER[(yy & 3) * 4 + (xx & 3)] >= 8:
                    continue
                v = SHADE if not rim[yy, xx] else (1 + SHADE) / 2
                sh[yy, xx, :3] = int(round(v * 255))
        Image.fromarray(sh, "RGBA").save(ROOM / ("far_part%d_sh.png" % part))
        out["parts"][str(part)] = [fw, fh]
        print("part%d: %dx%d -> %dx%d" % (part, w, h, fw, fh))
    (ROOM / "far.json").write_text(json.dumps(out) + "\n", encoding="utf-8")
    print("wall", wall.round(1), "wrote", ROOM)


if __name__ == "__main__":
    main()
