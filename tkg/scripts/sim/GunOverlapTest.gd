extends Node

## Which guns can overlap on a hull, as a report (Jon, Nov 17: "Overlap is fine"): every hull whose mounts say their side (`HullData.gun_sides`),
## at the grade with the most weapon mounts, every pair of its weapon mounts, every pair of weapons
## (any gun goes on any mount, Jon's ruling B), drawn boxes as `MountPoints.part_rect` gives them at 1x.
## `-- sheet=GunOverlapTest` (headless). Why: docs/why/Database.md#on-ship-guns

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	var guns: Array[ModuleData] = []
	for id: StringName in DB.modules:
		var m := DB.modules[id] as ModuleData
		if m.slot == ModuleData.Slot.WEAPON:
			guns.append(m)
	var hulls := 0
	var pairs := 0
	var seen := {}
	var per := {}   # hull key -> "i×j" -> overlapping gun pairs, so the report says which mounts clash
	for fr: HullData in DB.hull_frames:
		var hull := DB.at_tier(fr, HullData.TIER_NAMES.size() - 1)
		var key := DB.hull_art_key(hull.weight, hull.tier, hull.manufacturer)
		if hull.gun_sides.is_empty() or seen.has(key):
			continue
		seen[key] = true
		hulls += 1
		var mp := MountPoints.new()
		mp.ship = hull
		var pts := hull.mounts_along(ModuleData.Slot.WEAPON, hull.slots_for(ModuleData.Slot.WEAPON))
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				for a in guns:
					for b in guns:
						pairs += 1
						var ra := _box(mp, a, i, pts[i])
						var rb := _box(mp, b, j, pts[j])
						if ra.intersects(rb):
							var pk := "%s mounts %d and %d" % [key, i + 1, j + 1]
							per[pk] = int(per.get(pk, 0)) + 1
		mp.free()
	print("  %d hulls, %d weapons, %d pairs of guns on pairs of mounts" % [hulls, guns.size(), pairs])
	for pk: String in per:
		print("  clash: %s (%d of %d gun pairs)" % [pk, per[pk], guns.size() * guns.size()])
	# Every gun with an on-ship picture has one for both sides: one side only would stand
	# on the other side's mounts as its hold icon (the KH-500 and Widowmanufacturer on top, Nov 17).
	var one_sided: Array[String] = []
	for id: StringName in ShipGun.ids():
		if ShipGun.of(id, &"top") == null or ShipGun.of(id, &"belly") == null:
			one_sided.append(String(id))
	h._ok("every on-ship gun has a top and a belly picture (missing: %s)" % ", ".join(one_sided),
		one_sided.is_empty() and not ShipGun.ids().is_empty())
	h._ok("there is a hull with on-ship guns to check", hulls > 0 and pairs > 0)
	_manufacturers()
	_sharp()
	# (overlap is allowed, Jon Nov 17: the clashes above are a report, not a failure)
	h.verdict("gunoverlaptest")
	get_tree().quit(h.code())


## The box `m` is drawn in on mount `i` (a copy, so the catalogue's part is never moved).
func _box(mp: MountPoints, m: ModuleData, i: int, at: Vector2) -> Rect2:
	var c := m.duplicate() as ModuleData
	c.mount = i
	return mp.part_rect(c, ModuleData.Slot.WEAPON, at, 1.0)


## The yard guns drawn in each manufacturer's colours: both sides, the plain gun's canvas and anchor,
## a different picture, and only unbranded guns on that manufacturer's hull. Why: docs/why/ShipGun.md#manufacturer-drawn-yard-guns
func _manufacturers() -> void:
	var bad: Array[String] = []
	for manufacturer: StringName in [&"graevor", &"pyrath", &"orvaken"]:
		for id: StringName in [&"beam", &"slug", &"torch"]:
			for side: StringName in [&"top", &"belly"]:
				var p := ShipGun.of(id, side)
				var g := ShipGun.of(id, side, manufacturer)
				if p == null or g == null or g.tex == p.tex or g.size() != p.size() or g.anchor != p.anchor:
					bad.append("%s %s %s" % [manufacturer, id, side])
	h._ok("Graevor, Pyrath and Orvaken draw each yard gun on both sides, on the plain canvas and anchor (wrong: %s)"
		% ", ".join(bad), bad.is_empty())
	h._ok("a branded gun ignores the manufacturer", ShipGun.of(&"kh20", &"top", &"pyrath").tex == ShipGun.of(&"kh20", &"top").tex)
	h._ok("a manufacturer with no copies falls back to the plain gun",
		ShipGun.of(&"beam", &"top", &"rasken").tex == ShipGun.of(&"beam", &"top").tex)
	# gun_for: the hull's manufacturer for an unbranded weapon only
	var mp := MountPoints.new()
	for fr: HullData in DB.hull_frames:
		var hull := DB.at_tier(fr, HullData.TIER_NAMES.size() - 1)
		if hull.manufacturer == &"pyrath" and not hull.gun_sides.is_empty():
			mp.ship = hull
			break
	h._ok("there is a Pyrath hull with on-ship guns", mp.ship != null)
	if mp.ship != null:
		var side: StringName = mp.ship.gun_sides[0]
		var beam := (DB.modules[&"beam"] as ModuleData).duplicate() as ModuleData
		var kh20 := (DB.modules[&"kh20"] as ModuleData).duplicate() as ModuleData
		beam.mount = 0
		kh20.mount = 0
		var gb := mp.gun_for(beam, ModuleData.Slot.WEAPON)
		var gk := mp.gun_for(kh20, ModuleData.Slot.WEAPON)
		h._ok("on a Pyrath hull the Mining Laser is Pyrath's drawing",
			gb != null and gb.tex == ShipGun.of(&"beam", side, &"pyrath").tex and gb.tex != ShipGun.of(&"beam", side).tex)
		h._ok("on a Pyrath hull the KH-20 keeps Graevor's own picture", gk != null and gk.tex == ShipGun.of(&"kh20", side).tex)
	mp.free()
	_drawn_parts()
	_seated()


## Every part of a manufacturer whose parts are drawn has its own pictures, none the placeholder:
## the 20 px sprite, the hold picture, and for a weapon an on-ship picture on both sides; and on
## its own hull a Orvaken gun is its own drawing, a yard gun Orvaken's copy. Why: docs/why/ShipGun.md#orvaken-parts
func _drawn_parts() -> void:
	var bad: Array[String] = []
	for id: StringName in DB.modules:
		var m := DB.modules[id] as ModuleData
		if not m.manufacturer in [&"graevor", &"pyrath", &"orvaken"]:
			continue
		var miss: Array[String] = []
		if m.sprite == null:
			miss.append("sprite")
		if m.hold_sprite == null:
			miss.append("hold")
		if m.slot == ModuleData.Slot.WEAPON:
			for side: StringName in [&"top", &"belly"]:
				if ShipGun.of(id, side) == null:
					miss.append(String(side))
		if not miss.is_empty():
			bad.append("%s (%s)" % [id, "/".join(miss)])
	h._ok("every Graevor, Pyrath and Orvaken part has its pictures (missing: %s)" % ", ".join(bad), bad.is_empty())
	var mp := MountPoints.new()
	var ok := 0
	var seen := 0
	for fr: HullData in DB.hull_frames:
		var hull := DB.at_tier(fr, HullData.TIER_NAMES.size() - 1)
		if hull.manufacturer != &"orvaken" or hull.gun_sides.is_empty():
			continue
		seen += 1
		mp.ship = hull
		var side: StringName = hull.gun_sides[0]
		var own := (DB.modules[&"breaker"] as ModuleData).duplicate() as ModuleData
		var yard := (DB.modules[&"beam"] as ModuleData).duplicate() as ModuleData
		own.mount = 0
		yard.mount = 0
		var go := mp.gun_for(own, ModuleData.Slot.WEAPON)
		var gy := mp.gun_for(yard, ModuleData.Slot.WEAPON)
		if go != null and go.tex == ShipGun.of(&"breaker", side).tex and gy != null 				and gy.tex == ShipGun.of(&"beam", side, &"orvaken").tex and gy.tex != ShipGun.of(&"beam", side).tex:
			ok += 1
	mp.free()
	h._ok("on Orvaken's %d hulls the Breaker Cannon is its own drawing, the Mining Laser Orvaken's copy (%d right)"
		% [seen, ok], seen == 3 and ok == seen)


## The guns drawn as they were made, not redrawn (`art/tools/ship_guns_hi.py`'s "drawing").
const DRAWINGS: Array[StringName] = [&"breakertorch", &"emberlance", &"heliostat", &"overpressure", &"plasma", &"pry", &"ventcan"]


## The sharp pictures: every installed gun side and every manufacturer's copy has one; a redrawn gun's is
## exactly twice its ship picture, anchor too, a drawing's within 6%; a copy's matches the plain gun's;
## and `MountPoints` draws them only at an even scale of 2 or more. Why: docs/why/ShipGun.md#sharp-guns
func _sharp() -> void:
	var bad: Array[String] = []
	for id: StringName in ShipGun.ids():
		for side: StringName in [&"top", &"belly"]:
			var g := ShipGun.of(id, side)
			var why := _sharp_wrong(g, id in DRAWINGS)
			if why != "":
				bad.append("%s %s: %s" % [id, side, why])
			for manufacturer: StringName in ([&"graevor", &"pyrath", &"orvaken"] if id in [&"beam", &"slug", &"torch"] else []):
				var c := ShipGun.of(id, side, manufacturer)
				if c == null or c.hi == null or g == null or c.hi == g.hi or c.hi.get_size() != g.hi.get_size() or c.hi_anchor != g.hi_anchor:
					bad.append("%s %s %s: no copy on the plain gun's sharp canvas and anchor" % [manufacturer, id, side])
	h._ok("every gun side and manufacturer copy has its sharp picture, 2x its ship picture (wrong: %s)" % "; ".join(bad),
		bad.is_empty() and not ShipGun.ids().is_empty())
	var kh := ShipGun.of(&"kh20", &"top")
	var picks: Array[String] = []
	for k: float in [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]:
		picks.append("%s:%s" % [k, "hi" if MountPoints.gun_picture(kh, k) == kh.hi else "tex"])
	h._ok("the sharp picture is drawn at 2x and 4x only (%s)" % ", ".join(picks),
		", ".join(picks) == "0.5:tex, 1.0:tex, 1.5:tex, 2.0:hi, 3.0:tex, 4.0:hi")
	var mp := MountPoints.new()
	for fr: HullData in DB.hull_frames:
		var hull := DB.at_tier(fr, HullData.TIER_NAMES.size() - 1)
		if hull.manufacturer == &"graevor" and not hull.gun_sides.is_empty():
			mp.ship = hull
			break
	var m := (DB.modules[&"kh20"] as ModuleData).duplicate() as ModuleData
	m.mount = 0
	var g := mp.gun_for(m, ModuleData.Slot.WEAPON)
	var at := Vector2(100, 80)
	h._ok("a redrawn gun's box at 2x is its 1x box doubled, and 1x is the ship picture's",
		g != null and g.hi != null and mp.part_rect(m, ModuleData.Slot.WEAPON, at, 2.0) == Rect2(at - g.anchor * 2.0, g.size() * 2.0)
		and mp.part_rect(m, ModuleData.Slot.WEAPON, at, 1.0) == Rect2(at - g.anchor, g.size()))
	mp.free()


## What is wrong with gun `g`'s sharp picture, or "": exactly twice its ship picture and anchor, or
## for a `drawing` within 0.94 to 1.06 of twice, its anchor within as much of its size.
func _sharp_wrong(g: ShipGun, drawing: bool) -> String:
	if g == null or g.hi == null:
		return "no sharp picture"
	var hs := Vector2(g.hi.get_size())
	var want := g.size() * 2.0
	if not drawing:
		return "" if hs == want and g.hi_anchor == g.anchor * 2.0 else "%s at %s, not %s at %s" % [hs, g.hi_anchor, want, g.anchor * 2.0]
	var f := hs / want
	var off := (g.hi_anchor - g.anchor * 2.0).abs() / want
	if f.x < 0.94 or f.x > 1.06 or f.y < 0.94 or f.y > 1.06 or off.x > 0.06 or off.y > 0.06:
		return "%s is %s of 2x, anchor %s off" % [hs, f, off]
	return ""


## The gun each manufacturer launches with, on the mount the launch fills first (the foremost one the
## lowest grade opens): nothing past its contact row over air, its foot at the mount within a row of the
## hull (a barrel may reach past it), as the yard's posts sit on solid hull. Why: docs/why/ShipGun.md#orvaken-parts
func _seated() -> void:
	var bad: Array[String] = []
	var seen := 0
	for fr: HullData in DB.hull_frames:
		var hull := DB.at_tier(fr, 0)
		var gid: StringName = DB.STARTER_WEAPON.get(hull.manufacturer, &"")
		var n := hull.slots_for(ModuleData.Slot.WEAPON)
		if gid == &"" or hull.gun_sides.is_empty() or n == 0:
			continue
		var key := DB.hull_art_key(hull.weight, 0, hull.manufacturer)
		var path := "res://art/sprites/hulls/%s/%s.png" % [DB.hull_art_dir(hull.manufacturer),
			DB.hull_art_name(hull.weight, 0, hull.manufacturer)]
		if not ResourceLoader.exists(path):
			continue
		var pts := hull.mounts_along(ModuleData.Slot.WEAPON, n)
		var front := 0
		for i in n:
			if pts[i].x > pts[front].x:
				front = i
		var side: StringName = hull.gun_sides[front]
		var g := ShipGun.of(gid, side)
		if g == null:
			continue
		seen += 1
		var miss := _air_under(g, side, pts[front], (load(path) as Texture2D).get_image())
		var line := "%s: %s on mount %d (%s) %s" % [key, gid, front + 1, side, miss if miss != "" else "seated"]
		if miss != "":
			bad.append(line)
	h._ok("every launch gun rests on solid hull (%d checked; %s)" % [seen, "; ".join(bad)], seen > 0 and bad.is_empty())


## What hangs over air when `g` stands on mount `at` of hull picture `img`: "" when nothing does.
func _air_under(g: ShipGun, side: StringName, at: Vector2, img: Image) -> String:
	var gi := g.tex.get_image()
	var ax := int(g.anchor.x)
	var ay := int(g.anchor.y)
	var foot := ay - 1 if side == &"top" else ay
	var air := 0
	var gap := 0
	for gy in gi.get_height():
		for gx in gi.get_width():
			if gi.get_pixel(gx, gy).a < 0.5:
				continue
			var hx := int(at.x) - ax + gx
			var hy := int(at.y) - ay + gy
			if (gy >= ay if side == &"top" else gy < ay) and not _solid(img, hx, hy):
				air += 1
			if gy == foot and absi(gx - ax) <= 1:
				gap = maxi(gap, _rows_to_hull(img, hx, int(at.y), side))
	if air == 0 and gap <= 1:
		return ""
	return "%d px past its contact row over air, foot %d rows off the hull" % [air, gap]


func _solid(img: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a >= 0.5


## Rows of air between a foot at row `row` (a top gun's contact row, a belly gun's) and the hull.
func _rows_to_hull(img: Image, x: int, row: int, side: StringName) -> int:
	for d in 99:
		var y := row + d if side == &"top" else row - 1 - d
		if y < 0 or y >= img.get_height():
			return 99
		if _solid(img, x, y):
			return d
	return 99
