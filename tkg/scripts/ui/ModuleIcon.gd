class_name ModuleIcon
extends ItemIcon

## Three channels (manufacturer, grade, use), none needing a word; the glyph shares the card's art.
## Why: docs/why/ModuleIcon.md#module-icon

const SIZE := 44

## Clear space inside the cell, applied in `part_scale` so the hull inherits it.
const PAD := 4.0

## Measured 0.82: 0.88 crushed the grades into one band, 0.80 leaves no colour margin.
## The 3.0:1 legibility floor (Elitaris's gold binds) is held by `-- holdtest`.
## Why: docs/why/ModuleIcon.md#plate-ground
const GROUND := 0.82

## Cells are authored at 2x; where the ship draws smaller the cells must scale with it.
## Why: docs/why/ModuleIcon.md#hold-magnification
const HOLD_K := 2.0

var module: ModuleData
## The part uses the box's own scale, not a hardcoded `HOLD_K` that agreed only by luck.
## Why: docs/why/ModuleIcon.md#part-scale
var plate_scale: float = HOLD_K
## The part alone, for shelves, where a boxed plate looks like a slot stuck to furniture.
var bare := false
## Where a drag from here would be taking it FROM. The drop target needs to know
## whether this is a refit or an install.

## Both drag sources use this, so a part is carried as the same object at the same size.
static func ghost_for(m: ModuleData, from: StringName, at: Vector2) -> Control:
	var g := ModuleIcon.new()
	g.setup(m, from)
	return ItemIcon.wrap_ghost(g, at)


func held_item() -> HoldItem:
	return module


func _ghost() -> Control:
	return ghost_for(module, origin, global_position)



func setup(m: ModuleData, from: StringName) -> void:
	module = m
	origin = from
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = _hint()
	queue_redraw()

## A Control showing the part and its cards, not a string.
## Uses `resolved_cards()` so what is drawn is what the deck gets (Grant Count Law).
## Why: docs/why/ModuleIcon.md#tooltip
func _make_custom_tooltip(_for_text: String) -> Object:
	if module == null:
		return null
	return tip_for(module)


## Shared with LOCAL's cutaway hover card so the two cannot drift.
static func tip_for(module: ModuleData) -> Control:
	var row := ReadoutRow.new()
	row.set_meta(&"module", module)
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holo_readout(module))
	var i := 0
	for c in module.resolved_cards():
		var v := CardView.new()
		# `true`: drawn bright, not at the unplayable dim (Jon, Nov 9); the lift and the click a
		# playable card gets live behind the hand and the mouse, and this one takes neither
		v.setup(c, true, 1)
		# IGNORE, not STOP: a tooltip that eats the mouse counts as leaving what you point at.
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(BobCard.new(v, i))
		i += 1
	# Nothing in a tooltip takes the mouse: the box's rules are HSeparators, which stop it by default.
	for n in row.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


## The part's box: wider than a card so the word lines run long, not tall (Jon, Nov 28, 7).
const READOUT_W := 256


## THE PART'S BOX IN THE TAG'S LOOK (Jon, Nov 28, 7): the readout on the GLITCH plate, opening
## and wearing as every tooltip does, and under it what each word its cards print does.
## Why: docs/why/ModuleIcon.md#holo-readout
static func holo_readout(module: ModuleData) -> PanelContainer:
	var ro := Widgets.module_readout(module, READOUT_W)
	# as tall as its lines, not its cards beside it (Jon, Dec 17: "Exchange box too")
	ro.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_on_plate(ro)
	var box := ro.get_child(0) as VBoxContainer
	if box != null:
		_words_into(box, keyword_lines(module))
	HoloTag.wear(ro)
	return ro


## Under a rule, each word and what it does, term in ICE, sentence in COLD; nothing for no words.
static func _words_into(box: VBoxContainer, words: Array[Array]) -> void:
	if words.is_empty():
		return
	box.add_child(UITheme.hsep())
	for k in words.size():
		var pair: Array = words[k]
		var term := UITheme.body(String(pair[0]).to_upper(), UITheme.ICE, UITheme.FS_SMALL)
		term.name = "Term%d" % k
		box.add_child(term)
		var said := UITheme.body(String(pair[1]), UITheme.COLD, UITheme.FS_SMALL)
		said.name = "Means%d" % k
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.custom_minimum_size = Vector2(READOUT_W - 16, 0)
		box.add_child(said)


## A readout on the GLITCH plate, every wrapping line its full width up front (measured one letter wide, the box
## stood tall).
static func _on_plate(ro: PanelContainer) -> void:
	var sb := HoloTag.plate().duplicate() as StyleBoxTexture
	sb.set_content_margin(SIDE_LEFT, 8)
	sb.set_content_margin(SIDE_RIGHT, 8)
	sb.set_content_margin(SIDE_TOP, 7)
	sb.set_content_margin(SIDE_BOTTOM, 7)
	ro.add_theme_stylebox_override("panel", sb)
	for l in ro.find_children("*", "Label", true, false):
		if (l as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(l as Label).custom_minimum_size.x = READOUT_W - 16


## ONE CARD IN THE PART'S LOOK (Jon, Dec 17, a choice's malfunction: "something similar for the shop"): the card's
## box (`Widgets.card_readout`: its name, type, and each word it prints with what it does) on the GLITCH plate, and
## the card beside it, bobbing, as `tip_for` lays a part. Nothing in it takes the mouse.
## Why: docs/why/ModuleIcon.md#holo-readout
static func card_tip(c: CardData) -> ReadoutRow:
	var row := ReadoutRow.new()
	row.add_theme_constant_override("separation", 6)
	var ro := Widgets.card_readout(c)
	ro.custom_minimum_size.x = READOUT_W
	# as tall as its lines, not the card's height beside it (Jon, Dec 17: "scale the box to the text lines")
	ro.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_on_plate(ro)
	HoloTag.wear(ro)
	row.add_child(ro)
	var v := CardView.new()
	v.setup(c, true, 1)
	row.add_child(BobCard.new(v, 0))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in row.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


## THE REFIT VIEW'S MALFUNCTIONS (Jon, Dec 17, "Refit view too": yes): the part hover's look for the cards in your
## deck, a box on the GLITCH plate as tall as its lines with each word they print said once, then each card bobbing,
## its count beside it past one. No words, no box. Nothing in it takes the mouse.
static func cards_tip(title: String, cards: Array[CardData], counts: Array[int]) -> ReadoutRow:
	var row := ReadoutRow.new()
	row.add_theme_constant_override("separation", 6)
	var words := keyword_lines_of(cards)
	if not words.is_empty():
		var ro := PanelContainer.new()
		ro.custom_minimum_size.x = READOUT_W
		ro.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		ro.add_child(box)
		box.add_child(UITheme.body(title, UITheme.ICE, UITheme.FS_SMALL))
		_words_into(box, words)
		_on_plate(ro)
		HoloTag.wear(ro)
		row.add_child(ro)
	for i in cards.size():
		var v := CardView.new()
		v.setup(cards[i], true, 1)
		row.add_child(BobCard.new(v, i))
		if counts[i] > 1:
			var x := UITheme.body("x%d" % counts[i], UITheme.LEAVE, UITheme.FS_SMALL)
			x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(x)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in row.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


## Each keyword the part's cards print, with what it does, once: [term, sentence], in card order.
static func keyword_lines(module: ModuleData) -> Array[Array]:
	return keyword_lines_of(module.resolved_cards())


## Each keyword `cards` print, with what it does, once: [term, sentence], in card order.
static func keyword_lines_of(cards: Array[CardData]) -> Array[Array]:
	var out: Array[Array] = []
	var seen := {}
	for c in cards:
		for raw in (c as CardData).keywords():
			var pair: Array = raw
			# by the word alone: each word has one sentence (Jon, Nov 29)
			var k := String(pair[0])
			if seen.has(k):
				continue
			seen[k] = true
			out.append(pair)
	return out


## THE READOUT'S ROW, with no plate round it (Jon, Nov 9: "remove the square border"): the
## part's panel and its cards float over the scene, each on a soft dark shadow drawn here,
## under the children. Why: docs/why/ModuleIcon.md#readout-bob
class ReadoutRow extends HBoxContainer:
	func _init() -> void:
		sort_children.connect(queue_redraw)

	func _draw() -> void:
		for c in get_children():
			var k := c as Control
			# (a card bobs on its own shadow; a count beside it needs none)
			if k == null or not k.visible or k is BobCard or k is Label:
				continue
			shadow(self, Rect2(k.position, k.size))

	## The soft shadow under a piece of the readout: two steps of black, 2 and 4 px off.
	static func shadow(ci: CanvasItem, r: Rect2) -> void:
		ci.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(0, 0, 0, 0.22), true)
		ci.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, 0.45), true)


## THE CARDS IN A PART'S READOUT bob, each on its own beat (Jon, Nov 9, then "wayyyy
## smoother"): the card sits in this holder, which moves it on a continuous sine, `SWING` px
## either way, on GameClock. The holder never moves; nothing here can be clicked; freed with
## the readout, the bob stops. Why: docs/why/ModuleIcon.md#readout-bob
class BobCard extends Control:
	const SWING := 2.0
	var card: Control
	var period := 2.0
	var phase := 0.0

	func _init(c: Control, i: int) -> void:
		card = c
		period = 1.6 + 0.2 * float(i % 5)
		phase = 1.7 * float(i)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = c.custom_minimum_size
		add_child(c)

	## Where the card sits at `t` seconds on its beat: a sine, so it eases at both ends.
	func offset_at(t: float) -> float:
		return SWING * sin(TAU * t / period + phase)

	func _process(_d: float) -> void:
		card.position.y = offset_at(GameClock.now())
		queue_redraw()

	## The card's shadow rides with it.
	func _draw() -> void:
		ReadoutRow.shadow(self, Rect2(card.position, card.size))


## Godot asks for a tooltip only when `tooltip_text` is non-empty, so this arms it.
func _hint() -> String:
	if module == null:
		return ""
	return module.name


## Drawn to the control's own size, as a 1x3 gun is the same icon at another footprint.
## Why: docs/why/ModuleIcon.md#draw-size
func _draw() -> void:
	var hi := hold_art(module, plate_scale)
	if bare and module != null:
		var mf: ManufacturerData = DB.manufacturers.get(module.manufacturer)
		draw_body(self, module, Rect2(Vector2.ZERO, size),
			mf.colour if mf != null else UITheme.COLD, Vector2i.ZERO, false,
			plate_scale, hi)
		return
	draw_plate(self, module, Rect2(Vector2.ZERO, size), Vector2i.ZERO,
		false, plate_scale, hi)


## The hold's own picture, only where it lands whole: 40 px a cell at an even scale, drawn at
## scale / 2. Null elsewhere (shelf, hull), which keeps `sprite`. Why: docs/why/ModuleIcon.md#hold-art
static func hold_art(m: ModuleData, scale: float) -> Texture2D:
	if m == null or m.hold_sprite == null:
		return null
	if scale < 2.0 or scale != roundf(scale) or int(scale) % 2 != 0:
		return null
	return m.hold_sprite

## Static and rect-taking so the hull draws the identical part at the identical size.
## `cells` stops the hull standing a gun on end just because the hold turned it.
## Why: docs/why/ModuleIcon.md#drawing-a-part
static func draw_plate(ci: CanvasItem, m: ModuleData, r: Rect2,
		cells := Vector2i.ZERO, mirror: bool = false,
		scale: float = HOLD_K, hi: Texture2D = null) -> void:
	if m == null:
		return
	var manufacturer: ManufacturerData = DB.manufacturers.get(m.manufacturer)
	var mark: Color = manufacturer.colour if manufacturer != null else UITheme.COLD
	var rar := ModuleData.rarity_colour(m.rarity)
	# Rarity is the ground, darkened to a tint, so plates sort by quality at a glance.
	ci.draw_rect(r, rar.lerp(UITheme.VOID, GROUND), true)

	# A bet that generated art will show the manufacturer, so no stripe. Revisit if it does not.
	# Why: docs/why/ModuleIcon.md#manufacturer-as-art

	# Drawn at the size the hull draws it, via `part_scale` on the same box (was min(w, h) / 26).
	# Why: docs/why/ModuleIcon.md#silhouette-size
	var f := m.footprint() if cells == Vector2i.ZERO else cells
	# The art is the rarity, not the manufacturer, which the field already says.
	draw_body(ci, m, r, mark, f, mirror, scale, hi)

	# What goes OVER the art: the edge, and the AUGMENTED mark, from one list (`plate_ink`).
	for q in plate_ink(m, r, scale):
		ci.draw_rect(q[0], q[1], true)


## Everything a plate inks over its art, as [Rect2, Color] in paint order: the edge (a
## contraband ground is darker than the screen, so only the edge shows), then the AUGMENTED
## mark, last, only when `m.augmented`. `-- attrtest` reads this list.
static func plate_ink(m: ModuleData, r: Rect2, scale: float = HOLD_K) -> Array:
	var out: Array = []
	if m == null:
		return out
	var e := ModuleData.rarity_ink(m.rarity)
	var p := r.position
	var z := r.size
	for side in [Rect2(p, Vector2(z.x, 1)), Rect2(p + Vector2(0, z.y - 1), Vector2(z.x, 1)),
			Rect2(p, Vector2(1, z.y)), Rect2(p + Vector2(z.x - 1, 0), Vector2(1, z.y))]:
		out.append([side, e])
	if m.augmented:
		out.append_array(augment_mark(r, scale))
	return out


## The AUGMENTED mark's legs at 1x, in pixels. Scaled with the plate, never
## under 3 so it still reads at 1x.
const MARK := 2.5

## THE AUGMENTED MARK: a small ICE wedge in the plate's top-right corner, cut from the corner
## like a folded tab, with a one-pixel VOID rim on its long side.
## Why: docs/why/ModuleIcon.md#the-augmented-mark
static func augment_mark(r: Rect2, scale: float = HOLD_K) -> Array:
	var n := maxi(3, int(roundf(MARK * scale)))
	n = mini(n, int(minf(r.size.x, r.size.y) * 0.5))
	var out: Array = []
	if n < 1:
		return out
	var x1 := roundf(r.end.x)
	var y0 := roundf(r.position.y)
	for y in n + 1:
		var w := float(n + 1 - y)
		out.append([Rect2(x1 - w, y0 + y, w, 1), UITheme.VOID])
	for y in n:
		var w2 := float(n - y)
		out.append([Rect2(x1 - w2, y0 + y, w2, 1), UITheme.ICE])
	return out

## One door for hull and hold to choose sprite or silhouette, so the two cannot drift.
## Why: docs/why/ModuleIcon.md#part-drawing
static func draw_body(ci: CanvasItem, m: ModuleData, box: Rect2, col: Color,
		cells := Vector2i.ZERO, mirror: bool = false, scale: float = 1.0,
		hi: Texture2D = null) -> void:
	if m == null:
		return
	var f := m.footprint() if cells == Vector2i.ZERO else cells
	# `hi` is the hold's 40 px a cell art (`hold_art`): half the scale, the same size on screen.
	if hi != null:
		draw_sprite(ci, hi, box, mirror, scale * 0.5, sprite_turn(hi, f))
		return
	if m.sprite != null:
		draw_sprite(ci, m.sprite, box, mirror, scale, sprite_turn(m.sprite, f))
		return
	fill_part(ci, m.slot, box, col, part_scale(m.slot, f, box.size),
		part_turn(m.slot, f), mirror)


## Scale comes from the view as a whole multiple, never fitted to the box.
## `upright` stands it on end like the silhouette path, or art hung out over neighbours.
## Why: docs/why/ModuleIcon.md#sprite-drawing
static func draw_sprite(ci: CanvasItem, tex: Texture2D, box: Rect2,
		mirror: bool = false, scale: float = 1.0, upright: bool = false) -> void:
	var src := Vector2(tex.get_size())
	if src.x < 1.0 or src.y < 1.0:
		return
	var k := maxi(1, int(roundf(scale)))
	var dst := src * float(k)
	var cy := box.get_center().y
	if not upright:
		var r := Rect2((box.position + (box.size - dst) * 0.5).round(), dst)
		# Mirrored about the BOX's middle, the same line `fill_part` reflects the
		# silhouette about, so a flipped part lands in the same place either way.
		if mirror:
			ci.draw_set_transform_matrix(Transform2D(Vector2(1.0, 0.0),
				Vector2(0.0, -1.0), Vector2(0.0, cy * 2.0)))
		ci.draw_texture_rect(tex, r, false)
		if mirror:
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		return

	# Anticlockwise to match `draw_part`, or art and silhouette disagree. Mirror composes after.
	# Why: docs/why/ModuleIcon.md#sprite-turning
	var c := box.get_center().round()
	var t := Transform2D(-PI * 0.5, c)
	if mirror:
		t = Transform2D(Vector2(1.0, 0.0), Vector2(0.0, -1.0),
			Vector2(0.0, cy * 2.0)) * t
	ci.draw_set_transform_matrix(t)
	# Drawn about the ORIGIN, because the transform carries it to the box.
	ci.draw_texture_rect(tex, Rect2((-dst * 0.5).round(), dst), false)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## One function for hold and hull. `mirror_y` is a parameter as `draw_set_transform` replaces.
## Why: docs/why/ModuleIcon.md#silhouette
static func draw_part(ci: CanvasItem, slot: ModuleData.Slot, at: Vector2,
		col: Color, s: float = 1.0, upright: bool = false,
		mirror_y: float = INF) -> void:
	var dark := col.lerp(Color("#0a0e13"), 0.55)
	var lite := col.lerp(Color.WHITE, 0.3)
	# Drawn about the origin and moved by a transform; a quarter turn anticlockwise stands it up.
	var t := Transform2D(-PI * 0.5 if upright else 0.0, at)
	if mirror_y != INF:
		t = Transform2D(Vector2(1.0, 0.0), Vector2(0.0, -1.0),
			Vector2(0.0, mirror_y * 2.0)) * t
	ci.draw_set_transform_matrix(t)
	match slot:
		ModuleData.Slot.WEAPON:
			ci.draw_rect(Rect2(-4.0 * s, -2.5 * s, 9.0 * s, 5.0 * s), dark, true)
			ci.draw_rect(Rect2(-4.0 * s, -2.5 * s, 9.0 * s, 1.0 * s), lite, true)
			ci.draw_rect(Rect2(5.0 * s, -1.0 * s, 7.0 * s, 2.0 * s), col, true)
			ci.draw_rect(Rect2(12.0 * s, -1.0 * s, 2.0 * s, 2.0 * s), UITheme.VOID, true)
		ModuleData.Slot.SYSTEM:
			ci.draw_rect(Rect2(-5.5 * s, -2.0 * s, 11.0 * s, 4.0 * s), dark, true)
			ci.draw_rect(Rect2(-5.5 * s, -2.0 * s, 11.0 * s, 1.0 * s), col, true)
			ci.draw_rect(Rect2(-3.5 * s, 0.0, 3.0 * s, 1.0 * s), lite, true)
		_:
			ci.draw_rect(Rect2(-1.5 * s, -3.5 * s, 3.0 * s, 7.0 * s), dark, true)
			ci.draw_rect(Rect2(-0.5 * s, -6.5 * s, 1.0 * s, 4.0 * s), col, true)
			ci.draw_rect(Rect2(-0.5 * s, -7.5 * s, 1.0 * s, 1.0 * s), lite, true)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## One function for the box a part occupies, so hold, hull and drag ghost agree.
## Same arithmetic as `MountPoints.part_rect`, or a part differs between gallery and ship.
## Why: docs/why/ModuleIcon.md#part-box
static func footprint_box(m: HoldItem, k: float = HOLD_K) -> Vector2:
	var f := m.footprint()
	var q := k / HOLD_K
	var step := (float(HoldGrid.CELL) + float(HoldGrid.GAP)) * q
	return Vector2(f) * step - Vector2(HoldGrid.GAP, HoldGrid.GAP) * q


## Silhouette size unscaled, read off the rectangles below, so change both together.
static func part_extent(slot: ModuleData.Slot) -> Vector2:
	match slot:
		ModuleData.Slot.WEAPON: return Vector2(18.0, 5.0)
		ModuleData.Slot.SYSTEM: return Vector2(11.0, 4.0)
		_: return Vector2(3.0, 11.0)


## Not zero: a weapon is drawn from its breech, so centring the origin hung barrels out.
## Why: docs/why/ModuleIcon.md#part-offset
static func part_offset(slot: ModuleData.Slot) -> Vector2:
	match slot:
		ModuleData.Slot.WEAPON: return Vector2(5.0, 0.0)
		ModuleData.Slot.SYSTEM: return Vector2.ZERO
		_: return Vector2(0.0, -2.0)


## The one way to centre a silhouette; the box centre is wrong for asymmetric shapes.
## Why: docs/why/ModuleIcon.md#filling-a-box
static func fill_part(ci: CanvasItem, slot: ModuleData.Slot, box: Rect2,
		col: Color, s: float, upright: bool, mirror: bool = false) -> void:
	# Mirror about the box's middle, not the draw origin, or the gun slides out of its plate.
	var my := box.get_center().y if mirror else INF
	draw_part(ci, slot, part_origin(slot, box, s, upright), col, s, upright, my)


## Not the box centre: the bounding box sits five units ahead of the breech.
## Split out so a test can ask where the ink will go.
## Why: docs/why/ModuleIcon.md#part-origin
static func part_origin(slot: ModuleData.Slot, box: Rect2, s: float,
		upright: bool) -> Vector2:
	var off := part_offset(slot) * s
	# `draw_part` turns anticlockwise about its origin, so the offset turns too.
	if upright:
		off = Vector2(off.y, -off.x)
	return (part_rect(slot, box, s, upright).get_center() - off).round()


## Separate from `fill_part` so a test can assert where the ink lands.
## Why: docs/why/ModuleIcon.md#part-origin
static func part_rect(slot: ModuleData.Slot, box: Rect2, s: float,
		upright: bool) -> Rect2:
	var ext := part_extent(slot) * s
	if upright:
		ext = Vector2(ext.y, ext.x)
	return Rect2((box.get_center() - ext * 0.5).round(), ext)


## Guns bolt on at the breech, systems at their middle. It follows the anticlockwise turn.
## Why: docs/why/ModuleIcon.md#mount-anchor
static func mount_anchor(slot: ModuleData.Slot, box: Vector2, upright: bool,
		cell: float = float(HoldGrid.CELL)) -> Vector2:
	if slot != ModuleData.Slot.WEAPON:
		return box * 0.5
	var half := cell * 0.5
	return Vector2(box.x * 0.5, box.y - half) if upright \
		else Vector2(half, box.y * 0.5)


## Matches long axis to long axis, as weapons are authored long across and masts long down.
## Why: docs/why/ModuleIcon.md#part-turning
static func part_turn(slot: ModuleData.Slot, f: Vector2i) -> bool:
	if f.x == f.y:
		return false
	var nat := part_extent(slot)
	return (f.y > f.x) != (nat.y > nat.x)


## For sprites the art's own shape decides, as the slot says nothing about a given PNG.
## Why: docs/why/ModuleIcon.md#part-turning
static func sprite_turn(tex: Texture2D, f: Vector2i) -> bool:
	if tex == null or f.x == f.y:
		return false
	var s := Vector2(tex.get_size())
	if s.x == s.y:
		return false
	return (f.y > f.x) != (s.y > s.x)


## Fractional on purpose: these are rectangles computed at draw time, not a bitmap.
## Why: docs/why/ModuleIcon.md#part-scale
static func part_scale(slot: ModuleData.Slot, f: Vector2i, box: Vector2) -> float:
	var nat := part_extent(slot)
	if part_turn(slot, f):
		nat = Vector2(nat.y, nat.x)
	var room := Vector2(maxf(4.0, box.x - PAD * 2.0), maxf(4.0, box.y - PAD * 2.0))
	return maxf(0.35, minf(room.x / nat.x, room.y / nat.y))
