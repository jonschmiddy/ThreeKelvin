class_name GoalLine
extends Control

## The goal always shows, with the shakedown slip under it until it is signed off, under the HUD.
## It ignores the mouse and hides over moves and popups.
## Why: docs/why/GoalLine.md#goal-line

const GOAL := "GOAL: REACH THE CORE"
## Placed from the screens' corner (Jon, Oct 20): below the top plate, 4 px into the picture.
const AT := Vector2(16.0, 47.0)
## ITS PLACE ON LOCAL (Jon, Oct 20, "snug:B"): snug under the HUD, 4 px into the
## screens' area as it is 4 px into the map's picture, at the same left.
const AT_LOCAL := Vector2(16.0, 4.0)
## Between the goal's line and the slip's, px.
const GAP := 1.0
## One line's height with its backing, px (where it cannot be measured).
const LINE_H := 13.0
## The backing's padding round the goal's words, px (`_backed`).
const PAD_H := 5.0
const PAD_V := 1.0
## Silkscreen at 8 px: its capitals' height, and the blank column every glyph
## carries on its right (its advance runs 1 px past its ink), px.
const CAP_H := 5.0
const INK_TAIL := 1.0
## Blank columns between the goal's last letter and the badge (Jon, Nov 4).
const BADGE_GAP := 6.0
## The fade in and out, s (none under reduced motion or headless).
const FADE_S := 0.2

var _panel: PanelContainer
var _goal: Label
## The shakedown slip under the goal (`ShakedownSlip`).
var _slip: ShakedownSlip
## the Custodian's badge, on the goal's line
var _badge: CustodianBadge
var _want := false
var _tw: Tween = null
var _backed: StyleBoxFlat
## WHERE IT STANDS between LOCAL's place (0) and the place below the map's and
## the chart's top plate (1); -1 before it has been placed.
var drop := -1.0



func _init() -> void:
	name = "GoalLine"
	top_level = true
	# (after the ladder has moved the top plate this frame, so the two move on
	# the same frame, never a frame apart)
	process_priority = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	modulate.a = 0.0
	_panel = PanelContainer.new()
	# The goal sits on the step's dim backing (Jon, Oct 20), as it stands over the picture.
	_backed = UITheme.flat(Color(UITheme.VOID, 0.72), Color(0, 0, 0, 0), 0, int(PAD_V), int(PAD_H))
	_panel.add_theme_stylebox_override("panel", _backed)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_goal = UITheme.body(GOAL, UITheme.EMBER, UITheme.FS_SMALL)
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_goal)
	# THE SHAKEDOWN SLIP, directly under the goal
	_slip = ShakedownSlip.new()
	add_child(_slip)
	# THE CUSTODIAN'S BADGE, after the goal's words (placed in `refresh`)
	_badge = CustodianBadge.new()
	add_child(_badge)


## What the slip shows on `cur`: the whole of it on LOCAL out of a fight, the latest tick
## alone off LOCAL while it is news, nothing in a fight; &"" nothing (`ShakedownSlip.mode`).
static func slip_mode(cur: Control) -> StringName:
	if Run.hull == null or not Hints.slip_on():
		return &""
	if cur is SectorScreen and in_fight(cur):
		return &""
	if cur is SectorScreen:
		# (not over an event's band: its choices are the one thing on screen then)
		var d := (cur as SectorScreen)._events
		if d != null and is_instance_valid(d) and d.page != &"":
			return &""
		return &"slip"
	return &"line" if Hints.slip_news() != &"" else &""


func _process(_d: float) -> void:
	refresh()


## Words, place and whether it shows, from the screens as they are now.
func refresh() -> void:
	var cur := Router.current
	var want := shows_on(cur)
	_slip.show_as(slip_mode(cur) if want else &"")
	drop = drop_now(cur, drop)
	if want:
		var sz := _panel.get_combined_minimum_size()
		_panel.size = sz
		# the line's room takes the badge in, at its widest (S0's), so nothing
		# that keeps off the goal moves as the jumps go by
		if CustodianBadge.enabled():
			var at := badge_at()
			_badge.position = at
			# (the backing runs on behind the badge, its eye and its count, to the line's
			# room: over a galaxy's gold close in, a giant elliptical at zoom 2, its blue
			# count could not be read, Nov 5)
			_panel.size.x = maxf(_panel.size.x, minf(at.x + float(_badge.drawn_w()) + PAD_H, at.x + CustodianBadge.MAX_W))
			sz =Vector2(maxf(sz.x, at.x + CustodianBadge.MAX_W), maxf(sz.y, at.y + CustodianBadge.BOX_H))
		size = sz
		position = fixed_at()
		if _slip.visible:
			_slip.position = step_at(cur) - position
	_fade(want)
	# The badge plays its arrival once the line is fully up, from the last count shown.
	# A departure skipped on its first frame would commit the jump mid fade.
	# Why: docs/why/GoalLine.md#custodian-badge
	var seen := Run.custodian_seen
	var g := CustodianBadge.count()
	var pending := CustodianBadge.enabled() and seen < g
	if pending and want and visible and modulate.a >= 0.99:
		_badge.arrive(g, seen)
		Run.custodian_seen = g
		pending = false
	_badge.refresh(visible and (want or modulate.a > 0.0), pending, seen)


## Badge sits BADGE_GAP columns after the goal's last ink column, on the capitals' middle.
static func badge_at() -> Vector2:
	var font := UITheme.pixel_font()
	var adv := font.get_string_size(GOAL, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
	var cap_top := PAD_V + ceilf(font.get_ascent(UITheme.FS_SMALL)) - CAP_H
	return Vector2(roundf(PAD_H + adv - INK_TAIL + BADGE_GAP), roundf(cap_top + floorf(CAP_H / 2.0) - 7.0))


## The badge (tests and the tooltip read it).
func badge() -> CustodianBadge:
	return _badge


## Where the goal stands: LOCAL's place, the map's place, or between them with the plate.
static func fixed_at() -> Vector2:
	var g: GoalLine = Router.hud.goal if Router.hud != null and is_instance_valid(Router.hud) else null
	return place_at(drop_now(Router.current, g.drop if g != null and is_instance_valid(g) else -1.0))


## The place at `k` (0 LOCAL's, 1 below the plate), global, whole pixels.
static func place_at(k: float) -> Vector2:
	var c := Router.content.get_global_rect() if Router.content != null else Rect2(8, 42, 944, 491)
	return (c.position + AT_LOCAL.lerp(AT, clampf(k, 0.0, 1.0))).round()


## Its place at rest on `cur`: below the plate on the map and the chart, LOCAL's
## anywhere else it shows (LOCAL, a fight).
static func rest_drop(cur: Control) -> float:
	return 1.0 if cur is SystemMapScreen or cur is StarchartScreen else 0.0


## A calm move between LOCAL and the map or the chart under way: the one kind
## of move the goal travels on.
static func _plate_moving() -> bool:
	if not ZoomLadder.busy() or not bool(ZoomLadder.active.get("_calm")):
		return false
	var zl := ZoomLadder.active
	return zl.r_old == ZoomLadder.LOCAL or zl.r_new == ZoomLadder.LOCAL


## The top plate's own slide, if it is moving: its `PanelSlide` (1 in place).
static func plate_slide() -> PanelSlide:
	for p: Variant in PanelSlide.live:
		if is_instance_valid(p) and not (p as PanelSlide).done and (p as PanelSlide).kind == &"band":
			return p as PanelSlide
	return null


## Per frame: with the plate while it slides, held while the camera moves, so it never jumps.
static func drop_now(cur: Control, was: float) -> float:
	if _plate_moving():
		var ps := plate_slide()
		if ps != null:
			return ps.k
		if was >= 0.0:
			return was
	return rest_drop(cur)


## Where the slip goes (global): directly under the goal, on all three.
func step_at(_cur: Control = null) -> Vector2:
	return fixed_at() + Vector2(0, _line_h() + GAP)


## The goal's line as the slip under it keeps off it: the goal's words,
## and the badge on them, which is 2 px taller (`CustodianBadge.BOX_H`).
static func _line_h() -> float:
	var h := _goal_h()
	if CustodianBadge.enabled():
		h = maxf(h, badge_at().y + CustodianBadge.BOX_H)
	return h


## One line of words on its backing (the goal's).
static func _goal_h() -> float:
	var g: GoalLine = Router.hud.goal if Router.hud != null and is_instance_valid(Router.hud) else null
	if g != null and is_instance_valid(g) and g._panel.size.y > 0.0:
		return g._panel.size.y
	return LINE_H


## Room is kept for the slip, or a tick's line, whether or not it shows, so it never lands on A.S.H.
static func stack_rect(cur: Control) -> Rect2:
	if cur == null or not is_instance_valid(cur) or not (cur is SectorScreen or cur is SystemMapScreen or cur is StarchartScreen):
		return Rect2()
	var font := UITheme.pixel_font()
	var w := font.get_string_size(GOAL, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
	# the badge on the goal's line, at its widest (S0's box)
	var bw := badge_at().x + CustodianBadge.MAX_W if CustodianBadge.enabled() else 0.0
	# (in a fight the goal's line alone; A.S.H. stands after it, so after the badge)
	if in_fight(cur):
		return Rect2(fixed_at(), Vector2(maxf(ceilf(w) + 10.0, bw), _line_h()))
	# (the backing's 5 px each side)
	w = maxf(ceilf(w) + 10.0, bw)
	if cur is SectorScreen and slip_mode(cur) == &"slip":
		var ss := ShakedownSlip.want_size(&"slip")
		return Rect2(fixed_at(), Vector2(maxf(w, ss.x), _line_h() + GAP + ss.y))
	w = maxf(w, ShakedownSlip.W)
	return Rect2(fixed_at(), Vector2(w, _line_h() + GAP + ShakedownSlip.LINE_H))


static func in_fight(cur: Control) -> bool:
	var sc := cur as SectorScreen
	return sc != null and is_instance_valid(sc) and sc.fighting()


## The slip as drawn (global), or empty.
func step_rect() -> Rect2:
	return Rect2(position + _slip.position, _slip.size) if visible and _slip.visible else Rect2()


## The slip (the harnesses).
func slip() -> ShakedownSlip:
	return _slip


## Static, so the hints can ask before the line's own `_process` has come up.
static func shows_on(cur: Control) -> bool:
	if Run.hull == null or Run.dead or cur == null or not is_instance_valid(cur):
		return false
	if Router.hud == null or not Router.hud.is_visible_in_tree():
		return false
	if Hints.menu_up():
		return false
	# (nor while a jump's hand-off still holds the map's UI back: `JumpSeam`)
	if JumpSeam.ui_held:
		return false
	# (through a move between LOCAL, the map and the chart it stays: a fixed
	# piece of the HUD; any other move, the dive or the dock, takes it)
	if ZoomLadder.busy() and not (bool(ZoomLadder.active.get("_calm")) and Router.nav_screen(cur)):
		return false
	if cur is SectorScreen:
		var sc := cur as SectorScreen
		# not over a jump's departure or an arrival: it comes up when the ship
		# stops and the controls are yours
		if sc._phase != SectorScreen.Phase.NONE:
			return false
		if sc._cutaway != null or sc._transfer != null or sc._card != null:
			return false
		var d := sc._events
		if d != null and is_instance_valid(d) and d._transfer != null and is_instance_valid(d._transfer):
			return false
		return true
	return cur is SystemMapScreen or cur is StarchartScreen


## The map's and the chart's picture inside its frame, global; empty elsewhere.
static func picture_rect(cur: Control) -> Rect2:
	var inner: Control = null
	if cur is StarchartScreen:
		inner = (cur as StarchartScreen)._chart
	elif cur is SystemMapScreen:
		inner = (cur as SystemMapScreen)._frame
	if inner == null or not is_instance_valid(inner) or not inner.is_visible_in_tree():
		return Rect2()
	return inner.get_global_rect()


## The frame round that picture (its panel), global.
static func frame_rect(cur: Control) -> Rect2:
	var inner: Rect2 = picture_rect(cur)
	if inner.size == Vector2.ZERO:
		return Rect2()
	var c: Control = (cur as StarchartScreen)._chart if cur is StarchartScreen else (cur as SystemMapScreen)._frame
	var p := c.get_parent_control()
	return p.get_global_rect() if p != null else inner


## EVERYTHING IT MUST NOT COVER on `cur`, global. Public: `GoalTest` measures
## against the same list, and a little more (`-- sheet=GoalTest`).
static func avoid_rects(cur: Control) -> Array:
	var out: Array = []
	if Router.hud != null and is_instance_valid(Router.hud):
		out.append(Router.hud.get_global_rect())
	if cur == null or not is_instance_valid(cur):
		return out
	# the side bar, and the toolbar row's own pieces (its spacers are air)
	if cur.has_method("ladder_side"):
		var side: Control = cur.call("ladder_side")
		if side != null and is_instance_valid(side) and side.is_visible_in_tree():
			out.append(side.get_global_rect())
	if cur.has_method("ladder_bar"):
		var bar: Control = cur.call("ladder_bar")
		if bar != null and is_instance_valid(bar) and bar.is_visible_in_tree():
			collect_inked_rects(bar, out)
	# the map's and the chart's frame (its picture, inside, is the second row's)
	var fr := frame_rect(cur)
	if fr.size != Vector2.ZERO:
		out.append(fr)
	if cur is SectorScreen:
		var sc := cur as SectorScreen
		# the fight log's LOG button at the band's right end (`FightLog`)
		out.append_array(FightLog.rects(sc))
		var d := sc._events
		if d != null and is_instance_valid(d):
			out.append_array(d.drawn_rects())
		if sc._hand != null and sc._hand.is_visible_in_tree():
			out.append(sc._hand.get_global_rect())
		var v := sc._view
		if v != null:
			var ship := v.ship_view()
			if ship != null and ship.is_visible_in_tree():
				out.append(ship.get_global_transform() * ship.ship_rect())
			if sc._self_plate != null and sc._self_plate.is_visible_in_tree():
				out.append(sc._self_plate.get_global_rect())
			for i in 12:
				var sl := v.slot(i)
				if sl == null or not sl.is_visible_in_tree():
					continue
				out.append(sl.get_global_transform() * sl.ink_rect())
				for r: Rect2 in [sl.intent_rect_global(), sl.readout_rect_global()]:
					if r.size != Vector2.ZERO:
						out.append(r)
			var subj := LocalSubject.of(v)
			if subj != null:
				out.append_array(subj.drawn_rects())
	return out


## The boxes of what is drawn in `c`: its labels, buttons and panels, not the
## containers and spacers that only hold them apart.
static func collect_inked_rects(c: Control, out: Array) -> void:
	for ch in c.get_children():
		var k := ch as Control
		if k == null or not k.is_visible_in_tree() or k.size.x <= 0.0:
			continue
		if k is Label or k is BaseButton or k is Panel or k is TextureRect or k is PanelContainer:
			out.append(k.get_global_rect())
		elif k is Container:
			collect_inked_rects(k, out)
		elif k.get_child_count() > 0:
			collect_inked_rects(k, out)
		elif k.get_class() != "Control" or k.get_script() != null:
			# something that draws itself
			out.append(k.get_global_rect())


func _fade(on: bool) -> void:
	if on == _want:
		return
	_want = on
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if not Router.animating() or not is_inside_tree():
		modulate.a = 1.0 if on else 0.0
		visible = on
		return
	visible = true
	_tw = create_tween()
	_tw.tween_property(self, "modulate:a", 1.0 if on else 0.0, FADE_S)
	if not on:
		_tw.tween_callback(func() -> void: visible = false)


## The rect it covers, global; empty while it is not up.
func rect() -> Rect2:
	return Rect2(position, size) if visible and modulate.a > 0.0 else Rect2()
