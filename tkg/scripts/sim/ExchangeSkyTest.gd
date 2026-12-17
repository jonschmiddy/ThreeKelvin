extends Node

## The Exchange's sky at the passing ships' scale (Jon, Dec 12: "way lower res than the ships that
## pass"): at every level, for `systems=N` stations, through the room's own `_ensure_sky`, the world
## is drawn one room pixel a pixel, stands where the coarse world stood, covers its whole hole and
## averages back to the coarse world; then each render style's window. `-- sheet=ExchangeSkyTest`.
## Why: docs/why/ExchangeScene.md#sky-scale

## Mean difference a channel between the fine world averaged back down and the coarse one: the
## same world measured 0.026 to 0.063 over 200 skies (Dec 12), another system's 0.143 and up.
const SAME_WORLD := 0.09

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


## Mean |fine block averaged - coarse pixel| a channel, alpha-weighted, over the coarse pixels the
## fine picture covers whole; and how many there were.
static func block_diff(coarse: SpaceBackdrop, fine: SpaceBackdrop) -> Vector2:
	var ci := coarse._body.get_image()
	var fi := fine._body.get_image()
	var s := coarse._body_px
	var ox := int(fine._body_off.x)
	var oy := int(fine._body_off.y)
	var sum := 0.0
	var count := 0
	for cy in ci.get_height():
		var y0 := cy * s - oy
		if y0 < 0 or y0 + s > fi.get_height():
			continue
		for cx in ci.get_width():
			var x0 := cx * s - ox
			if x0 < 0 or x0 + s > fi.get_width():
				continue
			var acc := Color(0, 0, 0, 0)
			for j in s:
				for i in s:
					var c := fi.get_pixel(x0 + i, y0 + j)
					acc += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			acc /= float(s * s)
			var k := ci.get_pixel(cx, cy)
			if acc.a == 0.0 and k.a == 0.0:
				continue
			sum += (absf(acc.r - k.r * k.a) + absf(acc.g - k.g * k.a) + absf(acc.b - k.b * k.a) + absf(acc.a - k.a)) / 4.0
			count += 1
	return Vector2(sum / maxf(1.0, float(count)), float(count))


## Every span of every opening's hole, in room pixels, read here apart from the room's own sum.
static func hole_spans(room: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for o: Dictionary in room.get("openings", []):
		for run: Array in o.get("runs", []):
			out.append(Rect2(float(o.x) + float(run[1]), float(o.y) + float(run[0]), float(run[2]), 1.0))
	return out


## The sky as the sector screen bakes it, no window given: the coarse world to measure against.
func _coarse(n: MapGen.MapNode, frame: Rect2) -> SpaceBackdrop:
	var sky := SpaceBackdrop.new()
	sky.size = ShopScene.PANEL
	sky.frame_in = frame
	sky.setup(n)
	return sky


func _level(dev: int, systems: int, times: Array[Vector2]) -> void:
	var lv := ShopScene.level_name(dev)
	var bad := {"scale": [], "place": [], "hole": [], "world": [], "coarse": []}
	var worst := 0.0
	for i in systems:
		var n: MapGen.MapNode = Run.map[i]
		var was := [n.type, n.development]
		n.type = MapGen.NodeType.STATION
		n.development = dev
		var ex := ExchangeScene.new()
		ex.room = ExchangeScene.exchange_room_for(dev, i)
		ex.sky_node = n
		var t0 := Time.get_ticks_usec()
		ex._ensure_sky()
		var t1 := Time.get_ticks_usec()
		var sky := ex._sky
		var ref := _coarse(n, sky.frame_in)
		times.append(Vector2(float(t1 - t0), float(Time.get_ticks_usec() - t1)))
		# The sky's view pixels are the room's, and its world's pixels are one of them each.
		if sky._body == null or sky._body_k != 1 or sky.size != ShopScene.PANEL \
				or ex._sky_vp.size != Vector2i(ShopScene.PANEL):
			bad.scale.append(i)
		var at := sky._body_origin(sky._body_box)
		if at != ref._body_origin(ref._body_box) or sky._body_box != ref._body_box \
				or sky._disc_r != ref._disc_r or sky._disc_top != ref._disc_top:
			bad.place.append(i)
		var drawn := Rect2(at + sky._body_off, Vector2(sky._body.get_size()) if sky._body != null else Vector2.ZERO)
		var box := Rect2(at, sky._body_box)
		for span in hole_spans(ex.room):
			var want := span.intersection(box)
			if want.has_area() and not (sky.bake_in.encloses(span) and drawn.encloses(want)):
				bad.hole.append(i)
				break
		if sky._body != null and ref._body != null:
			var d := block_diff(ref, sky)
			worst = maxf(worst, d.x)
			if d.x >= SAME_WORLD or d.y < 100.0:
				bad.world.append("%d (%.3f over %d)" % [i, d.x, int(d.y)])
		if ref._body_k != ref._body_px or ref._body_k < 2 or ref._body_off != Vector2.ZERO:
			bad.coarse.append(i)
		ref.free()
		ex.free()
		n.type = was[0]
		n.development = was[1]
	h._ok("%s: every world drawn one room pixel a pixel, as the ships are (off: %s)" % [lv, bad.scale],
		bad.scale.is_empty())
	h._ok("%s: every world stands where the coarse one stood, its disc the same (off: %s)" % [lv, bad.place],
		bad.place.is_empty())
	h._ok("%s: every pixel of the hole a world covers is baked (short: %s)" % [lv, bad.hole], bad.hole.is_empty())
	h._ok("%s: every world averages back to the coarse one, worst %.3f under %.2f (off: %s)" % [lv, worst,
		SAME_WORLD, bad.world], bad.world.is_empty())
	h._ok("%s: with no window given the sky keeps its coarse bake (off: %s)" % [lv, bad.coarse], bad.coarse.is_empty())


## The window in each render style, as Settings changes it while docked: SIMPLIFIED the sky alone
## as before; PAINTED and RADIANT their pass under it at the room's size; the world baked again only
## into or out of RADIANT, in its light. Why: docs/why/ExchangeScene.md#style
func _styles(systems: int) -> void:
	var was: StringName = DisplaySettings.render_style
	var bad := {"simplified": [], "painted": [], "radiant": [], "rebake": [], "drawn": []}
	for i in systems:
		var n: MapGen.MapNode = Run.map[i]
		var keep := [n.type, n.development]
		n.type = MapGen.NodeType.STATION
		n.development = MapGen.Development.CITY
		DisplaySettings.render_style = &"simplified"
		var ex := ExchangeScene.new()
		ex.room = ExchangeScene.exchange_room_for(n.development, i)
		ex.sky_node = n
		ex._ensure_sky()
		var sky := ex._sky
		var body := sky._body
		var vp := ex._sky_vp
		var panel := Vector2i(ShopScene.PANEL)
		for st: StringName in [&"simplified", &"painted", &"radiant", &"painted", &"simplified"]:
			DisplaySettings.render_style = st
			Sig.render_style_changed.emit()
			var p: Variant = ex._sky_pass
			var nodes: Array[Node] = p.nodes if p != null else []
			var vps: Array[SubViewport] = p.vps if p != null else []
			var lit := st == &"radiant"
			var anew := ex._sky != sky
			if anew != (sky.radiant_light != lit) or ex._sky.radiant_light != lit or ex._sky.baking() \
					or (not anew and sky._body != body):
				bad.rebake.append("%d %s" % [i, st])
			sky = ex._sky
			body = sky._body
			if vp.render_target_update_mode != SubViewport.UPDATE_ONCE or vps.any(
					func(v: SubViewport) -> bool: return v.render_target_update_mode != SubViewport.UPDATE_ONCE):
				bad.drawn.append("%d %s" % [i, st])
			# (a sky made again leaves the old one queued for freeing, gone at the frame's end)
			var kids := vp.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
			match st:
				&"simplified":
					if kids.size() != 1 or kids[0] != sky or sky.layer != SpaceBackdrop.Layer.ALL or not nodes.is_empty():
						bad.simplified.append(i)
				&"painted":
					var tvp: SubViewport = nodes[0] if nodes.size() == 2 else null
					var sm: ShaderMaterial = null
					if tvp != null and tvp.get_child_count() == 2:
						sm = (tvp.get_child(1) as ColorRect).material as ShaderMaterial
					if sm == null or kids.back() != sky or sky.layer != SpaceBackdrop.Layer.FRONT or vps.size() != 2 \
							or vps.any(func(v: SubViewport) -> bool: return v.size != panel) \
							or sm.get_shader_parameter("blocks") != Vector2(panel) or not sm.get_shader_parameter("reset") \
							or (vps[0].get_child(0) as SpaceBackdrop).layer != SpaceBackdrop.Layer.SKY:
						bad.painted.append(i)
				&"radiant":
					var back: SpaceBackdrop = nodes[0] if nodes.size() == 3 else null
					var rm: ShaderMaterial = (nodes[2] as ColorRect).material as ShaderMaterial if back != null else null
					var vc := RenderingServer.get_default_clear_color()
					if rm == null or kids.back() != sky or sky.layer != SpaceBackdrop.Layer.FRONT \
							or back.layer != SpaceBackdrop.Layer.SKY or back._body != null or back._job != null \
							or rm.get_shader_parameter("mid") != sky.bake_in.get_center() \
							or rm.get_shader_parameter("void_c") != Vector3(vc.r, vc.g, vc.b):
						bad.radiant.append(i)
		ex.free()
		n.type = keep[0]
		n.development = keep[1]
	DisplaySettings.render_style = was
	h._ok("styles: SIMPLIFIED's window is the sky alone, drawing all of it (off: %s)" % [bad.simplified],
		bad.simplified.is_empty())
	h._ok("styles: PAINTED's band memory and paint under the world, a block a room pixel (off: %s)" % [bad.painted],
		bad.painted.is_empty())
	h._ok("styles: RADIANT's one light under the world, its middle the window's (off: %s)" % [bad.radiant],
		bad.radiant.is_empty())
	h._ok("styles: only a change into or out of RADIANT bakes the world again, in its light (off: %s)" % [
		bad.rebake], bad.rebake.is_empty())
	h._ok("styles: a style change draws the window and its pass once more (off: %s)" % [bad.drawn],
		bad.drawn.is_empty())


## Ahead, PAINTED's pass is a step of its own once the bake is in (its viewports cost 3 to 9 ms to
## make), and the window is drawn in that step. Why: docs/why/ExchangeScene.md#style
func _ahead(n: MapGen.MapNode) -> void:
	var was: StringName = DisplaySettings.render_style
	var keep := [n.type, n.development]
	n.type = MapGen.NodeType.STATION
	n.development = MapGen.Development.CITY
	DisplaySettings.render_style = &"painted"
	var ex := ExchangeScene.new()
	ex.room = ExchangeScene.exchange_room_for(n.development, 0)
	ex.sky_node = n
	var first := ""
	var styled := ""
	var steps := 0
	while steps < 2000 and styled == "":
		var baked := ex._sky != null and not ex._sky.baking()
		if not ex.load_plate_ahead(Time.get_ticks_usec() + RoomsAhead.STEP_US):
			break
		steps += 1
		if steps == 1:
			first = "sky %s pass %s" % [ex._sky != null, ex._sky_pass != null]
		if ex._sky_pass != null:
			var p: Variant = ex._sky_pass
			styled = "baked before %s, nodes %d, drawn %s" % [baked, p.nodes.size(),
				ex._sky_vp.render_target_update_mode == SubViewport.UPDATE_ONCE and (p.vps as Array).all(
					func(v: SubViewport) -> bool: return v.render_target_update_mode == SubViewport.UPDATE_ONCE)]
	ex.free()
	n.type = keep[0]
	n.development = keep[1]
	DisplaySettings.render_style = was
	h._ok("ahead: the step that begins the sky makes no pass (%s)" % first, first == "sky true pass false")
	h._ok("ahead: PAINTED's pass is its own step after the bake, and draws the window (%s, step %d)" % [
		styled, steps], styled == "baked before true, nodes 2, drawn true")


## RADIANT's window lights its world, never moves it: baked with `radiant_light`, the same box, disc
## and picture as the other styles', its colours changed. Why: docs/why/SpaceBackdrop.md#radiant-light
func _lit_world(systems: int) -> void:
	var bad := {"shape": [], "same": []}
	var lit := 0
	for i in systems:
		var n: MapGen.MapNode = Run.map[i]
		var keep := [n.type, n.development]
		n.type = MapGen.NodeType.STATION
		n.development = MapGen.Development.CITY
		var ex := ExchangeScene.new()
		ex.room = ExchangeScene.exchange_room_for(n.development, i)
		var pair: Array[SpaceBackdrop] = []
		for on in [false, true]:
			var sky := SpaceBackdrop.new()
			sky.radiant_light = on
			sky.size = ShopScene.PANEL
			sky.bake_in = ex._sky_seen()
			sky.setup(n)
			sky.finish_bake()
			pair.append(sky)
		var a := pair[0]
		var b := pair[1]
		if a._body == null or b._body == null:
			if a._body != b._body:
				bad.shape.append(i)
		else:
			var ia := a._body.get_image()
			var ib := b._body.get_image()
			var cover := ia.get_size() == ib.get_size() and a._body_off == b._body_off \
				and a._disc_r == b._disc_r and a._disc_top == b._disc_top
			# (only the sphere is lit: a window that shows the rings alone keeps their colours)
			var k := float(a._body_px)
			var rr := a._disc_r / k
			var c := Vector2((a._body_box.x / k - 1.0) * 0.5, a._disc_top / k + rr)
			var differ := 0
			var sphere := 0
			for y in (ia.get_height() if cover else 0):
				for x in ia.get_width():
					var d := (a._body_off + Vector2(x, y) - Vector2.ONE * (k - 1.0) * 0.5) / k - c
					if d.length() < rr - 1.0:
						sphere += 1
						if ia.get_pixel(x, y) != ib.get_pixel(x, y):
							differ += 1
			if not cover:
				bad.shape.append(i)
			lit += 1 if sphere > 0 else 0
			if sphere > 0 and differ * 4 < sphere:
				bad.same.append("%d (%d of %d)" % [i, differ, sphere])
		for sky in pair:
			sky.free()
		ex.free()
		n.type = keep[0]
		n.development = keep[1]
	h._ok("radiant: the lit world stands in the same box and disc as the others' (off: %s)" % [bad.shape],
		bad.shape.is_empty())
	h._ok("radiant: most of the lit sphere's pixels are its own light's, %d of %d windows with a sphere (unchanged: %s)" % [
		lit, systems, bad.same], bad.same.is_empty() and lit > 0)


## A station in each kind of cloud gets its gas (`WindowSky._cloud`) in RADIANT and PAINTED, never in
## SIMPLIFIED; one outside gets none. Why: docs/why/ExchangeScene.md#painted-cloud
func _gas() -> void:
	var inside: Array[MapGen.MapNode] = []
	var kinds: Array[int] = []
	for n: MapGen.MapNode in Run.map:
		var f: Variant = NebulaField.at(n.gal) if n.in_nebula else null
		if f != null and not (f.kind in kinds):
			kinds.append(f.kind)
			inside.append(n)
	var bad: Array[String] = []
	for n: MapGen.MapNode in inside + [Run.map[0]]:
		var keep := [n.type, n.development]
		n.type = MapGen.NodeType.STATION
		n.development = MapGen.Development.SETTLEMENT
		var want: int = NebulaField.at(n.gal).kind if n in inside else -1
		for st: StringName in [&"simplified", &"painted", &"radiant"]:
			DisplaySettings.render_style = st
			var ex := ExchangeScene.new()
			ex.room = ExchangeScene.exchange_room_for(n.development, n.index)
			ex.sky_node = n
			ex._ensure_sky()
			var gas: Array[int] = []
			var off: Array[String] = []
			for c in ex._sky_vp.find_children("*", "ColorRect", true, false):
				var m := (c as ColorRect).material as ShaderMaterial
				if m == null or m.shader != LocalSky.NEB_SKY:
					continue
				gas.append(int(m.get_shader_parameter("kind")))
				var p := c.get_parent()
				if st == &"radiant" and (p != ex._sky_vp or not m.get_shader_parameter("radiant")):
					off.append("not RADIANT's window")
				# (PAINTED's: filled by `paint_cloud`, in the far picture over the stars)
				if st == &"painted" and (p != ex._sky_pass.vps[0] or c.get_index() < ex._sky_pass.vps[0].find_children("*", "SpaceBackdrop", false, false)[0].get_index()
						or not m.get_shader_parameter("painted") or not m.get_shader_parameter("blk_flow")
						or m.get_shader_parameter("radiant") or m.get_shader_parameter("p_pal") == null):
					off.append("not PAINTED's far picture")
			var ok := gas == ([want] if st != &"simplified" and want >= 0 else []) and off.is_empty()
			if not ok:
				bad.append("%d %s: %s %s" % [n.index, st, gas, off])
			ex.free()
		n.type = keep[0]
		n.development = keep[1]
	h._ok("gas: a station in each kind of cloud (systems %s, kinds %s) gets its gas in RADIANT and PAINTED, never SIMPLIFIED; one outside, none (off: %s)" % [
		inside.map(func(x: MapGen.MapNode) -> int: return x.index), kinds, bad], inside.size() >= 3 and bad.is_empty())


## No dust over the window's world, and nowhere else left out: every pixel of the view inside the
## world's disc, past the frame and counter, leaves out its mote; no other pixel does, at every level.
## Why: docs/why/ExchangeScene.md#dust
func _dust(systems: int) -> void:
	var bad := {"shown": [], "hidden": [], "mask": []}
	var discs := 0
	var fronts := 0
	for dev in [0, 1, 2, 3, 4]:
		for i in systems:
			var n: MapGen.MapNode = Run.map[i]
			var keep := [n.type, n.development]
			n.type = MapGen.NodeType.STATION
			n.development = dev
			var ex := ExchangeScene.new()
			ex.room = ExchangeScene.exchange_room_for(dev, i)
			ex.sky_node = n
			ex.hold_size = ExchangeScene.VIEW_SIZES[i % 3]
			ex._load_view_mask()
			ex._ensure_sky()
			var sky := ex._sky
			var img := sky._body_img
			var mask := ex._view_img
			var k := i % 3
			if mask == null:
				bad.mask.append("%d/%d" % [dev, i])
			elif img != null:
				var o := sky._body_origin(sky._body_box)
				var at := o + sky._body_off
				# (the sphere's middle in view pixels: `_lit_world`'s, a fine pixel a view pixel)
				var c := o + Vector2((sky._body_box.x - 1.0) * 0.5, sky._disc_top + sky._disc_r + (sky._body_px - 1) * 0.5)
				var box := Rect2(at, Vector2(img.get_size())).grow(4.0).intersection(Rect2(Vector2.ZERO, ShopScene.PANEL))
				var shown := 0
				var hidden := 0
				var inside := 0
				var front := 0
				for y in range(int(box.position.y), int(box.end.y)):
					for x in range(int(box.position.x), int(box.end.x)):
						var p := Vector2(x, y)
						var q := Vector2i(p - at)
						var world := q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() \
							and img.get_pixelv(q).a > 0.0
						var hid := ex._mote_hidden(p)
						var view: bool = mask.get_pixel(x, y)[k] > 0.5
						if p.distance_to(c) < sky._disc_r - 1.0:
							inside += 1 if view else 0
							shown += 1 if view and not hid else 0
							front += 1 if not view and _glass(ex, p) else 0
						if hid and not (world and view):
							hidden += 1
				discs += 1 if inside > 0 else 0
				fronts += 1 if front > 0 else 0
				if shown > 0:
					bad.shown.append("%d/%d (%d of %d)" % [dev, i, shown, inside])
				if hidden > 0:
					bad.hidden.append("%d/%d (%d)" % [dev, i, hidden])
			ex.free()
			n.type = keep[0]
			n.development = keep[1]
	h._ok("dust: every Exchange room carries its view mask (missing: %s)" % [bad.mask], bad.mask.is_empty())
	h._ok("dust: no mote on the world's disc through the glass, %d windows with one (shown: %s)" % [discs, bad.shown],
		bad.shown.is_empty() and discs > 0)
	h._ok("dust: no mote left out off the world, off the glass or on what stands in front of it, %d windows with something there (left out: %s)" % [fronts, bad.hidden],
		bad.hidden.is_empty() and fronts > 0)


## Whether room pixel `p` is in an opening's hole, whatever stands in front of it.
func _glass(ex: ExchangeScene, p: Vector2) -> bool:
	for o in ex.room.get("openings", []):
		var d: Dictionary = o
		var r := Rect2(float(d.x), float(d.y), float(d.w), float(d.h))
		if not r.has_point(p):
			continue
		if String(d.type) != "open":
			return true
		var runs: Array = d.runs if d.has("runs") else StationRoom._hole_runs(StringName(d.skin))
		for run in runs:
			var rx := float(run[1])
			var ry := float(run[0])
			if bool(d.get("fx", false)):
				rx = r.size.x - rx - float(run[2])
			if bool(d.get("fy", false)):
				ry = r.size.y - ry - 1.0
			if int(p.y - r.position.y) == int(ry) and p.x - r.position.x >= rx and p.x - r.position.x < rx + float(run[2]):
				return true
	return false


func _run() -> void:
	h.seed_run(7)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var systems := int(Harness.arg("systems", "8"))
	var times: Array[Vector2] = []
	for dev in [0, 1, 2, 3, 4]:
		_level(dev, systems, times)
	_styles(mini(systems, 4))
	_ahead(Run.map[0])
	_lit_world(mini(systems, 8))
	var was: StringName = DisplaySettings.render_style
	_gas()
	DisplaySettings.render_style = was
	_dust(mini(systems, 8))
	# Wall time, printed and not asserted: the bake rides ahead in slices (`RoomsAhead`).
	var fine: Array = times.map(func(v: Vector2) -> float: return v.x / 1000.0)
	var coarse: Array = times.map(func(v: Vector2) -> float: return v.y / 1000.0)
	fine.sort()
	coarse.sort()
	print("  bake ms over %d skies: fine median %.1f max %.1f, coarse median %.1f max %.1f" % [times.size(),
		fine[int(fine.size() / 2.0)], fine.back(), coarse[int(coarse.size() / 2.0)], coarse.back()])
	h.verdict("exchangeskytest")
	get_tree().quit(h.code())
