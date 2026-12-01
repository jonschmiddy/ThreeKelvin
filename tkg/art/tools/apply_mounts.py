"""Probate's weapon mounts as Jon set them on the mount editor (the guns page's db, collection "mounts").

    uv run --with pillow python -I tkg/art/tools/apply_mounts.py SAVED.json [--check]

SAVED.json is the editor's saved positions in any of these shapes: an ArtifactData `list` of the
"mounts" collection (documents with `id` and `data`), a list of the documents' bodies, or
{"light": body, ...}. A body is {"hull": "light", "weapon": [{"x", "y", "side"}, ...], "at"}, one
entry per weapon mount in Database.gd's order; a hull with no document keeps its mounts.

Writes each mount as (column, side, row) into probate_hulls.py's MOUNTS, so a later run of that tool
keeps it, then runs `probate_hulls.py --no-copy`, which splices HULL_MOUNTS into Database.gd. With
--check, runs the covering tests through tools/dev/godot.sh: GunOverlapTest (the seat and overlap
checks), mounts and YardSeatTest. Why: docs/why/ShipGun.md#probate-parts
"""
import io
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "probate_hulls.py")
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
HULLS = ("light", "medium", "heavy")


def bodies(doc):
    """{hull: body} from whichever shape the saved file has."""
    out = {}

    def walk(v, key=None):
        if isinstance(v, dict):
            if isinstance(v.get("weapon"), list):
                h = v.get("hull") or key
                if h in HULLS:
                    out[h] = v
                return
            if isinstance(v.get("data"), dict):
                walk(v["data"], v.get("id") or key)
                return
            for k, x in v.items():
                walk(x, k if k in HULLS else key)
        elif isinstance(v, list):
            for x in v:
                walk(x, key)

    walk(doc)
    return out


def current(src):
    """{hull: [[x, side, extra...]]} as MOUNTS lists them, and each list's span in the source."""
    out = {}
    for h in HULLS:
        m = re.search(r'"%s": dict\(\s*\n\s*weapon=(\[.*?\]),\n' % h, src, re.S)
        if not m:
            sys.exit("probate_hulls.py has no weapon list for the %s" % h)
        items = re.findall(r"\(([^()]*)\)", m.group(1))
        out[h] = ([[p.strip() for p in it.split(",")] for it in items], m.span(1))
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        sys.exit(__doc__)
    saved = bodies(json.load(io.open(args[0], encoding="utf-8")))
    if not saved:
        sys.exit("no saved mounts in %s" % args[0])
    src = io.open(TOOL, encoding="utf-8").read()
    cur = current(src)
    # replace from the end so the earlier spans stay right
    for h in sorted(saved, key=lambda k: cur[k][1][0], reverse=True):
        old, (a, b) = cur[h]
        w = saved[h]["weapon"]
        if len(w) != len(old):
            sys.exit("%s: %d mounts saved, %d in the game" % (h, len(w), len(old)))
        parts = []
        for i, (m, o) in enumerate(zip(w, old)):
            side = o[1].strip('"')
            if m.get("side", side) != side:
                sys.exit("%s mount %d: saved as %s, the game's is %s" % (h, i + 1, m.get("side"), side))
            x, y = int(round(float(m["x"]))), int(round(float(m["y"])))
            parts.append('(%d, "%s", %d)' % (x, side, y))
            print("  %-6s mount %d (%s): %s,%s -> %d,%d" % (h, i + 1, side, o[0], "art" if len(o) < 3 else o[2], x, y))
        src = src[:a] + "[" + ", ".join(parts) + "]" + src[b:]
    io.open(TOOL, "w", encoding="utf-8", newline="\n").write(src)
    r = subprocess.run([sys.executable, "-I", TOOL, "--no-copy"])
    if r.returncode:
        sys.exit(r.returncode)
    if "--check" in sys.argv:
        godot = os.path.join(REPO, "tools", "dev", "godot.sh")
        bad = 0
        for t in ("sheet=GunOverlapTest", "mounts", "sheet=YardSeatTest"):
            p = subprocess.run(["bash", godot, "-t", "900", "--headless", "--path", "tkg", "--", t], cwd=REPO,
                               capture_output=True, text=True, encoding="utf-8", errors="replace")
            for line in p.stdout.splitlines():
                if "FAIL" in line or "PENDING" in line or line.rstrip().endswith(("PASS", "FAILURES")):
                    print("  " + line.strip())
            bad += p.returncode != 0
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
