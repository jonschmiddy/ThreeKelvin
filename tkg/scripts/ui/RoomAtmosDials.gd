class_name RoomAtmosDials
extends RefCounted

## THE ROOMS' AIR, in one place (Jon's dial page, Dec 4): each room's dials (0-100, dust to 200) and what
## the room has for its air to come from (lamps, heat, its embers). `RoomAtmos` draws it; a shipyard joins
## by adding a key here and the room hooks (`ShipRoom.atmos_levels`, `atmos_work`).
## Why: docs/why/RoomAtmos.md#one-kit

## Jon's values (Dec 4 evening) for haze, metal, dust and steam; the rest at the page's starting values.
const DIALS := {
	&"korvan": {haze = 50, metal = 50, dust = 100, steam = 0, embers = 30, sparks = 40, shimmer = 20, shade = 30, mist = 15},
	&"solari": {haze = 35, metal = 50, dust = 100, steam = 100, embers = 35, sparks = 40, shimmer = 20, shade = 30, mist = 15},
	&"probate": {haze = 20, metal = 0, dust = 100, steam = 100, embers = 30, sparks = 40, shimmer = 20, shade = 30, mist = 15},
	&"old": {haze = 35, metal = 0, dust = 100, steam = 0, embers = 35, sparks = 40, shimmer = 20, shade = 30, mist = 15},
}
const KEYS: Array[StringName] = [&"haze", &"metal", &"dust", &"steam", &"embers", &"sparks", &"shimmer", &"shade", &"mist"]

## What a dial's 100 is in each layer's own units (one table for every room, so the dials compare).
const GAIN := {
	&"haze": 1.0, &"metal": 0.28, &"dust": 1.0, &"steam": 0.55, &"embers": 1.0, &"sparks": 1.0,
	&"shimmer": 1.0, &"shade": 0.5, &"mist": 0.22,
}

## The deck is seen at KD screen rows per world px of depth (the Cathedral look's measure).
const KD := 0.45

## A lamp: `p` its lens (x, row), `d` how far it hangs in front of the back wall (world px), `half` its
## cone's half angle and `soft` its edge (degrees), `w0` its rim's half width, `tilt` its aim toward the
## camera (degrees, 0 straight down), `air` its beam in the haze, `pool` its light on the deck, `hot` its
## centre's boost, `fall` its falloff, `face` its glass's half width (the penumbra).
## Why: docs/why/RoomAtmos.md#lamps
const SCENES := {
	&"korvan": {
		foot = 206, tint = Color(0.60, 0.68, 0.80), mist = Color(0.42, 0.48, 0.58), steam = Color(0.70, 0.76, 0.86),
		embers = &"weld", ember = Color(1.0, 0.72, 0.38), spark = Color(1.0, 0.86, 0.56),
		fixtures = true,
		lamps = [
			{p = Vector2(62, 42), d = 380, half = 22.0, col = Color(0.82, 0.90, 1.0), k = 0.95},
			{p = Vector2(206, 46), d = 390, half = 27.0, col = Color(0.86, 0.93, 1.0), k = 1.0},
			{p = Vector2(318, 39), d = 350, half = 22.0, col = Color(0.84, 0.91, 1.0), k = 0.9},
			{p = Vector2(430, 41), d = 300, half = 27.0, col = Color(0.90, 0.95, 1.0), k = 1.1},
			{p = Vector2(542, 44), d = 300, half = 27.0, col = Color(0.90, 0.95, 1.0), k = 1.1},
			{p = Vector2(652, 40), d = 360, half = 22.0, col = Color(1.0, 0.90, 0.74), k = 0.75},
			{p = Vector2(766, 45), d = 380, half = 27.0, col = Color(0.86, 0.93, 1.0), k = 1.0},
			{p = Vector2(903, 41), d = 380, half = 22.0, col = Color(0.84, 0.91, 1.0), k = 0.0, dead = true},
		],
		lamp = {w0 = 9.0, soft = 7.0, air = 0.5, pool = 0.10, hot = 0.7, fall = 2.4, face = 7.0},
		heat = [],
	},
	&"solari": {
		foot = 211, tint = Color(0.92, 0.64, 0.40), mist = Color(0.50, 0.34, 0.22), steam = Color(0.86, 0.74, 0.62),
		embers = &"rise", ember = Color(1.0, 0.55, 0.20), spark = Color(1.0, 0.80, 0.45),
		lamps = [
			{p = Vector2(35, 106)}, {p = Vector2(205, 106)}, {p = Vector2(382, 106)},
			{p = Vector2(558, 106)}, {p = Vector2(743, 106)}, {p = Vector2(920, 106)},
		],
		lamp = {d = 4, half = 34.0, soft = 10.0, w0 = 22.0, tilt = 58.0, col = Color(1.0, 0.60, 0.26), k = 1.0,
			air = 0.42, pool = 0.18, hot = 0.5, fall = 1.6, face = 18.0},
		heat = [Rect2i(11, 50, 48, 62), Rect2i(181, 50, 48, 62), Rect2i(358, 50, 48, 62), Rect2i(534, 50, 48, 62),
			Rect2i(719, 50, 48, 62), Rect2i(896, 50, 48, 62)],
	},
	&"probate": {
		foot = 208, tint = Color(0.80, 0.70, 0.56), mist = Color(0.42, 0.37, 0.30), steam = Color(0.78, 0.74, 0.68),
		embers = &"grit", ember = Color(0.78, 0.68, 0.55), spark = Color(1.0, 0.84, 0.50),
		lamps = [
			{p = Vector2(62, 53), d = 150, half = 34.0, w0 = 16.0, col = Color(1.0, 0.82, 0.55), k = 1.2, face = 10.0},
			{p = Vector2(318, 53), d = 150, half = 34.0, w0 = 16.0, col = Color(1.0, 0.82, 0.55), k = 1.2, face = 10.0},
			{p = Vector2(540, 53), d = 150, half = 34.0, w0 = 16.0, col = Color(1.0, 0.82, 0.55), k = 1.2, face = 10.0},
			{p = Vector2(206, 47), d = 300, half = 16.0, w0 = 8.0, col = Color(1.0, 0.88, 0.66), k = 0.7},
			{p = Vector2(428, 47), d = 300, half = 16.0, w0 = 8.0, col = Color(1.0, 0.88, 0.66), k = 0.7},
			{p = Vector2(652, 47), d = 300, half = 16.0, w0 = 8.0, col = Color(1.0, 0.88, 0.66), k = 0.7},
			{p = Vector2(903, 47), d = 300, half = 16.0, w0 = 8.0, col = Color(1.0, 0.88, 0.66), k = 0.7},
		],
		lamp = {soft = 8.0, air = 0.6, pool = 0.3, hot = 0.6, fall = 2.2, face = 5.0},
		heat = [],
	},
	&"old": {
		foot = 212, tint = Color(0.62, 0.56, 0.46), mist = Color(0.30, 0.27, 0.22), steam = Color(0.62, 0.58, 0.52),
		embers = &"flake", ember = Color(0.85, 0.80, 0.70), spark = Color(1.0, 0.74, 0.40),
		lamps = [{p = Vector2(482, 27), d = 300, half = 31.0, w0 = 17.0, col = Color(1.0, 0.72, 0.40), k = 1.0}],
		lamp = {soft = 9.0, air = 0.9, pool = 0.22, hot = 1.0, fall = 1.6, face = 12.0},
		heat = [Rect2i(466, 30, 32, 30)],
	},
}

## Harness and sheet overrides (`atmos=haze:0,metal:100` or `atmos=off`), read once.
static var _override: Dictionary[StringName, float] = {}
static var _read := false


## The dials a room draws with: Jon's values, then any override; an unknown room has none.
static func dials(room_id: StringName) -> Dictionary[StringName, float]:
	var out: Dictionary[StringName, float] = {}
	var base: Dictionary = DIALS.get(room_id, {})
	for k: Variant in base:
		out[StringName(str(k))] = float(base[k])
	if out.is_empty():
		return out
	for k: StringName in overrides():
		if k != &"off":
			out[k] = overrides()[k]
	return out


## What `RoomAtmos` reads a room's scene from, its lamps filled out from the room's lamp defaults.
static func scene(room_id: StringName) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	var s: Dictionary = SCENES.get(room_id, {})
	for k: Variant in s:
		out[str(k)] = s[k]
	var lamps: Array[Dictionary] = []
	for l: Dictionary in out.get("lamps", []):
		var full := {}
		for src: Dictionary in [out.get("lamp", {}), l]:
			for k: Variant in src:
				full[str(k)] = src[k]
		lamps.append(full)
	out["lamps"] = lamps
	return out


## Whether the kit is drawn at all (`atmos=off` builds nothing, so a before is the room as it was).
static func on() -> bool:
	return not overrides().has(&"off")


static func overrides() -> Dictionary[StringName, float]:
	if not _read:
		_read = true
		set_override(OS.get_cmdline_user_args())
	return _override


## `atmos=` in a list of user args: `off`, or `key:value` pairs joined by commas.
static func set_override(args: PackedStringArray) -> void:
	_override = {}
	for a in args:
		if not a.begins_with("atmos="):
			continue
		for part in a.substr(6).split(",", false):
			if part == "off":
				_override[&"off"] = 1.0
				continue
			var kv := part.split(":")
			if kv.size() == 2 and StringName(kv[0]) in KEYS:
				_override[StringName(kv[0])] = clampf(float(kv[1]), 0.0, 200.0)
	_read = true
