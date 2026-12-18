class_name MiniShell
extends RefCounted

## Everything round a science mini game on the desk's glass (150 x 140, an art pixel each): the
## game's canvas, the whole glass (A, Nov 20); its sounds; and after the end the pull over the game
## (`MiniLadder`, Nov 28): the grade the score earned under the place's ceiling, then the material.
## The game never shows a tier; this does (`ScienceHaul.tier_under`).
## Why: docs/why/MiniGame.md#the-shell

## Said once the game ends, with the tier its score and depth earned.
signal scored(tier: int)

const GW := 150
const GH := 140
## THE ONE BORDER COLOUR (Jon, Nov 19): the terminal's panel, under any room a game leaves.
const BORDER := MiniPix.PANEL
## The card's word after a give-up the game did not name.
const GAVE_UP := "GAVE UP"
## Each game's sounds (the phone page's sfx.json, Jon's picks Nov 17 to 18): [file, offset s].
## A positive offset starts it that much later, a negative one starts that far into the file.
const SFX := {
	&"coolant": {&"turn": [&"mg_coolant_turn", 0.0], &"flow": [&"mg_coolant_flow", 0.0], &"win": [&"mg_win", 1.3]},
	&"centrifuge": {&"seat": [&"mg_centrifuge_seat", 0.0], &"spin": [&"mg_centrifuge_spin", -0.06], &"win": [&"mg_win", 0.0]},
	&"icecore": {&"place": [&"mg_icecore_place", 0.0], &"confirm": [&"mg_icecore_confirm", 0.0], &"win": [&"mg_win", 0.4]},
	&"pulsar": {&"tick": [&"mg_pulsar_tick", 0.0], &"lock": [&"mg_pulsar_lock", 0.0], &"win": [&"mg_win", 0.3]},
	&"tray": {&"slide": [&"mg_tray_slide", 0.0], &"out": [&"mg_tray_out", 0.0], &"win": [&"mg_win", 0.3]},
	&"anomaly": {&"mark": [&"mg_anomaly_mark", 0.0], &"clear": [&"mg_anomaly_clear", 0.0], &"win": [&"mg_win", 0.3]},
	&"beams": {&"turn": [&"mg_beams_turn", 0.0], &"lit": [&"mg_beams_lit", 0.0], &"win": [&"mg_win", 0.3]},
	&"spectrum": {&"tube": [&"mg_spectrum_tube", 0.0], &"match": [&"mg_spectrum_match", 0.0], &"win": [&"mg_win", 0.35]},
	&"fourkelvin": {&"bump": [&"mg_fourk_bump", 0.0], &"thrust": [&"mg_fourk_thrust", 0.0], &"win": [&"mg_win", 0.0]},
	&"torch": {&"free": [&"mg_torch_free", 0.0], &"torch": [&"mg_torch_torch", 0.0], &"win": [&"mg_win", 0.35]},
	&"leak": {&"puff": [&"mg_leak_puff", 0.0], &"seal": [&"mg_leak_seal", 0.0], &"win": [&"mg_win", 0.15]},
	&"sling": {&"hit": [&"mg_sling_hit", 0.0], &"launch": [&"mg_sling_launch", 0.0], &"win": [&"mg_win", 0.3]},
	&"tuning": {&"detent": [&"mg_tuning_detent", 0.0], &"lock": [&"mg_tuning_lock", 0.0], &"win": [&"mg_win", 0.35]},
	&"seismic": {&"scan": [&"mg_seismic_scan", 0.0], &"dig": [&"mg_seismic_dig", 0.0], &"ore": [&"mg_seismic_ore", 0.0], &"win": [&"mg_win", 0.0]},
	&"corescan": {&"fill": [&"mg_tomo_fill", 0.0], &"crack": [&"mg_tomo_crack", -0.06], &"win": [&"mg_win", 0.1]},
	&"culture": {&"drop": [&"mg_culture_drop", 0.0], &"grow": [&"mg_culture_grow", 0.0], &"win": [&"mg_win", 0.0]},
	&"dock": {&"dock": [&"mg_dock_dock", 0.0], &"puff": [&"mg_dock_puff", 0.0], &"win": [&"mg_win", 0.15]},
	# the comet pages' picks, each the same file the page played (tk-scratch/science/comet/lib/sfx)
	&"skim": {&"tick": [&"mg_pulsar_tick", 0.0], &"hit": [&"mg_fourk_bump", 0.0], &"win": [&"mg_win", 0.3]},
	&"flick": {&"grab": [&"mg_tray_slide", 0.0], &"throw": [&"mg_sling_launch", 0.0], &"knock": [&"mg_sling_hit", 0.0],
		&"bank": [&"mg_icecore_place", 0.0], &"miss": [&"mg_tomo_crack", 0.0], &"hit": [&"mg_fourk_bump", 0.0], &"win": [&"mg_win", 0.3]},
	&"geyser": {&"hum": [&"mg_torch_torch", 0.0], &"hit": [&"mg_fourk_bump", 0.0], &"win": [&"mg_win", 0.3]},
	&"touchdown": {&"hum": [&"mg_fourk_thrust", 0.0], &"brake": [&"mg_torch_torch", 0.0], &"hit": [&"mg_fourk_bump", 0.0],
		&"land": [&"mg_dock_dock", 0.0], &"puff": [&"mg_dock_puff", 0.0], &"win": [&"mg_win", 0.3]},
}
const SFX_PATH := "res://assets/audio/sfx/%s.wav"
## The pull's sounds: a rung's tick (pitched up a step a rung), the reel's, and the stow on TAKE.
## The stop plays the grade's own `mg_reward_<tier>`. Why: docs/why/MiniGame.md#the-ladder
const STOW := &"hold_stow"

var game: MiniGame
var glass: Image
var depth := 1
var t := 0.0
var tier := -1
## The place's ceiling grade (0 common .. 4 legendary); -1, the sector's (`ScienceHaul.ceiling`).
var top := -1
var score := 0.0
var detail := ""
var haul := ""
## The material's own tier (a tier with no material pays the nearest lower one), its source, whether
## it went into the hold, and the names its reel ticks past.
var haul_tier: StringName = &""
var haul_source: StringName = &""
var held := true
var reel_names: Array[String] = []
## The game's canvas on the glass.
var at := Vector2i.ZERO
## The pull has landed: the name, its grade and TAKE are in.
var revealed := false
## The END word on the card, and its kind (the game's `finish`, else GAVE UP).
var end_text := ""
var end_kind := "neutral"
var _gave_up := false
## Whether the take has paid (`set_haul`): the card waits for it.
var _paid := false
var _done_at := -1.0
## When the pull began (the card up), and the reveal it plays (`MiniReveal`: the style Jon picks).
var _lad_t0 := 0.0
var _began := false
var reveal: MiniReveal = null
var _queued: Array = []
var _dirty := true
## Where looping sounds play (the desk); none headless, where nothing sounds.
var host: Node = null
var _loops: Dictionary = {}


## The game `g`, dealt now from `r` (seeded with `sd`) at `d` and `s`, paying up to grade `ceil`
## (-1: the sector's).
func start(g: MiniGame, d: int, s: int, r: RandomNumberGenerator, sd := 0, ceil := -1) -> void:
	game = g
	game.seed = sd
	depth = clampi(d, 1, 5)
	top = ceil
	glass = Image.create(GW, GH, false, Image.FORMAT_RGBA8)
	game.finished.connect(_on_finished)
	game.mount(depth, s, r)
	# a canvas two wider than the glass (152) loses a column each side, its own frame inside it
	at = Vector2i((GW - game.px.w) / 2, maxi(0, (GH - game.px.h) / 2))
	_compose()


func playing() -> bool:
	return game != null and not game.is_done()


## Seconds `dt` on: the game, its sounds, the reward and the line. True when the glass changed.
func tick(dt: float) -> bool:
	t += dt
	game.tick(dt)
	_take_asked()
	_play_due()
	_sync_loops()
	_pull()
	if reveal != null and reveal.flash and t - _took_t >= TOOK_FLASH:
		reveal.flash = false
		_dirty = true
	# the card comes up, then the pull runs: drawn every step until it has landed
	if _done_at >= 0.0 and not (revealed and card_up()):
		_dirty = true
	if game.dirty or _dirty:
		_compose()
		return true
	return false


## The player gives up (Esc): the game scores what it had (often 0).
func give_up() -> void:
	if playing():
		_gave_up = true
		game.give_up()


## What the haul paid, for the card: the material's name, its own tier, its source and whether it
## went into the hold (the take is in). The reel ticks past `names`, the reading's own list at that
## grade (`ScienceHaul.reel`); none given, that source's materials of the grade.
func set_haul(name: String, of_tier: StringName, source: StringName = &"", in_hold := true, names: Array = []) -> void:
	haul = name
	haul_tier = of_tier
	haul_source = source
	held = in_hold
	reel_names.clear()
	for nm: Variant in names:
		reel_names.append(String(nm))
	if reel_names.is_empty():
		for row in MaterialTable.rows_of(source, of_tier):
			reel_names.append(String(row.name))
	_paid = true
	_dirty = true


## The grade this place pays up to.
func ceiling() -> int:
	return top if top >= 0 else ScienceHaul.ceiling(depth)


## Seconds into the pull (-1 before it began).
func pull_u() -> float:
	return t - _lad_t0 if _began else -1.0


## Whether the pull is running: the card is up and it has not landed. A click then skips.
func spinning() -> bool:
	return card_up() and not revealed


## Straight to the landed card (a click or Esc while it runs), its grade's sound if not yet played.
func skip() -> void:
	if not spinning():
		return
	_pull()
	_lad_t0 = t - reveal.length() - 0.001
	reveal.skip_sounds()
	_pull()
	_compose()


## The pull on the clock: the reveal begins as the card comes up, plays its sounds, and lands.
func _pull() -> void:
	if not card_up():
		return
	if not _began:
		_began = true
		_lad_t0 = t
		reveal = MiniReveal.make()
		reveal.begin(card_tier(), {name = haul, source = haul_source, held = held, names = reel_names},
			ceiling(), {status = end_text, kind = end_kind, depth = depth})
	var u := pull_u()
	reveal.sounds(u)
	if not revealed and u >= reveal.length():
		revealed = true
		_dirty = true


## TAKE: the plain stow (the material is already in the hold).
func take_sound() -> void:
	Audio.play(STOW, 0.04)


## Whether the result card is up: 0.6 s after the end, once the haul is paid. While it is, a
## click anywhere on the glass, or Esc, leaves (A).
func card_up() -> bool:
	return _done_at >= 0.0 and _paid and t >= _done_at + MiniKit.CARD_DELAY


## The pointer at glass point `gf` (fractional glass pixels).
func press(gf: Vector2) -> void:
	var g := Vector2i(gf.floor())
	if playing():
		game.pf = gf - Vector2(at)
		game.glass_down(g - at)
		_take_asked()


func motion(gf: Vector2) -> void:
	if playing():
		game.pf = gf - Vector2(at)
		game.move(Vector2i(gf.floor()) - at)


func release(gf: Vector2) -> void:
	if playing():
		game.pf = gf - Vector2(at)
		game.up(Vector2i(gf.floor()) - at)
		_take_asked()


## The right button at glass point `gf`, pressed or let go.
func press_alt(gf: Vector2, pressed: bool) -> void:
	if playing():
		game.pf = gf - Vector2(at)
		game.glass_alt(Vector2i(gf.floor()) - at, pressed)
		_take_asked()


func key(k: StringName, pressed: bool) -> void:
	if playing():
		game.key(k, pressed)
		_take_asked()


func wheel(dir: int) -> void:
	if playing():
		game.wheel(dir)
		_take_asked()


## Every looping sound off (the game ended, or the desk is left).
func stop_sounds() -> void:
	for p: AudioStreamPlayer in _loops.values():
		p.stop()
		p.queue_free()
	_loops.clear()


## The game's looping sounds as it wants them now (Four Kelvin's thrust, the torch's flame).
func _sync_loops() -> void:
	if host == null:
		return
	var want: Dictionary = game.loops if playing() else {}
	for name: StringName in _loops.keys():
		if not want.has(name):
			(_loops[name] as AudioStreamPlayer).stop()
			(_loops[name] as AudioStreamPlayer).queue_free()
			_loops.erase(name)
	for name: StringName in want:
		if _loops.has(name):
			continue
		var row: Array = (SFX.get(game.id(), {}) as Dictionary).get(name, [])
		if row.is_empty():
			continue
		var w := (load(SFX_PATH % row[0]) as AudioStreamWAV).duplicate() as AudioStreamWAV
		Audio.loop_whole(w)
		var p := AudioStreamPlayer.new()
		p.stream = w
		p.bus = &"SFX"
		host.add_child(p)
		p.play()
		_loops[name] = p


func _take_asked() -> void:
	for name: StringName in game.asked:
		_sound(name)
	game.asked.clear()


func _on_finished(sc: float, d: String) -> void:
	# the sounds the last move asked for (the win among them) are timed first
	_take_asked()
	score = sc
	detail = d
	end_text = game.end_text
	end_kind = game.end_kind
	if _gave_up:
		# a give-up says so; every game names its own end (`say_end`, held by MiniGameTest)
		end_text = GAVE_UP
		end_kind = "neutral"
	tier = ScienceHaul.tier_under(sc, ceiling())
	_done_at = t
	_dirty = true
	scored.emit(tier)


func _sound(name: StringName) -> void:
	var row: Array = (SFX.get(game.id(), {}) as Dictionary).get(name, [])
	if row.is_empty():
		return
	var off := float(row[1])
	_queued.append([t + maxf(0.0, off), StringName(row[0]), maxf(0.0, -off)])
	_play_due()


func _play_due() -> void:
	var keep: Array = []
	for q: Array in _queued:
		if float(q[0]) <= t:
			Audio.play(q[1], 0.0, 30, 0.0, 1.0, float(q[2]))
		else:
			keep.append(q)
	_queued = keep


## The glass: the game's canvas, the whole of it; after the end, the result card over it.
func _compose() -> void:
	glass.fill(BORDER)
	var src := Rect2i(Vector2i(maxi(0, -at.x), maxi(0, -at.y)), game.px.img.get_size())
	src.size -= src.position
	glass.blit_rect(game.px.img, src, at + src.position)
	game.dirty = false
	_dirty = false
	if card_up() and reveal != null:
		reveal.paint(MiniPix.new(GW, GH, glass), pull_u())


## The pull's state as `MiniLadder.draw` reads it (a test compares the glass with it).
func pull_state() -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	out.assign({status = end_text, kind = end_kind, top = ceiling(), depth = depth, tier = card_tier(),
		source = haul_source, haul = haul, held = held, names = reel_names})
	return out


## Whether glass point `gf` is on TAKE once the pull has landed (Jon, Nov 29: TAKE is a real
## button; a click anywhere else does nothing).
func leave_hit(gf: Vector2) -> bool:
	return not playing() and card_up() and revealed and reveal != null \
		and reveal.take_box().has_point(Vector2i(gf.floor()))


## TAKE let go (a click, Enter or Esc): it stays down, and the haul's name flashes once, while the
## screen goes. Why: docs/why/DeskScene.md#take-leaves-at-once
func took() -> void:
	_took_t = t
	_take_down = false
	if reveal != null:
		reveal.take_look = MiniKit.TAKE_DOWN
		reveal.flash = true
		_dirty = true


## Whether TAKE has been let go (`took`).
func taken() -> bool:
	return _took_t >= 0.0


## TAKE under the pointer at `gf`: its hover look while the pointer is on it (kept pressed while held).
func take_hover(gf: Vector2) -> void:
	if reveal == null or not revealed or taken():
		return
	var look := "active-hover" if leave_hit(gf) else "active"
	if _take_down:
		look = MiniKit.TAKE_DOWN if leave_hit(gf) else "active"
	if reveal.take_look != look:
		reveal.take_look = look
		_dirty = true


## The press on TAKE: true when it went down on it.
func take_down(gf: Vector2) -> bool:
	if taken():
		return false
	_take_down = leave_hit(gf)
	if _take_down:
		reveal.take_look = MiniKit.TAKE_DOWN
		_dirty = true
	return _take_down


## The release: true when it was pressed on TAKE and let go on it, which takes the haul.
func take_up(gf: Vector2) -> bool:
	if taken():
		return false
	var hit := _take_down and leave_hit(gf)
	_take_down = false
	if reveal != null:
		reveal.take_look = "active-hover" if leave_hit(gf) else "active"
		_dirty = true
	return hit


var _take_down := false
## When TAKE was let go (`t`), -1 before; the name's flash lasts TOOK_FLASH.
var _took_t := -1.0
const TOOK_FLASH := 0.12


## The card's tier: the material's own (a tier with no material pays the nearest lower one).
func card_tier() -> int:
	var key := haul_tier if haul_tier != &"" else ScienceHaul.tier_key(tier)
	return clampi(UITheme.TIER_ORDER.find(key), 0, 4)
