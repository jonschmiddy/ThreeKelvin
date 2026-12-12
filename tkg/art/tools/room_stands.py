"""What the ship-select rooms read off their own pictures, baked to data so an exported build needs no
PNG pixels (a game reads its textures through the importer, and a headless run gets none).

    python tkg/art/tools/room_stands.py                                  # write every room's stands.json
    python tkg/art/tools/room_stands.py --check                          # the gate (unit_rooms): data matches art

Per room folder under art/sprites/station/shiprooms/, `stands.json`:
  post_lip     the first row of the post's lit lip: the post's top rows at least half as wide as its
               widest (its cradle pad, down to the narrow neck), the pad's brightest row and every row over
               it at least 0.65 as bright. ShipRoom.tuck() hides the pad above it behind the hull.
  berth_bands  Graevor's only: the column bands of light7.png (the berth lamps' ship light), one per
               berth, [first, last]. ShipRoomGraevor.berth_band() gives a hull its band's light.
Why: docs/why/ShipRoom.md#the-lit-lip-meets-the-hull, docs/why/ShipRoomGraevor.md#a-hull-takes-its-berths-light
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOMS = os.path.normpath(os.path.join(HERE, "..", "sprites", "station", "shiprooms"))
BAND_ROWS = (250, 270, 290)


def read_png(path):
    """(width, height, px) with px[x, y] an RGBA tuple: a plain 8-bit PNG decoded with zlib alone, so the
    gate's check needs no Pillow."""
    import struct
    import zlib
    data = open(path, "rb").read()
    assert data[1:4] == b"PNG", path
    pos, idat, w = 8, b"", 0
    while pos < len(data):
        n, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if kind == b"IHDR":
            w, h, depth, ctype, _c, _f, inter = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and ctype in (2, 6) and inter == 0, "%s: an 8-bit RGB(A) PNG" % path
        elif kind == b"IDAT":
            idat += body
        pos += 12 + n
    bpp = 4 if ctype == 6 else 3
    raw = zlib.decompress(idat)
    stride = w * bpp
    rows, prev, i = [], bytearray(stride), 0
    for _y in range(h):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line)
        prev = line

    class Px:
        def __getitem__(self, xy):
            x, y = xy
            r = rows[y][x * bpp:x * bpp + bpp]
            return tuple(r) if bpp == 4 else tuple(r) + (255,)
    return w, h, Px()


def post_lip(path):
    w, h, px = read_png(path)
    wid, lum = [], []
    for y in range(h):
        n, s = 0, 0.0
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                n += 1
                s += (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
        wid.append(n)
        lum.append(s / max(1, n))
    widest = max(wid)
    end = 0
    while end < len(wid) and wid[end] * 2 >= widest:
        end += 1
    top = 0
    for y in range(end):
        if lum[y] > lum[top]:
            top = y
    while top > 0 and lum[top - 1] >= 0.65 * lum[top]:
        top -= 1
    return top


def berth_bands(path):
    w, h, px = read_png(path)
    on = [any(sum(px[x, y][:3]) > 0 for y in BAND_ROWS) for x in range(w)]
    bands, start = [], -1
    for x in range(w + 1):
        o = x < w and on[x]
        if o and start < 0:
            start = x
        elif not o and start >= 0:
            bands.append([start, x - 1])
            start = -1
    return bands


def measure(room):
    d = os.path.join(ROOMS, room)
    out = {"post_lip": post_lip(os.path.join(d, "post.png"))}
    if os.path.exists(os.path.join(d, "light7.png")):
        out["berth_bands"] = berth_bands(os.path.join(d, "light7.png"))
    return out


def rooms():
    return sorted(r for r in os.listdir(ROOMS) if os.path.exists(os.path.join(ROOMS, r, "post.png")))


def main():
    check = "--check" in sys.argv
    bad = 0
    for room in rooms():
        path = os.path.join(ROOMS, room, "stands.json")
        if check:
            if not os.path.exists(path):
                print("room_stands: %s has no stands.json (run room_stands.py)" % room)
                bad += 1
                continue
            have = json.load(open(path, encoding="utf-8"))
            want = measure(room)
            if have != want:
                print("room_stands: %s's stands.json %s is stale: the art says %s" % (room, have, want))
                bad += 1
            continue
        data = measure(room)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(data) + "\n")
        print("  %-7s %s" % (room, data))
    if check:
        print("room_stands: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
