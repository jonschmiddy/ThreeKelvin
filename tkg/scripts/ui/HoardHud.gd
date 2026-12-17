class_name HoardHud
extends HBoxContainer

## HOARD +N, between the hull and HEAT in the top bar on a hull with Hoard: the Block its next fight starts with, never
## the scrap (Jon, Dec 16: picked "HOARD +4" of five takes). Why: docs/why/HoardHud.md#hoard-n

## The one in the bar, for the words a spend says (`PerkShow`); null when there is none.
static var live: HoardHud = null

## One Block ticking off, s, and how long the number flashes as it goes.
const TICK_S := 0.22
const FLASH_S := 0.4
## At 0 Block the readout stays, this faint.
const DIM_A := 0.45

var _rule: Control = null
var _num: Label = null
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


## The hover: how the number is arrived at, for `scrap` in the hold (Jon, Dec 16, wording 2 of three).
## Why: docs/why/HoardHud.md#the-hover
static func how(scrap: int) -> String:
	return "1 BLOCK PER %d SCRAP IN YOUR HOLD, UP TO %d. YOU HAVE %d: +%d NEXT FIGHT." % [Combat.HOARD_PER,
		Combat.HOARD_MAX, scrap, mini(Combat.HOARD_MAX, scrap / Combat.HOARD_PER)]


## Into the HUD's row after the hull's figure, behind `rule`: the word in the bar's label style, the number in steel.
func add_to(row: HBoxContainer, rule: Control) -> void:
	_rule = rule
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_constant_override("separation", HudBar.STAT_GAP)
	row.add_child(self)
	var word := UITheme.body("HOARD", UITheme.COLD, UITheme.FS_SMALL)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(word)
	# the Block colour (`HitText.colour(&"block")`), held at "+8" so HEAT does not move as it ticks
	_num = UITheme.body("", UITheme.BRACE, UITheme.FS_SMALL)
	_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_num.custom_minimum_size.x = UITheme.pixel_font().get_string_size("+%d" % Combat.HOARD_MAX,
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
	add_child(_num)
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
	tooltip_text = Widgets.tip(how(Run.scrap_total()))
	if _shown < 0:
		_shown = _target
	if _shown != _target and not is_processing():
		_step = 0.0
		set_process(true)
	_paint()


## The number as `_shown` is now; faint at 0.
func _paint() -> void:
	modulate.a = DIM_A if _shown <= 0 else 1.0
	_num.text = "+%d" % _shown


## What the readout shows now (the harness reads it).
func shown() -> int:
	return _shown


func _process(dt: float) -> void:
	_step -= dt
	_pulse = maxf(0.0, _pulse - dt)
	_num.self_modulate = Color.WHITE.lerp(Color(2.2, 2.2, 2.2), _pulse / FLASH_S)
	if _step <= 0.0 and _shown != _target:
		_step = TICK_S
		var down := _target < _shown
		_shown += -1 if down else 1
		if down:
			_pulse = FLASH_S
		_paint()
	if _shown == _target and _pulse <= 0.0:
		set_process(false)
