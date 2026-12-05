class_name CardResolver
extends RefCounted

## Declarative card resolution. Every effect on CardData is handled here once,
## so adding a card is a data change, not a code change.

static func resolve(c: CardData, cb: Combat, from_charge: bool) -> void:
	# The scrap first: a card it cannot pay for resolves nothing and gains no energy (the credit
	# cost it replaced paid its +energy before refusing). Why: docs/why/CardResolver.md#scrap-first
	var spent := _pay_scrap(c, cb)
	if spent < 0:
		Sig.resources_changed.emit()
		return
	if c.energy_gain > 0:
		cb.energy += c.energy_gain
		cb.log_line("+%d energy." % c.energy_gain, &"good")
	_choices(c, cb)
	_attack(c, cb, spent)
	_launch(c, cb)
	_defend(c, cb, spent)
	# After everything that reads heat: Thermal Purge once zeroed the gauge, then hit for 2.
	heat_blast(_vent(c, cb), cb)
	_repair(c, cb)
	_after(c, cb, from_charge)
	Sig.resources_changed.emit()


## Spend N scrap, all or nothing, then Spend up to N: what that took, or -1 when refused.
static func _pay_scrap(c: CardData, cb: Combat) -> int:
	if c.scrap_need() <= 0:
		return 0
	if Run.scrap_total() < c.scrap_need():
		cb.log_line("Not enough scrap.", &"sys")
		return -1
	if c.scrap_cost > 0:
		Run.spend_scrap(c.scrap_cost)
		cb.log_line("Spent %d scrap." % c.scrap_cost, &"sys")
	var up := c.spend_now()
	if up > 0:
		Run.spend_scrap(up)
		cb.log_line("Spent %d scrap." % up, &"sys")
	return up


## Discards, and the pick a card asks for.
static func _choices(c: CardData, cb: Combat) -> void:
	# Discard comes first, so a card that discards then draws cannot pull the junk back.
	if c.discard_hand:
		var n := cb.hand.size()
		cb.discard.append_array(cb.hand)
		cb.hand.clear()
		cb.log_line("Discarded %d card%s." % [n, "" if n == 1 else "s"], &"sys")
		Sig.hand_changed.emit()

	# A pick is a pause: what you discard is chosen from the hand you had, not the draw.
	if c.discard > 0 or c.decommission > 0:
		cb.choose_kind = &"decommission" if c.decommission > 0 else &"discard"
		cb.choosing = mini(maxi(c.discard, c.decommission), cb.hand.size())


## The card's hits: its heat as damage, then its printed, pile and spend damage as one volley.
## A Cut card pays for each hit that reaches the hull (`Combat.damage_enemy`).
static func _attack(c: CardData, cb: Combat, spent: int) -> void:
	var cut := cb.cut_pay() if c.cut else 0
	if c.damage_equals_heat:
		var d := maxi(1, Run.heat + 2)
		cb.damage_enemy(d, 1, c.name, null, cut)
		cb.attacks_this_turn += 1

	if c.deals_damage():
		var dmg := c.base_damage(spent)
		if c.heat_scale > 0:
			dmg += int(Run.heat / c.heat_scale)
		if flashpoint_live(c):
			dmg += c.flashpoint
			cb.log_line("  flashpoint +%d/hit" % c.flashpoint, &"good")
		if c.adapt > 0:
			dmg += cb.adapt_bonus
		dmg += cb.salvo_hit(c)
		if cb.lock_on > 0:
			dmg += cb.lock_on
			cb.log_line("  lock-on +%d/hit" % cb.lock_on, &"good")
		cb.damage_enemy(dmg, c.hits, c.name, null, cut)
		if c.adapt > 0:
			cb.adapt_bonus += c.adapt
		cb.lock_on = 0
		cb.attacks_this_turn += 1

	if c.is_feed(): cb.feed_salvo(c.salvo)  # a Feed: loads the guns, not an attack


## Drones out, and Evoke calling them in.
static func _launch(c: CardData, cb: Combat) -> void:
	if c.drone_damage > 0:
		var d2 := Combat.Drone.new()
		d2.damage = c.drone_damage
		cb.drones.append(d2)
		cb.log_line("Drone launched (%d/turn)." % c.drone_damage, &"good")

	if c.drone_brace > 0:
		cb.drone_brace += c.drone_brace
		cb.log_line("Screen drone launched (+%d brace/turn)." % c.drone_brace, &"good")

	if c.evoke > 0:
		var n := cb.drones.size()
		if n > 0:
			cb.damage_enemy(c.evoke, n, "Evoke (%d drones)" % n)
			cb.drones.clear()
		else:
			cb.log_line("No drones to evoke.", &"sys")


## Brace (with the pile's and a spend's), Block, Feedback, Negate.
static func _defend(c: CardData, cb: Combat, spent: int) -> void:
	var a := c.brace_now() + c.spend_brace * spent
	if a > 0:
		cb.brace += a
		cb.log_line("Brace +%d." % a, &"you")

	if c.brace_from_heat:
		var a2 := maxi(2, int(Run.heat / 2) + 2)
		cb.brace += a2
		cb.log_line("%s +%d brace from heat." % [c.name, a2], &"you")

	var b := c.block_now() if c.block > 0 or c.pile_block > 0 else 0
	if b > 0:
		cb.block += b
		cb.log_line("Block +%d (decays)." % b, &"you")

	if c.feedback > 0:
		cb.feedback += c.feedback

	if c.negate_next:
		cb.negate_next = true
		cb.log_line("Next attack on you will be negated.", &"good")


static func _repair(c: CardData, cb: Combat) -> void:
	if c.heal > 0 or c.heal_scale > 0:
		var amount := c.heal_now()
		if c.heal_scale > 0:
			# Missing hull is read at the moment of play; see `CardData.heal_scale`.
			var missing := maxi(0, Run.max_hp() - Run.hp)
			amount += int(missing / c.heal_scale)
		var healed := Run.heal(amount)
		if healed > 0:
			cb.log_line("Hull +%d." % healed, &"good")


## Lock-on, the Cut bonuses, flat scrap, the draw, and the card's own heat last.
static func _after(c: CardData, cb: Combat, from_charge: bool) -> void:
	# LOCK-ON STACKS (Jon, Oct 23: "Lock on should stack"). A second sight card
	# adds to the first rather than replacing it; the next attack spends it all.
	if c.lock_on > 0:
		cb.lock_on += c.lock_on
		cb.log_line("Lock-on +%d. Next attack +%d a hit." % [c.lock_on, cb.lock_on], &"you")

	# After the card's own hits, so Dibs's Cut misses its own bonus (the lead's call, Dec 3).
	if c.cut_more > 0:
		cb.cut_more_turn += c.cut_more
		cb.log_line("Cuts pay %d more this turn." % cb.cut_more_turn, &"you")
	if c.cut_more_fight > 0:
		cb.cut_more_fight += c.cut_more_fight
		cb.log_line("Cuts pay %d more this fight." % cb.cut_more_fight, &"you")
	if c.scrap_gain > 0:
		cb.stow_scrap(c.scrap_gain)
		cb.log_line("+%d scrap." % c.scrap_gain, &"good")

	if c.draw > 0:
		# Never reshuffle mid-turn: that is what makes 0-cost draw loop forever.
		cb.draw_cards(c.draw, false)

	var h := c.heat_now()
	if h > 0:
		Run.heat += h
		if from_charge:
			cb.log_line("  +%d heat from discharge." % h, &"heat")


## Sheds the card's vent and returns the heat it took off.
static func _vent(c: CardData, cb: Combat) -> int:
	var shed := 0
	if c.vent_all:
		shed = Run.heat
		Run.heat = 0
		if shed > 0:
			cb.log_line("Purged %d heat." % shed, &"heat")
	if c.vent > 0:
		# Vent adds the ship's dissipation, which no longer sheds on its own, making it a decision.
		# Why: docs/why/CardResolver.md#vent-dissipation
		var v := mini(Run.heat, c.vent + Run.dissipation())
		Run.heat -= v
		shed += v
		if v > 0:
			cb.log_line("Vented %d heat." % v, &"heat")
	return shed


## Flashpoint pays when the card's own heat leaves you over the cap (Jon, Nov 16, 3B):
## you cross, then vent or burn. Already over still counts.
static func flashpoint_live(c: CardData) -> bool:
	return c.flashpoint > 0 and Run.heat + c.heat_now() > Run.heat_cap()


## Solari 3 (Heat Blast): any vent from any card hits for half the heat shed, rounded up.
## Why: docs/why/CardResolver.md#heat-blast
static func heat_blast(shed: int, cb: Combat) -> void:
	if shed <= 0 or not Run.has_set(&"solari", 3):
		return
	cb.damage_enemy(heat_blast_damage(shed), 1, "Heat Blast")


static func heat_blast_damage(shed: int) -> int:
	return (shed + 1) / 2
