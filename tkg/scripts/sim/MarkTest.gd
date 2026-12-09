extends Node

## One mark means "this one" (stripped-down UI C1, Jon, Nov 9): the mint outline on the card you
## point at and a deck, the ember brackets (`MarkOutline`) on your ship, an enemy and a wreck,
## nothing marked at rest; the fight's aim as on main, the armed card in its orange.
##   tools/dev/godot.sh --headless --path tkg -- sheet=MarkTest
## Why: docs/why/MarkTest.md#test-purpose

var _tree: SceneTree
var h := Harness.new()


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await _tree.process_frame


func _screen() -> SectorScreen:
	return Router.current as SectorScreen


func _run() -> void:
	_tree = get_tree()
	await _frames(2)
	_theme()
	await _fight()
	h.verdict("marktest")
	_tree.quit(h.code())


## THE ONE COLOUR, on every hover box the theme and the widgets build.
func _theme() -> void:
	print("\n--- the theme")
	_ok("MARK is its own colour, none of the palette's", not [UITheme.ICE, UITheme.HOT, UITheme.FLARE,
		UITheme.GOOD, UITheme.TRACTOR, UITheme.CHILL, UITheme.EMBER].has(UITheme.MARK))
	_ok("the outline is 2 px", UITheme.MARK_PX == 2)
	var t := UITheme.build()
	var hover := t.get_stylebox("hover", "Button") as StyleBoxFlat
	_ok("a button's hover box is the outline: MARK, %d px" % UITheme.MARK_PX,
		hover != null and hover.border_color == UITheme.MARK and hover.border_width_top == UITheme.MARK_PX)
	_ok("and its text stays its resting colour, not FLARE",
		t.get_color("font_hover_color", "Button") == t.get_color("font_color", "Button"))
	var normal := t.get_stylebox("normal", "Button")
	_ok("a hovered button is the size it was at rest",
		hover.get_minimum_size() == normal.get_minimum_size())
	var commit := Widgets.commit(Button.new())
	var ch := commit.get_theme_stylebox("hover") as StyleBoxFlat
	_ok("a commit plate's hover is the same outline", ch != null and ch.border_color == UITheme.MARK
		and ch.border_width_left == UITheme.MARK_PX)
	var ob := UITheme.outline_boxes()
	_ok("a quiet button's hover is the same outline", (ob.hover as StyleBoxFlat).border_color == UITheme.MARK)
	var m := MarkOutline.new()
	var mat := m.material as ShaderMaterial
	_ok("a picture's mark is the fight's brackets in FLARE (Jon's pick, Nov 9), the picture untouched",
		mat != null and mat.get_shader_parameter("col") == UITheme.FLARE and m.get_child_count() == 0)
	m.free()
	_ok("the cutaway's hull outline is that outline", CutawayView.Outline.new() is MarkOutline)
	var st := StationScreen.new()
	var cell := st._deck_cell(&"services", "SHIPYARD", "repairs")
	var dh := cell.get_theme_stylebox("hover") as StyleBoxFlat
	_ok("a deck cell's hover is the outline and nothing at rest", dh != null and dh.border_color == UITheme.MARK
		and dh.border_width_top == UITheme.MARK_PX and cell.get_theme_stylebox("normal") is StyleBoxEmpty)
	cell.free()
	st.free()


## THE FIGHT: nothing at rest, the card and its target outlined while aimed, the line up, all
## gone on release; then the wreck under the pointer.
func _fight() -> void:
	print("\n--- a fight")
	Router.animate_in_harness = true
	h.seed_run(4242)
	Run.start_new_run(&"korvan", int(HullData.Weight.MEDIUM))
	for n: MapGen.MapNode in Run.map:
		if n.index > 0 and n.type == MapGen.NodeType.SYSTEM and not n.cleared \
				and n.region != MapGen.Region.FAUNA:
			Run.at = n.index
			break
	Run.map[Run.at].visited = true
	SectorScreen._approached_at = Run.at
	Router.show_local()
	await _frames(120)
	var sc := _screen()
	if not _ok("LOCAL is up with your ship", sc != null and sc._ship_outline != null):
		return
	_ok("your ship's hover outline is the one outline, off at rest",
		sc._ship_outline is MarkOutline and not sc._ship_outline.visible)
	Router.start_combat(DB.enemies[&"cutter"], [], false, true)
	for i in 600:
		await _tree.process_frame
		sc = _screen()
		if sc != null and sc.fighting() and not sc._hold and not sc._opening and i > 90 \
				and sc._hand._views.size() > 0:
			break
	await _frames(60)
	sc = _screen()
	var v := sc._view if sc != null else null
	if not _ok("a fight is up with a hand", sc != null and v != null and sc.combat != null and sc._hand._views.size() > 0):
		return
	var slot := v.slot(0)
	_ok("the enemy has the outline, off at rest, and no brackets", slot != null and slot.mark != null
		and not slot.mark.visible and slot.mark.art == slot.art and not slot._hot)
	_ok("your hull in the fight has no outline, no brackets", v._ship_slot.mark == null and not v._ship_slot._hot)
	var rest_marked := 0
	for cv: CardView in sc._hand._views:
		if cv.marked:
			rest_marked += 1
	_ok("no card is outlined at rest", rest_marked == 0)
	_ok("no aim line at rest", sc._aim_line == null or not sc._aim_line.visible)

	# pointed at: the card lifts and is outlined, in its own colours
	var card: CardView = null
	for cv: CardView in sc._hand._views:
		if sc.combat.can_play(cv.card) and cv.card.damage > 0:
			card = cv
			break
	if not _ok("a playable attack card to point at", card != null):
		return
	var tint0: Color = card._tint
	card._on_hover_in()
	# the lift is a 0.12 s tween on the frame clock: wait for it, with room, rather than count
	# frames (on a loaded machine twelve headless frames were under 0.12 s)
	for i in 240:
		await _tree.process_frame
		if is_equal_approx(card.position.y, card._base_y - 8.0):
			break
	_ok("pointed at, the card is outlined and lifted 8 px (%.1f of %.1f)" % [card.position.y, card._base_y - 8.0],
		card.marked and is_equal_approx(card.position.y, card._base_y - 8.0))
	_ok("its glyph tint is its manufacturer's, not FLARE", card._tint == tint0 and card._tint != UITheme.FLARE)
	card._on_hover_out()
	await _frames(12)
	_ok("pointed away, the outline goes", not card.marked)

	# aimed at the enemy: card, line and target
	var from := card.get_global_rect().get_center()
	sc._on_card_grabbed(card, from)
	var to := slot.get_global_transform() * slot.ink_rect().get_center()
	# (the first move decides the gesture, the second arms it, the third is tracked)
	for p in [from + Vector2(0, -6), to, to]:
		var mm := InputEventMouseMotion.new()
		mm.position = p
		sc._input(mm)
	await _frames(3)
	_ok("aimed, the card is armed and framed in the aim's orange (Jon, Nov 9)", sc._aim_view == card and card.armed
		and card.marked)
	_ok("the target wears the brackets as on main, not the outline; your hull neither",
		slot._hot and not slot.mark.visible and not v._ship_slot._hot)
	_ok("the wavy line is up, the old one (its lock and waves)", sc._aim_line != null and sc._aim_line.visible
		and sc._aim_line is AimLine and AimLine.LOCK_R == 8.0 and AimLine.WAVE_F.size() == 2)
	await _tree.create_timer(0.3).timeout
	# the lifted card draws whole (Jon, Nov 9: its top was clipped by the hand panel)
	var cr := card.get_global_rect()
	var clipped := ""
	var anc: Node = card.get_parent()
	while anc != null:
		var ac := anc as Control
		if ac != null and ac.clip_contents and not ac.get_global_rect().grow(0.5).encloses(cr):
			clipped = ac.name if ac.name != "" else str(ac)
		anc = anc.get_parent()
	_ok("the armed card and its frame lie whole in the picture, clipped by nothing (%s)" % str(cr),
		clipped == "" and Rect2(Vector2.ZERO, Vector2(960, 540)).encloses(cr) and cr.position.y < sc._hand_holder.get_global_rect().position.y)
	var dim := 0
	for cv: CardView in sc._hand._views:
		if not sc.combat.can_play(cv.card) and not is_equal_approx(cv.modulate.a, UITheme.DIM):
			dim += 1
	_ok("a card you cannot pay for sits at DIM (%.2f)" % UITheme.DIM, dim == 0)
	# aimed at nothing: the target's outline goes, the card stays armed
	var mm2 := InputEventMouseMotion.new()
	mm2.position = Vector2(480.0, 120.0)
	sc._input(mm2)
	await _frames(2)
	_ok("aimed at empty space, nothing on the board is lit", not slot._hot and not v._ship_slot._hot
		and not slot.mark.visible and card.marked)
	# let go there: everything goes
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = false
	mb.position = Vector2(480.0, 120.0)
	sc._input(mb)
	await _frames(3)
	_ok("let go over nothing: the card is back, no outline, no line, the card still in hand",
		sc._aim_view == null and not card.armed and not card.marked and not sc._aim_line.visible
		and sc.combat.hand.has(card.card) and not slot._hot)

	# C2: out of moves, END TURN alone lights; nothing else on screen changes
	await _only_move(sc, v)
	# the wreck: outlined under the pointer once it can be opened
	await _wreck(sc, v)


## END TURN, THE ONLY MOVE (C2; the dim gone, Jon, Dec 8): with nothing playable on your turn
## END TURN alone changes, in look A (SOLID, the ember plate) or B (LIT, the cue's breathing
## mark round it); no glass over the screen, nothing moves; a move coming back puts it back.
func _only_move(sc: SectorScreen, v: EncounterView) -> void:
	print("\n--- END TURN, the only move")
	var boxes_before: Array[Rect2] = _boxes(sc, v)
	_rails(sc)
	_ok("with a card to play, END TURN is plain", not sc.end_lit() and _end_button(sc).cue == 0.0)
	# out of energy: lit exactly when no card in the hand is free
	var energy0 := sc.combat.energy
	sc.combat.energy = 0
	Sig.player_combat_state_changed.emit()
	await _frames(30)
	var free := 0
	for c: CardData in sc.combat.hand:
		if sc.combat.can_play(c):
			free += 1
	_ok("out of energy with %d free card(s) in hand: lit %s" % [free, str(sc.end_lit())], sc.end_lit() == (free == 0))
	# an empty hand: END TURN is the one move. Every node there was before it lit, to find a glass.
	var hand0: Array = sc.combat.hand.duplicate()
	sc.combat.hand.clear()
	Sig.hand_changed.emit()
	await _frames(3)
	var before := _all_nodes()
	var mods := _shades(sc)
	await _tree.create_timer(0.6).timeout
	var b := _end_button(sc)
	var nb := b.get_theme_stylebox("normal") as StyleBoxFlat
	_ok("A (SOLID, the game's): END TURN on the ember plate with dark text, no mark round it",
		sc.end_lit() and SectorScreen.end_look == SectorScreen.EndLook.SOLID and nb != null and nb.bg_color == UITheme.EMBER
		and b.get_theme_color("font_color") == UITheme.VOID and b.cue == 0.0 and not b.disabled)
	await _legible(sc, "A")
	var added := _all_nodes().filter(func(n: Node) -> bool: return not before.has(n))
	_ok("no glass: not one node added while it lit (%d)" % added.size(), added.is_empty())
	_ok("nothing else on screen changed shade (the screen, the hand's panel, the board)", _shades(sc) == mods)
	_ok("nothing clickable moved", _boxes(sc, v) == boxes_before)
	sc._playing = true
	await _frames(3)
	_ok("while the turn plays out, END TURN is plain", not sc.end_lit() and _end_button(sc).get_theme_color("font_color") != UITheme.VOID)
	# B (LIT): the switch flipped, the same moment again
	SectorScreen.end_look = SectorScreen.EndLook.LIT
	sc._playing = false
	# (a breath is 1.8 s on the clock, however many frames that is headless)
	var cues: Array[float] = []
	var t_end := Time.get_ticks_msec() + 2200
	while Time.get_ticks_msec() < t_end:
		await _tree.process_frame
		cues.append(b.cue)
	var top := cues.find(cues.max())
	var after: Array[float] = cues.slice(top)
	var nb2 := b.get_theme_stylebox("normal") as StyleBoxFlat
	_ok("B (LIT): the plate and the words are the resting ones (%s)" % (nb2.bg_color if nb2 != null else "none"),
		sc.end_lit() and nb2 != null and nb2.bg_color != UITheme.EMBER and b.get_theme_color("font_color") != UITheme.VOID)
	_ok("B: the mark breathes, from dark up to full and back down (first %.2f, top %.2f, lowest after %.2f)" % [cues[0], cues.max(), after.min()],
		cues[0] < 0.1 and cues.max() > 0.95 and after.min() < 0.2)
	var ring := b.get_global_rect().grow(float(UITheme.MARK_PX))
	var clear := sc._hand_wrap.get_global_rect().encloses(ring)
	for o: Control in [sc._flee_button, sc._hail_button, sc._draw_pile, sc._discard_pile]:
		clear = clear and not ring.intersects(o.get_global_rect())
	_ok("B: the mark, %d px round END TURN, stays in the hand's panel and off its neighbours (%s)" % [UITheme.MARK_PX, ring], clear)
	await _legible(sc, "B")
	_ok("B: nothing clickable moved", _boxes(sc, v) == boxes_before)
	SectorScreen.end_look = SectorScreen.EndLook.SOLID
	# the hand and the energy back: a move again
	sc.combat.hand.assign(hand0)
	sc.combat.energy = energy0
	Sig.hand_changed.emit()
	Sig.player_combat_state_changed.emit()
	await _tree.create_timer(0.6).timeout
	var nb3 := b.get_theme_stylebox("normal") as StyleBoxFlat
	_ok("a move comes back: END TURN is plain again, no mark", not sc.end_lit() and b.cue == 0.0
		and nb3 != null and nb3.bg_color != UITheme.EMBER and b.get_theme_color("font_color") != UITheme.VOID)
	_ok("and still nothing moved", _boxes(sc, v) == boxes_before)


## END TURN's one, two and three lines (the longest costs) in look `tag`: the button stays its
## 68x32, its words need no more than that, and the ink stands off the plate (4.5:1 or more).
func _legible(sc: SectorScreen, tag: String) -> void:
	var b := _end_button(sc)
	var keep: Array[Combat.EndCost] = b.costs.duplicate()
	var size0 := b.size
	var bad: Array[String] = []
	var sets: Array = [[], [Combat.EndCost.new("a", 12, 0)], [Combat.EndCost.new("a", 12, 0), Combat.EndCost.new("b", 0, 10)]]
	for rows: Array in sets:
		var typed: Array[Combat.EndCost] = []
		typed.assign(rows)
		sc.set_end_words(typed)
		await _frames(2)
		var need := b.get_minimum_size()
		if not b.size.is_equal_approx(Vector2(68, 32)) or need.x > b.size.x + 0.5 or need.y > b.size.y + 0.5:
			bad.append("%d line(s) need %s in %s" % [b.text.count("\n") + 1, need, b.size])
	var plate := (b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	var ratio := _contrast(b.get_theme_color("font_color"), plate)
	var typed0: Array[Combat.EndCost] = []
	typed0.assign(keep)
	sc.set_end_words(typed0)
	_ok("%s: END TURN's one to three lines fit its 68x32 and read %.1f:1 on its plate (%s)" % [tag, ratio, "; ".join(bad) if not bad.is_empty() else "fit"],
		bad.is_empty() and size0.is_equal_approx(Vector2(68, 32)) and ratio >= 4.5)


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a) + 0.05
	var lb := _lum(b) + 0.05
	return maxf(la, lb) / minf(la, lb)


static func _lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


func _all_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [_tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		stack.append_array(n.get_children())
	return out


## The shades a dim would change: the screen's (the HUD is in it), the hand's panel's, the board's.
func _shades(sc: SectorScreen) -> Array[Color]:
	var out: Array[Color] = []
	for c: CanvasItem in [sc, sc._hand_wrap, sc._view]:
		out.append(c.modulate)
		out.append(c.self_modulate)
	return out


func _end_button(sc: SectorScreen) -> Button:
	return sc._end_button


## THE RAILS (Jon, Nov 28, 2): END TURN twice FLEE's height, HAIL as FLEE, the two piles the
## same size and level; every piece inside the hand's panel and none over another.
func _rails(sc: SectorScreen) -> void:
	var e := sc._end_button.get_global_rect()
	var f := sc._flee_button.get_global_rect()
	var hl := sc._hail_button.get_global_rect()
	var dr := sc._draw_pile.get_global_rect()
	var di := sc._discard_pile.get_global_rect()
	_ok("END TURN is twice FLEE's height, HAIL is FLEE's (%.0f, %.0f, %.0f)" % [e.size.y, f.size.y, hl.size.y],
		is_equal_approx(e.size.y, 2.0 * f.size.y) and is_equal_approx(f.size.y, hl.size.y))
	_ok("the draw and discard piles are the same size and level (%s, %s)" % [dr, di],
		dr.size.is_equal_approx(di.size) and is_equal_approx(dr.position.y, di.position.y))
	var panel := sc._hand_wrap.get_global_rect()
	var parts: Array[Rect2] = [e, f, hl, dr, di]
	var fits := true
	for i in parts.size():
		fits = fits and panel.encloses(parts[i])
		for j in range(i + 1, parts.size()):
			fits = fits and not parts[i].intersects(parts[j])
	_ok("all five inside the hand's panel, which kept the drawer's height, none over another (panel %s)" % panel,
		fits and panel.size.y <= SectorScreen.DRAWER_H + 0.5)


## The fixed clickable things on the fight screen: the three buttons, the piles, your hull.
func _boxes(sc: SectorScreen, v: EncounterView) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b: Control in [sc._end_button, sc._flee_button, sc._hail_button, sc._draw_pile, sc._discard_pile, v._ship_slot]:
		out.append(b.get_global_rect())
	return out


func _wreck(sc: SectorScreen, v: EncounterView) -> void:
	print("
--- a wreck")
	var slot := v.slot(0)
	sc.combat.damage_enemy(9999, 1, "test")
	# a win lowers the band and lands on LOCAL by itself, the wreck where the ship was
	var seen_dead_unmarked := true
	for i in 1800:
		await _tree.process_frame
		sc = _screen()
		if sc == null:
			continue
		if is_instance_valid(slot) and slot._dead and slot.mark.visible:
			seen_dead_unmarked = false
		if sc.settled_local() and sc._view.slot(0) != null and sc._view.slot(0)._dead 				and sc._view.slot(0).opened.is_valid() and sc._view.slot(0).modulate.a > 0.99:
			break
	await _frames(30)
	sc = _screen()
	var w := sc._view.slot(0) if sc != null else null
	if not _ok("the fight is won and LOCAL is up with an openable wreck", w != null and w._dead and w.opened.is_valid()):
		return
	_ok("the dead ship wore no outline on the way down", seen_dead_unmarked)
	_ok("the wreck is not outlined at rest", not w.mark.visible)
	var on := InputEventMouseMotion.new()
	on.position = w.ink_rect().get_center()
	w._gui_input(on)
	await _frames(2)
	_ok("pointed at its hull, the wreck wears the outline", w.mark.visible)
	var off := InputEventMouseMotion.new()
	off.position = Vector2(-50.0, -50.0)
	w._gui_input(off)
	await _frames(2)
	_ok("pointed off it, the outline goes", not w.mark.visible)
	w._gui_input(on)
	await _frames(1)
	w.mouse_exited.emit()
	await _frames(1)
	_ok("and leaving the slot takes it off too", not w.mark.visible)
