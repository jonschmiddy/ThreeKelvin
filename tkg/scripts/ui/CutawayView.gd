class_name CutawayView
extends Control

## Every move is Run's rule, the same calls as the refit screen, so the two cannot disagree.
## Loot uses the same calls as `TransferView`, so taking in one shows it gone in the other.
## Why: docs/why/CutawayView.md#cutaway

signal closed

const EASE_S := 0.4
## The escape menu's shared backdrop, drawn before this view so only the scene behind breaks up.
const BACKDROP := preload("res://shaders/pause_backdrop.gdshader")
const PANEL_W := 250
## The gap kept round the room the exploded ship must fit in, right of the left panel.
const MARGIN := 8.0

var _src: ShipView
## In the yard, the stands under your ship are drawn where the yard seats them (Jon).
var stands: Array = []
## Whether LOCAL's own picture of the ship is hidden while this is open. The
## yard keeps its own (its stands and reflection are baked round it).
var hide_src := true
## The real scene is zoomed, not a copy (Jon): your ship there is the ship; restored on close.
## Why: docs/why/CutawayView.md#cutaway
var scenes: Array[Control] = []
var sky: LocalSky = null
var _scene_was: Array = []
var _scene_q: Array[Vector2] = []
var _sky_fixed := Vector2.ZERO
var _src_mounts: Array[MountPoints] = []
## The left panel replaces the station elevator, sliding it out in the first half (Jon).
var slide_out: Array[Control] = []
var _slide_was: Array = []
var _scrim: ColorRect
var _scrim_mat: ShaderMaterial
var _src_hidden := false
var _stand_layer: StandLayer
var _stage: Control
var _ship: ShipView
## A Orvaken hull's damage, patched here and only here (Jon, Dec 1). Why: docs/why/PatchLayer.md#the-layer
var _patches: PatchLayer
var _mounts: MountPoints
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _hold: HoldGrid
var _name: Label
var _class: Label
var _attrs: AttrBlock
var _mount_line: Label
var _say: Label
var _done: Button
## The open popup (a wreck's bay, or this system's own pile), if any.
var _popup: PanelContainer = null
var _pop_jetsam: MapGen.Jetsam = null
var _pop_grid: SalvageGrid = null
var _pop_scroll: ScrollContainer
var _pop_take: Button
var _pop_empty: Label
var _pop_beside := Rect2()

## The push-in's scale, and where the exploded ship's art origin lands.
var k: int = 2
var _target := Vector2.ZERO
var _from := Vector2.ZERO
var _from_s := 1.0
## THE LEFT PANEL and how wide it came out: everything right of it is the
## hull's.
var _hold_panel: PanelContainer
var _hold_w := 0.0
## 0 LOCAL .. 1 the cutaway, and where it is heading
var t := 0.0
var _goal := 1.0
var _lifted: ModuleData = null
var _lifted_mount := -1
var _busy := false
## What the card shows: a module, `&"dross"` for the malfunctions, or null.
var _shown: Variant = null
## The rename prompt (ShipScreen's own), while it is up.
var _rename: Control = null
var _perks: PerkBox
## The perks' scroller: as tall as every row, so it never scrolls on a real hull; past the panel, it scrolls.
var _perk_scroll: ScrollContainer
var _routines: RoutineBox
var _dross: Label
## The row the routines and the malfunctions share (`_build_left`).
var _tail: HFlowContainer
var _keys: Label
## THE DECK (Jon, Dec 8): its stack under the gauges; clicked, every card in a popup (Dec 16).
## Why: docs/why/CutawayView.md#the-deck
var _deck_stack: DeckStack
var _deck_pop: DeckPopup = null
## A Dec 16 mock (`-- perkshow=1`): the perks named as they act; here, a patch's spend. Why: docs/why/FeelTakes.md#perk-show
var _perk_show: PerkShow = null
## A part's cards fanned and swept into the stack as it is fitted, and out as it comes off (Jon, Dec 16), the
## parts aboard when they last played, which it compares, and whether a play is waiting for the frame's end.
## Why: docs/why/DeckFly.md#fan-then-sweep
var _deck_fly: DeckFly
var _deck_was: Array[ModuleData] = []
var _deck_known := false
var _deck_due := false
## The three gaps between the left panel's blocks (`Rule`, `_fit_gaps`).
var _gap_a: Rule = null
var _gap_b: Rule = null
var _gap_c: Rule = null
var _say_until := 0
## What the push-in's scale was chosen from, for the harnesses.
var fit_note := ""
var _room := Rect2()
var _layout_ok := true
## Whether every empty mount's words found a place (see `_layout`).
var _words_ok := true
## The room as it lands: the picture centres on its bounds, so words stay inside what shows.
var _real_room := Rect2()
var _real_k := 0
## The words set away from their rings, sprite px: outside the bounds the
## picture is centred on (so they never move the ship), inside `_pic`.
var _far_bounds := Rect2()
## The last layout's `_layout_key` and bounds.
var _laid_key := ""
var _laid_bounds := Rect2()
## Where the exploded ship -- hull, parts, tags, rings -- is drawn, this view's px.
var _pic := Rect2()
## (static: the 1x room's third of a million offsets are sorted once a session)
static var _offs_cache := {}
var _last_gp := Vector2.INF
## For clips: a fixed step per frame so a 30 fps film shows the real 0.4 s.
static var fixed_step := 0.0
## For the harness's study of the zoom (`sheet=CutawayShot yardstudy`): the
## blur held off, so a frame can be laid back over the unzoomed picture.
static var harness_no_blur := false


## Open over `host`, from LOCAL's own hull `src`.
static func open_over(host: Control, src: ShipView) -> CutawayView:
	var c := CutawayView.new()
	c._src = src
	host.add_child(c)
	c._build()
	return c


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# (after LOCAL's ship has stepped its bob this frame, so the copy below and
	# the mounts that read it are never a frame behind it)
	process_priority = 10


func _build() -> void:
	_build_backdrop()
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_ship = ShipView.new()
	_ship.self_clip = false
	_ship.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stand_layer = StandLayer.new()
	_stage.add_child(_stand_layer)
	_stage.add_child(_ship)
	_ship.zoom(1)
	_patches = PatchLayer.attach(_ship, true)
	_mounts = MountPoints.new()
	_mounts.attach(_ship)
	_mounts.tooltips = false
	_mounts.process_priority = 11
	_ship.add_child(_mounts)
	_mounts.dropped.connect(_on_mount_drop)
	_mounts.lifted.connect(_on_lift)
	_mounts.released.connect(_on_release)
	_mounts.gui_input.connect(_on_hull_input)
	_mounts.mouse_exited.connect(func() -> void: _patches.point(null))
	_mounts.extra_cursor = func(p: Vector2) -> bool: return _patches.point(_spot_at(p))

	_build_left()
	_build_panel()
	# a Dec 16 mock, off unless `-- perkshow=1`: a patch's scrap lowering next fight's Hoard, said on the patch
	# Why: docs/why/FeelTakes.md#perk-show
	if FeelTakes.perkshow() > 0:
		_perk_show = PerkShow.new()
		add_child(_perk_show)
	Sig.ship_changed.connect(_on_ship_changed)
	# (and when a pile here changes: a partner took something, an event paid out)
	Sig.map_changed.connect(_on_ship_changed)
	_measure.call_deferred()


## The Esc menu's backdrop over the scene, on a copy of the screen taken here: a yard hall's air reads the
## screen early, and the backdrop broke up a copy with no stands or crew in it. Why: docs/why/CutawayView.md#backdrop
func _build_backdrop() -> void:
	# (unseen until `_measure` has placed it: for a frame the panel and the ship stood at the corner)
	visible = false
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim_mat = ShaderMaterial.new()
	_scrim_mat.shader = BACKDROP
	_scrim_mat.set_shader_parameter(&"amount", 0.0)
	_scrim.material = _scrim_mat
	add_child(_scrim)


## Sizes, the push-in's scale and where everything lands; then the ease in.
func _measure() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	# The ship keeps its idle bob (Jon); in a zoomed scene it copies LOCAL's ship frame for frame.
	# Why: docs/why/CutawayView.md#cutaway
	if _src != null and is_instance_valid(_src) and Router.animating() and _src._bob_amp > 0:
		if scenes.is_empty():
			_ship.bob(_src._bob_amp, _src._bob_hz)
		else:
			_ship._bob_amp = _src._bob_amp
			_ship._bob_off = _src._bob_off
			_ship.refresh()
	_refresh()
	# the left panel: as wide as the hold (or the ship's numbers), the whole height
	_hold_w = ceilf(_hold_panel.get_combined_minimum_size().x)
	_hold_panel.size = Vector2(_hold_w, _panel_h())
	_hold_panel.position = Vector2(-_hold_w, 0)
	_choose_scale()
	# FROM LOCAL'S OWN HULL: its art origin on screen and its scale
	if _src != null and is_instance_valid(_src):
		var g := _src.get_global_transform()
		# (the canvas's corner with the bob taken out: this view's ship is placed by
		# its control, and its own bob is added on top, as LOCAL's is)
		var corner := _src.canvas_to_local(Vector2(0.0, -float(_src._bob_amp + _src._bob_off)))
		_from = get_global_transform().affine_inverse() * (g * corner)
		_from_s = _src.art_scale() * g.get_scale().x
		var art0 := g * corner
		if scenes.is_empty() and hide_src:
			_src.visible = false
		if not scenes.is_empty():
			# where your ship's art origin sits in each picture, unzoomed
			for sc: Control in scenes:
				# (its offsets, not its position: LOCAL's row is anchored, and a
				# position put back on an anchored control left it the wrong size)
				_scene_was.append([sc.scale, sc.offset_left, sc.offset_top, sc.offset_right, sc.offset_bottom, sc.size])
				_scene_q.append(sc.get_global_transform().affine_inverse() * art0)
			if sky != null and is_instance_valid(sky):
				_sky_fixed = sky.get_global_transform().affine_inverse() * art0
			_stand_layer.visible = false
			for c: Control in slide_out:
				_slide_was.append([c.position, c.modulate.a])
				# Its row's sort stands it back in place (CANNOT UNDOCK, Dec 12): out again on that sort.
				# Why: docs/why/CutawayView.md#elevator-held-out
				var row := c.get_parent() as Container
				if row != null and not row.sort_children.is_connected(_keep_out):
					row.sort_children.connect(_keep_out)
			# The scene's ship is hidden and this one drawn crisp: never a blurred copy under it.
			_src.visible = false
			_src_hidden = true
			if _src._burning and not _ship._burning:
				_ship.burn(true)
			# (its own parts come off it here: the yard's copies go while this is open)
			for c in _src.get_children():
				if c is MountPoints and (c as MountPoints).visible:
					(c as MountPoints).visible = false
					_src_mounts.append(c)
	else:
		_from = _target
		_from_s = float(k)
	_refresh()
	t = 0.0
	_goal = 1.0
	if not Router.animating():
		t = 1.0
	_apply()
	visible = true
	Audio.ship_zoom(true)


## 2x if the exploded ship fits right of the left panel, else 1x: 1.5x doubles every other pixel.
func _choose_scale() -> void:
	var room := Rect2(_hold_w + MARGIN, MARGIN, size.x - _hold_w - MARGIN * 2.0, size.y - MARGIN * 2.0)
	fit_note = ""
	_real_k = 0
	for kk: int in [2, 1]:
		var b := _layout(kk, room)
		# (every part and word is inside the room by construction; a ring on the
		# hull's very edge may stand a few px past it, into the margin, not more)
		var fits := _layout_ok and _words_ok and b.size.x * kk <= room.size.x + MARGIN and b.size.y * kk <= room.size.y + MARGIN
		fit_note += "%dx %s in %dx%d; " % [kk,
			("fits, %dx%d" % [int(b.size.x * kk), int(b.size.y * kk)]) if fits else ("does not fit, %dx%d" % [int(b.size.x * kk), int(b.size.y * kk)]),
			int(room.size.x), int(room.size.y)]
		if fits or kk == 1:
			k = kk
			_room = room
			_ship.zoom(k)
			_ship.size = Vector2(_ship.canvas_width(), _ship.canvas_height())
			_stand_layer.set_stands(_stand_rects(), k)
			if _mounts != null:
				_mounts.refresh()
			b = _layout(k, room)
			_target = (room.get_center() - b.get_center() * float(k)).round()
			# centred, but up off A.S.H.'s band at the foot while the room has rows to spare
			# Why: docs/why/CutawayView.md#ash-band
			var over := _target.y + b.end.y * float(k) - (size.y - Ash.cutaway_band())
			if over > 0.0:
				_target.y -= minf(over, maxf(0.0, _target.y + b.position.y * float(k) - room.position.y))
			# and once more against the room where it really landed, for the
			# words set away from their rings (the rest comes out the same)
			_real_room = Rect2((room.position - _target) / float(k), room.size / float(k))
			_real_k = k
			b = _layout(k, room)
			_pic = Rect2(_target + b.position * float(k), b.size * float(k))
			if _far_bounds.has_area():
				_pic = _pic.merge(Rect2(_target + _far_bounds.position * float(k), _far_bounds.size * float(k)))
			return


## Each part goes to the nearest place where it and its tag fit clear; boxes match `MountPoints`.
## Skipped when nothing it reads has changed: a move in the hold is a `ship_changed` too (#34).
## Why: docs/why/CutawayView.md#exploded-layout
func _layout(kk: int, room: Rect2) -> Rect2:
	var memo := _layout_key(kk, room)
	if memo != "" and memo == _laid_key:
		return _laid_bounds
	var img := _ship.canvas()
	var h := Run.hull
	# (the canvas carries the bob's headroom and its current step; the mounts are
	# art px, so the hull is read with both taken out)
	var dy := _ship._bob_amp + _ship._bob_off
	var lift := {}
	var sides := {}
	_layout_ok = true
	if img == null or h == null:
		return Rect2(0, 0, 200, 80)
	var w := img.get_width()
	var ht := img.get_height()
	# the hull's pixels as a summed-area table: "is anything of the hull in this
	# rect" in four reads, whatever the rect's size
	var sat := PackedInt32Array()
	sat.resize((w + 1) * (ht + 1))
	for y in ht:
		var row := 0
		var cy := y + dy
		for x in w:
			if cy >= 0 and cy < ht and img.get_pixel(x, cy).a > 0.1:
				row += 1
			sat[(y + 1) * (w + 1) + x + 1] = sat[y * (w + 1) + x + 1] + row
	var on_hull := func(r: Rect2) -> bool:
		var x0 := clampi(int(floor(r.position.x)), 0, w)
		var y0 := clampi(int(floor(r.position.y)), 0, ht)
		var x1 := clampi(int(ceil(r.end.x)), 0, w)
		var y1 := clampi(int(ceil(r.end.y)), 0, ht)
		if x1 <= x0 or y1 <= y0:
			return false
		return sat[y1 * (w + 1) + x1] - sat[y0 * (w + 1) + x1] - sat[y1 * (w + 1) + x0] + sat[y0 * (w + 1) + x0] > 0
	var ink := Rect2(_ship.ink_rect())
	ink.position.y -= float(_ship._bob_amp)
	var rs := Rect2(ink.get_center() - room.size / (2.0 * kk), room.size / float(kk))
	var bounds := ink
	var f := UITheme.pixel_font()
	var placed: Array[Rect2] = _exhaust_lanes(ink, rs)  # (nothing over a flame or in its path)
	var free := func(r: Rect2, pad: float) -> bool:
		if not rs.encloses(r) or on_hull.call(r.grow(pad)):
			return false
		for q in placed:
			if r.grow(1.5).intersects(q):
				return false
		return true
	var offs := _offsets(rs.size)
	var parts: Array = []
	var empties: Array = []
	for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		var pts := h.mounts_along(slot, Run.slots_for(slot))
		for i in pts.size():
			var m := Run.module_at(slot, i)
			if m == null:
				empties.append([slot, i, pts[i]])
			else:
				parts.append([slot, i, pts[i], m])
	# the yard's stands: nothing lands on them either
	for r: Rect2 in _stand_rects():
		placed.append(r)
		bounds = bounds.merge(r)
	# the rings first: a part never lands on one
	for e in empties:
		var ring := Rect2((e[2] as Vector2) - Vector2.ONE * (MountPoints.R + 1.0), Vector2.ONE * (MountPoints.R + 1.0) * 2.0)
		placed.append(ring)
		bounds = bounds.merge(ring)
	# the biggest parts first: they have the fewest places to go
	parts.sort_custom(func(a: Array, c: Array) -> bool:
		return _mounts.part_rect(a[3], a[0], a[2], 1.0).get_area() > _mounts.part_rect(c[3], c[0], c[2], 1.0).get_area())
	var laid: Array[Laid] = []
	for p in parts:
		var slot: ModuleData.Slot = p[0]
		var pt: Vector2 = p[2]
		var m: ModuleData = p[3]
		var key := MountPoints.spot_key(slot, int(p[1]))
		var b := _mounts.part_rect(m, slot, pt, 1.0)
		var lp := Laid.new()
		lp.key = key
		lp.gun = slot == ModuleData.Slot.WEAPON
		lp.pt = pt
		lp.b = b
		lp.tw = f.get_string_size(m.name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
		lp.order.append_array(["L", "R"] if pt.x > ink.get_center().x else ["R", "L"])
		lp.order.append_array(["T", "B"])
		if _spot_for(lp, kk, offs, free):
			placed.append_array([lp.pr, lp.tag])
			laid.append(lp)
		else:
			# nowhere inside this room: straight up off the hull, and say so
			_layout_ok = false
			var o := Vector2(0, (ink.position.y - 5.0) - b.end.y)
			lift[key] = o
			sides[key] = lp.order[0]
			var pr := Rect2(b.position + o, b.size)
			placed.append(pr)
			bounds = bounds.merge(pr)
	# two more parts on one side of the hull than the other: one crosses, if it lands about as close (Jon, Dec 15)
	_balance(laid, ink.get_center().y, kk, offs, free, placed)
	for lp in laid:
		lift[lp.key] = lp.o
		sides[lp.key] = lp.side
		bounds = bounds.merge(lp.pr).merge(lp.tag)
	# THE EMPTY MOUNTS' WORDS, near the ring, off the hull and everything placed
	# (an "EMPTY WEAPON" laid over the hull plating read as part of it)
	var missed: Array = []
	for e in empties:
		var pt: Vector2 = e[2]
		var key := MountPoints.spot_key(int(e[0]), int(e[1]))
		var lw := f.get_string_size(MountPoints.empty_text(int(e[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
		var near := false
		# (nearest first: past the reach's corner, none can be in it)
		var ny := MountPoints.R + 14.0
		var nx := lw / (2.0 * kk) + MountPoints.R + 6.0
		var reach := Vector2(nx * 1.3, ny).length() + 0.1
		for o in offs:
			if absf(o.y) > ny or absf(o.x) > nx:
				if Vector2(o.x * 1.3, o.y).length() > reach:
					break
				continue
			var r := _sprite_box(MountPoints.label_box(pt * kk, o, lw, kk), kk)
			if free.call(r, 1.0):
				sides["empty:" + key] = o
				placed.append(r)
				bounds = bounds.merge(r)
				near = true
				break
		if not near:
			missed.append(e)
	# Empty-mount words take the nearest clear space with a leader; EMPTY UTILITY never fit.
	# Why: docs/why/CutawayView.md#exploded-layout
	_words_ok = true
	_far_bounds = Rect2()
	var real := _real_room if _real_k == kk else Rect2(bounds.get_center() - rs.size * 0.5, rs.size)
	real = real.grow(-1.0)
	if real.size.x <= 0.0 or real.size.y <= 0.0:
		# (no room yet: laid out before the view has a size, and again once it has)
		missed.clear()
	var leads: Array[Rect2] = []
	var asc := f.get_ascent(UITheme.FS_SMALL)
	var desc := f.get_descent(UITheme.FS_SMALL)
	for e in missed:
		var pt: Vector2 = e[2]
		var key := MountPoints.spot_key(int(e[0]), int(e[1]))
		var lw := f.get_string_size(MountPoints.empty_text(int(e[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
		var ring := Rect2(pt - Vector2.ONE * (MountPoints.R + 1.0), Vector2.ONE * (MountPoints.R + 1.0) * 2.0)
		var found := false
		# A ring shut in (a belly gun's, in a yard stand) only takes words that need no leader,
		# so search just those, not the whole room (#34: seconds a change).
		var r0 := (MountPoints.R + 2.0) * kk
		var start := Rect2(pt - Vector2.ONE * (r0 + 1.0) / kk, Vector2.ONE * (2.0 * r0 + 2.0) / kk)
		var shut := false
		for q in placed:
			if q != ring and q.encloses(start):
				shut = true
				break
		# (the offsets whose box, grown 2 as `label_leader` grows it, comes within
		# r0 + 2 of the ring, with a pixel of slack for the rounding)
		var sx := (lw * 0.5 + r0 + 6.0) / kk
		var sy0 := -(desc + r0 + 8.0) / kk
		var sy1 := (asc + r0 + 3.0) / kk
		var lim := Vector2(sx * 1.3, maxf(-sy0, sy1)).length() + 0.1
		for o in offs:
			if shut:
				if Vector2(o.x * 1.3, o.y).length() > lim:
					break
				if absf(o.x) > sx or o.y < sy0 or o.y > sy1:
					continue
			var box := MountPoints.label_box(pt * kk, o, lw, kk)
			var r := _sprite_box(box, kk)
			if not real.encloses(r) or on_hull.call(r.grow(1.0)):
				continue
			var clear := true
			for q in placed:
				if r.grow(1.5).intersects(q):
					clear = false
					break
			if clear:
				for q in leads:
					if r.grow(1.0).intersects(q):
						clear = false
						break
			if not clear:
				continue
			# the leader, pixel by pixel, over nothing but its own ring
			var line := MountPoints.label_leader(pt * kk, box, kk)
			var dots: Array[Rect2] = []
			for p in line:
				var d := Rect2(p / float(kk), Vector2.ONE / float(kk))
				for q in placed:
					if q != ring and d.intersects(q):
						clear = false
						break
				if clear:
					for q in leads:
						if d.grow(0.5).intersects(q):
							clear = false
							break
				if not clear:
					break
				dots.append(d)
			if not clear:
				continue
			sides["empty:" + key] = o
			sides["lead:" + key] = not line.is_empty()
			placed.append(r)
			leads.append_array(dots)
			_far_bounds = r if not _far_bounds.has_area() else _far_bounds.merge(r)
			found = true
			break
		if not found:
			_words_ok = false
	_mounts.lift = lift
	_mounts.tag_side = sides
	_laid_key = memo
	_laid_bounds = bounds
	return bounds


## Everything `_layout` reads, or "" with nothing to lay out.
func _layout_key(kk: int, room: Rect2) -> String:
	if _ship.canvas() == null or Run.hull == null:
		return ""
	var key := [kk, room, _real_room if _real_k == kk else Rect2(), Run.hull.get_instance_id(),
		_ship.canvas().get_size(), _ship.ink_rect(), _ship._bob_amp, _stand_rects()]
	for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		key.append(Run.slots_for(slot))
	for m in Run.installed:
		key.append_array([m.get_instance_id(), m.slot, m.mount, m.name, m.size])
	return str(key)


## Each engine's flame box run out sternward to the room's edge (sprite px): no part, tag or word goes in one.
## Why: docs/why/CutawayView.md#exhaust-lanes
func _exhaust_lanes(ink: Rect2, rs: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b: Rect2 in _ship.flame_reach():
		if b.get_center().x < ink.get_center().x:
			out.append(Rect2(minf(rs.position.x, b.position.x), b.position.y, b.end.x - minf(rs.position.x, b.position.x), b.size.y))
		else:
			out.append(Rect2(b.position.x, b.position.y, maxf(rs.end.x, b.end.x) - b.position.x, b.size.y))
	return out


## One part as `_layout` lays it: its box on the hull, its tag's width and sides to try, and where it went.
class Laid:
	var key := ""
	var gun := false
	var pt := Vector2.ZERO
	var b := Rect2()
	var tw := 0.0
	var order: Array[String] = []
	var o := Vector2.ZERO
	var side := ""
	var pr := Rect2()
	var tag := Rect2()


## `e`'s nearest clear place with room for its tag, kept above the hull's middle row `cy` when `half` is
## -1 and below it when 1, and no farther out than `reach` (as `_offsets` measures); false, with `e`
## unchanged, when there is none.
func _spot_for(e: Laid, kk: int, offs: Array[Vector2], free: Callable, half := 0, cy := 0.0, reach := INF) -> bool:
	for o in offs:
		if Vector2(o.x * 1.3, o.y).length() > reach:
			return false
		var pr := Rect2(e.b.position + o, e.b.size)
		if half != 0 and (pr.get_center().y < cy) != (half < 0):
			continue
		if not free.call(pr, 2.0):
			continue
		for sd in e.order:
			var tag := _sprite_box(MountPoints.tag_box(_px(pr, kk), sd, e.tw), kk)
			if not tag.intersects(pr) and free.call(tag, 1.0):
				e.o = o
				e.side = sd
				e.pr = pr
				e.tag = tag
				return true
	return false


## A part crosses to the hull's other side only to a place this much farther out at most (`_balance`).
const CROSS := 1.15


## While one side of the hull holds two more parts than the other, its system or utility mounted nearest the
## other side moves to its nearest clear place there, if that is no more than `CROSS` farther out (Jon, Dec 15).
## Why: docs/why/CutawayView.md#balanced-layout
func _balance(laid: Array[Laid], cy: float, kk: int, offs: Array[Vector2], free: Callable, placed: Array[Rect2]) -> void:
	var tried := {}
	while true:
		var up: Array[Laid] = []
		var down: Array[Laid] = []
		for e in laid:
			if e.pr.get_center().y < cy:
				up.append(e)
			else:
				down.append(e)
		if absi(up.size() - down.size()) < 2:
			return
		var to := 1 if up.size() > down.size() else -1
		var heavy := up if to == 1 else down
		heavy.sort_custom(func(a: Laid, c: Laid) -> bool: return a.pt.y * to > c.pt.y * to)
		var moved := false
		for e in heavy:
			if e.gun or tried.has(e.key):
				continue
			tried[e.key] = true
			placed.erase(e.pr)
			placed.erase(e.tag)
			moved = _spot_for(e, kk, offs, free, to, cy, Vector2(e.o.x * 1.3, e.o.y).length() * CROSS)
			placed.append_array([e.pr, e.tag])
			if moved:
				break
		if not moved:
			return


## Offsets sorted nearest first, sideways at 1.3x, and kept since layout runs on every change.
func _offsets(room: Vector2) -> Array[Vector2]:
	var key := "%d:%d" % [int(room.x), int(room.y)]
	if _offs_cache.has(key):
		return _offs_cache[key]
	var nx := int(room.x / 2.0)
	var ny := int(room.y / 2.0)
	var keys := PackedInt64Array()
	var all: Array[Vector2] = []
	for iy in range(-ny, ny + 1):
		for ix in range(-nx, nx + 1):
			var o := Vector2(ix * 2, iy * 2)
			keys.append((int(Vector2(o.x * 1.3, o.y).length() * 16.0) << 24) | all.size())
			all.append(o)
	keys.sort()
	var out: Array[Vector2] = []
	out.resize(keys.size())
	for i in keys.size():
		out[i] = all[keys[i] & 0xFFFFFF]
	_offs_cache[key] = out
	return out


## A sprite-px rect at scale `kk` in screen px (what the boxes are measured in),
## and back.
static func _px(r: Rect2, kk: int) -> Rect2:
	return Rect2(r.position * kk, r.size * kk)


static func _sprite_box(r: Rect2, kk: int) -> Rect2:
	return Rect2(r.position / kk, r.size / kk)


func _process(delta: float) -> void:
	if not scenes.is_empty() and _ship._bob_amp > 0 and _src != null and is_instance_valid(_src) \
			and _ship._bob_off != _src._bob_off:
		_ship._bob_off = _src._bob_off
		_ship.refresh()
	if _goal != t:
		var sp := (fixed_step if fixed_step > 0.0 else delta) / EASE_S
		t = minf(_goal, t + sp) if _goal > t else maxf(_goal, t - sp)
		if not Router.animating():
			t = _goal
		_apply()
		if t <= 0.0 and _goal <= 0.0:
			_finish_close()
			return
	_sync_cover()


## The camera, the backdrop, the parts and the left panel at progress `t`.
func _apply() -> void:
	var e := FxKit.ease_in_out(t)
	# whole pixels: the hull's drawn width a whole number, its origin on the grid
	var s := lerpf(_from_s, float(k), e)
	var cw := maxf(_ship.canvas_width() / float(k), 1.0)
	s = roundf(s * cw) / cw
	_stage.scale = Vector2.ONE * (s / float(k))
	_stage.position = _from.lerp(_target, e).round()
	if not scenes.is_empty() and _scene_was.size() == scenes.size() and _from_s > 0.0:
		# the scene, scaled with the ship and moved so your ship in it lands where
		# the parts are lifted from
		var zs := s / _from_s
		var to_g := get_global_transform() * _stage.position
		for i in scenes.size():
			var sc := scenes[i]
			if not is_instance_valid(sc):
				continue
			var base: Vector2 = _scene_was[i][0]
			sc.scale = base * zs
			var to := (sc.get_parent() as CanvasItem).get_global_transform().affine_inverse() * to_g
			sc.position = (to - _scene_q[i] * sc.scale).round()
			# (and its own size, which a moved anchored control does not keep)
			sc.size = _scene_was[i][5]
			# (a picture lit in its own pixels -- the yard -- relit where it now is,
			# this frame, not the next)
			if sc.has_method(&"sync_light"):
				sc.call(&"sync_light")
		if sky != null and is_instance_valid(sky):
			sky.set_zoom(zs, _sky_fixed, sky.get_global_transform().affine_inverse() * to_g)
	var x := clampf((e - 0.35) / 0.65, 0.0, 1.0)
	if _mounts != null:
		_mounts.explode = x
		_mounts.tags = x > 0.0
		_mounts.queue_redraw()
	_panel.modulate.a = x
	_panel_vis()
	if slide_out.is_empty() or _slide_was.size() != slide_out.size():
		_hold_panel.position.x = roundf(lerpf(-_hold_w, 0.0, e))
	else:
		# the elevator out in the first half, the panel in in the second
		_slide(e)
		_hold_panel.position.x = roundf(lerpf(-_hold_w, 0.0, clampf((e - 0.5) / 0.5, 0.0, 1.0)))
	# the Esc menu's curve: cubic ease-out, 0 to 1, on the push-in's own progress
	_scrim_mat.set_shader_parameter(&"amount", 0.0 if harness_no_blur else 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0))


## The elevator (`slide_out`) at eased progress `e`: off the left edge over the push-in's first half.
func _slide(e: float) -> void:
	var go := clampf(e / 0.5, 0.0, 1.0)
	for i in mini(slide_out.size(), _slide_was.size()):
		var c := slide_out[i]
		if is_instance_valid(c):
			var p0: Vector2 = _slide_was[i][0]
			c.position.x = roundf(lerpf(p0.x, -c.size.x - 16.0, go))
			c.modulate.a = float(_slide_was[i][1]) * (1.0 - go)


## Its row has just sorted, so the elevator stands where it rests now: that is its rest, and out it goes again.
## Why: docs/why/CutawayView.md#elevator-held-out
func _keep_out() -> void:
	for i in mini(slide_out.size(), _slide_was.size()):
		if is_instance_valid(slide_out[i]):
			_slide_was[i][0] = slide_out[i].position
	_slide(FxKit.ease_in_out(t))


## THE RENAME PROMPT, the refit screen's own (`ShipScreen.rename_prompt`), over
## the cutaway; from the pencil by the name.
func open_rename() -> void:
	if _rename != null or Run.hull == null:
		return
	_rename = ShipScreen.rename_prompt(self, func() -> void:
		_rename = null
		_refresh())


## Shut at once, no ease: LOCAL is going away under it (SCAN SECTOR).
func close_now() -> void:
	if _goal > 0.0:
		close()
		if not Router.animating():
			return
	t = 0.0
	_goal = 0.0
	_finish_close()


func is_open() -> bool:
	return _goal > 0.0


func close() -> void:
	if _goal <= 0.0:
		return
	close_popup()
	if deck_popup() != null:
		_deck_pop.close()
	_shown = null
	_panel_vis()
	if _lifted != null:
		Run.unlift_part(_lifted, _lifted_mount)
		_lifted = null
	_goal = 0.0
	Audio.ship_zoom(false)
	if not Router.animating():
		t = 0.0
		_apply()
		_finish_close()


## The stands in art px (the space the mounts are in), each `[tex, rect]` as a
## Rect2 with its texture in the layer; here only the rects.
func _stand_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if stands.is_empty():
		return out
	var ink := Rect2(_ship.ink_rect())
	ink.position.y -= float(_ship._bob_amp)
	for st: Dictionary in stands:
		var tex: Texture2D = st.tex
		out.append(Rect2(ink.position + (st.at as Vector2), tex.get_size()))
	return out


## THE YARD'S STANDS, drawn under the hull at the push-in's scale.
class StandLayer extends Control:
	var _tex: Array = []
	var _rects: Array[Rect2] = []
	var _k := 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_stands(rects: Array[Rect2], kk: int) -> void:
		var cut := get_parent().get_parent() as CutawayView
		_tex.clear()
		for st: Dictionary in cut.stands:
			_tex.append(st.tex)
		_rects = rects
		_k = kk
		queue_redraw()

	func _draw() -> void:
		var ship := get_parent().get_child(get_index() + 1) as ShipView
		var o := ship.canvas_to_local(Vector2.ZERO) if ship != null else Vector2.ZERO
		for i in mini(_tex.size(), _rects.size()):
			var r: Rect2 = _rects[i]
			draw_texture_rect(_tex[i], Rect2(o + r.position * float(_k), r.size * float(_k)), false)


func _finish_close() -> void:
	_last_gp = Vector2.INF
	for i in scenes.size():
		if is_instance_valid(scenes[i]) and i < _scene_was.size():
			var w: Array = _scene_was[i]
			scenes[i].scale = w[0]
			scenes[i].offset_left = w[1]
			scenes[i].offset_top = w[2]
			scenes[i].offset_right = w[3]
			scenes[i].offset_bottom = w[4]
	if sky != null and is_instance_valid(sky):
		sky.set_zoom(1.0, Vector2.ZERO, Vector2.ZERO)
	for i in mini(slide_out.size(), _slide_was.size()):
		var c := slide_out[i]
		if is_instance_valid(c):
			var row := c.get_parent() as Container
			if row != null and row.sort_children.is_connected(_keep_out):
				row.sort_children.disconnect(_keep_out)
			c.position = _slide_was[i][0]
			c.modulate.a = _slide_was[i][1]
			if c.get_parent() is Container:
				(c.get_parent() as Container).queue_sort()
	if _src_hidden and _src != null and is_instance_valid(_src):
		_src.visible = true
	_src_hidden = false
	for mp in _src_mounts:
		if is_instance_valid(mp):
			mp.visible = true
	_src_mounts.clear()
	if _src != null and is_instance_valid(_src):
		if scenes.is_empty() and hide_src:
			_src.visible = true
	closed.emit()
	queue_free()


# --------------------------------------------------------------- the panel

func _build_panel() -> void:
	_panel = PanelContainer.new()
	# THE TOOLTIP'S OWN PLATE, the one Godot puts round the MODULES page's popup
	_panel.add_theme_stylebox_override("panel", get_theme_stylebox(&"panel", &"TooltipPanel"))
	# (the card is something to read, not to press: the pointer goes through it)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_panel_box = VBoxContainer.new()
	_panel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_panel_box)


## The card shows once the ship is out, while a module is pointed at and nothing is carried.
func _panel_vis() -> void:
	_panel.visible = _panel.modulate.a > 0.01 and _shown != null and not _carrying()


## The malfunctions in the deck, as cards, each with how many (the refit
## screen's `_dross_block`, on the card's plate).
func _dross_tip() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tally: Dictionary = {}
	for id in Run.dross:
		tally[id] = int(tally.get(id, 0)) + 1
	for id in tally:
		var card := DB.malfunction(id)
		if card == null:
			continue
		var cv := CardView.new()
		cv.setup(card, true, 1)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cv)
		if int(tally[id]) > 1:
			var x := UITheme.body("x%d" % int(tally[id]), UITheme.LEAVE, UITheme.FS_SMALL)
			x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(x)
	return row


func _carrying() -> bool:
	var d: Variant = get_viewport().gui_get_drag_data() if is_inside_tree() else null
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).get("module") is HoldItem


## Built by `ModuleIcon.tip_for`, the MODULES page's popup (Jon), so the two cannot drift.
## Why: docs/why/CutawayView.md#cutaway-card
func _show(m: Variant, at: Rect2 = Rect2()) -> void:
	var fresh: bool = typeof(m) != typeof(_shown) or m != _shown
	if fresh:
		_shown = m
		Widgets.clear(_panel_box)
		# a part's readout floats with no plate (Jon, Nov 9); a material's and the dross keep it
		_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if m is ModuleData
			else get_theme_stylebox(&"panel", &"TooltipPanel"))
		if m is ModuleData:
			_panel_box.add_child(ModuleIcon.tip_for(m as ModuleData))
		elif m is MaterialData or m is CreditChit or m is ScrapPile:
			# A material's tooltip too (Jon, Oct 22): `_quiet` strips Godot's own.
			_panel_box.add_child(MaterialIcon.tip_for(m as HoldItem))
		elif typeof(m) == TYPE_STRING_NAME and m == &"dross":
			_panel_box.add_child(_dross_tip())
	if fresh and m != null and at.has_area():
		var local := Rect2(get_global_transform().affine_inverse() * at.position, at.size)
		_panel.reset_size()
		_panel.size = _panel.get_combined_minimum_size()
		_panel.position = _beside(local, _panel.size, _popup.get_rect() if _popup != null else Rect2())
	_panel_vis()


# --------------------------------------------------------------- the left panel

## The one left panel holds name, hold and numbers, from Jon's several iterations.
## Why: docs/why/CutawayView.md#left-panel
func _build_left() -> void:
	_hold_panel = PanelContainer.new()
	_hold_panel.add_theme_stylebox_override("panel",
		UITheme.flat(Color(UITheme.PANEL, UITheme.PANEL_A), UITheme.LINE, 1, 5, 10))
	_hold_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_hold_panel)
	var hc := VBoxContainer.new()
	# (tight: the heavy's five rows of hold, its numbers, perks and keys all have
	# to stand in the content area's height)
	hc.add_theme_constant_override("separation", 1)
	_hold_panel.add_child(hc)
	# Name and pencil open refit's prompt; name and manufacturer sit close so gaps get room.
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	hc.add_child(head)
	# The name and its pencil at twice their old size, whole pixels (Jon, Dec 9: "double the size of the
	# ship name and the ship renaming icon"), room the perks' rules gave back.
	# Why: docs/why/CutawayView.md#left-panel
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 2 * NAME_K)
	head.add_child(name_row)
	_name = UITheme.body("", UITheme.ICE, UITheme.FS_BODY * NAME_K)
	# (a long name of your own is cut with dots at the panel's edge, the pencil kept beside it: `_fit_name`)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_name)
	_pencil = ShipScreen.NameEdit.new()
	# its mark the name's capitals' height (Jon, Dec 9: "It's too big rn"), its box still the 2x one's to hit
	_pencil.follow(_name, PENCIL_HIT)
	_pencil.pressed.connect(open_rename)
	name_row.add_child(_pencil)
	_class = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	head.add_child(_class)
	_hold = HoldGrid.new()
	_hold.dropped.connect(_on_hold_drop)
	hc.add_child(_hold)
	# Three blocks with air between them (Jon), gaps as tall as the panel has room for.
	_gap_a = Rule.new()
	hc.add_child(_gap_a)
	_build_keys(_gap_a)
	_attrs = AttrBlock.new()
	_attrs.custom_minimum_size.x = 196
	hc.add_child(_attrs)
	_build_deck_block(hc)
	_gap_b = Rule.new()
	hc.add_child(_gap_b)
	# THE HULL'S PERKS, as the refit screen shows them (the same builder, `ShipScreen.fill_perks`)
	# A SAFETY NET (Jon, Dec 9: "if it gets SUPER long or busy .. we can have a scroll section for the perks?"):
	# more rows than the panel holds scroll under the wheel, with the theme's thin bar only then (`_fit_gaps`).
	# Why: docs/why/CutawayView.md#left-panel
	_perk_scroll = ScrollContainer.new()
	_perk_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_perk_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	hc.add_child(_perk_scroll)
	_perks = PerkBox.new()
	_perks.add_theme_constant_override("separation", 1)
	_perks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_perk_scroll.add_child(_perks)
	# (a hull swap changes its rows, and the gaps with them)
	_perks.minimum_size_changed.connect(_fit_gaps)
	# THE RUN'S ROUTINES (science) and the malfunctions, the two one-line facts
	# with their detail on hover, in one row that wraps: side by side where the
	# panel is wide enough (the heavy's, the fullest, which has no line to spare:
	# stacked, its gaps fell from 12 to 5), one over the other where it is not
	_tail = HFlowContainer.new()
	_tail.add_theme_constant_override("h_separation", 10)
	_tail.add_theme_constant_override("v_separation", 1)
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hc.add_child(_tail)
	# (the gaps are measured off the panel's minimum, and the row's height is
	# only known once it has wrapped)
	_tail.minimum_size_changed.connect(_fit_gaps)
	# apart from the hull's perks, so a swap shows them staying: one line with the
	# names on hover (`ShipScreen.fill_routines`), hidden with none
	_routines = RoutineBox.new()
	_routines.add_theme_constant_override("separation", 0)
	_tail.add_child(_routines)
	# THE DECK'S SECRET: malfunctions dealt into it, their cards on hover
	_dross = UITheme.body("", UITheme.LEAVE, UITheme.FS_SMALL)
	_dross.mouse_filter = Control.MOUSE_FILTER_STOP
	_tail.add_child(_dross)
	# DONE set apart by the third gap; the spacer takes only what the three cannot split evenly
	_gap_c = Rule.new()
	hc.add_child(_gap_c)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hc.add_child(sp)
	_build_foot(hc)


## The name's scale over the panel's small type: 2, so FS_HEAD.
const NAME_K := 2
## The pencil's box: as big as when its mark was drawn at 2x, so it is as easy to hit.
const PENCIL_HIT := Vector2(34, 22)
var _pencil: ShipScreen.NameEdit = null


## The name as wide as it reads, or as wide as the rest of the panel leaves beside the pencil: the name never
## widens the panel.
func _fit_name() -> void:
	if _name == null or _pencil == null:
		return
	var row := _name.get_parent() as HBoxContainer
	var head := row.get_parent()
	var inner := 0.0
	for c in _hold_panel.get_child(0).get_children():
		if c != head and c is Control and (c as Control).visible:
			inner = maxf(inner, (c as Control).get_combined_minimum_size().x)
	var f := _name.get_theme_font(&"font")
	var want := ceilf(f.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size(&"font_size")).x)
	var room := inner - _pencil.get_combined_minimum_size().x - row.get_theme_constant(&"separation")
	var w := minf(want, maxf(room, 1.0))
	if not is_equal_approx(_name.custom_minimum_size.x, w):
		_name.custom_minimum_size.x = w


## THE DECK BLOCK (Jon, Dec 9: "Maybe we get rid of R turns F flips? And we just combine both of these into that
## section?"): under the gauges, the deck's stack at the left and the mounts, the deck's cards and the hand beside it
## in short lines; clicking the stack opens the deck (`DeckPopup`). Ship select's stack, its emblem on the backs (Jon picked
## B: "the emblem on the cards is tuff"), without its count: the lines beside it count the cards.
## Why: docs/why/CutawayView.md#the-deck
func _build_deck_block(hc: VBoxContainer) -> void:
	var pad := MarginContainer.new()
	pad.name = "DeckBlock"
	pad.add_theme_constant_override("margin_top", DECK_AIR)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hc.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", DECK_SEP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	_deck_stack = DeckStack.new()
	_deck_stack.count = false
	_deck_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_deck_stack.clicked.connect(open_deck)
	row.add_child(_deck_stack)
	_deck_fly = DeckFly.new()
	_deck_fly.stack = _deck_stack
	_deck_fly.counted.connect(func(n: int) -> void: _mount_line.text = _deck_line(n))
	add_child(_deck_fly)
	_mount_line = UITheme.body("", UITheme.CHILL, UITheme.FS_SMALL)
	_mount_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_mount_line)
	_deck_fly.line = _mount_line


## Air over the deck block, and between its stack and its lines.
const DECK_AIR := 6
const DECK_SEP := 8


## The key's line and the toasts over the gap under the hold grid, drawn there only while one shows (`_sync_cover`),
## so nothing moves when either comes. R TO ROTATE only while a part is in hand: `keys_now`.
func _build_keys(gap: Rule) -> void:
	_say = UITheme.body("", UITheme.TRACTOR, UITheme.FS_SMALL)
	_say.visible = false
	_say.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_say.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.add_child(_say)
	_keys = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
	_keys.visible = false
	_keys.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.add_child(_keys)


## Where R acts: where `_point` last saw the pointer, else the window's own.
func _pointer() -> Vector2:
	return _last_gp if _last_gp != Vector2.INF else _hold.get_global_mouse_position()


## The toast while it lasts, else R's hint while a part is in hand, else the gap's own rule.
func _sync_cover() -> void:
	if _say == null:
		return
	if _say.visible and GameClock.now_ms() > _say_until:
		_say.visible = false
	var line := "" if _say.visible or _goal <= 0.0 else keys_now()
	if _keys.text != line:
		_keys.text = line
	var keys := line != ""
	if _keys.visible != keys:
		_keys.visible = keys
	_gap_a.lay()


## The hint while a part is in hand, the only time it shows (Jon, Dec 9: "when a player is holding and dragging a
## module have it show 'R TO ROTATE'"); R still turns a hold part under the pointer too, unannounced.
func keys_now() -> String:
	return "%s TO ROTATE" % Keys.describe(&"hold_turn") if _carrying() else ""


## The panel's foot: DONE alone, at the right; Esc still closes (Jon, Nov 9, stripped-down UI 7).
func _build_foot(hc: VBoxContainer) -> void:
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	hc.add_child(foot)
	_done = Widgets.button("DONE", close)
	_done.custom_minimum_size = Vector2(0, 22)
	foot.add_child(_done)


## Every card in the deck a fight deals from, in a popup over the view (the stack clicked).
func open_deck() -> void:
	_show(null, Rect2())
	_deck_pop = DeckPopup.open(self, DeckBuilder.build())
	_deck_pop.closed.connect(func() -> void: _deck_pop = null)


## The deck's popup while it is open, else null (the harnesses).
func deck_popup() -> DeckPopup:
	return _deck_pop if is_instance_valid(_deck_pop) else null


## A GAP BETWEEN TWO BLOCKS OF THE LEFT PANEL: `gap` px tall, a one-pixel rule
## across its middle.
class Rule extends Control:
	var gap := 12:
		set(v):
			gap = v
			custom_minimum_size = Vector2(0, v)
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, gap)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			lay()

	## A line laid over the gap (`_build_keys`): its width, centred on the gap's height, the rule hidden under it.
	func lay() -> void:
		var shown := false
		for c in get_children():
			var k := c as Control
			if k == null:
				continue
			var h := k.get_combined_minimum_size().y
			k.position = Vector2(0, floorf((size.y - h) * 0.5))
			k.size = Vector2(size.x, h)
			shown = shown or k.visible
		if shown != _covered:
			_covered = shown
			queue_redraw()

	var _covered := false

	func _draw() -> void:
		if _covered:
			return
		var y := floorf(size.y * 0.5)
		draw_rect(Rect2(0, y, size.x, 1), UITheme.LINE)


## The three gaps share the spare height evenly, up to `GAP_CAP` each, and the panel ends under DONE (Jon, Dec 9: "B,
## panel shrinks to fit: tight 14 px gaps"). `GAP_MIN` is only the floor `CutawayTest` holds them to.
## Why: docs/why/CutawayView.md#left-panel
const GAP_CAP := 14
const GAP_MIN := 8
## Below this each, the gaps stop shrinking and the perks scroll instead (no real hull comes near it).
const SCROLL_AT := 2
var _fitting := false


func _fit_gaps() -> void:
	if _gap_a == null or size.y <= 0.0 or _fitting:
		return
	_fitting = true
	var gaps: Array[Rule] = [_gap_a, _gap_b, _gap_c]
	for g in gaps:
		g.gap = 0
	# every row's height first; only where that leaves the gaps under SCROLL_AT does the scroller give some back
	var rows_h := _perks.get_combined_minimum_size().y
	_perk_scroll.custom_minimum_size.y = rows_h
	var spare := int(size.y - _hold_panel.get_combined_minimum_size().y)
	if spare < SCROLL_AT * gaps.size():
		var one: float = (_perks.get_child(0) as Control).get_combined_minimum_size().y if _perks.get_child_count() > 0 else 0.0
		_perk_scroll.custom_minimum_size.y = maxf(one, rows_h + spare - SCROLL_AT * gaps.size())
		spare = int(size.y - _hold_panel.get_combined_minimum_size().y)
	var g0 := mini(maxi(0, spare) / gaps.size(), GAP_CAP)
	for g in gaps:
		g.gap = g0
	_hold_panel.size = Vector2(_hold_panel.size.x, _panel_h())
	_fitting = false


## The panel ends under DONE (Jon, Dec 9: "B, panel shrinks to fit"): no taller than its contents, nor the view.
func _panel_h() -> float:
	if _hold_panel == null:
		return size.y
	return minf(size.y, _hold_panel.get_combined_minimum_size().y)


# --------------------------------------------------------------- the popup

## A lighter shell than `TransferView` on purpose, sharing its grid and calls so they agree.
## Why: docs/why/CutawayView.md#cutaway-popup
func open_popup(h: MapGen.Jetsam, beside: Rect2) -> void:
	close_popup()
	if h == null:
		return
	_pop_jetsam = h
	if h.is_wreck():
		h.opened = true
	_pop_beside = Rect2(get_global_transform().affine_inverse() * beside.position, beside.size)
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override("panel",
		UITheme.flat(Color(UITheme.PANEL, 0.98), UITheme.LINE, 1, 8, 10))
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_popup)
	move_child(_popup, _panel.get_index())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_popup.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := UITheme.body(("%s · WRECK" % h.label) if h.is_wreck() else "SECTOR LOOT",
		UITheme.THEM if h.is_wreck() else UITheme.CHILL, UITheme.FS_SMALL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var x := Widgets.button("X", close_popup)
	x.custom_minimum_size = Vector2(18, 16)
	head.add_child(x)
	_pop_empty = UITheme.body("NOTHING LEFT IN IT", UITheme.COLD, UITheme.FS_SMALL)
	v.add_child(_pop_empty)
	_pop_scroll = ScrollContainer.new()
	_pop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(_pop_scroll)
	_pop_grid = SalvageGrid.new()
	_pop_grid.on_put = func(m: HoldItem) -> bool:
		var n: MapGen.MapNode = Run.node_at()
		return n != null and _pop_jetsam != null and Run.put_in(n, _pop_jetsam, m)
	_pop_grid.picked.connect(func(_m: HoldItem) -> void: _refresh())
	var g := _pop_grid
	g.revealed.connect(func(m: HoldItem, _i: int) -> void: TransferView.ring_reveal(g, h, m))
	g.skipped.connect(func(rest: Array) -> void: TransferView.ring_best(g, h, rest))
	_pop_scroll.add_child(_pop_grid)
	_pop_take = Widgets.button("TAKE ALL", func() -> void: _take_all(_pop_jetsam))
	_pop_take.custom_minimum_size = Vector2(92, 20)
	_pop_take.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(_pop_take)
	if h.is_wreck():
		Audio.play(&"wreck_open")
	else:
		Audio.play(&"hold_lift", 0.05)
	_fill_popup()
	# The reveal, and the ladder with it, once per container, as on the two-grid screen.
	# Why: docs/why/CutawayView.md#popup-reveal
	if TransferView.first_look(h):
		_pop_grid.scan(TransferView.seen_before(h))


func close_popup() -> void:
	if _popup != null:
		_popup.queue_free()
	_popup = null
	_pop_jetsam = null
	_pop_grid = null


func popup_open() -> bool:
	return _popup != null


func _fill_popup() -> void:
	if _popup == null:
		return
	var n: MapGen.MapNode = Run.node_at()
	_fill(_pop_grid, _pop_jetsam)
	var left := Run.jetsam_left(n, _pop_jetsam) if n != null else 0
	_pop_empty.visible = left <= 0
	_pop_take.disabled = left <= 0
	var gh := _pop_grid.get_combined_minimum_size().y
	_pop_scroll.custom_minimum_size = Vector2(4.0 * HoldGrid.CELL + (14.0 if gh > 3.0 * HoldGrid.CELL else 0.0),
		clampf(gh, float(HoldGrid.CELL), 3.0 * HoldGrid.CELL))
	_popup.reset_size()
	_popup.size = _popup.get_combined_minimum_size()
	# (off the exploded ship where there is room, so no ring is under it)
	_popup.position = _beside(_pop_beside, _popup.size, _pic)


## Place beside the thing: right, left, under, over, then a corner, never on it.
func _beside(r: Rect2, sz: Vector2, avoid: Rect2) -> Vector2:
	var area := Rect2(_hold_w + MARGIN, MARGIN, size.x - _hold_w - MARGIN * 2.0, size.y - MARGIN * 2.0)
	var cy := clampf(r.get_center().y - sz.y * 0.5, area.position.y, area.end.y - sz.y)
	var cx := clampf(r.get_center().x - sz.x * 0.5, area.position.x, area.end.x - sz.x)
	var cands: Array[Vector2] = [
		Vector2(maxf(r.end.x + 10.0, area.position.x), cy),
		Vector2(r.position.x - 10.0 - sz.x, cy),
		Vector2(cx, r.end.y + 10.0),
		Vector2(cx, r.position.y - 10.0 - sz.y)]
	var corners: Array[Vector2] = [
		Vector2(area.end.x - sz.x, area.position.y), Vector2(area.end.x - sz.x, area.end.y - sz.y),
		Vector2(area.position.x, area.end.y - sz.y), Vector2(area.position.x, area.position.y)]
	for pass_ in 3:
		for c in (corners if pass_ == 1 else cands):
			var q := Rect2(c.round(), sz)
			if not area.encloses(q) or q.intersects(r):
				continue
			if pass_ < 2 and avoid.has_area() and q.intersects(avoid):
				continue
			return c.round()
	return Vector2(area.end.x - sz.x, area.position.y).round()


func _class_line() -> String:
	var mf: ManufacturerData = DB.manufacturers.get(Run.hull.manufacturer) if Run.hull != null else null
	return "%s · %s · %s" % [mf.name.to_upper() if mf != null else "UNBRANDED",
		HullData.weight_name(Run.hull.weight).to_upper(), Run.hull.tier_letter()]


func _accent() -> Color:
	var mf: ManufacturerData = DB.manufacturers.get(Run.hull.manufacturer) if Run.hull != null else null
	return mf.colour if mf != null else UITheme.CHILL


func _refresh() -> void:
	if Run.hull == null:
		return
	_hold.refresh()
	_quiet(_hold)
	_name.text = Run.display_name().to_upper()
	_fit_name()
	_class.text = _class_line()
	_class.add_theme_color_override("font_color", _accent())
	# the real hull beside its pips, as the yard prints it (tutorial stranger fixes, Dec 8)
	_attrs.setup(Run.attributes(), _accent(), true)
	# the deck a fight deals from (`DeckBuilder.build`: every part's cards, the malfunctions), counted
	# where ship select counts it (`Run.deck_size`)
	_deck_stack.manufacturer = DB.manufacturers.get(Run.hull.manufacturer) as ManufacturerData
	_deck_stack.n = Run.deck_size()
	_deck_stack.queue_redraw()
	# (while cards fly the line ticks with them: `DeckFly.counted`)
	if not _deck_fly.busy():
		_mount_line.text = _deck_line(Run.deck_size())
	_attrs.add_theme_constant_override("separation", 0)
	ShipScreen.fill_perks(_perks, false, true)
	ShipScreen.fill_routines(_routines)
	_dross.text = "MALFUNCTIONS · %d IN YOUR DECK" % Run.dross_count()
	_dross.visible = Run.dross_count() > 0
	# (an empty row would still take the panel's separation)
	_tail.visible = _routines.visible or _dross.visible
	_fit_gaps()
	_fill_popup()
	_layout(k, _room)
	_mounts.refresh()
	_panel_vis()
	_deck_moved()


## The deck block's lines, counting `cards` in the deck: one line, and no hold count over the hold (Jon, Dec 7: "to
## make more room on the left panel").
func _deck_line(cards: int) -> String:
	var fitted := 0
	var mounts := 0
	for slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
		mounts += Run.slots_for(slot)
		fitted += Run.slots_used(slot)
	return "MOUNTS %d OF %d\n%d CARDS\n%d CARDS A TURN" % [fitted, mounts, cards, Run.hand_size()]


## What the settled refit put on the ship or took off it, its cards fanned into the stack or out (`DeckFly`). Never
## while a part is in the hand; the view's first settle only remembers. Why: docs/why/DeckFly.md#fan-then-sweep
func _deck_moved() -> void:
	if _lifted != null:
		return
	if not _deck_known:
		_deck_known = true
		_deck_was.assign(Run.installed)
		return
	# one play for the frame: a swap settles twice (the old part into the hold, then the new one on)
	if not _deck_due:
		_deck_due = true
		_fly_deck.call_deferred()


## What came aboard and what left since the last play, its cards played once the view has laid them out.
func _fly_deck() -> void:
	_deck_due = false
	if _lifted != null or not is_inside_tree():
		return
	var added: Array[ModuleData] = []
	var gone: Array[ModuleData] = []
	for m in Run.installed:
		if not _deck_was.has(m):
			added.append(m)
	for m in _deck_was:
		if not Run.installed.has(m):
			gone.append(m)
	_deck_was.assign(Run.installed)
	var cin: Array[CardData] = []
	var cout: Array[CardData] = []
	var from := Rect2()
	var to := Rect2()
	for m in added:
		cin.append_array(m.resolved_cards())
		from = _part_box(m)
	# (in this view a part leaves the ship only into the hold: dragged there, or pushed there by a swap)
	for m in gone:
		cout.append_array(m.resolved_cards())
		to = _hold_box(m)
	if cin.is_empty() and cout.is_empty():
		return
	# over everything in the view but an open deck popup
	move_child(_deck_fly, -1)
	if _deck_pop != null:
		move_child(_deck_pop, -1)
	_deck_fly.play(cin, from, cout, to, Run.deck_size() - cin.size() + cout.size(),
		DB.manufacturers.get(Run.hull.manufacturer) as ManufacturerData)


## A fitted part as drawn on the hull, global px (the hull's middle if it is not drawn).
func _part_box(m: ModuleData) -> Rect2:
	var xf := _mounts.get_global_transform()
	for s in _mounts.spots():
		if s.held == m:
			var r := _mounts.part_rect(m, s.slot, _mounts.part_drawn_at(s), _mounts.part_mag())
			return Rect2(xf * r.position, r.size * xf.get_scale())
	return UiRect.of(_ship)


## A part in the hold as drawn there, global px (the hold's box if it is not drawn).
func _hold_box(m: ModuleData) -> Rect2:
	for c in _hold.get_children():
		if c is ItemIcon and (c as ItemIcon).held_item() == m:
			return UiRect.of(c as Control)
	return UiRect.of(_hold)


## A container's untaken things into a grid (taken ones are gone from it: they
## are in your hold, or somebody else's).
func _fill(g: SalvageGrid, h: MapGen.Jetsam) -> void:
	var n: MapGen.MapNode = Run.node_at()
	var items: Array = []
	if h != null and n != null:
		for i in h.items.size():
			if not n.taken.has(h.option(i)):
				items.append(h.items[i])
	g.setup(items, {}, 4)
	_quiet(g)


## No Godot tooltips in here: the card is the popup, and a second would stack on it.
func _quiet(g: Control) -> void:
	for c in g.get_children():
		if c is ItemIcon:
			(c as Control).tooltip_text = ""


func _on_ship_changed() -> void:
	if is_inside_tree():
		_refresh()


func _toast(s: String, bad: bool = false) -> void:
	_say.text = s
	_say.add_theme_color_override("font_color", UITheme.BAD if bad else UITheme.TRACTOR)
	_say.visible = true
	_say_until = GameClock.now_ms() + 1800
	_sync_cover()


# --------------------------------------------------------------- moving parts
# Run's rule, every one of them (see the head of this file).

func _on_lift(m: ModuleData) -> void:
	if m == null or not Run.installed.has(m):
		return
	_lifted = m
	_lifted_mount = Run.lift_part(m)
	Audio.play(&"hold_lift", 0.08)


func _on_release() -> void:
	var m := _lifted
	_lifted = null
	if m == null or Run.installed.has(m) or Run.cargo.has(m):
		return
	Run.unlift_part(m, _lifted_mount)


## Onto a ring on the hull. From the loot, the thing is claimed into the hold
## first (the same claim SECTOR LOOT makes), then fitted from there.
func _on_mount_drop(payload: Dictionary, slot: ModuleData.Slot, index: int) -> void:
	var m: ModuleData = payload.get("module")
	if m == null or _busy:
		return
	if String(payload.get("origin", &"")) == "bag":
		_busy = true
		var got: bool = await Run.take_item(m)
		_busy = false
		if not got:
			_toast("NO ROOM IN THE HOLD FOR %s" % m.name.to_upper(), true)
			return
		TransferView.take_fx()
	var r := Run.fit_at_mount(m, slot, index, _lifted_mount if m == _lifted else -1)
	if r == Run.Refit.REFUSED:
		return
	if r == Run.Refit.FITTED or m == _lifted:
		_lifted = null
	Audio.act(&"module_install")
	_toast(("FITTED %s" if r == Run.Refit.FITTED else "SWAPPED %s") % m.name.to_upper())
	_refresh()


## Onto a cell of the hold: from the hold, off the ship, or out of the loot.
func _on_hold_drop(payload: Dictionary, at: Vector2i) -> void:
	var m: HoldItem = payload.get("module")
	if m == null or _busy:
		return
	if String(payload.get("origin", &"")) == "bag":
		_busy = true
		# (named now: scrap poured into the piles aboard leaves its pile at 0)
		var said := m.name.to_upper()
		var got: bool = await Run.take_item(m)
		_busy = false
		if not got:
			_toast("NO ROOM IN THE HOLD FOR %s" % said, true)
			return
		# where it was dropped, if it fits there (it is in the hold already); money was cashed, not held
		if not m is CreditChit:
			Run.stow_at(m, at)
		TransferView.take_fx()
		_toast("TAKEN %s" % said)
		_refresh()
		return
	if not Run.stow_at(m, at, m == _lifted):
		_refresh()
		return
	if m == _lifted:
		_lifted = null
		_toast("STORED %s" % m.name.to_upper())
	Audio.play(&"hold_stow", 0.08)
	_refresh()


## Everything left in one container, into the hold, as far as it will go.
func _take_all(h: MapGen.Jetsam) -> void:
	var n: MapGen.MapNode = Run.node_at()
	if h == null or n == null or _busy:
		return
	# Nothing is taken before it is revealed: the rest are shown first, with their one sound.
	if _pop_grid != null and _pop_grid.revealing():
		_pop_grid.skip_reveal()
	_busy = true
	var took := 0
	var left := 0
	for i in h.items.size():
		if n.taken.has(h.option(i)):
			continue
		if await Run.take_from_jetsam(n, h, i):
			took += 1
		else:
			left += 1
	_busy = false
	if took > 0:
		TransferView.take_fx()
	if left > 0:
		_toast("NO ROOM IN THE HOLD FOR %d MORE" % left, true)
	elif took > 0:
		_toast("TAKEN %d" % took)
	_refresh()


# --------------------------------------------------------------- the pointer

func _input(e: InputEvent) -> void:
	if _goal <= 0.0:
		return
	var key := e as InputEventKey
	if _rename != null:
		# THE PROMPT HAS THE KEYS: letters go to its field, Esc shuts it
		if key != null and key.pressed and key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_rename.queue_free()
			_rename = null
		return
	if key != null and key.pressed and not key.echo and key.is_action_pressed(&"hold_turn"):
		# R: the part in the hand, else the one under the pointer in the hold
		if ShipScreen.turn_carried(get_viewport()) or ShipScreen.turn_in_hold(_hold, _pointer()):
			get_viewport().set_input_as_handled()
			_quiet(_hold)
		return
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		# a popup first, then the cutaway
		get_viewport().set_input_as_handled()
		if deck_popup() != null:
			_deck_pop.close()
		elif _popup != null:
			close_popup()
		else:
			close()
		return
	var mm := e as InputEventMouseMotion
	# (not through the deck's popup: no part's card under it)
	if mm != null and deck_popup() == null:
		_point(mm.global_position)


## WHAT IS UNDER THE POINTER, for the card: a part on the hull, a module in the
## hold, or one in the open popup -- the same card wherever it is.
func _point(gp: Vector2) -> void:
	_last_gp = gp
	if _carrying():
		_panel_vis()
		return
	var m: HoldItem = null
	var at := Rect2()
	# the open popup first: it is drawn over everything but the card
	if _pop_grid != null:
		for c in _pop_grid.get_children():
			if c is ItemIcon and (c as Control).is_visible_in_tree() and UiRect.of(c as Control).has_point(gp):
				m = (c as ItemIcon).held_item()
				# (beside the whole popup, so the card covers none of it)
				at = UiRect.of(_popup)
	if m == null:
		# (any item, not only a module: `icon_at` is R's, which turns parts)
		var ic := _hold.item_at(gp)
		if ic != null:
			m = ic.held_item()
			at = UiRect.of(ic)
	var over_popup := _popup != null and UiRect.of(_popup).has_point(gp)
	if m == null and not over_popup:
		var lp := _mounts.get_global_transform().affine_inverse() * gp
		var part := _mounts.part_under(lp)
		if part != null:
			m = part
			for s in _mounts.spots():
				if s.held == part:
					var r := _mounts.part_rect(part, s.slot, _mounts.part_drawn_at(s), _mounts.part_mag())
					at = Rect2(_mounts.get_global_transform() * r.position, r.size * _mounts.get_global_transform().get_scale())
	if not (m is ModuleData or m is MaterialData or m is CreditChit or m is ScrapPile):
		m = null
	if m == null and _dross.is_visible_in_tree() and UiRect.of(_dross).has_point(gp):
		_show(&"dross", UiRect.of(_dross))
		return
	_show(m, at)


## A click on the hull: on a part, the part's (a lift); on the hull's own
## pixels, nothing; on the clear canvas round it, the sky's.
func _on_hull_input(e: InputEvent) -> void:
	var mm := e as InputEventMouseMotion
	if mm != null:
		_patches.point(_spot_at(mm.position))
		return
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	# a part first (it lifts), then a damage spot (it patches), then the rest of the hull (nothing)
	if _mounts.part_under(mb.position) != null or _mounts.hit_drawn(mb.position):
		return
	var spot := _spot_at(mb.position)
	if spot != null:
		_mounts.accept_event()
		if _perk_show != null:
			_perk_show.spent_at = _patches.get_global_transform() * _patches.at(spot)
		_patches.press(spot)
		return
	if on_hull(_ship, mb.position):
		return
	_mounts.accept_event()
	_sky_click(mb.global_position)


## The damage spot under a point in the parts' pixels, or null: never under a drawn part, never
## while a part is carried (the module covers the hole, Dec 1).
func _spot_at(p: Vector2) -> PatchSpot:
	if _patches == null or _carrying() or _mounts.part_under(p) != null or _mounts.hit_drawn(p):
		return null
	var q := _patches.get_global_transform().affine_inverse() * (_mounts.get_global_transform() * p)
	return _patches.spot_at(q)


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and t >= 0.98:
		accept_event()
		_sky_click(mb.global_position)


## A sky click shuts a popup, else the cutaway; the wreck behind does not open (Jon).
func _sky_click(_gp: Vector2) -> void:
	if _popup != null:
		close_popup()
		return
	close()


# --------------------------------------------------------------- the hover outline

## Only the ship's own pixels, give or take two, take the click, not the empty canvas.
static func on_hull(v: ShipView, p: Vector2) -> bool:
	var img := v.canvas()
	if img == null:
		return false
	var kk := v.art_scale()
	var origin := ((v.size - Vector2(v.canvas_width(), v.canvas_height())) * 0.5).floor()
	var c := ((p - origin) / maxf(kk, 0.5)).floor()
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := Vector2i(int(c.x) + dx, int(c.y) + dy)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() \
					and img.get_pixel(q.x, q.y).a > 0.1:
				return true
	return false


## The hull's outline is the game's one outline (`MarkOutline`, C1): kept under this name
## for the screens and harnesses that build it here.
## Why: docs/why/CutawayView.md#hull-outline
class Outline extends MarkOutline:
	pass
