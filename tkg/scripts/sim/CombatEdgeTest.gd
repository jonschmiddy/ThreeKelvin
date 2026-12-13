extends Node

## Two edges of Combat: a card costing scrap, and a turn that starts after a drone wins.
## Run as `-- sheet=CombatEdgeTest`.

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	_scrap_card()
	_drone_ends_it()
	_feedback_hits_the_attacker()
	_feedback_shared()
	h.verdict("combatedgetest")
	get_tree().quit(h.code())


func _fresh() -> Combat:
	h.seed_run(777)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var cb := Combat.new()
	cb.plan(DB.enemies[&"lancer"], 1)
	return cb


## A card the player cannot pay for is not playable, so it is greyed and never spent; a Spend
## card's price is scrap since Dec 3 (it was credits, which only Orvaken's cards ever cost).
func _scrap_card() -> void:
	var cb := _fresh()
	var smelt := CardData.new()
	smelt.name = "Smelt"
	smelt.energy = 1
	smelt.scrap_cost = 5
	smelt.brace = 10
	cb.hand.assign([smelt])
	cb.energy = 3
	Run.credits = 500
	h._ok("with no scrap aboard (and credits to spare), a Spend 5 scrap card cannot be played",
		Run.scrap_total() == 0 and not cb.can_play(smelt))
	cb.play(0)
	h._ok("and playing it anyway keeps the card and the energy (%d cards, %d energy)"
		% [cb.hand.size(), cb.energy], cb.hand.size() == 1 and cb.energy == 3)
	Run.store_scrap(5)
	h._ok("with 5 scrap in the hold it can be played", cb.can_play(smelt))


## FEEDBACK HITS THE ATTACKER (Jon, Nov 29, Thorns): the ship that swung at you takes it, not
## your target; once an attack, however many hits; dodged, blocked or braced still fires it,
## Negate does not; an attacker it kills dies and the turn goes on.
func _feedback_hits_the_attacker() -> void:
	var cb := _two_ships()
	var shot := cb.enemies[0]
	var aimed := cb.enemies[1]
	cb.current_target = aimed
	cb.feedback = 5
	var hp0 := [shot.hp, aimed.hp]
	shot.intent = _swing(3, 3)
	cb._act_one(shot)
	h._ok("the attacker takes it, once for three hits (%d -> %d), and your target does not (%d -> %d)"
		% [hp0[0], shot.hp, hp0[1], aimed.hp], shot.hp == hp0[0] - 5 and aimed.hp == hp0[1])
	# (each act picks the ship's next intent at its end, so the swing is set before every one)
	cb.block = 999
	var before := shot.hp
	shot.intent = _swing(3, 3)
	cb._act_one(shot)
	h._ok("an attack blocked whole still pays it back (%d -> %d)" % [before, shot.hp], shot.hp == before - 5)
	cb.block = 0
	Run.hull.dodge = 1.0
	before = shot.hp
	shot.intent = _swing(3, 3)
	cb._act_one(shot)
	h._ok("an attack at full dodge (some hits or all missed) still pays it back (%d -> %d)" % [before, shot.hp], shot.hp == before - 5)
	Run.hull.dodge = 0.0
	cb.negate_next = true
	before = shot.hp
	shot.intent = _swing(3, 3)
	cb._act_one(shot)
	h._ok("a negated attack pays nothing back (%d -> %d)" % [before, shot.hp], shot.hp == before)
	# the attacker it kills: wreckage, the other ship still acts and pays its own back
	shot.hp = 5
	aimed.hp = 50
	shot.intent = _swing(3, 3)
	aimed.intent = _swing(2, 1)
	cb.current_target = aimed
	cb._enemy_act()
	h._ok("an attacker it kills is wreckage, the fight goes on, the other ship pays its own (%d, %d, finished %s)"
		% [shot.hp, aimed.hp, cb.finished], shot.hp <= 0 and aimed.hp == 45 and not cb.finished)
	aimed.hp = 5
	aimed.intent = _swing(2, 1)
	cb._enemy_act()
	h._ok("and killing the last one wins the fight (%s)" % cb.result, cb.finished and aimed.hp <= 0)


## In a shared fight the swing names its ship by index (`_on_swing`), and so does the hit back.
func _feedback_shared() -> void:
	var cb := _two_ships()
	cb.shared = SharedFight.new()
	cb.shared_at = Run.at
	cb.current_target = cb.enemies[0]
	cb.feedback = 4
	var pick := -1
	var loop: Array = cb.enemies[1].template.loop
	for i in loop.size():
		if (loop[i] as IntentData).damage > 0 and pick < 0:
			pick = i
	var hit_which: Array[int] = []
	var on_hit := func(on_you: bool, w: int, _t: int, _a: int, _m: int, _h: int) -> void:
		if not on_you:
			hit_which.append(w)
	Sig.combat_hit.connect(on_hit)
	var hp0 := [cb.enemies[0].hp, cb.enemies[1].hp]
	cb._on_swing(Run.at, 1, SharedFight.Pick.LOOP, pick)
	Sig.combat_hit.disconnect(on_hit)
	h._ok("shared: ship 1's swing is paid back to ship 1 (%s), not the target, ship 0 (%d -> %d, %d -> %d)"
		% [str(hit_which), hp0[0], cb.enemies[0].hp, hp0[1], cb.enemies[1].hp],
		pick >= 0 and hit_which == [1] and cb.enemies[1].hp == hp0[1] - 4 and cb.enemies[0].hp == hp0[0])


func _two_ships() -> Combat:
	h.seed_run(777)
	Run.start_new_run(&"graevor", int(HullData.Weight.HEAVY))
	Run.hull.dodge = 0.0
	Run.installed.clear()
	Run.hp = Run.max_hp()
	var cb := Combat.new()
	cb.plan(DB.enemies[&"cutter"], 1, [DB.enemies[&"cutter"]])
	for e in cb.enemies:
		e.block = 0
		e.brace = 0
		e.hp = 50
	cb.block = 0
	cb.brace = 0
	return cb


func _swing(damage: int, hits: int) -> IntentData:
	var i := IntentData.new()
	i.name = "Test swing"
	i.damage = damage
	i.hits = hits
	return i


## A drone that kills the last foe ends the fight; the due charge must not fire after it.
func _drone_ends_it() -> void:
	var cb := _fresh()
	cb.enemies[0].hp = 1
	var drone := Combat.Drone.new()
	drone.damage = 50
	cb.drones.append(drone)
	var blast := CardData.new()
	blast.name = "Blast"
	blast.heat = 4
	var charged := Combat.ChargingCard.new()
	charged.card = blast
	charged.turns_left = 1
	cb.charging.append(charged)
	var starts := [0]
	var count := func(_t: int) -> void: starts[0] += 1
	Sig.turn_started.connect(count)
	var heat := Run.heat
	cb.begin_turn()
	Sig.turn_started.disconnect(count)
	h._ok("the drone wins the fight", cb.finished)
	h._ok("the charge does not fire after the win (heat %d to %d)" % [heat, Run.heat],
		Run.heat == heat)
	h._ok("and no new turn is announced (%d)" % starts[0], starts[0] == 0)
