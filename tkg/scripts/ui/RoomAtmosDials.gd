class_name RoomAtmosDials
extends RefCounted

## THE ROOMS' AIR, in one place (Jon's dial page, Dec 4): each room's dials (0-100, dust to 200) and what
## the room has for its air to come from (lamps, heat, its embers). `RoomAtmos` draws it; a shipyard joins
## by adding a key here and the room hooks (`ShipRoom.atmos_levels`, `atmos_work`).
## Why: docs/why/RoomAtmos.md#one-kit

## Jon's values (Dec 4 evening) for haze, metal, dust and steam, his Dec 5 cuts and swaps (Graevor's embers and
## the kit's sparks, Pyrath's dust, the Old hangar's metal and sparks; Orvaken's and Old's embers become slag and
## rust), the new layers near 50 for the levels page, then every room at his picks there (wake 0 in all four).
## Why: docs/why/RoomAtmos.md#dec-5-picks
const DIALS := {
	&"graevor": {haze = 50, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 100, shade = 100, mist = 50,
		plate = 0, wet = 50, drips = 50, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 50, slag = 0, rust = 0,
		wake = 0, shadows = 0, flash = 0, crane = 0, shake = 50, screens = 0, door = 0},
	&"pyrath": {haze = 50, metal = 100, dust = 0, steam = 100, embers = 100, sparks = 0, shimmer = 100, shade = 100,
		mist = 100, plate = 0, wet = 0, drips = 0, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 50, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
	&"orvaken": {haze = 50, metal = 100, dust = 100, steam = 100, embers = 0, sparks = 0, shimmer = 100, shade = 100,
		mist = 100, plate = 0, wet = 0, drips = 0, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 50, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 50, screens = 0, door = 0},
	&"old": {haze = 50, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 0, shade = 100, mist = 100,
		plate = 0, wet = 50, drips = 50, tired = 50, stir = 0, bounce = 0, cool = 0, pick = 0, slag = 0, rust = 0,
		wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
	# The station Shipyard's five halls start at Graevor's levels (Jon, Dec 5), less what a hall has nothing to
	# draw from. Why: docs/why/RoomAtmos.md#shipyards
	&"yard_unclaimed": {haze = 50, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 100, shade = 100,
		mist = 50, plate = 0, wet = 50, drips = 50, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 0, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
	&"yard_outpost": {haze = 50, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 100, shade = 100,
		mist = 50, plate = 0, wet = 50, drips = 50, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 0, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
	&"yard_settlement": {haze = 50, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 100, shade = 100,
		mist = 50, plate = 0, wet = 50, drips = 50, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 0, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
	&"yard_city": {haze = 50, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 100, shade = 100,
		mist = 0, plate = 0, wet = 0, drips = 0, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 0, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
	&"yard_capital": {haze = 25, metal = 0, dust = 100, steam = 0, embers = 0, sparks = 0, shimmer = 100, shade = 100,
		mist = 0, plate = 0, wet = 0, drips = 0, tired = 0, stir = 100, bounce = 0, cool = 0, pick = 0, slag = 0,
		rust = 0, wake = 0, shadows = 0, flash = 0, crane = 0, shake = 0, screens = 0, door = 0},
}
const KEYS: Array[StringName] = [&"haze", &"metal", &"dust", &"steam", &"embers", &"sparks", &"shimmer", &"shade", &"mist",
	&"plate", &"wet", &"drips", &"tired", &"stir", &"bounce", &"cool", &"pick", &"slag", &"rust",
	&"wake", &"shadows", &"flash", &"crane", &"shake", &"screens", &"door"]

## What a dial's 100 is in each layer's own units (one table for every room, so the dials compare).
const GAIN := {
	&"haze": 1.0, &"metal": 0.28, &"dust": 1.0, &"steam": 0.55, &"embers": 1.0, &"sparks": 1.0,
	&"shimmer": 1.0, &"shade": 0.5, &"mist": 0.22, &"plate": 1.0, &"wet": 1.0, &"drips": 1.0, &"tired": 1.0,
	&"stir": 1.0, &"bounce": 1.0, &"cool": 1.0, &"pick": 1.0, &"slag": 1.0, &"rust": 1.0,
	&"wake": 1.0, &"shadows": 1.0, &"flash": 1.0, &"crane": 1.0, &"shake": 1.0, &"screens": 1.0, &"door": 1.0,
}

## The deck is seen at KD screen rows per world px of depth (the Cathedral look's measure).
const KD := 0.45

## A room's lamps (`p` its lens, `d` its depth, `half`/`soft` its cone, `w0` its rim, `tilt`, `air`, `pool`, `hot`,
## `fall`, `face`) and what else it has (heat, puddles, drips, a pipe, rust, its own sparks).
## Why: docs/why/RoomAtmos.md#scenes
const SCENES := {
	&"graevor": {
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
			{p = Vector2(903, 41), d = 380, half = 22.0, col = Color(0.84, 0.91, 1.0), k = 0.0, dead = true, sputter = true},
		],
		lamp = {w0 = 9.0, soft = 7.0, air = 0.5, pool = 0.10, hot = 0.7, fall = 2.4, face = 7.0},
		heat = [], own_sparks = true, door = {own = true},
		puddles = [Vector4(520, 342, 18, 3), Vector4(318, 374, 18, 3), Vector4(790, 380, 22, 4), Vector4(205, 453, 20, 4),
			Vector4(640, 430, 18, 4)],
		drips = [Vector3(322, -8, 374), Vector3(211, -8, 453), Vector3(636, -8, 430)],
	},
	&"pyrath": {
		foot = 211, tint = Color(0.92, 0.64, 0.40), mist = Color(0.50, 0.34, 0.22), steam = Color(0.86, 0.74, 0.62),
		embers = &"rise", ember = Color(1.0, 0.55, 0.20), spark = Color(1.0, 0.80, 0.45),
		lamps = [
			{p = Vector2(35, 106)}, {p = Vector2(205, 106)}, {p = Vector2(382, 106)},
			{p = Vector2(558, 106)}, {p = Vector2(743, 106)}, {p = Vector2(920, 106)},
		],
		lamp = {d = 4, half = 34.0, soft = 10.0, w0 = 22.0, tilt = 58.0, col = Color(1.0, 0.60, 0.26), k = 1.0,
			air = 0.42, pool = 0.18, hot = 0.5, fall = 1.6, face = 18.0},
		heat_cols = [Vector4(35, 124, 30, 72), Vector4(205, 124, 30, 72), Vector4(382, 124, 30, 72),
			Vector4(558, 124, 30, 72), Vector4(743, 124, 30, 72), Vector4(920, 124, 30, 72)],
		mist_two = true,
		door = {rect = Rect2i(903, 182, 35, 21), kind = &"roll", every = 24.0, at = 5.0},
	},
	&"orvaken": {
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
		door = {rect = Rect2i(199, 165, 18, 32), kind = &"split", every = 22.0, at = 3.0},
		heat = [],
	},
	# (the back wall moved 3 px left with its lamp on Dec 8, the floor's drips and puddles did not: ShipRoomOld.md#centred)
	&"old": {
		foot = 212, tint = Color(0.62, 0.56, 0.46), mist = Color(0.30, 0.27, 0.22), steam = Color(0.62, 0.58, 0.52),
		embers = &"flake", ember = Color(0.85, 0.80, 0.70), spark = Color(1.0, 0.74, 0.40),
		lamps = [{p = Vector2(479, 27), d = 300, half = 31.0, w0 = 17.0, col = Color(1.0, 0.72, 0.40), k = 1.0}],
		lamp = {soft = 9.0, air = 0.9, pool = 0.22, hot = 1.0, fall = 1.6, face = 12.0},
		heat = [Rect2i(463, 30, 32, 30)],
		puddles = [Vector4(482, 398, 26, 4), Vector4(300, 442, 18, 4), Vector4(690, 426, 20, 4)],
		drips = [Vector3(478, -8, 398), Vector3(305, -8, 442), Vector3(686, -8, 426)], drip_spread = 3.0,
		pipe = Rect2i(554, 40, 4, 166),
		door = {rect = Rect2i(701, 123, 129, 83), kind = &"roll", every = 26.0, at = 2.0},
		rust_from = [Rect2(397, 8, 160, 1), Rect2(227, 8, 110, 1), Rect2(607, 8, 110, 1)],
	},
	# The Shipyard halls' lamps as their light maps paint them: the ceiling tubes wash the back wall from just in
	# front of it and pool at its foot; the capital's lamps stand at its columns' feet and light them upward.
	# `yard` is the lamp's number in yard.json (its level follows the yard's flicker and tired lamp). Puddles lie
	# on the floors' own wet stains. Why: docs/why/RoomAtmos.md#shipyards
	&"yard_unclaimed": {
		foot = 207, tint = Color(0.70, 0.62, 0.50), mist = Color(0.40, 0.36, 0.30), steam = Color(0.70, 0.66, 0.60),
		ember = Color(1.0, 0.72, 0.38), spark = Color(1.0, 0.86, 0.56), own_sparks = true,
		lamps = [{p = Vector2(37, 22), yard = 0}, {p = Vector2(150, 22), yard = 1}, {p = Vector2(286, 22), yard = 2},
			{p = Vector2(382, 22), yard = 3}, {p = Vector2(721, 22), yard = 4},
			{p = Vector2(525, 73), yard = 5, w0 = 14.0, face = 12.0}, {p = Vector2(591, 73), yard = 6, w0 = 14.0, face = 12.0}],
		lamp = {d = 6, half = 26.0, soft = 8.0, w0 = 22.0, tilt = 6.0, col = Color(1.0, 0.93, 0.78), k = 0.9, air = 0.4,
			pool = 0.10, hot = 0.6, fall = 4.0, face = 18.0},
		puddles = [Vector4(112, 331, 16, 3), Vector4(397, 337, 14, 3), Vector4(740, 259, 16, 3), Vector4(72, 447, 16, 3)],
		drips = [Vector3(112, -8, 331), Vector3(397, -8, 337), Vector3(72, -8, 447)],
	},
	&"yard_outpost": {
		foot = 207, tint = Color(0.60, 0.64, 0.70), mist = Color(0.40, 0.44, 0.50), steam = Color(0.70, 0.74, 0.80),
		ember = Color(1.0, 0.72, 0.38), spark = Color(1.0, 0.86, 0.56), own_sparks = true,
		lamps = [{p = Vector2(3, 20), yard = 0}, {p = Vector2(77, 20), yard = 1}, {p = Vector2(138, 20), yard = 2},
			{p = Vector2(198, 20), yard = 3}, {p = Vector2(259, 20), yard = 4}, {p = Vector2(325, 20), yard = 5},
			{p = Vector2(398, 20), yard = 6}, {p = Vector2(468, 20), yard = 7}, {p = Vector2(560, 20), yard = 8},
			{p = Vector2(648, 20), yard = 9}, {p = Vector2(723, 20), yard = 10}],
		lamp = {d = 6, half = 24.0, soft = 8.0, w0 = 18.0, tilt = 6.0, col = Color(0.82, 0.9, 1.0), k = 1.0, air = 0.4,
			pool = 0.10, hot = 0.6, fall = 4.0, face = 16.0},
		puddles = [Vector4(97, 356, 18, 3), Vector4(70, 440, 14, 3), Vector4(395, 329, 12, 2), Vector4(605, 293, 10, 2)],
		drips = [Vector3(97, -8, 356), Vector3(70, -8, 440), Vector3(395, -8, 329)],
	},
	&"yard_settlement": {
		foot = 207, tint = Color(0.72, 0.64, 0.52), mist = Color(0.42, 0.37, 0.30), steam = Color(0.72, 0.68, 0.62),
		ember = Color(1.0, 0.72, 0.38), spark = Color(1.0, 0.86, 0.56), own_sparks = true,
		lamps = [{p = Vector2(119, 20), yard = 0}, {p = Vector2(256, 20), yard = 1}, {p = Vector2(374, 20), yard = 2},
			{p = Vector2(452, 20), yard = 3}, {p = Vector2(558, 20), yard = 4}, {p = Vector2(664, 20), yard = 5}],
		lamp = {d = 6, half = 26.0, soft = 8.0, w0 = 18.0, tilt = 6.0, col = Color(1.0, 0.85, 0.62), k = 1.0, air = 0.4,
			pool = 0.10, hot = 0.6, fall = 4.0, face = 16.0},
		puddles = [Vector4(95, 345, 18, 3), Vector4(70, 429, 14, 3), Vector4(395, 320, 12, 2), Vector4(605, 284, 10, 2)],
		drips = [Vector3(95, -8, 345), Vector3(70, -8, 429), Vector3(395, -8, 320)],
	},
	&"yard_city": {
		foot = 207, tint = Color(0.50, 0.56, 0.66), mist = Color(0.36, 0.40, 0.50), steam = Color(0.66, 0.70, 0.78),
		ember = Color(1.0, 0.72, 0.38), spark = Color(1.0, 0.86, 0.56), own_sparks = true,
		lamps = [{p = Vector2(100, 2), yard = 0}, {p = Vector2(256, 2), yard = 1}, {p = Vector2(411, 2), yard = 2},
			{p = Vector2(570, 2), yard = 3}, {p = Vector2(727, 2), yard = 4}],
		lamp = {d = 6, half = 28.0, soft = 8.0, w0 = 26.0, tilt = 6.0, col = Color(1.0, 0.93, 0.82), k = 1.0, air = 0.4,
			pool = 0.10, hot = 0.6, fall = 4.0, face = 22.0},
	},
	&"yard_capital": {
		foot = 207, tint = Color(0.56, 0.56, 0.54), mist = Color(0.38, 0.38, 0.40), steam = Color(0.70, 0.70, 0.72),
		ember = Color(1.0, 0.72, 0.38), spark = Color(1.0, 0.86, 0.56), own_sparks = true,
		lamps = [{p = Vector2(16, 182), yard = 0}, {p = Vector2(111, 182), yard = 1}, {p = Vector2(199, 182), yard = 2},
			{p = Vector2(282, 182), yard = 3}, {p = Vector2(377, 182), yard = 4}, {p = Vector2(495, 182), yard = 5},
			{p = Vector2(623, 182), yard = 6}, {p = Vector2(742, 182), yard = 7}],
		lamp = {up = true, top = 0.0, d = 4, half = 14.0, soft = 4.0, w0 = 3.0, col = Color(0.86, 0.92, 1.0), k = 1.0,
			air = 0.4, pool = 0.0, hot = 0.6, fall = 2.0, face = 3.0},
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
