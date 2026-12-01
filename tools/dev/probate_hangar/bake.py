"""Bake Probate's ship-select hangar (the Hook line) from Jon's approved mock, for ShipRoomProbate.

    uv run --with playwright --with pillow --with numpy python tools/dev/probate_hangar/bake.py [MOCK_DIR]
    ... bake.py --frames 2,6,13.5 OUT_DIR [MOCK_DIR]   the mock's own frames at those room-clock seconds

MOCK_DIR is the mock's folder (default tk-scratch/makers/probate/hangar beside the repo). It runs the
mock's own page.html code (build.py's output, up to its views) in the installed Chrome with dump.js, and
writes tkg/art/sprites/station/shiprooms/probate/: the hall, the belt, the line's props, the floor scrap,
the wall lamps' glass, the steady light map, every hull stage, every part at the mock's 24 angles with its
fall, and line.json. Nothing is redrawn here: the game loads what the mock drew. The post and stands.json
are not baked here (post.png is copied from r4/post_probate.png; then run art/tools/room_stands.py).

Uses the installed Chrome (or Edge), no download; deletes its temp profile and any %TEMP% cdp-* /
playwright-* folders the run left, as badge/dump_golden.py does.
"""
import base64, json, os, re, shutil, sys, tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
OUT = REPO / "tkg" / "art" / "sprites" / "station" / "shiprooms" / "probate"
TMP = Path(tempfile.gettempdir())
PATTERNS = ("cdp-*", "playwright-artifacts-*", "playwright_*")
LW, LH = 480, 270
# the light map's two bytes: L x 10000 and haze x 100, as 16 bits over a hi and a lo picture
L_SCALE = 10000.0
H_SCALE = 100.0


def mock_dir(args):
    if args:
        return Path(args[0])
    for up in [REPO] + list(REPO.parents):
        p = up / "tk-scratch" / "makers" / "probate" / "hangar"
        if p.is_dir():
            return p
    raise SystemExit("no tk-scratch/makers/probate/hangar beside the repo: pass the mock's folder")


def page_html(src):
    page = (src / "page.html").read_text(encoding="utf-8")
    a = page.index("<script>") + len("<script>")
    b = page.index("const FULL=", a)
    fin = (src / "build_final.py").read_text(encoding="utf-8")
    # the approved room's settings: build_final's BASE (or its older FULL), plus any picks passed in PROBATE_PICKS
    m = re.search(r'^BASE = "(.*?)"', fin, re.M) or re.search(r"const FULL=\{\{(.*?)\}\};", fin)
    if not m:
        raise SystemExit("build_final.py has no BASE settings")
    cfg = "{" + m.group(1) + os.environ.get("PROBATE_PICKS", "") + "}"
    ready = """
window.__ready=()=>{const all=[...Object.values(TIMG),...Object.values(BIMG),...Object.values(PIMGS),...Object.values(IM),
  ...Object.values(PIMG),...Object.values(OIMG),WEM,PPOST];return all.every(i=>i.complete&&i.naturalWidth>0)};"""
    code = page[a:b]
    # the page runs inside one (()=>{ ... })(): the dump goes inside it, so it reaches the page's names
    close = "\n})();" if code.lstrip().startswith("(()=>{") else ""
    body = code + "\n" + (HERE / "dump.js").read_text(encoding="utf-8") + ready + close
    return "<!doctype html><meta charset=utf-8><body><script>" + body + "</script></body>", cfg


def temp_dirs():
    out = set()
    for p in PATTERNS:
        out.update(str(x) for x in TMP.glob(p))
    return out


def run(html, cfg, frames=None):
    before = temp_dirs()
    private = tempfile.mkdtemp(prefix="playwright_probate-")
    profile = os.path.join(private, "profile")
    os.makedirs(os.path.join(private, "tmp"))
    for k in ("TEMP", "TMP", "TMPDIR"):
        os.environ[k] = os.path.join(private, "tmp")
    page_file = Path(private) / "dump.html"
    page_file.write_text(html, encoding="utf-8")
    try:
        from playwright.sync_api import sync_playwright
        with sync_playwright() as p:
            ctx, err = None, None
            for ch in ("chrome", "msedge"):
                try:
                    ctx = p.chromium.launch_persistent_context(profile, channel=ch, headless=True,
                                                               viewport={"width": 400, "height": 300}, device_scale_factor=1)
                    break
                except Exception as e:
                    err = e
            if ctx is None:
                raise SystemExit("no Chrome or Edge to launch: %s" % err)
            try:
                page = ctx.pages[0] if ctx.pages else ctx.new_page()
                page.on("pageerror", lambda e: print("page error:", e))
                page.goto(page_file.as_uri())
                page.wait_for_function("window.__ready && window.__ready()", timeout=60000)
                if frames is not None:
                    got = json.dumps({str(t): page.evaluate("([c, t]) => window.__frame(c, t)", [cfg, t]) for t in frames})
                else:
                    got = page.evaluate("(c) => window.__dump(c)", cfg)
            finally:
                ctx.close()
    finally:
        shutil.rmtree(private, ignore_errors=True)
        for d in sorted(temp_dirs() - before):
            shutil.rmtree(d, ignore_errors=True)
            print(("deleted stray " if not os.path.exists(d) else "could not delete ") + d)
    return json.loads(got)


def one_piece(stage_png, heat_png):
    """Keep a hull stage's largest 8-connected piece and clear the rest (and their heat): the mock's torch
    edges leave single slag, lip or cable pixels from an earlier cut floating once a later cut takes the
    edge they hung from, and Jon's rule is that every stage is one piece. Returns the pixels cleared."""
    im = Image.open(stage_png).convert("RGBA")
    a = np.asarray(im).copy()
    on = a[..., 3] > 0
    h, w = on.shape
    lab = np.zeros((h, w), np.int32)
    sizes = [0]
    for y in range(h):
        for x in range(w):
            if not on[y, x] or lab[y, x]:
                continue
            n = len(sizes)
            lab[y, x] = n
            todo, size = [(y, x)], 0
            while todo:
                cy, cx = todo.pop()
                size += 1
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        yy, xx = cy + dy, cx + dx
                        if 0 <= yy < h and 0 <= xx < w and on[yy, xx] and not lab[yy, xx]:
                            lab[yy, xx] = n
                            todo.append((yy, xx))
            sizes.append(size)
    if len(sizes) <= 2:
        return 0
    keep = int(np.argmax(sizes))
    drop = on & (lab != keep)
    a[drop] = 0
    Image.fromarray(a, "RGBA").save(stage_png)
    if heat_png.exists():
        hb = np.asarray(Image.open(heat_png).convert("RGBA")).copy()
        hb[drop] = 0
        Image.fromarray(hb, "RGBA").save(heat_png)
    return int(drop.sum())


def f32(d, k):
    return np.frombuffer(base64.b64decode(d["f32"][k]), dtype=np.float32).reshape(LH, LW)


def save16(name, rgb, scale):
    v = np.clip(np.rint(rgb * scale), 0, 65535).astype(np.uint32)
    hi = (v >> 8).astype(np.uint8)
    lo = (v & 255).astype(np.uint8)
    Image.fromarray(hi, "RGB").save(OUT / (name + "_hi.png"))
    Image.fromarray(lo, "RGB").save(OUT / (name + "_lo.png"))


def main():
    if len(sys.argv) > 3 and sys.argv[1] == "--frames":
        ts = [float(x) for x in sys.argv[2].split(",")]
        out = Path(sys.argv[3])
        out.mkdir(parents=True, exist_ok=True)
        html, cfg = page_html(mock_dir(sys.argv[4:]))
        for k, b in run(html, cfg, ts).items():
            (out / ("mock_%05.1f.png" % float(k))).write_bytes(base64.b64decode(b))
        print("wrote", len(ts), "mock frames to", out)
        return
    src = mock_dir(sys.argv[1:])
    html, cfg = page_html(src)
    print("mock", src, "settings", cfg)
    d = run(html, cfg)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "line").mkdir(exist_ok=True)
    keep = {"mock_t2"}
    for k, b in d["png"].items():
        if k in keep:
            (Path(tempfile.gettempdir()) / "probate_mock_t2.png").write_bytes(base64.b64decode(b))
            continue
        (OUT / (k + ".png")).write_bytes(base64.b64decode(b))
    L = np.stack([f32(d, "Lr"), f32(d, "Lg"), f32(d, "Lb")], -1)
    Hz = np.stack([f32(d, "Hr"), f32(d, "Hg"), f32(d, "Hb")], -1)
    dL = np.stack([f32(d, "dip_Lr"), f32(d, "dip_Lg"), f32(d, "dip_Lb")], -1)
    dH = np.stack([f32(d, "dip_Hr"), f32(d, "dip_Hg"), f32(d, "dip_Hb")], -1)
    print("light max", float(L.max()), "haze max", float(Hz.max()))
    if L.max() * L_SCALE > 65535 or Hz.max() * H_SCALE > 65535:
        raise SystemExit("the light map no longer fits its 16 bits: change L_SCALE / H_SCALE here and in the shader")
    save16("light", L, L_SCALE)
    save16("haze", Hz, H_SCALE)
    # the tired lamp's own light and haze (the dip is 0.45 of it), as a share of the steady map
    lamp_l = np.clip((L - dL) / 0.55, 0, None)
    lamp_h = np.clip((Hz - dH) / 0.55, 0, None)
    sl = np.where(L > 1e-6, lamp_l / np.maximum(L, 1e-6), 0).max(-1)
    sh = np.where(Hz > 1e-6, lamp_h / np.maximum(Hz, 1e-6), 0).max(-1)
    share = np.zeros((LH, LW, 3), np.uint8)
    share[..., 0] = np.clip(np.rint(sl * 255), 0, 255)
    share[..., 1] = np.clip(np.rint(sh * 255), 0, 255)
    Image.fromarray(share, "RGB").save(OUT / "lamp0.png")
    meta = d["meta"]
    meta["light"] = {"l_scale": L_SCALE, "h_scale": H_SCALE, "settings": cfg}
    (OUT / "line.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    post = src / "r4" / "post_probate.png"
    shutil.copyfile(post, OUT / "post.png")
    cleared = []
    for i, hk in enumerate(meta["line"]["hooks"]):
        for k in range(len(hk["stages"])):
            c = one_piece(OUT / "line" / ("h%d_s%d.png" % (i, k)), OUT / "line" / ("h%d_s%d_heat.png" % (i, k)))
            if c:
                cleared.append("h%d s%d: %d px" % (i, k, c))
    print("stray pixels cleared off the stages (the mock leaves them floating):", ", ".join(cleared) or "none")
    n = sum(len(h["stages"]) for h in meta["line"]["hooks"])
    p = sum(len(h["parts"]) for h in meta["line"]["hooks"])
    print("baked", n, "stages,", p, "parts into", OUT)


if __name__ == "__main__":
    main()
