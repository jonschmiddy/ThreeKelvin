"""The heavy's welder and his scissor lift drawn smaller, at the back berth's depth.

    uv run --with pillow --with numpy python tools/dev/orvaken_hangar/far_lift.py

Jon, Dec 5: "The two guys are basically identically the same size... even though the guy working on the heavy ship is
roughly 15 feet behind the guy working on the light ship." The heavy's lift stands on the back berth's floor (row 334),
the light's on the front's (372). The yard's own depth rule (YardSlot: size goes as the row's distance from the
floor's vanishing row, 30) puts row 334 at (334 - 30) / (372 - 30) = 0.889 of the front row's size; the deck's
KD = 0.45 rows per px of depth, taken with that vanishing row, is a camera 760 px back, and the 38 rows between the
two floors are 84 px (about 15 ft against a 34 px welder) of depth, which is Jon's estimate.

Pixel art is never filtered: each picture loses whole rows and columns. The content is cut into as many equal bands
as rows (or columns) must go, and each band drops the one that differs least from its neighbour (summed over every
frame, so the frames lose the same ones and the animation holds still), never two side by side, so the figure
shrinks evenly (the head as much as the legs) and every outline stays one pixel.

Writes shiprooms/orvaken/welder_far.png (life_welder_strip frames 6-8, the heavy's chest weld), klift_far.png and
klift_far_graevor.png (the lift's platform and base, the arms between are drawn in code at the scale), and far.json:
where the feet, the lift's middle and the torch's tip land in the smaller pictures. ShipRoomOrvakenLift reads it.
Why: docs/why/ShipRoomOrvaken.md#the-far-welder
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parents[3]
ART = REPO / "tkg" / "art" / "sprites" / "station"
OUT = ART / "shiprooms" / "orvaken"
HORIZON, FRONT, BACK = 30.0, 372.0, 334.0      # YardSlot.HORIZON, FRONT_FEET, BACK_FEET
K = (BACK - HORIZON) / (FRONT - HORIZON)
FRAMES = (6, 7, 8)                              # ShipRoomOrvakenLift.JOB[1]'s frames
FW, FH = 32, 40                                 # the strip's frame
FEET, CENTRE, TIP = 38, 20, (27, 24)            # in a frame: his feet's row, the lift's middle, the flame on metal
LIFT_W, PLAT, LIFT_FEET, BASE0, LIFT_H = 44, 14, 11, 40, 50
ARM_X, ARM_L, ARM_WMAX = 8, 27.0, 28.0          # ShipRoomOrvakenLift.KL and graevor()'s x + 8
GRAEVOR_RECT = (227, 0, 271, 50)


def costs(a, axis):
    """What dropping index i along `axis` loses: how far it differs from index i - 1, over every frame."""
    d = np.abs(np.diff(a, axis=axis)).sum(axis=tuple(i for i in range(a.ndim) if i != axis))
    return np.concatenate([[1e12], d])


def pick(cost, lo, hi, n, keep=()):
    """n drops in [lo, hi): one in each of n equal bands, the cheapest there, never two side by side."""
    drop = []
    for b in range(n):
        a = lo + (hi - lo) * b // n
        z = lo + (hi - lo) * (b + 1) // n
        best = None
        for i in range(max(a, 1), z):
            if i in keep or i - 1 in drop or i + 1 in drop:
                continue
            if best is None or cost[i] < cost[best]:
                best = i
        drop.append(best)
    return sorted(drop)


def kept(n, drop):
    return [i for i in range(n) if i not in drop]


def at(v, keep):
    """Where index v of the big picture lands in the small one (the nearest kept index)."""
    return min(range(len(keep)), key=lambda i: (abs(keep[i] - v), -keep[i]))


def premul(a):
    a = a.astype(float)
    a[..., :3] *= a[..., 3:] / 255.0
    return a


def welder():
    strip = np.asarray(Image.open(ART / "yard" / "life_welder_strip.png").convert("RGBA"))
    fr = np.stack([strip[:, f * FW:(f + 1) * FW] for f in FRAMES])
    ys, xs = np.where(fr[..., 3].max(0) > 0)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    p = premul(fr)
    dr = pick(costs(p, 1), y0 + 1, y1, (y1 - y0) - round((y1 - y0) * K), keep=(FEET,))
    dc = pick(costs(p, 2), x0 + 1, x1, (x1 - x0) - round((x1 - x0) * K))
    kr, kc = kept(FH, dr), kept(FW, dc)
    small = fr[:, kr][:, :, kc]
    h, w = small.shape[1], small.shape[2]
    img = Image.new("RGBA", (w * len(FRAMES), h))
    for i in range(len(FRAMES)):
        img.paste(Image.fromarray(small[i]), (i * w, 0))
    img.save(OUT / "welder_far.png")
    feet, centre = at(FEET, kr), at(CENTRE, kc)
    return {"frame": [w, h], "frames": list(FRAMES), "feet": feet, "centre": centre,
            "tip": [at(TIP[0], kc) - centre, at(TIP[1], kr) - feet],
            "content": [int(x1 - x0), int(y1 - y0)], "dropped_rows": dr, "dropped_cols": dc}


def lift():
    pics = {"klift_far.png": np.asarray(Image.open(OUT / "klift.png").convert("RGBA")),
            "klift_far_graevor.png": np.asarray(Image.open(ART / "shiprooms" / "graevor" / "atlas.png").convert("RGBA")
                                               .crop(GRAEVOR_RECT))}
    p = premul(pics["klift_far.png"])[None]
    rc = costs(p, 1)
    dc = pick(costs(p, 2), 1, LIFT_W - 1, LIFT_W - round(LIFT_W * K))
    dp = pick(rc, 1, PLAT, PLAT - round(PLAT * K), keep=(LIFT_FEET,))
    base = LIFT_H - BASE0
    db = pick(rc, BASE0 + 1, LIFT_H, base - round(base * K))
    kr = [r for r in kept(LIFT_H, dp + db) if r < PLAT or r >= BASE0]
    kc = kept(LIFT_W, dc)
    for name, a in pics.items():
        Image.fromarray(np.ascontiguousarray(a[kr][:, kc])).save(OUT / name)
    plat = PLAT - len(dp)
    return {"w": len(kc), "plat": plat, "feet": at(LIFT_FEET, kr), "base": base - len(db),
            "arm_x": at(ARM_X, kc), "L": round(ARM_L * K), "wmax": round(ARM_WMAX * K),
            "dropped_rows": dp + db, "dropped_cols": dc}


def main():
    meta = {"k": round(K, 4), "floor": BACK, "welder": welder(), "lift": lift()}
    (OUT / "far.json").write_text(json.dumps(meta, indent=1) + "\n", encoding="utf-8")
    print(json.dumps(meta))


if __name__ == "__main__":
    main()
