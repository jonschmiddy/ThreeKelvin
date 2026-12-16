class_name PerkShow
extends Control

## THE HULL PERKS, SAID WHEN THEY FIRE (Jon, Dec 16, round 2 of a mock behind `-- perkshow=1`): when a perk acts, the
## game's own pop text names it and fades in about a second. Hold Fire's energy off the energy box, Hoard's Block on
## your shield, a scrap spend's lost Block where the scrap went (round 3: Hoard said in plain words). Meltdown and a Cut into a full hold are said by the
## fight screen's own pops (`SectorScreen`). No icons, nothing that stays. Why: docs/why/FeelTakes.md#perk-show

## The take: say it when it fires.
const SAY := 1
## How long Hoard waits for the fight screen to settle before it is said, at most, s.
const SETTLE_S := 2.0

var cb: Combat = null
var energy: Control = null
var chips: Control = null
var view: EncounterView = null
## The screen whose own pops stack with these over your ship (a fight), else null (the refit view).
var screen: SectorScreen = null
## Where the last patch was pressed, global px (the refit view sets it).
var spent_at := Vector2.INF

var _fx: CombatFx
var _scrap_was := -1
var _hoard_said := false
## Hold Fire's +2 waiting to be said, and the turn it came with: the fight logs a turn before the screen has played
## the enemy's, so it is said when the energy box shows it.
var _hf_wait := 0
var _hf_turn := -1


static func attach(on: Control, c: Combat, e: Control, ch: Control, v: EncounterView) -> PerkShow:
	var p := PerkShow.new()
	p.cb = c
	p.energy = e
	p.chips = ch
	p.view = v
	p.screen = on as SectorScreen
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
	_scrap_was = Run.scrap_total()
	if cb == null:
		return
	Sig.turn_started.connect(_on_turn)
	if _has(&"hoard"):
		_say_hoard.call_deferred()


static func _has(perk: StringName) -> bool:
	return Run.hull != null and Run.hull.has_perk(perk)


## Next fight's Hoard for `scrap` aboard.
static func hoard_of(scrap: int) -> int:
	return mini(Combat.HOARD_MAX, scrap / Combat.HOARD_PER)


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


## HOARD: the Block the fight opened with, said on your shield once the screen has settled.
func _say_hoard() -> void:
	# until the chip has stood still a few frames: said while the screen still slid in, it landed on the hand's band
	var waited := 0.0
	var still := 0
	var was := Vector2.INF
	while waited < SETTLE_S and still < 6:
		await get_tree().process_frame
		waited += get_process_delta_time()
		var ok := chips != null and chips.get_child_count() > 0 and chips.is_visible_in_tree()
		var at := (chips.get_child(0) as Control).global_position if ok else Vector2.INF
		still = still + 1 if ok and at == was else 0
		was = at
	if _hoard_said or cb == null or cb.turn > 1 or cb.block <= 0 or not is_inside_tree():
		return
	_hoard_said = true
	var n := mini(cb.block, hoard_of(Run.scrap_total()))
	var at: Vector2
	var text := "+%d BLOCK FROM SCRAP" % n
	if chips != null and chips.get_child_count() > 0:
		# beside the chip, rising level with it: above it the words covered your hull bar and name
		var r := UiRect.of(chips.get_child(0) as Control)
		at = Vector2(r.end.x + 8.0 + HitText.ink_width(text) * 0.5, r.get_center().y + (HitText.CAP + HitText.RISE) * 0.5)
	else:
		at = HitText.above(UiRect.of(view.ship_view()))
	_fx.pop(_kept_on(at, text), text, HitText.colour(&"block"))


## A spend that lowers next fight's Hoard: the Block it costs, said where the scrap went (over your ship in a fight, on
## the patch in the refit view), in the Block colour, which stands out on a rusty hull as the scrap colour did not.
func _process(_delta: float) -> void:
	_say_hold_fire()
	var s := Run.scrap_total()
	if s < _scrap_was and _has(&"hoard") and hoard_of(s) < hoard_of(_scrap_was):
		var text := "-%d BLOCK NEXT FIGHT" % (hoard_of(_scrap_was) - hoard_of(s))
		# with the Hoard readout up (`-- hoardhud`), they rise to it. Why: docs/why/FeelTakes.md#hoard-hud
		if HoardHud.words_at() != Vector2.INF:
			_fx.pop(_kept_on(HoardHud.words_at(), text), text, HitText.colour(&"block"))
		elif screen != null:
			screen.perk_pop(text, HitText.colour(&"block"))
		elif spent_at != Vector2.INF:
			_fx.pop(_kept_on(spent_at + Vector2(0, -12), text), text, HitText.colour(&"block"))
	_scrap_was = s
