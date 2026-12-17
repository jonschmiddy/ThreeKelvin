class_name HoardHud
extends HBoxContainer

## A Dec 16 mock (`-- hoardhud=1..5`, Jon: "show Hoard next to the HULL bar"): the Block an Orvaken hull's next fight
## starts with, beside the hull in the top bar, in one of five takes. Never the scrap. Why: docs/why/FeelTakes.md#hoard-hud

## The one in the bar, for the words a spend says (`PerkShow`); null when there is none.
static var live: HoardHud = null

## One Block ticking off, s, and how long the cell it leaves stays lit.
const TICK_S := 0.22
const FLASH_S := 0.4
## The fight's Block chip's ink (`SectorScreen`'s `StatusChip.make(&"block", ...)`).
const CHIP := Color("#3a4a6e")
## At 0 Block the readout stays, this faint.
const DIM_A := 0.45
## Take 1's cell width: as tall as HEAT's, narrower.
const SMALL_W := 4.0
const TIP := "HOARD: %d BLOCK WHEN A FIGHT STARTS. 1 PER %d SCRAP, UP TO %d."

## 1 a meter like HEAT, 2 cells on the end of the hull's, 3 the fight's Block chip, 4 "HOARD +3 BLOCK", 5 "HOARD +3".
var take := 1
var _rule: Control = null
var _cells: Cells = null
var _num: Label = null
var _chip: StatusChip = null
var _shown := -1
var _target := 0
var _step := 0.0
var _pulse := 0.0


## Next fight's Block from the scrap aboard, as `Combat._hoard` gives it.
static func next_block() -> int:
	return mini(Combat.HOARD_MAX, Run.scrap_total() / Combat.HOARD_PER)


## Where a spend's words start, global: under the readout, so they rise to it; INF when it is not up.
static func words_at() -> Vector2:
	if live == null or not is_instance_valid(live) or not live.is_visible_in_tree():
		return Vector2.INF
	var r := live.get_global_rect()
	return Vector2(r.get_center().x, r.end.y + HitText.CAP + HitText.RISE + 4.0)


## Into the HUD's row after the hull's figure (1 and 3, behind `rule`), or on the end of the hull's cells (2).
func add_to(row: HBoxContainer, hull: BoxGauge, rule: Control) -> void:
	_rule = rule
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_constant_override("separation", HudBar.STAT_GAP if take == 1 or take >= 4 else 0)
	if take == 2:
		# one box with the hull's cells, two pixels on, so these read as more of that bar
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 2)
		row.add_child(pair)
		row.move_child(pair, hull.get_index())
		hull.reparent(pair, false)
		pair.add_child(self)
	else:
		row.add_child(self)
	if take == 1 or take >= 4:
		var word := UITheme.body("HOARD", UITheme.COLD, UITheme.FS_SMALL)
		add_child(word)
	if take >= 4:
		# (Jon, Dec 16: "why not [HOARD + 3 HULL]"; it gives Block, so the words say BLOCK)
		_num = UITheme.body("", UITheme.BRACE, UITheme.FS_SMALL)
		_num.custom_minimum_size.x = UITheme.pixel_font().get_string_size(_words(Combat.HOARD_MAX),
			HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
		add_child(_num)
	if take <= 2:
		_cells = Cells.new()
		_cells.ghost = take == 2
		# (1's are narrower than HEAT's, or the bar ran out with the dev tabs up)
		_cells.wide = BoxGauge.CELL.x if take == 2 else SMALL_W
		add_child(_cells)
	if take == 1:
		_num = UITheme.body("", UITheme.COLD, UITheme.FS_SMALL)
		var f := UITheme.pixel_font()
		_num.custom_minimum_size.x = f.get_string_size("8/8", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
		add_child(_num)
	if take == 3:
		_chip = StatusChip.make(&"block", "0", CHIP, "")
		_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_chip)
		_num = _chip.find_children("*", "Label", true, false)[0] as Label
	for c in find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _enter_tree() -> void:
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null


## Shown only on a hull with Hoard; a change of scrap ticks it there one Block at a time.
func refresh() -> void:
	var on := Run.hull != null and Run.hull.has_perk(&"hoard")
	visible = on
	if _rule != null:
		_rule.visible = on
	if not on:
		return
	_target = next_block()
	var words := TIP % [_target, Combat.HOARD_PER, Combat.HOARD_MAX]
	if take == 5 and FeelTakes.hoardtip() > 0:
		words = how(Run.scrap_total(), FeelTakes.hoardtip())
	tooltip_text = Widgets.tip(words)
	if _shown < 0:
		_shown = _target
	if _shown != _target and not is_processing():
		_step = 0.0
		set_process(true)
	_paint()


## HOW THE NUMBER IS ARRIVED AT, for `scrap` in the hold (Jon, Dec 16, on 5: "Maybe when a player hovers there can be
## a tooltip describing how that number is arrived at?"), in wording 1 sum first, 2 rule first, 3 sum and next step.
static func how(scrap: int, wording: int) -> String:
	var per := Combat.HOARD_PER
	var most := Combat.HOARD_MAX
	var b := mini(most, scrap / per)
	match wording:
		1:
			return "%d SCRAP = +%d BLOCK NEXT FIGHT. 1 PER %d SCRAP, UP TO %d." % [scrap, b, per, most]
		2:
			return "1 BLOCK PER %d SCRAP IN YOUR HOLD, UP TO %d. YOU HAVE %d: +%d NEXT FIGHT." % [per, most, scrap, b]
	if b >= most:
		return "%d SCRAP: +%d BLOCK, THE MOST." % [scrap, b]
	if scrap <= 0:
		return "NO SCRAP: NO BLOCK. %d SCRAP FOR +1." % per
	return "%d SCRAP: +%d BLOCK NEXT FIGHT. %d MORE SCRAP FOR +%d." % [scrap, b, per - scrap % per, b + 1]


## 4's "+3 BLOCK" and 5's "+3".
func _words(n: int) -> String:
	return "+%d BLOCK" % n if take == 4 else "+%d" % n


## What `_shown` is now: the cells, the figure, the chip; faint at 0.
func _paint() -> void:
	modulate.a = DIM_A if _shown <= 0 else 1.0
	if _cells != null:
		_cells.lit = _shown
		_cells.queue_redraw()
	if _num != null:
		_num.text = ("%d/%d" % [_shown, Combat.HOARD_MAX]) if take == 1 else (_words(_shown) if take >= 4 else str(_shown))


func _process(dt: float) -> void:
	_step -= dt
	_pulse = maxf(0.0, _pulse - dt)
	# the chip, or 4's and 5's words, flash as a Block goes (1 and 2 flash the cell)
	var lit: Control = _chip if _chip != null else (_num if take >= 4 else null)
	if lit != null:
		lit.self_modulate = Color.WHITE.lerp(Color(2.2, 2.2, 2.2), _pulse / FLASH_S)
	if _step <= 0.0 and _shown != _target:
		_step = TICK_S
		var down := _target < _shown
		_shown += -1 if down else 1
		if down:
			_pulse = FLASH_S
			if _cells != null:
				_cells.flash(_shown)
		_paint()
	if _shown == _target and _pulse <= 0.0:
		set_process(false)


## Eight cells the size of the hull's and HEAT's: lit, Block you start with; the rest dim like HEAT's empty ones, or
## only outlined (`ghost`, take 2) so the hull's bar does not read as eighteen cells.
class Cells extends Control:
	const BODY := UITheme.BRACE
	const GHOST := Color("#2a3644")
	var lit := 0
	var ghost := false
	var _gone := -1
	var _flash := 0.0
	var wide := BoxGauge.CELL.x:
		set(v):
			wide = v
			custom_minimum_size = Vector2(Combat.HOARD_MAX * (wide + BoxGauge.GAP) - BoxGauge.GAP, BoxGauge.CELL.y)

	func _init() -> void:
		wide = BoxGauge.CELL.x
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		set_process(false)

	## The cell a Block just left lights and fades.
	func flash(i: int) -> void:
		_gone = i
		_flash = FLASH_S
		set_process(true)

	func _process(dt: float) -> void:
		_flash -= dt
		queue_redraw()
		if _flash <= 0.0:
			set_process(false)

	func _draw() -> void:
		# as `BoxGauge` sets its cells in the row: centred, one down
		var y: float = floor((size.y - BoxGauge.CELL.y) * 0.5) + 1.0
		for i in Combat.HOARD_MAX:
			var p := Vector2(i * (wide + BoxGauge.GAP), y)
			if i < lit:
				_cell(p, BODY, BODY.lerp(Color.WHITE, 0.35), CHIP)
			elif ghost:
				_outline(p)
			else:
				_cell(p, BoxGauge.CELL_BG_EMPTY, UITheme.BEVEL_LO, BoxGauge.CELL_LO_EMPTY)
			if i == _gone and _flash > 0.0:
				draw_rect(Rect2(p, Vector2(wide, BoxGauge.CELL.y)), Color(UITheme.ICE, _flash / FLASH_S), true)

	func _cell(p: Vector2, bg: Color, hi: Color, lo: Color) -> void:
		var c := Vector2(wide, BoxGauge.CELL.y)
		draw_rect(Rect2(p, c), bg, true)
		draw_rect(Rect2(p, Vector2(c.x, 1)), hi, true)
		draw_rect(Rect2(p, Vector2(1, c.y)), hi, true)
		draw_rect(Rect2(p + Vector2(0, c.y - 1), Vector2(c.x, 1)), lo, true)
		draw_rect(Rect2(p + Vector2(c.x - 1, 0), Vector2(1, c.y)), lo, true)

	func _outline(p: Vector2) -> void:
		var c := Vector2(wide, BoxGauge.CELL.y)
		draw_rect(Rect2(p, Vector2(c.x, 1)), GHOST, true)
		draw_rect(Rect2(p + Vector2(0, c.y - 1), Vector2(c.x, 1)), GHOST, true)
		draw_rect(Rect2(p, Vector2(1, c.y)), GHOST, true)
		draw_rect(Rect2(p + Vector2(c.x - 1, 0), Vector2(1, c.y)), GHOST, true)
