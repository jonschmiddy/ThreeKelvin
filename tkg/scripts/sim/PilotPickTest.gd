extends Node

## The sim pilot's two Orvaken fixes (Dec 7): a discard or decommission gives up the card worth
## least, not the dearest, and a Orvaken hold's piles never count toward HOLD_LIMIT.
## Why: docs/why/Policy.md#hand-choices

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	SaveGame.clear()
	h.seed_run(4848)
	_choice()
	_piles(&"orvaken")
	_piles(&"graevor")
	SaveGame.clear()
	h.verdict("pilotpicktest")
	get_tree().quit(h.code())


func _card(n: String, energy: int, damage: int) -> CardData:
	var c := CardData.new()
	c.name = n
	c.energy = energy
	c.damage = damage
	return c


func _choice() -> void:
	print("a discard or decommission")
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var cb := Combat.new()
	cb.plan(DB.enemies[&"lancer"], 1)
	var gun := _card("Big Gun", 3, 20)
	var chaff := _card("Chaff", 0, 0)
	cb.hand.assign([gun, chaff])
	var p := Policy.new()
	h._ok("Combat.best_choice still takes the dearest card (%s)" % cb.hand[cb.best_choice()].name,
		cb.hand[cb.best_choice()] == gun)
	h._ok("the pilot gives up the card worth least, not its best gun (%s)" % cb.hand[p.choice(cb)].name,
		cb.hand[p.choice(cb)] == chaff)
	var jam := DB.malfunction(&"jammed")
	cb.hand.assign([gun, jam, chaff])
	h._ok("a malfunction goes first (%s)" % cb.hand[p.choice(cb)].name, cb.hand[p.choice(cb)] == jam)


## Six small piles and nothing else in the hold, then the pilot tidies it.
func _piles(m: StringName) -> void:
	print("%s: six piles in a four-thing hold" % m)
	Run.start_new_run(m, int(HullData.Weight.MEDIUM))
	for it in Run.cargo.duplicate():
		Run.take_from_hold(it)
	for i in 6:
		Run.place_in_hold(ScrapPile.of(5))
	var placed := Run.piles().size()
	Policy.new().manage_cargo()
	var left := Run.piles().size()
	if m == &"orvaken":
		h._ok("Orvaken keeps every pile: they are its repair stock (%d of %d, %d scrap)"
			% [left, placed, Run.scrap_total()], placed == 6 and left == 6 and Run.scrap_total() == 30)
	else:
		h._ok("another manufacturer's totes still count and are shed to four (%d of %d, %d scrap)"
			% [left, placed, Run.scrap_total()],
			placed == 6 and left == Policy.HOLD_LIMIT and Run.scrap_total() == 20)
