class_name LabUpgrade
extends Control

## THE LAB'S UPGRADE PAGE (Jon, Nov 18): the hull one grade up, C to B to A to S, paid in
## materials, in the RECIPES page's place. "Artifact materials pay for a whole grade step."
## Why: docs/why/LabUpgrade.md#the-labs-upgrade-page

## Something that glows changed: whoever blooms it (`LabZoom`) redraws.
signal lit_changed
## UPGRADE pressed: the Lab opens the hold to pay (`LabZoom`).
signal upgrade

const W := 960
const H := 540
const T := 26
const GLASS := Rect2i(26, 26, 908, 488)
const BG := LabBoard.BG
const OWN := LabBoard.OWN
const OWN_D := LabBoard.OWN_D
const NEXT := LabBoard.NEXT
const NEXT_D := LabBoard.NEXT_D
const HOT := LabBoard.HOT
const BAD := LabBoard.BAD
const ICE := LabBoard.ICE
const CHILL := LabBoard.CHILL
const LATER_R := LabBoard.LATER_R
const LATER_T := LabBoard.LATER_T
const HR := LabBoard.HR
## The hull's picture: its middle, and the two grade rings right of it.
const PIC := Vector2i(250, 200)
const RING_A := Vector2i(600, 150)
const RING_B := Vector2i(780, 150)
## The stat rows: where they start, and their pitch.
const ROWS_X := 560
const ROWS_Y := 222
const ROW_H := 16

var tint := Color(190.0 / 255.0, 240.0 / 255.0, 235.0 / 255.0)
## The light pass (see LabBoard): only what glows.
var light := false
## Every box drawn, for the box test: [name, Rect2i].
var leaves: Array = []
var phase := 0.0
var commit_button: LabPlate
## The bill under the key, as drawn: what a test reads.
var bill_words := ""
## The step just made: its log line, "" when none, and the hull as it was before it.
var done := ""
var from: HullData = null
var _live: Control
var _clock := 0.0
var _frame := -1
var _pic_key := ""
var _pic: Array[Texture2D] = []


func _init() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_live = Control.new()
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.size = Vector2(W, H)
	_live.draw.connect(func() -> void:
		paint_live(_live)
		lit_changed.emit())
	add_child(_live)
	commit_button = LabPlate.new("UPGRADE", &"commit")
	commit_button.size = Vector2(150, 19)
	commit_button.position = Vector2(W - T - 14 - 150, 461)
	commit_button.pressed.connect(func() -> void: upgrade.emit())
	add_child(commit_button)


## What the step would add, as [word, now, next] for each number that moves.
static func changes(h: HullData, up: HullData) -> Array[Array]:
	var out: Array[Array] = []
	if h == null or up == null:
		return out
	for row: Array in [["MAX HULL", "max_hull"], ["HEAT CAP", "heat_cap"], ["WEAPON MOUNTS", "weapon_slots"],
			["SYSTEM MOUNTS", "system_slots"], ["REACTOR", "reactor"], ["COOLING", "dissipation"]]:
		var a := int(h.get(row[1]))
		var b := int(up.get(row[1]))
		if a != b:
			out.append([row[0], a, b])
	return out


## The perks the next grade adds, as their names.
static func new_perks(h: HullData, up: HullData) -> Array[String]:
	var out: Array[String] = []
	if h == null or up == null:
		return out
	for p in up.tier_perks:
		if not h.tier_perks.has(p) and DB.hull_perks.has(p):
			out.append(String(DB.hull_perks[p].name).to_upper())
	return out


## Read the run again. Never builds a node.
func refresh() -> void:
	var up := Science.next_grade(Run.hull)
	var n := Run.node_at()
	commit_button.visible = up != null and not Run.science_off and done == ""
	commit_button.disabled = not Science.can_grade_up(n)
	commit_button.queue_redraw()
	queue_redraw()
	_live.queue_redraw()
	lit_changed.emit()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	var f := int(floorf(_clock / LabBoard.FRAME_S)) % LabBoard.FRAMES
	if f != _frame:
		_frame = f
		phase = float(f) / float(LabBoard.FRAMES)
		_live.queue_redraw()


## A frame of the loop held, for a photograph (`stationshot`).
func hold_phase(p: float) -> void:
	set_process(false)
	phase = p
	_live.queue_redraw()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	leaves.clear()
	bill_words = ""
	paint(self)


func _text(ci: CanvasItem, x: int, ycap: int, s: String, c: Color, sz: int = 8, lit: bool = false, name: String = "") -> int:
	var w := LabBoard.tw(s, sz)
	if light:
		if lit:
			LabBoard.text_at(ci, x, ycap, s, c, sz)
		return w
	LabBoard.text_at(ci, x, ycap, s, c, sz)
	var cap := 5 if sz == 8 else 10
	leaves.append([name if name != "" else s, Rect2i(x, ycap - 1, w, cap + 2)])
	return w


## The hull's sprite as the Lab's phosphor, two textures (as it looks, what glows).
func _picture() -> Array[Texture2D]:
	var h := Run.hull
	if h == null or h.sprite == null:
		return []
	var key := "%s|%d|%s" % [h.name, h.tier, tint.to_html()]
	if key != _pic_key:
		var im := h.sprite.get_image()
		if im == null:
			return []
		im = im.duplicate()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_pic.assign(LabAugment.phosphor(im, OWN, OWN_D, true))
		_pic_key = key
	return _pic


## The page's still parts onto `ci`: as it looks, or (`light`) what glows.
func paint(ci: CanvasItem) -> void:
	if Run.science_off or Run.hull == null:
		_text(ci, 380, 250, "THE LAB IS SHUT FOR THIS RUN.", CHILL)
		return
	var h := Run.hull
	# the step on show: this grade to the next, or (just made) the one before to this
	var a := h
	var b := Science.next_grade(h)
	if done != "" and from != null:
		a = from
		b = h
	# the hull, as the Lab sees it
	var pic := _picture()
	if not pic.is_empty():
		var tex: Texture2D = pic[1] if light else pic[0]
		var s := clampi(mini(360 / maxi(1, tex.get_width()), 220 / maxi(1, tex.get_height())), 1, 3)
		var sz := Vector2i(tex.get_size()) * s
		ci.draw_texture_rect(tex, Rect2(PIC - sz / 2, sz), false)
		if not light:
			leaves.append(["hull", Rect2i(PIC - sz / 2, sz)])
	var name := h.name.to_upper()
	_text(ci, PIC.x - LabBoard.tw(name, 16) / 2, 330, name, ICE, 16, false)
	var grade := "%s GRADE" % h.tier_letter()
	_text(ci, PIC.x - LabBoard.tw(grade) / 2, 348, grade, OWN, 8, true)
	# the step: this grade's ring, an arrow, the next one's
	_grade_ring(ci, RING_A, a.tier_letter(), &"owned")
	if b == null:
		_text(ci, ROWS_X, ROWS_Y, "S IS THE TOP GRADE.", ICE)
		_text(ci, ROWS_X, ROWS_Y + ROW_H, "THERE IS NO STEP ABOVE IT.", CHILL)
		_caption(ci, h, null)
		return
	for x in range(RING_A.x + HR + 8, RING_B.x - HR - 8):
		if (x / 3) % 2 == 0 or done != "":
			ci.draw_rect(Rect2(x, RING_A.y, 1, 1), NEXT if done == "" else OWN)
	_grade_ring(ci, RING_B, b.tier_letter(), &"owned" if done != "" else &"next")
	var y := ROWS_Y
	for row: Array in changes(a, b):
		_text(ci, ROWS_X, y, String(row[0]), CHILL)
		_text(ci, ROWS_X + 130, y, "%d → %d" % [int(row[1]), int(row[2])], HOT if done == "" else OWN, 8, true, "change " + String(row[0]))
		y += ROW_H
	for p in new_perks(a, b):
		_text(ci, ROWS_X, y, "NEW PERK", CHILL)
		_text(ci, ROWS_X + 130, y, p, HOT if done == "" else OWN, 8, true)
		y += ROW_H
	_caption(ci, a, b)


## A grade's ring with its letter: lit (yours) or ember (the next).
func _grade_ring(ci: CanvasItem, c: Vector2i, letter: String, st: StringName) -> void:
	var col := OWN if st == &"owned" else NEXT
	if not light:
		for yy in range(-HR, HR + 1):
			for xx in range(-HR, HR + 1):
				if xx * xx + yy * yy <= HR * HR:
					ci.draw_rect(Rect2(c.x + xx, c.y + yy, 1, 1), LabBoard.mixc(BG, col, 0.14))
	_ring(ci, c, HR, col)
	_ring(ci, c, HR - 3, LabBoard.mixc(BG, col, 0.45))
	var lw := LabBoard.tw(letter, 16)
	# (inside its ring's box, so no box of its own)
	LabBoard.text_at(ci, c.x - lw / 2, c.y - 5, letter, HOT if st != &"owned" else OWN, 16)
	if not light:
		leaves.append(["ring " + letter, Rect2i(c.x - HR - 1, c.y - HR - 1, 2 * HR + 3, 2 * HR + 3)])


func _ring(ci: CanvasItem, c: Vector2i, r: int, col: Color) -> void:
	var seen := {}
	for i in 720:
		var a := TAU * float(i) / 720.0
		var p := Vector2i(roundi(c.x + r * cos(a)), roundi(c.y + r * sin(a)))
		if not seen.has(p):
			seen[p] = true
			ci.draw_rect(Rect2(p, Vector2.ONE), col)


## The strip under the page: the step in words, and its key with the bill.
func _caption(ci: CanvasItem, h: HullData, up: HullData) -> void:
	if not light:
		for x in range(GLASS.position.x + 10, GLASS.end.x - 10):
			ci.draw_rect(Rect2(x, 446, 1, 1), LabBoard.mixc(BG, tint, 0.3))
	var x := 60
	if up == null:
		_text(ci, x, 457, "%s, %s GRADE" % [h.name.to_upper(), h.tier_letter()], ICE, 16)
		return
	var head := "%s GRADE → %s GRADE" % [h.tier_letter(), up.tier_letter()]
	# (just made: `h` is the hull as it was, `up` as it is)
	if done != "":
		head = "NOW %s GRADE" % up.tier_letter()
	_text(ci, x, 457, head, HOT if done == "" else OWN, 16, true)
	_text(ci, x, 475, "THE HULL KEEPS ITS DAMAGE. YOUR PARTS STAY FITTED.", ICE)
	_text(ci, x, 487, "AN ARTIFACT PAYS A WHOLE STEP.", CHILL)
	if not commit_button.visible:
		return
	var r := Rect2i(commit_button.position, commit_button.size)
	if not light:
		leaves.append(["[UPGRADE]", r])
	elif not commit_button.disabled:
		LabBoard.text_at(ci, r.position.x + floori((r.size.x - LabBoard.tw("UPGRADE")) / 2.0), r.position.y + 7, "UPGRADE", HOT)
	var cost := Science.grade_cost()
	var have := Science.hold_points()
	var words := "%d %s" % [cost, Science.WORD]
	var col := CHILL
	if not Science.can_pay(cost, true):
		words = "YOU HAVE %d OF %d" % [have, cost]
		col = BAD
	if not light:
		bill_words = words
	_text(ci, r.position.x + (r.size.x - LabBoard.tw(words)) / 2, 486, words, col, 8, false, "upgrade cost")


func paint_live(ci: CanvasItem) -> void:
	if Run.science_off or Run.hull == null or Science.next_grade(Run.hull) == null or done != "":
		return
	var a := 0.6 + 0.4 * sin(TAU * phase)
	for k in 3:
		_ring(ci, RING_B, HR + 2 + k, Color(NEXT_D.lerp(NEXT, a * (1.0 - k / 3.0)), 0.8))


## THE MOCKUP'S BOX TEST on what is drawn now, with the header's boxes: every leaf inside the
## glass, no two overlapping. Empty when it passes.
func check(extra: Array = []) -> PackedStringArray:
	var bad := PackedStringArray()
	var all: Array = leaves.duplicate()
	all.append_array(extra)
	for l: Array in all:
		if not GLASS.encloses(l[1]):
			bad.append("'%s' %s is outside the glass" % [l[0], l[1]])
	for i in all.size():
		for j in range(i + 1, all.size()):
			if (all[i][1] as Rect2i).intersects(all[j][1]):
				bad.append("'%s' overlaps '%s'" % [all[i][0], all[j][0]])
	return bad
