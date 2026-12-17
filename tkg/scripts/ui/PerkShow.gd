class_name PerkShow
extends Control

## THE HULL PERKS, SAID WHEN THEY FIRE (Jon, Dec 16, round 2 of a mock behind `-- perkshow=1`): when a perk acts, the
## game's own pop text names it and fades in about a second. Hold Fire's energy off the energy box; Meltdown and a
## Cut into a full hold are said by the fight screen's own pops (`SectorScreen`). Hoard says nothing: HOARD +N in the
## top bar shows it (`HoardHud`). No icons, nothing that stays. Why: docs/why/FeelTakes.md#perk-show

## The take: say it when it fires.
const SAY := 1

var cb: Combat = null
var energy: Control = null

var _fx: CombatFx
## Hold Fire's +2 waiting to be said, and the turn it came with: the fight logs a turn before the screen has played
## the enemy's, so it is said when the energy box shows it.
var _hf_wait := 0
var _hf_turn := -1


static func attach(on: Control, c: Combat, e: Control) -> PerkShow:
	var p := PerkShow.new()
	p.cb = c
	p.energy = e
	on.add_child(p)
	return p


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the game's own pop text, on a layer over everything (the energy box sits in the hand's band)
	_fx = CombatFx.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fx)


func _ready() -> void:
	if cb == null:
		return
	Sig.turn_started.connect(_on_turn)


func _local(p: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * p


## HOLD FIRE: a turn that opens with its +2, said off the energy box once the box shows it.
func _on_turn(turn: int) -> void:
	if cb == null or cb.held_fire <= 0 or energy == null:
		return
	_hf_wait = cb.held_fire
	_hf_turn = turn


func _say_hold_fire() -> void:
	if _hf_wait <= 0 or cb == null or cb.turn != _hf_turn:
		_hf_wait = 0
		return
	if (energy as BoxGauge).value <= Run.reactor():
		return
	var text := "+%d ENERGY  HOLD FIRE" % _hf_wait
	_hf_wait = 0
	_fx.pop(_kept_on(HitText.above(UiRect.of(energy.get_parent().get_parent() as Control)), text), text,
		HitText.colour(&"gain"))


## `at` (global) moved in so all of `text`, centred on it, stays on screen; in this overlay's px.
func _kept_on(at: Vector2, text: String) -> Vector2:
	var p := _local(at)
	var half := HitText.ink_width(text) * 0.5 + 4.0
	p.x = clampf(p.x, half, size.x - half)
	return p.round()


func _process(_delta: float) -> void:
	_say_hold_fire()
