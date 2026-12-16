class_name PerkShow
extends Control

## THE HULL PERKS AT WORK (Jon, Dec 16, a mock behind `-- perkshow=1|2|3`): Hold Fire's +2 while you have not
## attacked, Meltdown's hit on every enemy once heat is over the line, Hoard's Block as the fight opens, what a
## scrap spend does to the next Hoard, and scrap the hold turned away. One idea per take: 1 chips beside the
## readout, 2 drawn on the readout itself, 3 a tag on your ship. Drawn over the screen, never clicked.
## Why: docs/why/FeelTakes.md#perk-show

const CHIPS := 1
const READOUT := 2
const SHIP := 3

## StatusChip's dark ink, a touch see-through.
const INK := Color(0.043, 0.059, 0.086, 0.92)
const TEXT_S := 8
## How long a spend's Hoard drop, and a pay-out the hold turned away, stay up.
const SPEND_S := 2.6
const OVER_S := 2.4

## The system a fight left scrap outside in: LOCAL's loot door points at it after the fight.
static var left_at := -1

var take := CHIPS
var cb: Combat = null
var energy: Control = null
var chips: Control = null
var view: EncounterView = null
## The refit view's own anchors: its perk rows and the hull (no fight there).
var perk_rows: Control = null
var ship: ShipView = null

var _now := 0.0
var _hf_a := 0.0
var _burn := 0
var _hoard := 0
var _hoard_turn := -1
var _scrap_was := -1
var _spend_t := -INF
var _spend_from := 0
var _spend_to := 0
var _over_t := -INF
var _over_was := 0
var _waiting := 0
var _steel := UITheme.CHILL
var _furnace := UITheme.FLARE
var _rust := UITheme.RUST


static func attach(on: Control, c: Combat, e: Control, ch: Control, v: EncounterView) -> PerkShow:
	var p := PerkShow.new()
	p.cb = c
	p.energy = e
	p.chips = ch
	p.view = v
	on.add_child(p)
	return p


func _init() -> void:
	take = FeelTakes.perkshow()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# (Hoard and scrap keep the totes' rust, as the +N SCRAP pops do)
	for pair in [[&"graevor", "_steel"], [&"pyrath", "_furnace"]]:
		var mf := DB.manufacturers.get(pair[0]) as ManufacturerData
		if mf != null:
			set(pair[1], mf.colour.lightened(0.2))
	_scrap_was = Run.scrap_total()
	if cb != null:
		_hoard_turn = cb.turn
		if _has(&"hoard"):
			_hoard = mini(Combat.HOARD_MAX, Run.scrap_total() / Combat.HOARD_PER)
		Sig.combat_ended.connect(func(_r: StringName, _t: String) -> void:
			if cb != null and cb.overflow > 0:
				left_at = Run.at)


static func _has(perk: StringName) -> bool:
	return Run.hull != null and Run.hull.has_perk(perk)


## Next fight's Hoard for `scrap` aboard.
static func hoard_of(scrap: int) -> int:
	return mini(Combat.HOARD_MAX, scrap / Combat.HOARD_PER)


func _live() -> bool:
	return cb != null and not cb.finished and is_visible_in_tree()


func _process(delta: float) -> void:
	_now += delta
	var hf := _live() and _has(&"hold_fire") and cb.attacks_this_turn == 0 and not cb.stunned and not cb.waiting
	_hf_a = move_toward(_hf_a, 1.0 if hf else 0.0, delta / 0.15)
	_burn = cb.end_turn_burn() if _live() and _has(&"meltdown") else 0
	var s := Run.scrap_total()
	if _has(&"hoard") and s < _scrap_was and hoard_of(s) < hoard_of(_scrap_was):
		_spend_from = hoard_of(_scrap_was) if _now - _spend_t > SPEND_S else _spend_from
		_spend_to = hoard_of(s)
		_spend_t = _now
	_scrap_was = s
	if cb != null and cb.overflow > _over_was:
		_over_t = _now
	_over_was = cb.overflow if cb != null else 0
	_waiting = _waiting_here() if cb == null and ship == null else 0
	# (over LOCAL's loot door, which is added after this)
	if _waiting > 0 and get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1)
	queue_redraw()


## Scrap the last fight here left in SECTOR LOOT, still there (LOCAL only).
func _waiting_here() -> int:
	if left_at < 0 or left_at != Run.at or Run.node_at() == null:
		return 0
	var h := Run.sector_jetsam(Run.node_at(), false)
	var n := 0
	if h != null:
		for it in h.items:
			if it is ScrapPile:
				n += (it as ScrapPile).amount
	return n


# ------------------------------------------------------------------ where things are

func _loc(r: Rect2) -> Rect2:
	var inv := get_global_transform().affine_inverse()
	return Rect2(inv * r.position, r.size)


func _ship_box() -> Rect2:
	var sv := ship if ship != null else (view.ship_view() if view != null else null)
	if sv == null or not is_instance_valid(sv):
		return Rect2()
	var r := sv.ship_rect()
	var xf := sv.get_global_transform()
	return _loc(Rect2(xf * r.position, r.size * xf.get_scale()))


## Your ship's plate (name, hull bar, chips) in a fight.
func _plate_box() -> Rect2:
	var col := chips.get_parent() as Control if chips != null else null
	return _loc(UiRect.of(col)) if col != null and col.is_visible_in_tree() else Rect2()


func _block_chip() -> Rect2:
	if chips == null or cb == null or cb.block <= 0 or chips.get_child_count() == 0:
		return Rect2()
	return _loc(UiRect.of(chips.get_child(0) as Control))


## The HOARD row of the refit view's perks, else nothing.
func _hoard_row() -> Rect2:
	if perk_rows == null:
		return Rect2()
	var want: String = String(DB.hull_perks[&"hoard"].name).to_upper()
	for c in perk_rows.get_children():
		var l := (c as Node).get_child(0) as Label if (c as Node).get_child_count() > 0 else null
		if l != null and l.text.to_upper().begins_with(want):
			return _loc(UiRect.of(c as Control))
	return Rect2()


## Where a spend's Hoard drop shows: in the fight, right of your chips; in the refit view, after the perk's name.
func _spend_box() -> Rect2:
	var hr := _hoard_row()
	if hr.size.x > 0.0:
		var name_w := UITheme.pixel_font().get_string_size("HOARD", HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_S).x
		return Rect2(hr.position + Vector2(name_w + 6.0, floorf((hr.size.y - 16.0) * 0.5)), Vector2(0, 16))
	return Rect2(_after_chips(), Vector2(0, 16))


## Right of the last chip under your ship (or where the first would be), for one more.
func _after_chips() -> Vector2:
	if chips == null:
		return Vector2.ZERO
	var r := _loc(UiRect.of(chips))
	var x := r.get_center().x
	for c in chips.get_children():
		x = maxf(x, _loc(UiRect.of(c as Control)).end.x)
	if chips.get_child_count() > 0:
		x += 3.0
	# (take 1's own HOARD chip sits there first)
	if take == CHIPS and _hoard_up() and _block_chip().size.x > 0.0:
		x += _chip_w("HOARD") + 3.0
	var p := _plate_box()
	var y := r.position.y if chips.get_child_count() > 0 else p.end.y + 2.0
	return Vector2(x, y)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	var stack: Array[Array] = []
	if cb != null and _live():
		_draw_hold_fire(stack)
		_draw_meltdown(stack)
		_draw_hoard(stack)
		_draw_overflow(stack)
	_draw_spend(stack)
	_draw_waiting()
	if take == SHIP and not stack.is_empty():
		_ship_tags(stack)


func _draw_hold_fire(stack: Array[Array]) -> void:
	if _hf_a <= 0.01:
		return
	var a := _hf_a
	match take:
		CHIPS:
			var box := _loc(UiRect.of(energy.get_parent().get_parent() as Control)) if energy != null else Rect2()
			_chip(Vector2(box.end.x + 4, box.position.y + 1), &"hold", "+2 NEXT TURN", _steel, a)
		READOUT:
			_ghost_pips(a)
		SHIP:
			stack.append([["HOLD FIRE", _steel], ["+2 ENERGY NEXT TURN", UITheme.ICE], a])


## Take 2: Hold Fire's two cells, hollow, after the energy you have, and +2 by the count.
func _ghost_pips(a: float) -> void:
	if energy == null:
		return
	var g := _loc(UiRect.of(energy))
	var cap := Run.reactor()
	var y := g.position.y + floorf((g.size.y - BoxGauge.CELL.y) * 0.5) + 1.0
	var pulse := 0.6 + 0.4 * absf(sin(_now * 4.0))
	var x := g.position.x + cap * (BoxGauge.CELL.x + BoxGauge.GAP) + 3.0
	for i in Combat.HOLD_FIRE:
		var r := Rect2(Vector2(x + i * (BoxGauge.CELL.x + BoxGauge.GAP), y), BoxGauge.CELL)
		draw_rect(r, Color(UITheme.FLARE, 0.18 * a * pulse), true)
		draw_rect(r.grow(-0.5), Color(UITheme.FLARE, a * pulse), false, 1.0)
	_text(Vector2(x + 1, y + BoxGauge.CELL.y + 9), "+2", Color(UITheme.FLARE, a))


func _draw_meltdown(stack: Array[Array]) -> void:
	if _burn <= 0 or view == null:
		return
	var pulse := 0.55 + 0.45 * absf(sin(_now * 5.0))
	if take == SHIP:
		stack.append([["MELTDOWN", _furnace], ["%d TO EACH ENEMY" % _burn, UITheme.ICE], 1.0])
	for i in cb.enemies.size():
		var e: Combat.EnemyState = cb.enemies[i]
		var sl := view.slot(i)
		if e.hp <= 0 or sl == null:
			continue
		match take:
			CHIPS:
				var r := _loc(sl.readout_rect_global())
				var w := _chip_w("MELTDOWN -%d" % _burn)
				_chip(Vector2(roundf(r.get_center().x - w * 0.5), r.end.y + 3), &"heat", "MELTDOWN -%d" % _burn,
					UITheme.LEAVE, 1.0, pulse)
			READOUT:
				_burn_on_slot(sl, e, pulse)
			SHIP:
				_burn_line(sl, pulse)


## Take 2: the burn over the enemy like an intent (a flame and its number), and its bite flashing on the hull bar.
func _burn_on_slot(sl: EnemySlot, e: Combat.EnemyState, pulse: float) -> void:
	var it := _loc(sl.intent_rect_global())
	var f := UITheme.pixel_font()
	var n := str(_burn)
	var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_HEAD).x
	var w := 14.0 + 3.0 + nw
	var at := Vector2(roundf(it.get_center().x - w * 0.5), it.position.y - 22.0)
	_glyph(&"heat", at + Vector2(0, 2), UITheme.LEAVE, 1.0, 1.0)
	draw_string_outline(f, at + Vector2(17, 13), n, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_HEAD, 2, UITheme.VOID)
	draw_string(f, at + Vector2(17, 13), n, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_HEAD, UITheme.LEAVE)
	var b := _loc(sl.bar_rect_global())
	if b.size.x <= 0.0 or e.max_hp <= 0:
		return
	var x1 := b.position.x + b.size.x * clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0)
	var x0 := b.position.x + b.size.x * clampf(float(e.hp - _burn) / float(e.max_hp), 0.0, 1.0)
	var bite := Rect2(Vector2(floorf(x0), b.position.y), Vector2(maxf(1.0, ceilf(x1 - x0)), b.size.y))
	draw_rect(bite, Color(UITheme.LEAVE.lerp(Color.WHITE, 0.3), pulse), true)


## Take 3: a heat line from your ship to each enemy (the further ones bowed over the nearer), its number where it lands.
func _burn_line(sl: EnemySlot, pulse: float) -> void:
	var sb := _ship_box()
	var tgt := _loc(sl.holder_rect())
	if sb.size.x <= 0.0 or tgt.size.x <= 0.0:
		return
	var from := Vector2(sb.end.x - 6.0, sb.get_center().y)
	var to := Vector2(tgt.position.x + 4.0, tgt.get_center().y)
	var bow := 70.0 * float(sl.index)
	var mid := (from + to) * 0.5 + Vector2(0, -bow)
	var steps := int((to - from).length() / 10.0)
	var march := fmod(_now * 4.0, 1.0)
	for i in steps:
		var u := (float(i) + march) / float(maxi(1, steps))
		var p0 := from.lerp(mid, u).lerp(mid.lerp(to, u), u).round()
		draw_rect(Rect2(p0, Vector2(2, 2)), Color(UITheme.LEAVE, 0.85), true)
	var txt := "-%d" % _burn
	var f := UITheme.pixel_font()
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_HEAD).x
	var plate := Rect2((to + Vector2(-w - 10.0, -11.0)).round(), Vector2(w + 8.0, 18))
	draw_rect(plate, INK, true)
	draw_rect(plate.grow(-0.5), Color(UITheme.LEAVE, 0.6 + 0.4 * pulse), false, 1.0)
	draw_string(f, plate.position + Vector2(4, 15), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_HEAD, UITheme.LEAVE)


## Hoard's Block is marked on the fight's first turn while it lasts.
func _hoard_up() -> bool:
	return _hoard > 0 and cb != null and cb.turn == _hoard_turn and cb.block > 0


func _draw_hoard(stack: Array[Array]) -> void:
	if not _hoard_up():
		return
	var bc := _block_chip()
	match take:
		CHIPS:
			if bc.size.x > 0.0:
				_chip(Vector2(bc.end.x + 3, bc.position.y), &"tote", "HOARD", _rust, 1.0)
		READOUT:
			if bc.size.x > 0.0:
				# the Block number's own chip, edged rust, a tote stamped on its left: this Block is the scrap's
				var tag := Rect2(bc.position.x - 15, bc.position.y, 16, bc.size.y)
				draw_rect(tag, _rust, true)
				_glyph(&"tote", tag.position + Vector2(2, floorf((tag.size.y - 12.0) * 0.5)), UITheme.VOID, 1.0, 1.0)
				draw_rect(Rect2(tag.position, Vector2(bc.end.x - tag.position.x, bc.size.y)).grow(-0.5), _rust, false, 1.0)
		SHIP:
			stack.append([["HOARD", _rust], ["+%d BLOCK FROM SCRAP" % _hoard, UITheme.ICE], 1.0])


## Scrap a pay-out could not fit: it waits outside, in SECTOR LOOT, once the fight ends.
func _draw_overflow(stack: Array[Array]) -> void:
	if cb.overflow <= 0:
		return
	var fresh := clampf(1.0 - (_now - _over_t) / OVER_S, 0.0, 1.0)
	var flash := 1.0 if fresh <= 0.0 else 0.5 + 0.5 * absf(sin(_now * 10.0))
	match take:
		CHIPS:
			var txt := "%d LEFT OUTSIDE" % cb.overflow
			var at := _after_chips() + (Vector2(0, 19) if _now - _spend_t < SPEND_S else Vector2.ZERO)
			_chip(at, &"tote", txt, UITheme.BAD, 1.0, flash)
		READOUT:
			pass
		SHIP:
			if fresh > 0.0:
				stack.append([["HOLD FULL", UITheme.BAD], ["%d SCRAP LEFT OUTSIDE" % cb.overflow, UITheme.ICE], 1.0])


## A spend that lowered next fight's Hoard, for a moment, where it happened.
func _draw_spend(stack: Array[Array]) -> void:
	var age := _now - _spend_t
	if age > SPEND_S:
		return
	var a := clampf((SPEND_S - age) / 0.3, 0.0, 1.0)
	var at := _spend_box()
	var txt := ("%d TO %d" if perk_rows != null else "HOARD %d TO %d") % [_spend_from, _spend_to]
	match take:
		CHIPS:
			_chip(at.position, &"tote", txt, _rust, a, 0.5 + 0.5 * absf(sin(_now * 6.0)))
		READOUT:
			_hoard_pips(at, age, a)
		SHIP:
			if cb != null or ship != null:
				stack.append([["HOARD %d TO %d" % [_spend_from, _spend_to], _rust], ["NEXT FIGHT", UITheme.ICE], a])


## Take 2: Hoard's eight Block cells, those the spend took breaking off red.
func _hoard_pips(at: Rect2, age: float, a: float) -> void:
	var name_w := UITheme.pixel_font().get_string_size("HOARD", HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_S).x
	var x := at.position.x
	var y := at.position.y + floorf((at.size.y - 7.0) * 0.5)
	if perk_rows == null:
		draw_rect(Rect2(x - 3, at.position.y, name_w + 10.0 + Combat.HOARD_MAX * 6.0, at.size.y), INK, true)
		_text(Vector2(x, y + 7), "HOARD", Color(_rust, a))
		x += name_w + 4.0
	for i in Combat.HOARD_MAX:
		var r := Rect2(Vector2(x + i * 6.0, y), Vector2(5, 7))
		if i < _spend_to:
			draw_rect(r, Color(_rust, a), true)
		elif i < _spend_from:
			var fall := clampf((age - 0.5) / 0.6, 0.0, 1.0)
			var lit := Color(UITheme.BAD, a * (1.0 - fall))
			draw_rect(Rect2(r.position + Vector2(0, roundf(fall * 8.0)), r.size), lit, true)
		else:
			draw_rect(r, Color(UITheme.LINE, a), false, 1.0)


## LOCAL after the fight: the scrap waiting in SECTOR LOOT, marked on its door.
func _draw_waiting() -> void:
	if _waiting <= 0:
		return
	var d := LootDoor.of(get_parent() as Control)
	if d == null or d.door == null or not d.door.is_visible_in_tree():
		return
	var r := _loc(UiRect.of(d.door))
	var pulse := 0.55 + 0.45 * absf(sin(_now * 4.0))
	match take:
		CHIPS:
			var txt := "%d SCRAP" % _waiting
			_chip(Vector2(roundf(r.get_center().x - _chip_w(txt) * 0.5), r.position.y - 19.0), &"tote", txt, _rust, 1.0, pulse)
		READOUT:
			var n := str(_waiting)
			var f := UITheme.pixel_font()
			var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_S).x + 18.0
			var b := Rect2(Vector2(r.end.x - w + 6.0, r.position.y - 8.0), Vector2(w, 14))
			draw_rect(b, Color(UITheme.BAD, 0.9), true)
			_glyph(&"tote", b.position + Vector2(2, 1), UITheme.VOID, 1.0, 1.0)
			_text(b.position + Vector2(16, 10), n, UITheme.ICE)
		SHIP:
			var ls: Array = [["%d SCRAP DID NOT FIT" % _waiting, UITheme.ICE]]
			var sz := HoloTag.measure(ls)
			var at := Vector2(roundf(r.get_center().x - sz.x * 0.5), r.position.y - sz.y - 6.0)
			HoloTag.draw_tag(self, Rect2(at, sz), ls, 0.7 + 0.3 * pulse, 1)


## Take 3: every live tag stacked over your ship, the nearest at the hull.
func _ship_tags(stack: Array[Array]) -> void:
	var sb := _ship_box()
	if sb.size.x <= 0.0:
		return
	var y := sb.position.y - 6.0
	# (in the refit view the parts' words ring the hull: the tag sits on the hull itself)
	if perk_rows != null:
		y = roundf(sb.get_center().y + 14.0)
	for i in stack.size():
		var item: Array = stack[i]
		var ls: Array = [item[0], item[1]]
		var sz := HoloTag.measure(ls)
		var at := Vector2(roundf(sb.get_center().x - sz.x * 0.5), roundf(y - sz.y))
		HoloTag.draw_tag(self, Rect2(at, sz), ls, float(item[2]), 1 if i == 0 else 0)
		y = at.y - 4.0


# ------------------------------------------------------------------ pieces

func _text(at: Vector2, s: String, col: Color) -> void:
	draw_string(UITheme.pixel_font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_S, col)


func _chip_w(s: String) -> float:
	return 4.0 + 12.0 + 3.0 + UITheme.pixel_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_S).x + 4.0


## A status chip as `StatusChip` draws one: dark ink, a coloured edge, a 12 px glyph, a few words.
func _chip(at: Vector2, glyph: StringName, s: String, col: Color, a: float, edge: float = 1.0) -> void:
	var r := Rect2(at.round(), Vector2(_chip_w(s), 16))
	draw_rect(r, Color(INK, INK.a * a), true)
	draw_rect(r.grow(-0.5), Color(col, a * edge), false, 1.0)
	_glyph(glyph, r.position + Vector2(4, 2), col, a, 1.0)
	_text(r.position + Vector2(19, 11), s, Color(UITheme.ICE, a))


## 12 px glyphs in StatusChip's manner: hold (two bars, a gun stood down), heat (a flame), tote (a scrap bin).
func _glyph(kind: StringName, o: Vector2, col: Color, a: float, _k: float) -> void:
	var lit := Color(col.lerp(Color.WHITE, 0.35), a)
	var c := Color(col, a)
	var dim := Color(col.lerp(StatusChip.CHIP_INK, 0.35), a)
	match kind:
		&"hold":
			draw_rect(Rect2(o + Vector2(2, 1), Vector2(3, 10)), c, true)
			draw_rect(Rect2(o + Vector2(7, 1), Vector2(3, 10)), c, true)
			draw_rect(Rect2(o + Vector2(2, 1), Vector2(3, 1)), lit, true)
			draw_rect(Rect2(o + Vector2(7, 1), Vector2(3, 1)), lit, true)
		&"heat":
			draw_rect(Rect2(o + Vector2(5, 0), Vector2(2, 2)), lit, true)
			draw_rect(Rect2(o + Vector2(4, 2), Vector2(4, 2)), lit, true)
			draw_rect(Rect2(o + Vector2(3, 4), Vector2(6, 3)), c, true)
			draw_rect(Rect2(o + Vector2(2, 7), Vector2(8, 3)), c, true)
			draw_rect(Rect2(o + Vector2(5, 7), Vector2(2, 3)), lit, true)
			draw_rect(Rect2(o + Vector2(3, 10), Vector2(6, 2)), dim, true)
		&"tote":
			draw_rect(Rect2(o + Vector2(1, 3), Vector2(10, 8)), c, true)
			draw_rect(Rect2(o + Vector2(1, 3), Vector2(10, 1)), lit, true)
			draw_rect(Rect2(o + Vector2(3, 1), Vector2(2, 2)), dim, true)
			draw_rect(Rect2(o + Vector2(7, 0), Vector2(3, 3)), dim, true)
			draw_rect(Rect2(o + Vector2(3, 6), Vector2(6, 1)), dim, true)
