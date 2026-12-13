extends Node

## THE BEAT (Jon, Dec 8): END TURN pressed, your own costs at once, `SectorScreen.TURN_BEAT_S`, then
## the enemy's first shot; the same in a shared fight once the enemy's turn comes in. Hull and heat on
## screen never move before the shot that causes them lands. Why: docs/why/TurnBeatTest.md#test-overview

var h := Harness.new()
var _tree: SceneTree
## Frames since END TURN was pressed, and the frame each shot at you landed on.
var _frame := 0
var _landed: Array[int] = []


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await _tree.process_frame
	Router.animate_in_harness = true
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	for raw in Run.map:
		var n: MapGen.MapNode = raw
		n.ambush_rolled = true
		n.ambush_pending = false
	for raw in Run.map:
		if (raw as MapGen.MapNode).type == MapGen.NodeType.SYSTEM:
			Run.at = (raw as MapGen.MapNode).index
			break
	SectorScreen._approached_at = Run.at
	Router.show_local()
	await Harness.frames(_tree, 30)
	Sig.hit_landed.connect(func(_d: int, on_you: bool, _w: int, _a: int) -> void:
		if on_you:
			_landed.append(_frame))
	await _solo()
	await _shared()
	h.verdict("turnbeattest")
	_tree.quit(h.code())


# ------------------------------------------------------------------ solo

## Junk in hand and heat past the cap: -N HULL and +N HEAT the moment END TURN goes, then the beat.
func _solo() -> void:
	print("\n--- solo")
	var sc := await _fight()
	if sc == null:
		return
	var cb: Combat = Router.combat
	cb.hand.append(DB.malfunction(&"deadcell"))
	Run.heat = Run.heat_cap() + 2
	Sig.hand_changed.emit()
	Sig.resources_changed.emit()
	await Harness.frames(_tree, 4)
	var hp0 := Run.hp
	var heat0 := Run.heat
	var hull := cb.end_turn_hull()
	var heat := cb.end_turn_heat()
	_ok("END TURN says -%d HULL, +%d HEAT (%s)" % [hull, heat, sc._end_button.text.replace("\n", " / ")],
		hull > 0 and heat > 0)
	var seen := await _press(sc, hp0 - hull, heat0 + heat)
	_ok("solo: your costs on the first frame (hull %d, heat %d)" % [seen.hull1, seen.heat1],
		seen.hull1 == hp0 - hull and seen.heat1 == heat0 + heat)
	_check_beat("solo", seen)
	await _leave()


# ------------------------------------------------------------------ shared

## A shared fight with the host played by the harness: your costs as you press, then the enemy's
## swing over the wire, held from its first shot and played after the beat once the turn has come in.
func _shared() -> void:
	print("\n--- shared (the host's half played by the harness)")
	var sc := await _fight()
	if sc == null:
		return
	var cb: Combat = Router.combat
	cb.shared = SharedFight.new()
	cb.shared.turn = cb.turn
	cb.shared_at = Run.at
	cb.hand.append(DB.malfunction(&"deadcell"))
	Sig.hand_changed.emit()
	await Harness.frames(_tree, 4)
	var hp0 := Run.hp
	var heat0 := Run.heat
	var hull := cb.end_turn_hull()
	var heat := cb.end_turn_heat()
	_frame = 0
	_landed.clear()
	sc._end_button.pressed.emit()
	await _tree.process_frame
	_ok("shared: your costs at once (hull %d of %d, heat %d of %d), waiting on the others" % [
		_hull_shown(), hp0 - hull, _heat_shown(), heat0 + heat],
		_hull_shown() == hp0 - hull and _heat_shown() == heat0 + heat and cb.waiting and not sc._hold)
	await Harness.frames(_tree, 20)
	# the others end their turn: the host's swing at you, then the turn moves on
	var pick := _attack_pick(cb.enemies[0])
	var before := _hull_shown()
	var heat_before := _heat_shown()
	_frame = 0
	cb._on_swing(Run.at, 0, SharedFight.Pick.LOOP, pick)
	_ok("shared: the swing is held (hull shown %d, Run %d)" % [_hull_shown(), Run.hp],
		sc._hold and _hull_shown() == before and _heat_shown() == heat_before)
	cb.block = 0
	cb.turn += 1
	cb.shared.turn = cb.turn
	cb.waiting = false
	cb.begin_turn()
	var seen := await _watch(sc, before, heat_before)
	_check_beat("shared", seen)
	cb.shared = null
	cb.shared_at = -1
	await _leave()


# ------------------------------------------------------------------ helpers

## END TURN pressed; the turn watched to its end.
func _press(sc: SectorScreen, hull: int, heat: int) -> Dictionary:
	_frame = 0
	_landed.clear()
	sc._end_button.pressed.emit()
	return await _watch(sc, hull, heat)


## Frame by frame until the turn has played out: the first frame's numbers, the frame the first shot
## flew, and any frame the hull or heat on screen moved before a shot landed.
func _watch(sc: SectorScreen, hull: int, heat: int) -> Dictionary:
	var out := {hull1 = -1, heat1 = -1, shot = -1, early = "", after = -1}
	for i in 600:
		await _tree.process_frame
		_frame += 1
		if out.hull1 < 0:
			out.hull1 = _hull_shown()
			out.heat1 = _heat_shown()
		if out.shot < 0 and (not sc._volleys.is_empty() or sc._view.fx.in_flight()):
			out.shot = _frame
		if _landed.is_empty() and out.early == "" and (_hull_shown() != hull or _heat_shown() != heat):
			out.early = "frame %d: hull %d (was %d), heat %d (was %d)" % [_frame, _hull_shown(), hull, _heat_shown(), heat]
		if not _landed.is_empty() and out.after < 0:
			out.after = _hull_shown()
		if not sc._hold and not sc._playing and i > 2:
			break
	out.landed = _landed.duplicate()
	return out


func _check_beat(tag: String, seen: Dictionary) -> void:
	var beat := roundi(SectorScreen.TURN_BEAT_S * 60.0)
	_ok("%s: the first shot flies after the beat (frame %d, the beat %d frames)" % [tag, seen.shot, beat],
		seen.shot >= beat - 1 and seen.shot <= beat + 12)
	_ok("%s: hull and heat on screen held until the shot lands (%s)" % [tag, "held" if seen.early == "" else seen.early],
		seen.early == "" and not (seen.landed as Array).is_empty())
	_ok("%s: the shot landed after it flew (frame %s)" % [tag, str(seen.landed)],
		not (seen.landed as Array).is_empty() and int(seen.landed[0]) > int(seen.shot))


## Your hull and heat as the screen shows them now.
func _hull_shown() -> int:
	return Run.hp if SectorScreen.shown_hull < 0 else SectorScreen.shown_hull


func _heat_shown() -> int:
	return Run.heat if SectorScreen.shown_heat < 0 else SectorScreen.shown_heat


## The first of an enemy's loop that fires at you.
func _attack_pick(e: Combat.EnemyState) -> int:
	for i in e.template.loop.size():
		if (e.template.loop[i] as IntentData).damage > 0:
			return i
	return 0


## A fight against one Cutter made to last and to hit: its hand up and yours.
func _fight() -> SectorScreen:
	Run.heat = 0
	Run.hp = Run.max_hp()
	Router.start_combat(DB.enemies[&"cutter"], [], false, false)
	await Harness.frames(_tree, 20)
	var sc := Router.current as SectorScreen
	if not _ok("a fight is up", sc != null and sc.fighting() and Router.combat != null):
		return null
	Run.hull.dodge = 0.0
	for e in Router.combat.enemies:
		var es := e as Combat.EnemyState
		es.max_hp = 999
		es.hp = 999
		es.intent = es.template.loop[_attack_pick(es)]
	for i in 600:
		await _tree.process_frame
		if Hints.hand_settled(sc):
			break
	await Harness.frames(_tree, 10)
	return sc


func _leave() -> void:
	if Router.combat != null:
		Router.combat.release()
	Router.combat = null
	Router.show_local()
	await Harness.frames(_tree, 40)
