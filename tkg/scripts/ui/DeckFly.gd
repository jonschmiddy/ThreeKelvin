class_name DeckFly
extends Control

## THE CARDS GOING IN (Jon, Dec 16, take 2 of three, "fan then sweep"): a part fitted in the refit view fans its
## cards up over it at full size, lit, for a beat, then sweeps them into the deck's stack together. A part taken off
## flies nothing: the stack dips, "-N CARDS" rises by its lines, the count ticks down. Drawn over the view, never in
## the pointer's way. Why: docs/why/DeckFly.md#fan-then-sweep, docs/why/DeckFly.md#taking-off

## The count beside the stack, as the cards land or leave.
signal counted(n: int)

## A card back's scale against a face: the stack's backs are 24x34 against 112x160.
const BACK_S := 0.21
const LIT_IN := UITheme.MARK
const BACK_FILL := Color8(22, 26, 34)

## Going in, s from the fit: fanned out over the part, held, landed in the stack (each card a little after the last).
const IN_FAN := 0.24
const IN_HOLD := 0.78
const IN_LAND := 1.2
const IN_STAGGER := 0.03
const LAND_STAGGER := 0.02
## Taking off, s: the stack sunk by OUT_SINK, held while the count ticks a card each OUT_TICK, settled back from
## OUT_REST to OUT_END. A px a card, at most OUT_PX. A swap's cards go in OUT_LEAD after.
const OUT_SINK := 0.2
const OUT_TICK := 0.1
const OUT_REST := 0.7
const OUT_END := 1.05
const OUT_PX := 4.0
const OUT_LEAD := 0.45

## The deck's stack in the left panel (`DeckStack`), where cards land.
var stack: Control
## The lines beside it ("MOUNTS / N CARDS / N CARDS A TURN"): a part taken off says "-N CARDS" right of them.
var line: Label = null

var _t := 0.0
var _end := 0.0
var _n := 0
var _flights: Array[Flight] = []
var _flash_until := -1.0
var _field := DeckStack.PLAIN_FIELD
var _ink := UITheme.COLD
## How far the stack sinks, px (0 when no take-off is playing), and the take-off's own pop text.
var _sink := 0.0
var _fx: CombatFx = null
## A fit's "+N CARDS", said when its first card lands (-1: nothing waiting).
var _say_at := -1.0
var _say_text := ""


## One card's path: its keys, the colour it is lit, when it changes the count and by how much.
class Flight:
	var view: CardView
	var keys: Array[Pose] = []
	var lit := Color.WHITE
	var tick_at := -1.0
	var tick := 0
	var flash := false
	## Its glow, solidity, face and scale as last placed, for `_draw`.
	var drawn := Vector4.ZERO

	func add(t: float, p: Vector2, s: float, face: float, a: float, glow: float = 0.0, arc: float = 0.0,
			ease_kind: int = 0) -> Flight:
		var k := Pose.new()
		k.t = t
		k.p = p
		k.s = s
		k.face = face
		k.a = a
		k.glow = glow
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
	var arc := 0.0
	var ease_kind := 0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# (Godot turns `_process` on as a node with one enters the tree: idle until a play)
	set_process(not _flights.is_empty())


## Plays one refit's cards: `cin` came aboard with a part drawn at `from` (global px), `cout` left with one;
## `before` is the count shown until they land. A new play finishes the last at once.
func play(cin: Array[CardData], from: Rect2, cout: Array[CardData], before: int,
		mf: ManufacturerData) -> void:
	_stop()
	_n = before
	counted.emit(_n)
	_field = mf.field if mf != null else DeckStack.PLAIN_FIELD
	_ink = mf.colour if mf != null else UITheme.COLD
	var home := _stack_mid()
	var lead := 0.0
	if not cout.is_empty():
		_out(cout.size(), home)
		lead = OUT_LEAD
	if not cin.is_empty():
		_in(cin, _local(from), home, lead)
	_end = 0.0
	for f in _flights:
		_end = maxf(_end, f.keys[f.keys.size() - 1].t)
	_t = 0.0
	set_process(true)
	_step(0.0)


## Whether cards are still in the air (the harnesses).
func busy() -> bool:
	return not _flights.is_empty()


## How far the stack has sunk, px (the harnesses).
func sunk() -> float:
	return _sink


## How long one play lasts, s: cards in, out, or both (a swap).
static func length(cin: int, cout: int) -> float:
	var t := 0.0
	if cout > 0:
		t = OUT_END
	if cin > 0:
		t = maxf(t, (OUT_LEAD if cout > 0 else 0.0) + IN_LAND + (cin - 1) * LAND_STAGGER)
	return t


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
	_deaf(v)
	add_child(v)
	f.view = v
	_flights.append(f)
	return f


static func _deaf(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_deaf(c)


## A removed part's `k` cards (Jon, Dec 16, the "quiet" take): no card flies. The stack sinks by the cards'
## thickness, "-N CARDS" rises by its lines in the game's pop text, the count ticks down, the stack settles back.
func _out(k: int, home: Vector2) -> void:
	for i in k:
		# no card: a tick of the count, kept on the clock like a flight
		var f := Flight.new()
		f.add(0.0, home, 0.0, 0.0, 0.0).add(OUT_END, home, 0.0, 0.0, 0.0)
		f.tick_at = OUT_SINK * 0.5 + minf(i * OUT_TICK, OUT_REST - OUT_SINK)
		f.tick = -1
		_flights.append(f)
	_sink = minf(OUT_PX, float(k))
	_say("-%d CARDS" % k, HitText.colour(&"miss"))


## "-N CARDS" or "+N CARDS" by the deck's lines, in the game's pop text (Jon, Dec 16: "When adding a part have + X
## CARDS too"). Why: docs/why/DeckFly.md#taking-off
func _say(text: String, col: Color) -> void:
	if _fx == null:
		_fx = CombatFx.new()
		_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_fx)
	move_child(_fx, -1)
	_fx.pop(_said_at(text, _stack_mid()), text, col, false)


## The count's words: right of the lines, level with "N CARDS" as it rises, clear of the panel's other words (centred
## on the stack it ran off the panel over the stats; just after "N CARDS" it rose into MOUNTS); else over the stack.
func _said_at(text: String, home: Vector2) -> Vector2:
	if line == null or not line.is_inside_tree():
		return home + Vector2(0, -24)
	var font := line.get_theme_font(&"font")
	var fs := line.get_theme_font_size(&"font_size")
	var w := 0.0
	for row in line.text.split("\n"):
		w = maxf(w, font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var r := line.get_global_rect()
	var x := r.position.x + w + 8.0
	var at := get_global_transform().affine_inverse() * Vector2(x, r.get_center().y + (HitText.CAP + HitText.RISE) * 0.5)
	return at + Vector2(HitText.ink_width(text) * 0.5, 0)


## A fitted part's cards: up off the part, fanned lit over it, held, then swept into the stack together.
func _in(cin: Array[CardData], from: Rect2, home: Vector2, lead: float) -> void:
	var spots := _fan_spots(cin.size(), from)
	var src := from.get_center()
	for i in cin.size():
		var f := _card(cin[i]).add(lead, src, 0.3, 1.0, 0.0)
		f.lit = LIT_IN
		f.add(lead + IN_FAN + i * IN_STAGGER, spots[i], 1.0, 1.0, 1.0, 1.0, 0.0, 1)
		f.add(lead + IN_HOLD, spots[i] + Vector2(0, -3), 1.0, 1.0, 1.0, 1.0)
		var land := lead + IN_LAND + i * LAND_STAGGER
		f.add(land, home, BACK_S, 0.0, 1.0, 0.0, 30.0, 2)
		f.tick_at = land
		f.tick = 1
		f.flash = true
	# said on the clock, not queued now: a swap's "-N CARDS" is long gone by then and the two never stack
	_say_at = lead + IN_LAND
	_say_text = "+%d CARDS" % cin.size()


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
				_flash_until = _t + 0.2
		_place(f)
	if _say_at >= 0.0 and _t >= _say_at:
		_say_at = -1.0
		_say(_say_text, HitText.colour(&"gain"))
	if stack != null:
		stack.self_modulate = Color(1.7, 1.7, 1.7) if _t < _flash_until else Color.WHITE
		_sink_stack()
	queue_redraw()
	if _t >= _end + 0.02:
		_stop()


## The take-off's stack: sunk quickly, held while the count ticks, eased back up by the end of the take-off.
func _sink_stack() -> void:
	var ds := stack as DeckStack
	if ds == null or _sink <= 0.0:
		return
	var u := FxKit.ease_out(clampf(_t / OUT_SINK, 0.0, 1.0))
	if _t > OUT_REST:
		u = 1.0 - FxKit.ease_in_out(clampf((_t - OUT_REST) / (OUT_END - OUT_REST), 0.0, 1.0))
	ds.sink = _sink * u


## A card at its place for `_t`.
func _place(f: Flight) -> void:
	if f.view == null:
		return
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
	var v := f.view
	v.scale = Vector2(s, s)
	v.position = (p - Vector2(CardView.CARD_W, CardView.CARD_H) * s * 0.5).round()
	v.modulate = Color(1, 1, 1, al * face)
	f.drawn = Vector4(lerpf(a.glow, b.glow, u), al, face, s)


func _draw() -> void:
	for f in _flights:
		var v := f.view
		if v == null:
			continue
		var m := f.drawn
		var r := Rect2(v.position, Vector2(CardView.CARD_W, CardView.CARD_H) * m.w)
		# the back, as the stack draws one, while the face turns over
		var back := m.y if m.z < 0.99 else 0.0
		if back > 0.01:
			draw_rect(r, Color(BACK_FILL, back), true)
			draw_rect(r.grow(-1), Color(_field.darkened(0.3), back), true)
			draw_rect(r, Color(_ink.darkened(0.2), back), false, 1.0)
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
		if stack is DeckStack:
			(stack as DeckStack).sink = 0.0
	_sink = 0.0
	# (a play cut short by the next says nothing more)
	_say_at = -1.0
	set_process(false)
	queue_redraw()
