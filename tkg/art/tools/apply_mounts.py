"""Probate's mounts as Jon set them on the Mount Placer, into probate_hulls.py and HULL_MOUNTS.

    uv run --with pillow python -I tkg/art/tools/apply_mounts.py SAVED [--all-hulls] [--check]

SAVED is a JSON file, or a folder of them, in any shape the Mount Placer gives (`read_rig.py` reads
the same ones): its download (rigging-probate.json, {"hulls": {key: rig}}), its db docs (collection
"rigs", one per hull: a list of the docs, of {"id", "data"} rows, or an ArtifactData read saved with
out_dir, one file per doc). Points are [x, y] or {"x", "y"}. Only hulls the page marked edited are
written unless --all-hulls is given.

Each Probate hull's weapon mounts go into probate_hulls.py's MOUNTS as (column, side, row), its
system and utility mounts as points, so a later run of that tool keeps them; then
`probate_hulls.py --no-copy` splices HULL_MOUNTS into Database.gd. (read_rig.py --apply writes
HULL_MOUNTS alone, which the next probate_hulls.py run would undo: it sends Probate here.)
With --check, runs GunOverlapTest (the seat and overlap checks), mounts and YardSeatTest
through tools/dev/godot.sh. Why: docs/why/ShipGun.md#probate-parts
"""
import io
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import read_rig

TOOL = os.path.join(HERE, "probate_hulls.py")
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
PREFIX = "probate/hull_"


def load(path):
    """Every document in the file or folder, as one list read_rig.hulls_of takes."""
    if os.path.isdir(path):
        out = []
        for root, _d, files in os.walk(path):
            for f in sorted(files):
                if f.endswith(".json"):
                    out += load(os.path.join(root, f))
        return out
    data = json.load(io.open(path, encoding="utf-8"))
    if isinstance(data, dict) and isinstance(data.get("documents"), list):
        return data["documents"]
    if isinstance(data, dict) and "hulls" in data:
        return [dict(h, key=h.get("key", k)) for k, h in data["hulls"].items()]
    return data if isinstance(data, list) else [data]


def block(weight, h):
    pts = lambda a: "[%s]" % ", ".join("(%d, %d)" % (x, y) for x, y in a)
    weapon = ", ".join('(%d, "%s", %d)' % (x, s, y) for (x, y), s in zip(h["weapon"], h["guns"]))
    return ('    "%s": dict(\n        weapon=[%s],\n        system=%s,\n        utility=%s),\n'
            % (weight, weapon, pts(h["system"]), pts(h["utility"])))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        sys.exit(__doc__)
    hulls = read_rig.hulls_of(load(args[0]))
    src = io.open(TOOL, encoding="utf-8").read()
    wrote = []
    for key in sorted(hulls):
        if not key.startswith(PREFIX):
            continue
        h, weight = hulls[key], key[len(PREFIX):].split("_")[0]
        if not (h["edited"] or "--all-hulls" in sys.argv):
            print("  %s: not edited on the page, kept" % key)
            continue
        guns = h.get("guns") or []
        if len(guns) != len(h["weapon"]) or any(g not in ("top", "belly") for g in guns):
            sys.exit("%s: %d weapon points, sides %s" % (key, len(h["weapon"]), guns))
        m = re.search(r'    "%s": dict\(\n.*?utility=\[.*?\]\),\n' % weight, src, re.S)
        if not m:
            sys.exit("probate_hulls.py has no MOUNTS entry for the %s" % weight)
        src = src[:m.start()] + block(weight, h) + src[m.end():]
        wrote.append(key)
        print("  %s: %d weapon (%s), %d system, %d utility" % (key, len(h["weapon"]), "/".join(guns),
                                                              len(h["system"]), len(h["utility"])))
    if not wrote:
        sys.exit("nothing to write: no edited Probate hull in %s" % args[0])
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
