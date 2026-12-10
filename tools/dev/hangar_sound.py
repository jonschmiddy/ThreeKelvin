"""The ship-select hangars' sound (Jon, Nov 25: "K A, S A, O A + flicker 1 (filament tick) at +10 dB, buzz at +10 dB"):
the game's files and their measurements, made from the sound3 page's own code so the game plays the sounds the
approved mixes were built from. Docs: docs/why/HangarSound.md.

  uv run --with numpy --with scipy --with soundfile --with psutil --with pyloudnorm python -I tools/dev/hangar_sound.py build
      writes tkg/assets/audio/hangar/*.wav, tkg/assets/audio/sfx/hangar_banner.wav and tkg/assets/audio/hangar/hangar.json
  ... python -I tools/dev/hangar_sound.py measure FILE.wav [FILE.wav ...]
      integrated LUFS, LRA and true peak of each file (a game capture, or a reference mix), the mixer's own meters
  python -I tools/dev/hangar_sound.py plans
      bakes each room's cues off its life into tkg/assets/audio/hangar/cues.json (`-- sheet=HangarCuesBake`);
      needs no sound3 folder or packages. Rerun after changing a room's life or HangarCues (HangarSoundTest says so)
  ... python -I tools/dev/hangar_sound.py hall PROBE.wav
      the Godot hall's decay and level from a probe capture (`-- sheet=HangarSoundFilm probe=1`)
  ... --with imageio-ffmpeg python -I tools/dev/hangar_sound.py probate
      Probate's Hook line (Jon, Dec 2: mix B, welders W1): its p_* files from tk-scratch/makers/probate/hangar/sound
      and its bus numbers (the page mixer's B with W1, its bus watched), merged into hangar.json; the other rooms'
      files are left as they are
  ... python -I tools/dev/hangar_sound.py air
      the rooms' air sounds Jon picked on Dec 5 (Thalpyr's quench B, Old's drips B and brownout B) from
      TK_SCRATCH/shipselect/air_sound, and Old's buzz on its spread lamp, merged into hangar.json; the other files
      are left as they are

Needs the sound3 folder: TK_SCRATCH/shipselect/sound3 (TK_SCRATCH, else the nearest tk-scratch above the repo that has it).
"""
import json
import math
import os
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
if sys.argv[1:2] == ["plans"]:                                # before the imports below: no sound3, no packages
    import subprocess
    sys.exit(subprocess.call(["bash", "tools/dev/godot.sh", "-t", "300", "--headless", "--path", "tkg", "--",
                              "sheet=HangarCuesBake"], cwd=str(REPO)))
SCRATCH = Path(os.environ.get("TK_SCRATCH") or next((q / "tk-scratch" for q in REPO.parents
                                                   if (q / "tk-scratch" / "shipselect" / "sound3").is_dir()), ""))
S3 = SCRATCH / "shipselect" / "sound3"
sys.path.insert(0, str(S3 / "tools"))
sys.argv = [sys.argv[0], str(S3 / "out")] + sys.argv[1:]      # mix.py reads its OUT from argv[1]
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy import signal  # noqa: E402
import mix as M  # noqa: E402
import flick as FL  # noqa: E402

ARGS = sys.argv[2:]
SR = M.SR
GS = S3 / "out" / "game_stems"
OUT = REPO / "tkg" / "assets" / "audio" / "hangar"
SFX = REPO / "tkg" / "assets" / "audio" / "sfx"
# Godot's EQ21 band centres
EQ21 = [22, 32, 44, 63, 90, 125, 175, 250, 350, 500, 700, 1000, 1400, 2000, 2800, 4000, 5600, 8000, 11000, 16000, 22000]

# name: (source wav(s) under game_stems, how it is stored)
#   mono: a point source (the mixer narrows these to 30 %), stereo: as it is, narrow=w: mid + w x side (a hero's 60 %)
#   loop: folded into a seamless loop (the mixer's loop_to without the resample), rate: stored sample rate
FILES = {
    "k_bed_1": ("korvan_bedA/A1.wav", dict(loop=True, dark=0.1)),
    "k_bed_2": ("korvan_bedA/A2.wav", dict(loop=True, dark=0.1)),
    "k_crane_1": ("korvan_craneA/A1.wav", dict(narrow=0.6)),
    "k_crane_2": ("korvan_craneA/A2.wav", dict(narrow=0.6)),
    "k_door_1": ("korvan_doorA/A1.wav", dict(narrow=0.6)),
    "k_door_2": ("korvan_doorA/A2.wav", dict(narrow=0.6)),
    "engine_1": ("engine/A1.wav", dict(mono=True)),
    "sag_1": ("sag/A2.wav", dict(mono=True)),
    "crane_travel_1": ("crane_travel/B2.wav", dict(mono=True, loop=True)),
    "fork_1": ("fork/C1.wav", dict(mono=True, loop=True)),
    "weld_1": ("weld/A2.wav", dict(mono=True, loop=True)),
    "weld_2": ("weld/A1.wav", dict(mono=True, loop=True)),
    "grind_1": ("grind/A1.wav", dict(mono=True, loop=True)),
    "grind_2": ("grind/B1.wav", dict(mono=True, loop=True)),
    "crate_1": ("crate/A2.wav", dict(mono=True)),
    "crate_2": ("crate/C2.wav", dict(mono=True)),
    "s_bed_1": ("thalpyr_bedA/A1.wav", dict(loop=True, dark=0.1)),
    "s_bed_2": ("thalpyr_bedA/A2.wav", dict(loop=True, dark=0.1)),
    "s_roar_1": ("thalpyr_roarA/A1.wav", dict(narrow=0.6)),
    "s_roar_2": ("thalpyr_roarA/A2.wav", dict(narrow=0.6)),
    "s_pour_1": ("thalpyr_pourA/A1.wav", dict(mono=True)),
    "s_pour_2": ("thalpyr_pourA/A2.wav", dict(mono=True)),
    "s_embers_1": ("thalpyr_embers/D1.wav", dict(loop=True, dark=0.3)),
    "plate_1": ("plate/B1.wav", dict(mono=True)),
    "plate_2": ("plate/B2.wav", dict(mono=True)),
    "chain_1": ("chain/A1.wav", dict(mono=True, loop=True)),
    "trolley_1": ("trolley/A2.wav", dict(mono=True, loop=True)),
    "o_bed_1": ("old_bedA/A1.wav", dict(loop=True, dark=0.1)),
    "o_bed_2": ("old_bedA/A2.wav", dict(loop=True, dark=0.1)),
    "o_lamp_1": ("old_lampA/A1.wav", dict(narrow=0.6)),
    "o_lamp_2": ("old_lampA/A2.wav", dict(narrow=0.6)),
    "o_hum_1": ("hum/B1.wav", dict(loop=True, dark=0.3, narrow=0.8)),
}
ROOMS = {"korvan": "k", "thalpyr": "s", "old": "o"}


def to_mono(x):
    return x.mean(1, keepdims=True)


def narrow(x, w):
    mid = x.mean(1, keepdims=True)
    return mid + (x - mid) * w


def fold_loop(x):
    """A seamless loop: the tail crossfaded into the head (mix.fold), declick edges no longer at the seam."""
    return M.fold(x)


def write(path, x, rate=SR):
    path.parent.mkdir(parents=True, exist_ok=True)
    y = x if rate == SR else signal.resample_poly(x, rate, SR, axis=0)
    peak = np.abs(y).max()
    if peak > 0.89:                                            # a sharp take at -20 would clip: stored lower, its
        y = y * (0.89 / peak)                                  # `loud` says so and the game plays it up to level
    sf.write(str(path), y.astype(np.float32), rate, subtype="PCM_16")
    back, _ = sf.read(str(path), always_2d=True)
    return back if rate == SR else signal.resample_poly(back, SR, rate, axis=0)


def lp_comp(x):
    """dB to add when the game's low-pass darkens the file by `dark`: the mixer normalised every stem after its
    darkening, the game's file is normalised before it. 21 steps of dark 0..1."""
    base = M.loud1(x)
    out = []
    for i in range(21):
        d = i / 20
        y = x if d == 0 else M.lowpass(x, 7000 - 5200 * d)
        out.append(round(base - M.loud1(y), 2))
    return out


def measure_file(name, x, spec):
    m = x.mean(1)
    return dict(loud=round(M.loud1(x), 3), len=round(len(x) / SR, 4), onset=round(M.sync_point(x, "onset"), 3),
                hit=round(M.sync_point(x, "hit"), 3), loop=bool(spec.get("loop")), ch=int(x.shape[1]),
                lp=lp_comp(x), peak_db=round(20 * math.log10(np.abs(m).max() + 1e-12), 1))


def air_loop(room):
    """The mixer's synthesized room air, 30 s (the length its breath was tuned on for Old; Korvan's and Thalpyr's
    60 s mixes breathe 3 and 10 times, here 2 and 5 a lap), stored at 22.05 kHz: nothing in it is above 1 kHz."""
    x = M.air(room, 30 * SR, int(M.h01(room, "A", "air") * 2 ** 31))
    return M.norm(x, -20.0)


def flick_files():
    snd = FL.idea_sounds(1)
    out = {}
    for kind, vs in snd.items():
        for i, (x, src) in enumerate(vs):
            out[f"o_flick_{kind}_{i + 1}"] = (to_mono(M.norm(x, -20.0)), src)
    return out


def eq21_gains():
    """The mixer's bus EQ (HP 30 Hz and BUS_EQ) as Godot EQ21 band gains: its response at each band's centre."""
    sos = np.vstack([M.HP30] + list(M.BUS_EQ()))
    w, h = signal.sosfreqz(sos, worN=np.array(EQ21, float), fs=SR)
    return [round(float(20 * np.log10(abs(v) + 1e-12)), 2) for v in h]


def bus_numbers(room):
    """Run the approved mix and keep what its bus did: the level it gave the mix (LAST_GAIN_DB), the compressor's
    threshold in the bus's own terms, and the 50 ms crest factor (Godot's compressor reads peaks, the mixer RMS)."""
    got = {}
    real_bus = M.bus

    def spy(x, target, tp=-3.5):
        n = len(x)
        y = np.vstack([x, x, x])
        y = signal.sosfilt(M.HP30, y, axis=0)
        for s in M.BUS_EQ():
            y = signal.sosfilt(s, y, axis=0)
        mid = y[n:2 * n]
        m = np.mean(mid ** 2, 1)
        w = int(0.05 * SR)
        from scipy import ndimage
        rms = np.sqrt(ndimage.uniform_filter1d(m, w) + 1e-12)
        pk = ndimage.maximum_filter1d(np.abs(mid).max(1), w)
        got["thr_rms_db"] = float(np.median(20 * np.log10(rms)) + 6)
        got["crest_db"] = float(np.median(20 * np.log10(pk + 1e-12) - 20 * np.log10(rms)))
        got["pre_lufs"] = float(M.integrated(mid))
        out = real_bus(x, target, tp)
        got["gain_db"] = float(M.LAST_GAIN_DB)
        return out

    M.bus = spy
    try:
        mixv = M.render(room, "A")[0]
    finally:
        M.bus = real_bus
    got["mix"] = M.measure(mixv)
    return got


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    files = {}
    for name, (src, spec) in FILES.items():
        x = M.read(GS / src)
        if spec.get("mono"):
            x = to_mono(x)
        if spec.get("narrow"):
            x = narrow(x, spec["narrow"])
        if spec.get("loop") and not spec.get("raw_loop"):
            x = fold_loop(x)
        x = M.norm(x, -20.0)
        y = write(OUT / f"{name}.wav", x)
        files[name] = measure_file(name, y, spec) | dict(src=f"sound3/out/game_stems/{src}")
        print(name, files[name]["loud"], files[name]["onset"], files[name]["hit"], flush=True)
    for room, k in ROOMS.items():
        y = write(OUT / f"{k}_air_1.wav", air_loop(room), 22050)
        files[f"{k}_air_1"] = measure_file(f"{k}_air_1", y, dict(loop=True)) | dict(src=f"mix.air({room})")
    for name, (x, src) in flick_files().items():
        y = write(OUT / f"{name}.wav", x)
        files[name] = measure_file(name, y, {}) | dict(src=f"flick.idea_sounds(1): {src}")
    y = write(OUT / "o_buzz_1.wav", old_buzz())
    files["o_buzz_1"] = measure_file("o_buzz_1", y, dict(loop=True)) | dict(src="sound3 buzz.py on the spread lamp")
    b = M.read(S3 / "keep" / "banner_B2.mp3")
    page_loud = M.loud1(b) - 16.1                              # the page played it at -16.1 dB beside the mixes
    y = write(SFX / "hangar_banner.wav", M.norm(b, -20.0))
    files["hangar_banner"] = measure_file("hangar_banner", y, {}) | dict(src="sound3/keep/banner_B2.mp3",
                                                                       page_loud=round(page_loud, 2))
    rooms = {}
    for room in ROOMS:
        rooms[room] = {k: (round(v, 2) if isinstance(v, float) else v) for k, v in bus_numbers(room).items()}
        print(room, rooms[room], flush=True)
    data = dict(_note="Made by tools/dev/hangar_sound.py from tk-scratch/shipselect/sound3; docs/why/HangarSound.md",
                files=files, rooms=rooms, eq21=eq21_gains(), eq21_hz=EQ21)
    (OUT / "hangar.json").write_text(json.dumps(data, indent=1), encoding="utf-8")


def measure(paths):
    for p in paths:
        x, sr = sf.read(p, always_2d=True)
        if sr != SR:
            x = signal.resample_poly(x, SR, sr, axis=0)
        x = x[:, :2] if x.shape[1] >= 2 else np.repeat(x, 2, 1)
        import pyloudnorm as pyln
        lufs = pyln.Meter(SR).integrated_loudness(x)
        st = M.short_term(x)                                   # the mixer's LRA reads its signal as a loop
        st = st[st > -70]
        rel = st[st > 10 * np.log10(np.mean(10 ** (st / 10))) - 20]
        lra = float(np.percentile(rel, 95) - np.percentile(rel, 10))
        print(json.dumps(dict(file=Path(p).name, seconds=round(len(x) / SR, 2), lufs=round(lufs, 1), lra=round(lra, 1),
                              tp=round(M.true_peak(x), 1), hot_2_5k=round(M.band_share(x, 2000, 5000), 4),
                              lows_below_500=round(M.band_share(x, 20, 500), 3))), flush=True)


def _decay(wet, sr):
    """Schroeder decay of a tail: RT60 from its -5 to -25 dB fall (x3), and from -5 to -15 (x6, the early part)."""
    e = np.cumsum(wet[::-1] ** 2)[::-1]
    db = 10 * np.log10(e / e[0] + 1e-20)
    i5, i15, i25 = (int(np.argmax(db < -k)) for k in (5, 15, 25))
    return round(3 * (i25 - i5) / sr, 2), round(6 * (i15 - i5) / sr, 2)


def hall(path):
    """A probe capture (`-- sheet=ShipRoomShot hallprobe=1`): the room hushed, crate_1 dry alone 2 s after the probe
    starts, the same into the hall alone at 8 s. The capture's probe start is found by its first sound. Prints the
    game's wet/dry energy and RT60 beside the mixer's own hall fed the same thud (its tail x 0.9, shelved)."""
    x, sr = sf.read(path, always_2d=True)
    if sr != SR:
        x = signal.resample_poly(x, SR, sr, axis=0)
    m = x[:, :2].mean(1)
    env = np.abs(m) > 1e-4
    on = int(np.argmax(env))                                  # the dry thud's first sample
    dry = m[on:on + int(5.5 * SR)]
    wet = m[on + int(6 * SR):]
    g = dict(wet_over_dry_db=round(10 * math.log10(np.sum(wet ** 2) / np.sum(dry ** 2)), 2), rt60=_decay(wet, SR))
    c = M.read(OUT / "crate_1.wav")
    cfg = M.CONCEPTS["A"]
    ir = M.hall_ir(cfg["rt"], cfg["size"], cfg["warmth"], seed=int(M.h01("old", "A", "ir") * 2 ** 31), n_max=12 * SR)
    pad = np.vstack([c, np.zeros((12 * SR, 2))])
    w = M.sos_apply(M.shelf_sos(5000, -6.0, True), signal.fftconvolve(pad, ir, axes=0)[:len(pad)]) * 0.9
    mm = w.mean(1)
    ref = dict(wet_over_dry_db=round(10 * math.log10(np.sum(mm ** 2) / np.sum(c.mean(1) ** 2)), 2), rt60=_decay(mm, SR))
    print(json.dumps(dict(game=g, mixer=ref)))


# ------------------------------------------------------------------ Probate's Hook line (Jon, Dec 2: mix B + welders W1)
PB = SCRATCH / "makers" / "probate" / "hangar" / "sound"
# name: (take under PB/takes, how it is stored): mix B's takes, as the page mixed them (its tools/mixes.py SPEC["B"])
PROBATE = {
    "p_bed_1": ("bed/B1.wav", dict(loop=True, dark=0.1)),
    "p_bed_2": ("bed/B2.wav", dict(loop=True, dark=0.1)),
    "p_travel_1": ("line_travel/A1.wav", dict(loop=True, narrow=0.8)),
    "p_stop_1": ("line_stop/A2.wav", dict(mono=True)),
    "p_stop_2": ("line_stop/A1.wav", dict(mono=True)),
    "p_torch_1": ("torch_cut/C1.wav", dict(narrow=0.6)),
    "p_torch_2": ("torch_cut/C2.wav", dict(narrow=0.6)),
    "p_heavy_1": ("drop_heavy/C1.wav", dict(narrow=0.6)),
    "p_heavy_2": ("drop_heavy/C2.wav", dict(narrow=0.6)),
    "p_light_1": ("drop_light/C1.wav", dict(mono=True)),
    "p_light_2": ("drop_light/A1.wav", dict(mono=True)),
    "p_belt_1": ("belt_run/A1.wav", dict(mono=True, loop=True)),
    "p_sort_1": ("sort_toss/C1.wav", dict(mono=True)),
    "p_shout_1": ("shout/A1.wav", dict(mono=True)),
}


def probate_buzz():
    """The tired wall lamp's buzz over one lamp period (`ShipRoomProbateLife.tired_k`, 201 frames = 6.7 s), so the
    game plays it at the room clock's place (a synced layer): 100 Hz mains and its harmonics under 3 kHz (670 whole
    cycles a lap), soft-clipped, faint while the lamp holds, swelling on each dip. Its envelope reads tired_k's
    schedule from the life file, so it cannot drift from the lamp."""
    src = (REPO / "tkg" / "scripts" / "ui" / "ShipRoomProbateLife.gd").read_text(encoding="utf-8")
    assert "posmod(fr, 201)" in src, "tired_k's period changed: update probate_buzz"
    n = int(round(201 / 30 * SR))
    t = np.arange(n) / SR
    tone = sum(np.sin(2 * np.pi * 100 * h * t) / h ** 1.3 for h in range(1, 30) if 100 * h < 3000)
    tone = np.tanh(1.8 * tone) + 0.06 * np.sign(np.sin(2 * np.pi * 200 * t)) * np.random.default_rng(3).random(n)
    tone = M.lowpass(tone[:, None], 2800)
    k = {0: 0.45, 1: 0.45, 2: 0.8, 5: 0.6}
    lvl = np.array([k.get(int(round(s * 30)) % 201, 1.0) for s in t])
    env = np.where(lvl < 1.0, 1.0 - 0.6 * (lvl - 0.45) / 0.55, 0.1)
    w = int(0.01 * SR)
    env = np.convolve(np.r_[env[-w:], env, env[:w]], np.ones(w) / w, "same")[w:-w]
    return M.norm(tone * env[:, None], -20.0)


def probate_bus():
    """Mix B with welders W1 as Jon picked it, run through the page mixer with its bus watched: the level the bus gave
    it and the compressor's threshold, as `bus_numbers` keeps them for the other rooms."""
    got = {}
    real_bus = M.bus
    sys.path.insert(0, str(PB / "tools"))
    import welders as WL  # noqa: E402   (it imports the page's mixes.py; both share this mix module)
    X = WL.X

    def spy(x, target, tp=-3.5):
        n = len(x)
        y = np.vstack([x, x, x])
        y = signal.sosfilt(M.HP30, y, axis=0)
        for s in M.BUS_EQ():
            y = signal.sosfilt(s, y, axis=0)
        from scipy import ndimage
        m = np.mean(y[n:2 * n] ** 2, 1)
        rms = np.sqrt(ndimage.uniform_filter1d(m, int(0.05 * SR)) + 1e-12)
        got["thr_rms_db"] = float(np.median(20 * np.log10(rms)) + 6)
        got["pre_lufs"] = float(M.integrated(y[n:2 * n]))
        out = real_bus(x, target, tp)
        got["gain_db"] = float(M.LAST_GAIN_DB)
        got["mix"] = M.measure(out)
        return out

    M.bus = spy
    try:
        X.OUT = PB / "mix"
        X.WELD = {"lane": WL.lane_for(WL.IDEAS["W1"])}
        X.OPTS = {"name": "B_W1_bus"}
        X.build("B", X.events())
    finally:
        M.bus = real_bus
    return {k: (round(v, 2) if isinstance(v, float) else v) for k, v in got.items()}


def probate():
    """Probate's files and its bus numbers, merged into hangar.json; the other rooms' files are left as they are."""
    data = json.loads((OUT / "hangar.json").read_text(encoding="utf-8"))
    for name, (src, spec) in PROBATE.items():
        x = M.tame(M.read(PB / "takes" / src))                  # as sound3's game stems were tamed
        if spec.get("mono"):
            x = to_mono(x)
        if spec.get("narrow"):
            x = narrow(x, spec["narrow"])
        if spec.get("loop"):
            x = fold_loop(x)
        y = write(OUT / f"{name}.wav", M.norm(x, -20.0))
        data["files"][name] = measure_file(name, y, spec) | dict(src=f"makers/probate/hangar/sound/takes/{src}")
        print(name, data["files"][name]["loud"], data["files"][name]["onset"], data["files"][name]["hit"], flush=True)
    y = write(OUT / "p_buzz_1.wav", probate_buzz())
    data["files"]["p_buzz_1"] = measure_file("p_buzz_1", y, dict(loop=True)) | dict(src="hangar_sound.py probate_buzz")
    data["rooms"]["probate"] = probate_bus()
    print("probate", data["rooms"]["probate"], flush=True)
    (OUT / "hangar.json").write_text(json.dumps(data, indent=1), encoding="utf-8")


# ------------------------------------------------------------------ the rooms' air (Jon, Dec 5: THALPYR B, OLD B)
AIR = SCRATCH / "shipselect" / "air_sound"
# name: (file under AIR, its level window s, its sync): each as the air3 audition's mix.py loaded it, levelled as it
# levelled them (the loudest 50 ms, 400 ms for the long ones, K-weighted), so `loud` here is that window's level
AIRS = {
    "s_quench_1": ("quench_B1.wav", 0.4),
    "o_dip_1": ("dip_B1.wav", 0.4),
    "o_drip_1": ("drip_B2_00.wav", 0.05),
    "o_drip_2": ("drip_B1_00.wav", 0.05),
    "o_drip_3": ("drip_B1_01.wav", 0.05),
}


def kw_loud(x, win):
    """The air3 audition's level: K-weighting's close cousin (2nd-order HP at 100 Hz, +4 dB over 2 kHz), its loudest
    `win` s window (the whole file when shorter)."""
    m = x.mean(1) if x.ndim > 1 else x
    m = signal.sosfiltfilt(signal.butter(2, 100, "hp", fs=SR, output="sos"), m)
    m = m + 0.585 * signal.sosfiltfilt(signal.butter(1, 2000, "hp", fs=SR, output="sos"), m)
    n = int(win * SR)
    if len(m) <= n:
        return 10 * math.log10(np.mean(m ** 2) + 1e-12)
    c = np.cumsum(np.r_[0, m ** 2])
    return 10 * math.log10(((c[n:] - c[:-n]) / n).max() + 1e-12)


def air_take(path):
    """A take as air3's mix.py loaded it: mono, its DC off, 4 ms in, out over the last quarter (0.25 s at most)."""
    x, sr = sf.read(str(path), always_2d=True)
    assert sr == SR, path
    x = x.mean(1)
    x = x - x.mean()
    fi = int(0.004 * SR)
    x[:fi] *= np.linspace(0, 1, fi)
    fo = min(int(0.25 * SR), len(x) // 4)
    x[-fo:] *= np.linspace(1, 0, fo) ** 2
    return x[:, None]


def air_lp(x, win):
    """`lp` for these files: dB the game's low-pass takes off their window level at each of 21 steps of dark."""
    base = kw_loud(x, win)
    return [round(base - kw_loud(x if i == 0 else M.lowpass(x, 7000 - 5200 * i / 20), win), 2) for i in range(21)]


def old_spread():
    """ShipRoomOld's SPREAD and BOUTS, read from the room so the buzz cannot drift from the lamp."""
    import re
    src = (REPO / "tkg" / "scripts" / "ui" / "ShipRoomOld.gd").read_text(encoding="utf-8")
    sp = float(re.search(r"const SPREAD := ([0-9.]+)", src).group(1))
    bouts = [float(v) for v in re.search(r"const BOUTS := \[([^\]]*)\]", src).group(1).split(",")]
    return sp, bouts


def old_buzz():
    """The buzz (sound3 buzz.py, as built for Jon's Nov 25 pick) on the lamp's spread cycle (Jon, Dec 5: "1/3 as much"):
    the same texture and envelope rules, its swells on the bouts where the game now plays them. One lamp cycle long."""
    import buzz as B
    sp, bouts = old_spread()
    T = 10.0 * sp

    def at(t0):
        b = max([s for s in bouts if t0 >= s - 1e-4], default=0.0)
        return t0 + (sp - 1.0) * b

    offs = [(at(t0), ln, back) for t0, ln, back in M.OFFS]
    bursts = [(at(t0), st) for t0, st in M.BURSTS]

    def lamp(t):
        t = t % T
        for t0, ln, back in offs:
            if t0 <= t < t0 + ln:
                return 0.0
            k = int(round((t - t0 - ln) * 30))
            if 0 <= k < len(back):
                return back[k]
        f = 1.0
        for t0, st in bursts:
            k = int(round((t - t0) * 30))
            if 0 <= k < len(st):
                f = st[k]
        return f

    def envelopes(T_=T):
        """buzz.lamp_envelopes, run on one cycle of the spread schedule (it repeats the 10 s one T // 10 times)."""
        N = int(T_ * SR)
        nf = int(T_ * 30)
        lv = np.array([lamp(f / 30) for f in range(nf)])
        active = np.zeros(nf)
        for t0, st in bursts:
            a = int(round(t0 * 30))
            active[a:a + len(st) + 2] = 1
        for t0, ln, back in offs:
            a = int(round((t0 + ln) * 30))
            active[a:a + len(back) + 2] = 1
        out = lv == 0.0
        dip = (lv < 1) & ~out
        level = np.where(out, 0.0, np.where(active > 0, 1.0, B.BED))
        rough = np.where(dip, 1.0, np.where(active > 0, 0.55, 0.08))
        up = lambda v: np.repeat(v, SR // 30)[:N]
        level, rough, outs = up(level), up(rough), up(out.astype(float))
        sm = np.empty(N)
        a_up, a_dn = math.exp(-1 / (0.04 * SR)), math.exp(-1 / (0.35 * SR))
        a_cut, a_back = math.exp(-1 / (0.005 * SR)), math.exp(-1 / (0.02 * SR))
        g = B.BED
        for _ in range(2):
            prev_out = 0.0
            for i in range(0, N, 32):
                tgt = level[i]
                if outs[i] > 0:
                    k = a_cut
                elif prev_out > 0:
                    k = a_back
                else:
                    k = a_up if tgt > g else a_dn
                g = k ** 32 * g + (1 - k ** 32) * tgt
                sm[i:i + 32] = g
                prev_out = outs[i] if outs[i] > 0 else 0.0
        from scipy import ndimage
        rough = ndimage.uniform_filter1d(rough, int(0.03 * SR), mode="wrap")
        return sm, rough

    real = B.lamp_envelopes
    B.lamp_envelopes = envelopes
    try:
        x = B.buzz(T=T)
    finally:
        B.lamp_envelopes = real
    return M.norm(to_mono(x), -20.0)


def air():
    """The air sounds and Old's spread buzz, merged into hangar.json; the other files are left as they are."""
    data = json.loads((OUT / "hangar.json").read_text(encoding="utf-8"))
    for name, (src, win) in AIRS.items():
        x = air_take(AIR / src)
        y = write(OUT / f"{name}.wav", M.norm(x, -20.0))
        f = measure_file(name, y, {})
        f.update(loud=round(kw_loud(y, win), 3), lp=air_lp(y, win), level_win=win, src=f"shipselect/air_sound/{src}")
        data["files"][name] = f
        print(name, f["loud"], f["onset"], f["hit"], f["len"], flush=True)
    y = write(OUT / "o_buzz_1.wav", old_buzz())
    data["files"]["o_buzz_1"] = measure_file("o_buzz_1", y, dict(loop=True)) | dict(src="sound3 buzz.py on the spread lamp")
    print("o_buzz_1", data["files"]["o_buzz_1"]["loud"], data["files"]["o_buzz_1"]["len"], flush=True)
    (OUT / "hangar.json").write_text(json.dumps(data, indent=1), encoding="utf-8")


if __name__ == "__main__":
    cmd = ARGS[0] if ARGS else "build"
    if cmd == "build":
        build()
    elif cmd == "probate":
        probate()
    elif cmd == "air":
        air()
    elif cmd == "measure":
        measure(ARGS[1:])
    elif cmd == "hall":
        hall(ARGS[1])
