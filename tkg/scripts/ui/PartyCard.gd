class_name PartyCard
extends Control

## One partner on the PARTY screen (Jon, Dec 2, "1A + HOLD"): the ship as big as the card allows,
## hull, heat, fuel and credits, manufacturer, hull and grade, where they are, and their hold.
## Drawn, not built from labels: the card is resized on every layout and must not rebuild.
## Why: docs/why/PartyCard.md#party-card

## Partners' credits on the card. One switch, as Jon has not ruled on showing money.
const SHOW_CREDITS := true

const PAD := 8.0
const LINE_H := 11.0
const FS := UITheme.FS_SMALL
## The facts block: a label, ten boxes, a number.
const FACTS_W := 150.0
const BOX := 5.0
const BOXES := 10
## Hold cells tried largest first; the smallest still reads at 7 partners.
const CELLS: Array[float] = [32.0, 28.0, 24.0, 20.0, 16.0, 12.0, 10.0, 8.0, 6.0]
## The ship needs at least this much, or the hold shrinks first.
const SHIP_MIN := Vector2(64.0, 24.0)
## The least space between the ship, the facts and the hold.
const GAP_MIN := 8.0
const FLASH_MS := 700
const FLASH_STEP_MS := 90
const FLASH_TINT := Color(1.0, 0.42, 0.36)
## A disabled ship: grey and faded under the red DISABLED, so the word is the loudest thing.
## In co-op a loss is a wreck a partner can tow (Jon, Dec 2).
const LOST_TINT := Color(1.0, 1.0, 1.0, 0.45)
const STAMP := "DISABLED"
## The stamp's sizes, whole multiples of the pixel font's 8 so it stays crisp, largest first.
const STAMP_SIZES: Array[int] = [48, 40, 32, 24, 16, 8]
static var _grey: ShaderMaterial = null
const AWAY_TINT := Color(0.62, 0.62, 0.68)
const CELL_ITEM := Color(0.27, 0.34, 0.42)
const CELL_ITEM_TOP := Color(0.40, 0.49, 0.58)
const FUEL_ON := Color(0.59, 0.52, 0.33)
const FUEL_OFF := Color(0.18, 0.16, 0.10)
const HULL_OFF := Color(0.16, 0.28, 0.21)
const HEAT_OFF := Color(0.09, 0.13, 0.17)

## Peer id, and the screen's drop handlers: `can(at, data, id) -> bool`, `drop(at, data, id)`.
var id := 0
var can: Callable
var drop: Callable

var _b: ShipBuild = null
var _kit: PartyKit = null
var _state := &"here"
var _where := ""
var _plan: Dictionary[String, Rect2] = {}
var _cell := 0.0
## 1 a drop here would land, -1 it would not, 0 nothing held over.
var _lit := 0
var _gift := Vector2i.ZERO
var _flash_until := 0
var _box: Control
## Their fitted weapons, drawn on the hull as the cutaway draws them (passive, guns only).
var _guns: MountPoints
var _guns_of: ShipBuild = null
var _stamp: Control
var _art: ShipView
## The ship's drawn pixels at 1x on its full sheet, and where they sit in its canvas.
var _nat := Vector2.ZERO
var _ink_off := Vector2.ZERO
var _scale := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.clip_contents = true
	add_child(_box)
	# Over the ship, not under it: the card's own drawing is behind its children.
	_stamp = Control.new()
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.draw.connect(_draw_stamp)
	add_child(_stamp)
	set_process(false)


func setup(peer: int, on_can: Callable, on_drop: Callable) -> void:
	id = peer
	can = on_can
	drop = on_drop
	_art = ShipView.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.follow_peer(id)
	_art.bob(1, 0.19)
	_box.add_child(_art)
	_guns = MountPoints.new()
	_art.add_child(_guns)
	_guns.attach(_art)
	_guns.passive()
	# (greyed with a destroyed wreck: the guns take the hull's material)
	_guns.use_parent_material = true
	resized.connect(_layout)
	refresh()


## What the party says now. Cheap: no node is made, the ship repaints only on a new build.
func refresh() -> void:
	_b = Net.build_of(id)
	_kit = Net.kit_of(id)
	_fit_guns()
	_state = state_of(id)
	_where = where_text(id, _state)
	_layout()


## The partner's weapons on the hull their build says, when the build is a new one.
func _fit_guns() -> void:
	if _guns == null or _b == _guns_of:
		return
	_guns_of = _b
	_guns.ship = _b.hull if _b != null else null
	_guns.fitted = fitted_of(_b)
	_guns.refresh()


## What a partner's build has bolted on, as parts the mounts can draw: each one a copy of
## the catalogue's, so the sender's mount is never written onto the shared entry.
static func fitted_of(b: ShipBuild) -> Array[ModuleData]:
	var out: Array[ModuleData] = []
	if b == null:
		return out
	for part in b.parts:
		var base := ShipBuild.art_for(part)
		if base == null:
			continue
		var m := base.duplicate() as ModuleData
		m.mount = int(part.get("mount", 0))
		out.append(m)
	return out


static func state_of(peer: int) -> StringName:
	var b := Net.build_of(peer)
	if b != null and b.dead:
		return &"lost"
	var at := Net.where_is(peer)
	var f := Net.fight_at(at) if at >= 0 else null
	if f != null and not f.over and f.crew.has(peer):
		return &"fight"
	if at >= 0 and at == Net.where_is(Net.local_id()):
		return &"here"
	return &"away"


static func where_text(peer: int, st: StringName) -> String:
	match st:
		&"lost":
			return STAMP
		&"fight":
			return "IN A FIGHT HERE"
		&"here":
			return "HERE"
	var at := Net.where_is(peer)
	if at < 0 or at >= Run.map.size():
		return "NOT UNDER WAY"
	return "NOT HERE · %s" % MapGen.star_name(Run.map[at]).to_upper()


func _layout() -> void:
	if _art == null or size.x < 2.0 * PAD or size.y < 2.0 * PAD:
		return
	if _nat == Vector2.ZERO and _b != null:
		_art.use_half(false)
		_art.zoom(1)
		var ink := Rect2(_art.ink_rect())
		_nat = ink.size
		_ink_off = ink.get_center() - Vector2(_art.canvas_width(), _art.canvas_height()) * 0.5
	var cols := _kit.cols if _kit != null else 0
	var rows := _kit.rows if _kit != null else 0
	_plan = plan(size, cols, rows, _state == &"lost", _nat)
	_cell = _plan.get("cell", Rect2()).size.x
	var ship: Rect2 = _plan["ship"]
	_box.position = ship.position
	_box.size = ship.size
	var k := ship_scale(_nat, ship.size)
	if k != _scale:
		_scale = k
		_art.use_half(k < 1.0)
		_art.zoom(maxi(1, int(k)))
	# The canvas is centred in its box; moved so the drawn ship is, not its exhaust clearance.
	_art.size = ship.size
	_art.position = (ship.size * 0.5 - _art.size * 0.5 - _ink_off * maxf(k, 0.5)).round()
	_art.modulate = LOST_TINT if _state == &"lost" else (AWAY_TINT if _state == &"away" else Color.WHITE)
	_art.material = grey() if _state == &"lost" else null
	_stamp.position = ship.position
	_stamp.size = ship.size
	_stamp.queue_redraw()
	queue_redraw()


## The largest whole step that fits: 2x, 1x, the half sheet. 0.25 says even the half sheet is
## clipped: it is still drawn from the half sheet, and a plan that clips scores lowest.
static func ship_scale(nat: Vector2, room: Vector2) -> float:
	for k in [2.0, 1.0, 0.5]:
		if nat.x * k <= room.x and nat.y * k <= room.y:
			return k
	return 0.25


## Where everything on a card goes, for a card of `sz` with a `cols` x `rows` hold. Public and
## static so `-- sheet=PartyLayoutTest` can box-test every size without a party.
## Why: docs/why/PartyCard.md#card-plan
static func plan(sz: Vector2, cols: int, rows: int, lost: bool, nat: Vector2) -> Dictionary[String, Rect2]:
	var inner := Rect2(Vector2(PAD, PAD), sz - Vector2(PAD, PAD) * 2.0)
	var head_h := LINE_H * 3.0
	if lost and inner.size.x > inner.size.y * 3.0:
		# The lost strip: the name on the left, what is left of the ship beside it.
		var hw := minf(FACTS_W, inner.size.x * 0.5)
		var strip: Dictionary[String, Rect2] = {"head": Rect2(inner.position, Vector2(hw, inner.size.y))}
		strip["ship"] = Rect2(inner.position + Vector2(hw + 8.0, 0), Vector2(inner.size.x - hw - 8.0, inner.size.y))
		return strip
	if lost or cols < 1 or rows < 1:
		var out: Dictionary[String, Rect2] = {"head": Rect2(inner.position, Vector2(inner.size.x, head_h))}
		var low := 0.0 if lost else facts_h() + 4.0
		out["ship"] = Rect2(inner.position + Vector2(0, head_h), inner.size - Vector2(0, head_h + low))
		if not lost:
			out["facts"] = Rect2(Vector2(inner.position.x, inner.end.y - facts_h()), Vector2(minf(FACTS_W, inner.size.x), facts_h()))
		return out
	var best: Dictionary[String, Rect2] = {}
	var best_score := -INF
	for hh in [head_h, LINE_H * 2.0]:
		for cell in CELLS:
			for how in [&"band", &"side", &"stack"]:
				var p := _arrange(inner, hh, cols, rows, cell, how, nat)
				if p.is_empty():
					continue
				var ship: Rect2 = p["ship"]
				if ship.size.x < SHIP_MIN.x or ship.size.y < SHIP_MIN.y:
					continue
				# a bigger ship first, then the bigger hold, then the least space left round the ship
				var k := ship_scale(nat, ship.size) if nat != Vector2.ZERO else 1.0
				var shown := nat * k
				var waste := ship.get_area() - minf(shown.x, ship.size.x) * minf(shown.y, ship.size.y)
				# (stacking is for narrow cards: it leaves the bottom corner empty on a wide one)
				var score := k * 1.0e7 + (1.0e6 if hh > LINE_H * 2.5 else 0.0) + cell * 1.0e5 - waste
				score -= 5.0e4 if how == &"stack" else 0.0
				if score > best_score:
					best_score = score
					best = p
	if best.is_empty():
		# Too small for a hold: the name, the ship and the facts.
		return plan(sz, 0, 0, false, nat)
	return best


## Facts block height: hull, heat, fuel, and credits when shown.
static func facts_h() -> float:
	return LINE_H * (4.0 if SHOW_CREDITS else 3.0)


static func _arrange(inner: Rect2, head_h: float, cols: int, rows: int, cell: float, how: StringName,
		nat: Vector2 = Vector2.ZERO) -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	var grid := Vector2(cols, rows) * cell
	var hold_h := grid.y
	var fh := facts_h()
	if how == &"stack":
		# A narrow card: name, ship, facts, hold, one under the other, the space left spread
		# evenly into the three gaps between them (Jon, Dec 2: "more space between the sections").
		if grid.x > inner.size.x:
			return out
		var body := inner.size.y - head_h - fh - hold_h
		var gap := _gap(body, nat, inner.size.x, 3)
		var ship_h := body - 3.0 * gap
		var y := inner.position.y + head_h + gap
		out["head"] = Rect2(inner.position, Vector2(inner.size.x, head_h))
		out["ship"] = Rect2(Vector2(inner.position.x, y), Vector2(inner.size.x, ship_h))
		y += ship_h + gap
		out["facts"] = Rect2(Vector2(inner.position.x, y), Vector2(minf(FACTS_W, inner.size.x), fh))
		y += fh + gap
		out["cell"] = Rect2(0, 0, cell, cell)
		out["hold"] = Rect2(Vector2(inner.position.x, y), grid)
	elif how == &"band":
		# Name on top; facts and hold side by side along the bottom; the ship between.
		var band := maxf(fh, hold_h)
		if FACTS_W + 8.0 + grid.x > inner.size.x:
			return out
		var body := inner.size.y - head_h - band
		var gap := _gap(body, nat, inner.size.x, 2)
		var ship_h := body - 2.0 * gap
		var top := inner.position.y + head_h + gap + ship_h + gap
		out["head"] = Rect2(inner.position, Vector2(inner.size.x, head_h))
		out["facts"] = Rect2(Vector2(inner.position.x, top), Vector2(FACTS_W, fh))
		out["cell"] = Rect2(0, 0, cell, cell)
		out["hold"] = Rect2(Vector2(inner.end.x - grid.x, top), grid)
		out["ship"] = Rect2(Vector2(inner.position.x, inner.position.y + head_h + gap), Vector2(inner.size.x, ship_h))
	else:
		# Name and facts down the left; the hold down the right; the ship the full height between.
		var left := FACTS_W
		if head_h + fh > inner.size.y or hold_h > inner.size.y:
			return out
		var right := grid.x
		var ship_w := inner.size.x - left - right - 16.0
		if ship_w <= 0.0:
			return out
		out["head"] = Rect2(inner.position, Vector2(left, head_h))
		out["facts"] = Rect2(Vector2(inner.position.x, inner.end.y - fh), Vector2(left, fh))
		out["cell"] = Rect2(0, 0, cell, cell)
		out["hold"] = Rect2(Vector2(inner.end.x - grid.x, inner.position.y), grid)
		out["ship"] = Rect2(Vector2(inner.position.x + left + 8.0, inner.position.y), Vector2(ship_w, inner.size.y))
	return out


## The gap between sections when `body` px hold the ship and `n` gaps: what the ship at its
## whole step leaves, shared evenly, whole pixels, never under GAP_MIN.
## Why: docs/why/PartyCard.md#section-gaps
static func _gap(body: float, nat: Vector2, w: float, n: int) -> float:
	var sh := body - GAP_MIN * n
	if nat != Vector2.ZERO:
		var k := ship_scale(nat, Vector2(w, maxf(sh, 1.0)))
		sh = minf(sh, nat.y * maxf(k, 0.5))
	return maxf(GAP_MIN, floorf((body - sh) / n))


# --- what the screen tells it ------------------------------------------------

## A part or a purse is held over this card: `ok` it would land; `gift` the part's footprint, or zero.
func set_lit(state: int, gift: Vector2i = Vector2i.ZERO) -> void:
	if state == _lit and gift == _gift:
		return
	_lit = state
	_gift = gift
	queue_redraw()


func flash() -> void:
	_flash_until = Time.get_ticks_msec() + FLASH_MS
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var on := now < _flash_until
	var rest := LOST_TINT if _state == &"lost" else (AWAY_TINT if _state == &"away" else Color.WHITE)
	_art.modulate = FLASH_TINT if on and now % (FLASH_STEP_MS * 2) < FLASH_STEP_MS else rest
	if not on:
		set_process(false)


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return can.is_valid() and bool(can.call(at, data, id))


func _drop_data(at: Vector2, data: Variant) -> void:
	if drop.is_valid():
		drop.call(at, data, id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_DRAG_END:
		set_lit(0)


# --- drawing -----------------------------------------------------------------

## The wreck's material: every colour to its grey, alpha kept. Made once.
static func grey() -> ShaderMaterial:
	if _grey == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(g), c.a);
}"""
		_grey = ShaderMaterial.new()
		_grey.shader = sh
	return _grey


## DISABLED across a lost ship, as big as the panel allows, in the danger red.
## Why: docs/why/PartyCard.md#destroyed
func _draw_stamp() -> void:
	if _state != &"lost":
		return
	var f := UITheme.pixel_font()
	var room := size.x - 2.0 * PAD - 16.0
	var fs := stamp_size(f, room)
	var w := f.get_string_size(STAMP, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := ((_stamp.size - Vector2(w, fs)) * 0.5).round() + Vector2(0, fs)
	# One pixel of the font's own scale to the lower right, so it reads on any wreck.
	var px := float(fs) / 8.0
	_stamp.draw_string(f, at + Vector2(px, px), STAMP, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.VOID)
	_stamp.draw_string(f, at, STAMP, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.BAD)


## The largest crisp size the word fits in `room` px at.
static func stamp_size(f: Font, room: float) -> int:
	for fs in STAMP_SIZES:
		if f.get_string_size(STAMP, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room:
			return fs
	return STAMP_SIZES[-1]

func _draw() -> void:
	var edge := UITheme.LINE
	var width := 1.0
	if _lit > 0:
		edge = UITheme.MARK
		width = 2.0
	elif _lit < 0:
		edge = UITheme.BAD
		width = 2.0
	elif _state == &"fight":
		edge = UITheme.BAD
	elif _state == &"here":
		# every panel is one size, so where they are is said by the edge and the words
		edge = UITheme.HULL_GREEN
	elif _state == &"lost":
		edge = Color(UITheme.LEAVE, 0.5)
	# The star chart's plates' fill, so the stars show through as they do there (Jon, Dec 3).
	draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.PANEL, NavField.PLATE_A), true)
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), edge, false, width)
	if _plan.is_empty():
		return
	var f := UITheme.pixel_font()
	_draw_head(f, _plan["head"])
	if _b == null or _state == &"lost":
		return
	if _plan.has("facts"):
		draw_facts(self, f, _plan["facts"].position, _plan["facts"].size.x, _b.hp, _b.max_hp, _b.heat, _b.heat_cap,
			_kit.fuel if _kit != null else -1, _kit.tank if _kit != null else 1,
			_kit.credits if (_kit != null and SHOW_CREDITS) else -1)
	if _plan.has("hold") and _kit != null:
		_draw_hold(_plan["hold"])


func _draw_head(f: Font, r: Rect2) -> void:
	var who := Net.name_of(id).to_upper()
	var dim := _state == &"away" or _state == &"lost"
	_text(f, r.position + Vector2(0, FS), who, UITheme.COLD if dim else UITheme.ICE, r.size.x)
	var place_y := FS + LINE_H
	if r.size.y >= LINE_H * 3.0 and _b != null and _b.hull != null:
		var mk := DB.short_name(DB.manufacturer_name(_b.hull.manufacturer)).to_upper()
		var line := "%s · %s · %s" % [mk, _b.hull.name.to_upper(), _b.hull.tier_letter()]
		var col := UITheme.COLD if dim else DB.manufacturer_colour(_b.hull.manufacturer)
		_text(f, r.position + Vector2(0, FS + LINE_H), line, col, r.size.x)
		place_y += LINE_H
	var wc := UITheme.GOOD
	if _state == &"fight":
		wc = UITheme.LEAVE
	elif _state == &"lost":
		wc = UITheme.BAD
	elif dim:
		wc = UITheme.COLD
	_text(f, r.position + Vector2(0, place_y), _where, wc, r.size.x)


## Hull, heat, fuel and credits as box rows with numbers. Static: your own column draws the same.
static func draw_facts(ci: CanvasItem, f: Font, at: Vector2, w: float, hp: int, hp_max: int, heat: int,
		heat_cap: int, fuel: int, tank: int, credits: int) -> void:
	var n := clampi(int((w - 30.0 - 44.0) / (BOX + 1.0)), 4, BOXES)
	var rows: Array = [["HULL", hp, hp_max, UITheme.HULL_GREEN, HULL_OFF], ["HEAT", heat, heat_cap, UITheme.BRACE, HEAT_OFF]]
	if fuel >= 0:
		rows.append(["FUEL", fuel, tank, FUEL_ON, FUEL_OFF])
	var y := at.y
	for row: Array in rows:
		ci.draw_string(f, Vector2(at.x, y + FS), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FS, UITheme.COLD)
		var on := roundi(float(n) * float(row[1]) / float(maxi(1, int(row[2]))))
		for i in n:
			ci.draw_rect(Rect2(at.x + 30.0 + i * (BOX + 1.0), y + 2.0, BOX, BOX), row[3] if i < on else row[4], true)
		ci.draw_string(f, Vector2(at.x + 34.0 + n * (BOX + 1.0), y + FS), "%d/%d" % [row[1], row[2]],
			HORIZONTAL_ALIGNMENT_LEFT, -1, FS, UITheme.CHILL)
		y += LINE_H
	if credits >= 0:
		ci.draw_string(f, Vector2(at.x, y + FS), "CREDITS", HORIZONTAL_ALIGNMENT_LEFT, -1, FS, UITheme.COLD)
		ci.draw_string(f, Vector2(at.x + 50.0, y + FS), str(credits), HORIZONTAL_ALIGNMENT_LEFT, -1, FS, UITheme.ICE)


func _draw_hold(r: Rect2) -> void:
	var c := _cell
	for y in _kit.rows:
		for x in _kit.cols:
			draw_rect(Rect2(r.position + Vector2(x, y) * c, Vector2(c, c)), HoldGrid.CELL_WELL, true)
	for it in _kit.items:
		var box := Rect2(r.position + Vector2(it.position) * c + Vector2.ONE, Vector2(it.size) * c - Vector2(2, 2))
		draw_rect(box, CELL_ITEM, true)
		draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), CELL_ITEM_TOP, true)
	for x in range(_kit.cols + 1):
		draw_line(r.position + Vector2(x * c, 0), r.position + Vector2(x * c, r.size.y), UITheme.LINE, 1.0)
	for y in range(_kit.rows + 1):
		draw_line(r.position + Vector2(0, y * c), r.position + Vector2(r.size.x, y * c), UITheme.LINE, 1.0)
	if _lit != 0 and _gift != Vector2i.ZERO:
		var at := _kit.landing(_gift)
		if at.x >= 0:
			draw_rect(Rect2(r.position + Vector2(at) * c, Vector2(_gift) * c), UITheme.MARK, false, 2.0)


## Text cut to `w` so it never runs into the hold or past the card.
func _text(f: Font, at: Vector2, s: String, col: Color, w: float) -> void:
	var t := s
	while t.length() > 1 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x > w:
		t = t.left(t.length() - 1)
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, col)
