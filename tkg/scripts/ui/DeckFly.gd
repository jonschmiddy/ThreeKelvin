class_name DeckFly
extends Control

## THE CARDS GOING IN (Jon, Dec 16, a mock behind `-- deckfly=1|2|3`): a fitted part's cards shown going into the
## deck's stack in the refit view, and a removed part's coming out. Drawn over the view, never in the pointer's way.
## Why: docs/why/FeelTakes.md#deck-fly

## The count beside the stack, as each card lands or leaves.
signal counted(n: int)

## One after another, from the part to the stack.
const FLY := 1
## Fanned up over the part for a beat, then swept in together.
const FAN := 2
## The stack opens on the whole deck, the new cards slotted in and lit, then closes.
const OPEN := 3

## A card back's scale against a face: the stack's backs are 24x34 against 112x160.
const BACK_S := 0.21
const LIT_IN := UITheme.MARK
const LIT_OUT := UITheme.BAD
const BACK_FILL := Color8(22, 26, 34)

var take := FLY
## The deck's stack in the left panel (`DeckStack`), where cards land.
var stack: Control
## Where the row of take 3 lies: right of the left panel, as the pointed-at deck spreads.
var row_area := Rect2()

var _t := 0.0
var _end := 0.0
var _n := 0
var _flights: Array[Flight] = []
var _flash_until := -1.0
var _field := Color8(30, 38, 50)
var _ink := UITheme.COLD


## One card's path: keys of where it is, how big, face or back, how solid, how lit.
class Flight:
	var view: CardView
	var keys: Array[Pose] = []
	var lit := Color.WHITE
	## When it changes the count beside the stack, and by how much.
	var tick_at := -1.0
	var tick := 0
	var flash := false
	## Its glow, solidity, face and scale as last placed, for `_draw`.
	var drawn := Vector4.ZERO

	func add(t: float, p: Vector2, s: float, face: float, a: float, glow: float = 0.0, dim: float = 0.0,
			arc: float = 0.0, ease_kind: int = 0) -> Flight:
		var k := Pose.new()
		k.t = t
		k.p = p
		k.s = s
		k.face = face
		k.a = a
		k.glow = glow
		k.dim = dim
		k.arc = arc
		k.ease_kind = ease_kind
		keys.append(k)
		return self


## Where a card is at one moment. `arc` bends the way in (px up at its middle); `ease_kind` 0 in-out, 1 out, 2 in.
class Pose:
	var t := 0.0
	var p := Vector2.ZERO
	var s := 1.0
	var face := 1.0
	var a := 1.0
	var glow := 0.0
	var dim := 0.0
	var arc := 0.0
	var ease_kind := 0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Plays one refit's cards: `cin` came aboard with a part drawn at `from`, `cout` left with one now at `to`;
## `deck` is the deck after, `lit` which of its cards are new; `before` the count shown until they land.
func play(cin: Array[CardData], from: Rect2, cout: Array[CardData], to: Rect2, deck: Array[CardData],
		lit: Array[bool], before: int, mf: ManufacturerData) -> void:
	_stop()
	_n = before
	if mf != null:
		_field = mf.field.darkened(0.3)
		_ink = mf.colour.darkened(0.2)
	var home := _stack_mid()
	match take:
		FAN:
			_fan(cin, _local(from), cout, _local(to), home)
		OPEN:
			_open(deck, lit, cout, home)
		_:
			_fly(cin, _local(from), cout, _local(to), home)
	_end = 0.0
	for f in _flights:
		_end = maxf(_end, f.keys[f.keys.size() - 1].t)
	_t = 0.0
	set_process(true)
	_step(0.0)


## Whether cards are still in the air (the harnesses).
func busy() -> bool:
	return is_processing()


func _local(r: Rect2) -> Rect2:
	var inv := get_global_transform().affine_inverse()
	return Rect2(inv * r.position, r.size)


## The top back of the stack, where a card lands, in this view's px.
func _stack_mid() -> Vector2:
	if stack == null:
		return Vector2.ZERO
	return get_global_transform().affine_inverse() * (stack.get_global_transform() * Vector2(26, 19))


func _card(c: CardData) -> Flight:
	var f := Flight.new()
	var v := CardView.new()
	v.setup(c, true, 1)
	_ignore(v)
	add_child(v)
	f.view = v
	_flights.append(f)
	return f


static func _ignore(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore(c)


## Take 1: each card pops off the part and flies into the stack, one after another; a removed part's
## fly out of the stack to where it went in the hold, first.
func _fly(cin: Array[CardData], from: Rect2, cout: Array[CardData], to: Rect2, home: Vector2) -> void:
	var gap := minf(0.09, 0.3 / maxf(1.0, float(maxi(cin.size(), cout.size()) - 1)))
	var dest := to.get_center()
	for i in cout.size():
		var t0 := i * gap
		var up := home + Vector2(22, -26)
		var f := _card(cout[i]).add(t0, home, BACK_S, 0.0, 1.0)
		f.add(t0 + 0.12, up, 0.5, 1.0, 1.0, 0.0, 0.0, 0.0, 1)
		f.add(t0 + 0.46, dest, 0.3, 1.0, 0.0, 0.0, 0.0, 40.0)
		f.tick_at = t0
		f.tick = -1
	var lead := 0.0 if cout.is_empty() else 0.12 + cout.size() * gap
	var src := from.get_center()
	for i in cin.size():
		var t0 := lead + i * gap
		var up := src + Vector2(0, -minf(40.0, from.size.y * 0.5 + 24.0))
		var f := _card(cin[i]).add(t0, src, 0.3, 1.0, 0.0)
		f.add(t0 + 0.12, up, 0.8, 1.0, 1.0, 0.0, 0.0, 0.0, 1)
		f.add(t0 + 0.5, home, BACK_S, 0.0, 1.0, 0.0, 0.0, 70.0, 2)
		f.tick_at = t0 + 0.5
		f.tick = 1
		f.flash = true


## Take 2: the cards fan up over the part, full size, for a beat, then sweep into the stack together.
func _fan(cin: Array[CardData], from: Rect2, cout: Array[CardData], to: Rect2, home: Vector2) -> void:
	var lead := 0.0
	if not cout.is_empty():
		var spots := _fan_spots(cout.size(), to)
		for i in cout.size():
			var f := _card(cout[i]).add(0.0, home, BACK_S, 0.0, 1.0)
			f.lit = LIT_OUT
			f.add(0.18 + i * 0.02, spots[i], 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1)
			f.add(0.46, spots[i], 1.0, 1.0, 1.0, 1.0)
			f.add(0.7, spots[i] + Vector2(0, 24), 0.9, 1.0, 0.0, 0.0, 0.0, 0.0, 2)
			f.tick_at = 0.0
			f.tick = -1
		lead = 0.3
	if cin.is_empty():
		return
	var spots2 := _fan_spots(cin.size(), from)
	var src := from.get_center()
	for i in cin.size():
		var f := _card(cin[i]).add(lead, src, 0.3, 1.0, 0.0)
		f.lit = LIT_IN
		f.add(lead + 0.16 + i * 0.02, spots2[i], 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1)
		f.add(lead + 0.52, spots2[i] + Vector2(0, -3), 1.0, 1.0, 1.0, 1.0)
		var land := lead + 0.8 + i * 0.015
		f.add(land, home, BACK_S, 0.0, 1.0, 0.0, 0.0, 30.0, 2)
		f.tick_at = land
		f.tick = 1
		f.flash = true


## Where `n` fanned cards stand over `over`: an arch, centred on it, kept inside the view.
func _fan_spots(n: int, over: Rect2) -> Array[Vector2]:
	var step := minf(70.0, (size.x * 0.5) / maxf(1.0, float(n)))
	var w := CardView.CARD_W + step * (n - 1)
	var cx := clampf(over.get_center().x, w * 0.5 + 6.0, size.x - w * 0.5 - 6.0)
	var cy := clampf(over.position.y - 10.0 - CardView.CARD_H * 0.5, CardView.CARD_H * 0.5 + 6.0,
		size.y - CardView.CARD_H * 0.5 - 6.0)
	var out: Array[Vector2] = []
	for i in n:
		var off := float(i) - float(n - 1) * 0.5
		out.append(Vector2(roundf(cx + off * step), roundf(cy + absf(off) * 5.0)))
	return out


## Take 3: the stack opens into a row of the whole deck, the new cards drop into their gaps lit (the
## removed ones lift out red), and it closes again.
func _open(deck: Array[CardData], lit: Array[bool], cout: Array[CardData], home: Vector2) -> void:
	var k := deck.size() + cout.size()
	if k == 0:
		return
	var area := row_area if row_area.size.x > 0.0 else Rect2(0, 0, size.x, size.y)
	var step := float(84)
	if k > 1:
		step = minf(step, floorf((area.size.x - CardView.CARD_W) / float(k - 1)))
	var x0 := area.position.x + roundf((area.size.x - (CardView.CARD_W + step * (k - 1))) / 2.0) + CardView.CARD_W * 0.5
	var y := roundf(area.get_center().y)
	var shut := 0.72
	for i in k:
		var at := Vector2(x0 + i * step, y)
		var gone := i >= deck.size()
		var c: CardData = cout[i - deck.size()] if gone else deck[i]
		var f := _card(c)
		var o := float(i) * 0.008
		if gone:
			f.lit = LIT_OUT
			f.add(0.0, home, BACK_S, 0.0, 1.0).add(0.2 + o, at, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1)
			f.add(0.3, at, 1.0, 1.0, 1.0, 1.0)
			f.add(0.5, at + Vector2(0, -40), 1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 2)
			f.tick_at = 0.3
			f.tick = -1
		elif lit[i]:
			f.lit = LIT_IN
			f.add(0.0, at + Vector2(0, -46), 1.0, 1.0, 0.0).add(0.2, at + Vector2(0, -46), 1.0, 1.0, 0.0)
			f.add(0.34, at + Vector2(0, -8), 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 1)
			f.add(shut, at + Vector2(0, -8), 1.0, 1.0, 1.0, 1.0)
			f.tick_at = 0.34
			f.tick = 1
		else:
			f.add(0.0, home, BACK_S, 0.0, 1.0).add(0.2 + o, at, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1)
			f.add(0.3, at, 1.0, 1.0, 1.0, 0.0, 0.5)
			f.add(shut, at, 1.0, 1.0, 1.0, 0.0, 0.5)
		if not gone:
			var back := shut + 0.2 + float(k - 1 - i) * 0.006
			f.add(back, home, BACK_S, 0.0, 1.0, 0.0, 0.0, 0.0, 2)
			f.flash = lit[i]


func _process(delta: float) -> void:
	_step(CutawayView.fixed_step if CutawayView.fixed_step > 0.0 else delta)


func _step(dt: float) -> void:
	_t += dt
	for f in _flights:
		if f.tick_at >= 0.0 and _t >= f.tick_at:
			f.tick_at = -1.0
			_n += f.tick
			counted.emit(_n)
			if f.flash:
				_flash_until = _t + 0.16
		_place(f)
	if stack != null:
		stack.self_modulate = Color(1.7, 1.7, 1.7) if _t < _flash_until else Color.WHITE
	queue_redraw()
	if _t >= _end + 0.02:
		_stop()


## Every card at its place for `_t`.
func _place(f: Flight) -> void:
	var a := f.keys[0]
	var b := a
	for k in f.keys:
		if k.t <= _t:
			a = k
			b = k
		else:
			b = k
			break
	var u := 0.0 if b == a or b.t <= a.t else clampf((_t - a.t) / (b.t - a.t), 0.0, 1.0)
	match b.ease_kind:
		1:
			u = FxKit.ease_out(u)
		2:
			u = u * u
		_:
			u = FxKit.ease_in_out(u)
	var p := a.p.lerp(b.p, u) + Vector2(0, -b.arc * 4.0 * u * (1.0 - u))
	var s := lerpf(a.s, b.s, u)
	var al := lerpf(a.a, b.a, u)
	# a card turns over late on its way in, early on its way out, so it reads as a card the whole way
	var fu := clampf((u - 0.6) / 0.4, 0.0, 1.0) if b.face < a.face else clampf(u / 0.4, 0.0, 1.0)
	var face := lerpf(a.face, b.face, fu)
	var dim := lerpf(a.dim, b.dim, u)
	var v := f.view
	v.scale = Vector2(s, s)
	v.position = (p - Vector2(CardView.CARD_W, CardView.CARD_H) * s * 0.5).round()
	v.modulate = Color(1.0 - dim, 1.0 - dim, 1.0 - dim, al * face)
	f.drawn = Vector4(lerpf(a.glow, b.glow, u), al, face, s)


func _draw() -> void:
	for f in _flights:
		var v := f.view
		var m := f.drawn
		var r := Rect2(v.position, Vector2(CardView.CARD_W, CardView.CARD_H) * m.w)
		# the back, as the stack draws one, while the face turns over
		var back := m.y if m.z < 0.99 else 0.0
		if back > 0.01:
			draw_rect(r, Color(BACK_FILL, back), true)
			draw_rect(r.grow(-1), Color(_field, back), true)
			draw_rect(r, Color(_ink, back), false, 1.0)
		if m.x > 0.01:
			draw_rect(r.grow(2), Color(f.lit, m.x * m.y), false, 2.0)
			draw_rect(r.grow(4), Color(f.lit, 0.35 * m.x * m.y), false, 1.0)


## Everything in the air put away, the count at its end.
func _stop() -> void:
	for f in _flights:
		if f.tick_at >= 0.0:
			_n += f.tick
		if is_instance_valid(f.view):
			f.view.queue_free()
	if not _flights.is_empty():
		counted.emit(_n)
	_flights.clear()
	if stack != null:
		stack.self_modulate = Color.WHITE
	set_process(false)
	queue_redraw()
