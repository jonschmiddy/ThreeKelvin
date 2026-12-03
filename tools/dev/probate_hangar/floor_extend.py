"""The Hook line's floor below the mock's painted rows, rebuilt in the painted floor's own perspective.

    uv run --with pillow --with numpy python tools/dev/probate_hangar/floor_extend.py

Jon, Dec 3: "The floor near the bottom is at the wrong angle compared to the rest of the floor." The mock's hall
(403floor) painted the floor down to its seam at row 406 and filled the rows under it with a copy of rows 309-406:
the copied seams restarted at their own slants (a kink at row 406, and a join at x 480), and the horizontal seams
kept their spacing instead of widening toward the viewer.

This keeps every painted row (0-406) and rebuilds rows 407-539 from the last painted tile row (354-406):

- The slanted seams: each painted seam (found where it runs dark through rows 358-404) is carried straight on
  along its own line, one extra seam past each edge at the same spacing and slant trend.
- The horizontal seams: the painted ones (262, 309, 354, 406) widen about 15 % a row; the next fall at 466 and
  535. Each new tile row is the painted tile row stretched to its height, row for row.
- Across: each new tile is the painted tile above it stretched between its own seams, so every seam lands on its
  line and nothing kinks where the rebuild starts. The brick pile painted at the left is not carried down.

Idempotent: it reads only rows 354-406 and writes only rows 407 down. Run it after anything rewrites albedo.png.
Why: docs/why/ShipRoomProbate.md#floor
"""
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parents[3]
ALBEDO = REPO / "tkg" / "art" / "sprites" / "station" / "shiprooms" / "probate" / "albedo.png"
SRC_TOP, SRC_BOT = 354, 406          # the last painted tile row: its top seam and its bottom seam
ROWS = [406, 466, 535, 610]          # the seams of the rebuilt tile rows (widening as the painted ones do)
FIT_Y0, FIT_Y1 = 358, 404            # where the slanted seams are found
DARK = 10                            # a seam pixel is this much darker than the pixels two to each side
# the brick pile painted at the left of the last tile row (x0, y0, x1, y1): the rebuild takes its tile from the
# next tile right instead, so the pile is not repeated down the floor (floor A: nothing loose)
PILE = (0, 340, 66, 376)
TILE = 90


def seams(lum):
    """The slanted seams as (x at FIT_Y1, slope per row), sorted, with one more past each edge."""
    dark = np.zeros_like(lum, bool)
    dark[:, 2:-2] = (lum[:, 2:-2] < lum[:, :-4] - DARK) & (lum[:, 2:-2] < lum[:, 4:] - DARK)
    ys = np.arange(FIT_Y0, FIT_Y1 + 1)
    found = []
    for xt in range(-30, lum.shape[1] + 30):
        for xb in range(xt - 25, xt + 26):
            xs = np.round(xt + (xb - xt) * (ys - FIT_Y0) / (FIT_Y1 - FIT_Y0)).astype(int)
            ok = (xs >= 2) & (xs < lum.shape[1] - 2)
            if ok.sum() < 30:
                continue
            score = dark[ys[ok], xs[ok]].mean()
            if score > 0.45:
                found.append((score, xb, (xb - xt) / (FIT_Y1 - FIT_Y0)))
    found.sort(reverse=True)
    kept = []
    for f in found:
        if all(abs(f[1] - k[1]) > 15 for k in kept):
            kept.append(f)
    kept.sort(key=lambda k: k[1])
    xs = np.array([k[1] for k in kept], float)
    sl = np.array([k[2] for k in kept], float)
    fit = np.polyfit(xs, sl, 1)
    gap = float(np.median(np.diff(xs)))
    edge = [(xs[0] - gap, np.polyval(fit, xs[0] - gap))] + list(zip(xs, sl)) + \
        [(xs[-1] + gap, np.polyval(fit, xs[-1] + gap))]
    return edge


def main():
    im = Image.open(ALBEDO).convert("RGBA")
    px = np.asarray(im).copy()
    lum = px[..., :3].astype(float).mean(2)
    lines = seams(lum)
    w, h = im.size
    out = px.copy()
    src = px.copy()
    x0, y0, x1, y1 = PILE
    src[y0:y1, x0:x1] = px[y0:y1, x0 + TILE:x1 + TILE]
    for y in range(SRC_BOT + 1, h):
        k = max(i for i in range(len(ROWS) - 1) if ROWS[i] <= y)
        f = (y - ROWS[k]) / (ROWS[k + 1] - ROWS[k])
        ys = SRC_TOP + int(round(f * (SRC_BOT - SRC_TOP)))
        ys = min(ys, SRC_BOT - 1) if y != ROWS[k] else SRC_TOP
        xt = [x + s * (y - FIT_Y1) for x, s in lines]
        xsrc = [x + s * (ys - FIT_Y1) for x, s in lines]
        for x in range(w):
            j = max(0, min(len(xt) - 2, int(np.searchsorted(xt, x, side="right")) - 1))
            u = (x - xt[j]) / (xt[j + 1] - xt[j])
            sx = int(round(xsrc[j] + u * (xsrc[j + 1] - xsrc[j])))
            out[y, x] = src[ys, min(w - 1, max(0, sx))]
    Image.fromarray(out, "RGBA").save(ALBEDO)
    print("seams:", len(lines), "rebuilt rows %d-%d" % (SRC_BOT + 1, h - 1))


if __name__ == "__main__":
    main()
