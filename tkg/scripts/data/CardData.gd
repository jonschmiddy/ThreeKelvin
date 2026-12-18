class_name CardData
extends Resource

## A card a module (or the hull) contributes. Effects are declarative, read by CardResolver.

@export var name: String = ""
@export var energy: int = 1
@export var heat: int = 0
@export var copies: int = 1
## The verb-pool key, printed on the type line so set-bonus play can scan the lane.
@export var lane: StringName = &""

@export_group("Attack")
@export var damage: int = 0
@export var hits: int = 1
@export var salvo: int = 0              ## bonus per hit if not your first attack this turn
@export var charge_turns: int = 0       ## fires automatically after N turns
@export var heat_scale: int = 0         ## +1 damage per N current heat
@export var damage_equals_heat: bool = false
## Heat over the cap is a cost elsewhere; here it is Pyrath's trigger.
@export var flashpoint: int = 0
@export var adapt: int = 0              ## permanently grows this combat

@export_group("Defence")
@export var brace: int = 0              ## persists between turns, costs heat to hold
@export var block: int = 0              ## decays at end of enemy turn
@export var block_heat_scale: int = 0   ## +1 block per N current heat (Shimmer)
@export var brace_from_heat: bool = false
@export var feedback: int = 0
@export var negate_next: bool = false

@export_group("Utility")
@export var vent: int = 0
@export var vent_all: bool = false
@export var heal: int = 0
## Scales on hull you are MISSING: a flat heal is priced for a healthy turn.
## An out sharpens the greed clock: you push one jump further, so the death is still self-authored.
## Why: docs/why/CardData.md#heal-scale
@export var heal_scale: int = 0
@export var heal_heat_scale: int = 0    ## +1 repair per N current heat (Cauterise)
@export var draw: int = 0
@export var lock_on: int = 0
@export var energy_gain: int = 0
## SCRAP, Orvaken's (Nov 29 picks, built Dec 3): read from and paid into the totes in the hold.
## Why: docs/why/CardData.md#scrap-fields
@export var cut: bool = false           ## each hit that reaches the hull earns scrap
@export var cut_more: int = 0           ## your Cuts pay this much more this turn
@export var cut_more_fight: int = 0     ## and this much more for the rest of the fight
@export var scrap_cost: int = 0         ## Spend N scrap: short of it, nothing resolves
@export var scrap_spend: int = 0        ## Spend up to N scrap
@export var spend_damage: int = 0       ## damage for each scrap spent, as one hit
@export var spend_brace: int = 0        ## brace for each scrap spent
@export var pile_damage: int = 0        ## 1 damage per N scrap you hold
@export var pile_block: int = 0         ## 1 block per N scrap you hold
@export var pile_brace: int = 0         ## 1 brace per N scrap you hold
@export var pile_cap: int = 0           ## the pile clause's "up to", 0 for none
@export var scrap_gain: int = 0         ## +N scrap
@export var drone_damage: int = 0
@export var drone_brace: int = 0
@export var evoke: int = 0
@export var unplayable: bool = false

## Charged at end of turn, not on draw: a cost you can answer is a decision, not a punishment.
## Why: docs/why/CardData.md#junk-charging
@export var hand_damage: int = 0
@export var hand_heat: int = 0

## The only malfunction keyword that compounds: it charges again every turn it stays in hand.
## Why: docs/why/CardData.md#fused
@export var fused: bool = false

## Discard returns on reshuffle; decommission removes the card for the fight, which beats junk.
## Why: docs/why/CardData.md#discard-and-decommission
@export var discard: int = 0
@export var discard_hand: bool = false
@export var decommission: int = 0
@export var self_decommission: bool = false

## Derived from structure, so a card cannot be drawn as one type and resolve as another.
## Three types, not six: Charge, Drone and Defend were behaviours, which live in structure.
## Why: docs/why/CardData.md#card-type
func type_name() -> String:
	if unplayable:
		return "Malfunction"
	if deals_damage() or damage_equals_heat or heat_scale > 0 or drone_damage > 0:
		return "Attack"
	return "Skill"

## The picture says what playing it does, not the type, which the type line already prints.
## A priority ladder by headline. Shape, never colour, so it reads for colourblind players.
## Why: docs/why/CardData.md#glyph-kind
func glyph_kind() -> StringName:
	# THE PART, NOT THE ROLL. See base_glyph.
	if base_glyph != &"":
		return base_glyph
	# Sequencing first: these two change WHEN the card acts, and a player who
	# misreads them loses a turn rather than a few points.
	if unplayable:
		return &"malfunction"
	if charge_turns > 0:
		return &"charge"
	if drone_damage > 0 or drone_brace > 0:
		return &"drone"
	# An attack whose number is your heat is a different animal from one with a
	# number printed on it — it is the build asking you to run hot on purpose.
	if damage_equals_heat or heat_scale > 0 or flashpoint > 0:
		return &"pyre"
	# THE SPLIT THAT DOES THE MOST WORK. "Deal 2 x 5" and "Deal 40" are the same
	# picture under the old scheme and are not remotely the same card.
	if deals_damage():
		return &"burst" if hits > 1 else &"slug"
	# Defence, finest first: Brace, Block and Feedback are three plans, not one plate.
	if feedback > 0:
		return &"feedback"
	if negate_next:
		return &"slip"
	# The bigger number wins when a card does both, or Dig In would draw its smaller half.
	if brace_from_heat:
		return &"brace"
	# (a scrap clause counts as one, so Packed Hold, brace from the pile alone, is a brace)
	var br := brace + (1 if pile_brace > 0 or spend_brace > 0 else 0)
	var bl := block + (1 if pile_block > 0 else 0)
	if br > 0 or bl > 0:
		return &"brace" if br >= bl else &"block"
	# Utility, in the order a player would name the card by.
	if vent > 0 or vent_all:
		return &"vent"
	if heal > 0 or heal_scale > 0:
		return &"repair"
	if lock_on > 0:
		return &"lock"
	if draw > 0:
		return &"draw"
	if energy_gain > 0:
		return &"power"
	return &"utility"

## The heat pip prints the net, so a vent card is the same corner running backwards.
func net_heat() -> int:
	return heat_now() - vent

## Another manufacturer's card on a Orvaken hull runs a heat hotter (Nov 29, 4A); an unbranded or yard
## part's does not. Every heat read asks here. Why: docs/why/CardData.md#foreign-heat
const FOREIGN_HEAT := 1

func heat_now() -> int:
	return heat + (FOREIGN_HEAT if foreign() else 0)

## A card off another manufacturer's part (a shared one too: it is the part's), on a Orvaken hull.
func foreign() -> bool:
	if manufacturer == &"" or manufacturer == &"orvaken":
		return false
	var run := _run()
	return run != null and bool(run.is_orvaken())

## What a vent really sheds: its own number plus the ship's dissipation, as CardResolver
## takes it. The card's own number when there is no ship. For what the player reads.
func vent_total() -> int:
	if vent <= 0:
		return 0
	var run := _run()
	return vent + (int(run.dissipation()) if run != null and run.hull != null else 0)

## The heat corner's number: `net_heat` with the vent at its true size (Jon, Nov 16, 2A).
func shown_heat() -> int:
	return heat_now() - vent_total()

## The run, found at call time: naming the `Run` autoload here tied RunState's scripts into a
## cycle that leaked four of them at exit (parseall). Null outside the game.
static func _run() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Run") if tree != null else null

static func _heat() -> int:
	var run := _run()
	return int(run.heat) if run != null else 0

## The turns this card waits once played; nothing shortens it (Nov 16).
## `Combat.charge_turns_for` asks here, so a later rule has one door.
func charge_turns_now() -> int:
	return charge_turns

## The block this card gives at the current heat and pile; the card's own heat lands after.
func block_now() -> int:
	return block + (_heat() / block_heat_scale if block_heat_scale > 0 else 0) + pile_now(pile_block)

## The brace this card gives now, before what a spend adds.
func brace_now() -> int:
	return brace + pile_now(pile_brace)

## The scrap aboard as a card reads it: the hold's totes plus what this fight has cut. 0 outside.
static func _scrap() -> int:
	var run := _run()
	return int(run.scrap_total()) if run != null else 0

## A pile clause now: 1 per `per` scrap held, up to `pile_cap` when it has one. Spends nothing.
func pile_now(per: int) -> int:
	if per <= 0:
		return 0
	var n := _scrap() / per
	return mini(n, pile_cap) if pile_cap > 0 else n

## What Spend up to N takes now: all it may, of what there is.
func spend_now() -> int:
	return mini(scrap_spend, _scrap()) if scrap_spend > 0 else 0

## The scrap a play needs: the Spend cost, or 1 for Spend up to N (one that spends nothing is dead).
func scrap_need() -> int:
	return maxi(scrap_cost, 1 if scrap_spend > 0 else 0)

## Damage of any kind on the face: printed, from the pile, or per scrap spent.
func deals_damage() -> bool:
	return damage > 0 or pile_damage > 0 or spend_damage > 0

## Aimed at a ship rather than your own hull: the one rule the slots and the hand ask.
func aims_at_enemy() -> bool:
	return deals_damage() or damage_equals_heat or evoke > 0

## One hit before the ship's bonuses: printed, plus the pile's, plus `spent` scrap's.
func base_damage(spent: int) -> int:
	return damage + pile_now(pile_damage) + spend_damage * spent

## The flat repair at the current heat, before any missing-hull part (`heal_scale`).
func heal_now() -> int:
	return heal + (_heat() / heal_heat_scale if heal_heat_scale > 0 else 0)

## Salvo on a card that fires nothing is a Feed: it loads every gun until next turn ends.
func is_feed() -> bool:
	return salvo > 0 and damage <= 0 and not damage_equals_heat

## Kept though its hazard is gone: the glyph is decided once, on the base card.
## Empty on unresolved cards; `glyph_kind()` then computes the same answer.
## Why: docs/why/CardData.md#base-glyph
var base_glyph: StringName = &""

## Empty means `art_key()` slugs the card's name, saving 76 bookkeeping lines that fail quietly.
## Set it when a file cannot follow the name: shared art, or a rename that must not orphan it.
## Why: docs/why/CardData.md#card-art
@export var art: StringName = &""

## Written once here: a slug rule in two places disagrees the first time a name has a hyphen.
## Why: docs/why/CardData.md#card-art
func art_key() -> StringName:
	if art != &"":
		return art
	var out := ""
	var gap := false
	for ch in name.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
			gap = false
		elif not gap and out != "":
			out += "_"
			gap = true
	return StringName(out.rstrip("_"))

## Never load this inside `_draw`: it paints a solid white rectangle, the GPU texture being unbound.
## Exported, as `duplicate()` drops other properties and a plain var is null on held cards.
## Why: docs/why/CardData.md#resolved-sprite
@export var sprite: Texture2D

## Runtime-only, set by DeckBuilder
var source_module: String = ""
## The module's id, for lookups; `source_module` is a name for printing. Combat has only cards.
var source_id: StringName = &""
var manufacturer: StringName = &""

## The manufacturer the card is DRAWN and filed as: none for a shared card (Jon, Oct 18).
func look_manufacturer() -> StringName:
	return &"" if shared else manufacturer

## A shared card must look the same wherever it came from: four Ranges wore two manufacturers.
## The card is common and unbranded; the part it came off is a fact about the part.
## Why: docs/why/CardData.md#shared-cards
@export var shared: bool = false
## Rarity of the module that granted this, for the footer's rarity tick.
var source_rarity: int = 0

## The card's own rarity; -1 means the module decides. Separate from `source_rarity`, the part's.
## Why: docs/why/CardData.md#card-rarity
@export var rarity: int = -1

## Lives beside the fields it explains so they go stale together; checked against Combat.gd.
## Why: docs/why/CardData.md#keyword-glossary
const KW_NEGATE := "Negate"
const KW_GROWS := "Grows"

## ONE GENERAL DEFINITION PER WORD, with no number (Jon, Nov 29: "Each card effect should have one
## general definition"); the card's face carries its number. Why: docs/why/CardData.md#keyword-glossary
const DEFS := {
	"Block": "Stops damage until the enemy's turn ends.",
	"Brace": "Takes hits before your hull and adds heat each turn you keep it.",
	"Brace from heat": "More brace the hotter you are.",
	KW_NEGATE: "Stops the next attack on you.",
	"Feedback": "Hits the attacker back once per attack this fight.",
	"Salvo": "Hits harder if you attacked earlier this turn.",
	"Lock on": "Each hit of your next attack this turn does more damage, and it stacks.",
	"Charge": "Fires on a later turn.",
	KW_GROWS: "Playing it makes every Grows card hit harder this fight.",
	"Heat scaling": "Hits harder the hotter you are.",
	"Damage from heat": "Your heat sets the damage of one hit.",
	"Flashpoint": "Hits harder if it pushes your heat over the cap.",
	"Repair": "Repairs hull.",
	"Emergency repair": "Repairs more the more damaged you are.",
	"Vent": "Lowers your heat.",
	"Attack drone": "Launches a drone that hits your target at the start of each of your turns.",
	"Screen drone": "Launches a drone that gives you brace at the start of each of your turns.",
	"Evoke": "Your attack drones fire one last time, then leave.",
	"Fused": "Stays in your hand when your turn ends.",
	"Corrode": "Damages your hull if it's in your hand when your turn ends.",
	"Smolder": "Gives you heat if it's in your hand when your turn ends.",
	"Discard": "Moves cards from your hand to your discard pile.",
	"Decommission": "Removes cards from this fight.",
	# Lower case, as the faces print it ("Spend 4 scrap"): a hover target wraps its own word.
	"Cut": "Each hit that reaches the hull earns scrap.",
	"scrap": "Salvage you keep in totes in your hold.",
}


## The words this card prints, each with its one definition, in the card's order.
func keywords() -> Array:
	var out: Array = []
	for t in keyword_terms():
		out.append([t, String(DEFS[t])])
	return out


func keyword_terms() -> PackedStringArray:
	var out := PackedStringArray()
	var has := [
		["scrap", scrap_cost > 0 or scrap_spend > 0 or pile_damage > 0 or pile_block > 0 or pile_brace > 0
			or scrap_gain > 0], ["Cut", cut or cut_more > 0 or cut_more_fight > 0],
		["Block", block > 0], ["Brace", brace > 0 or brace_from_heat], ["Brace from heat", brace_from_heat],
		["Feedback", feedback > 0], [KW_NEGATE, negate_next], ["Salvo", salvo > 0],
		["Charge", charge_turns > 0], [KW_GROWS, adapt > 0], ["Heat scaling", heat_scale > 0],
		["Repair", heal_heat_scale > 0], ["Emergency repair", heal_scale > 0], ["Flashpoint", flashpoint > 0],
		["Damage from heat", damage_equals_heat], ["Lock on", lock_on > 0], ["Vent", vent_all or vent > 0],
		["Attack drone", drone_damage > 0], ["Screen drone", drone_brace > 0], ["Fused", fused],
		["Corrode", hand_damage > 0], ["Smolder", hand_heat > 0],
		# a malfunction played is out of the fight as a decommissioned card is (it was "Purge")
		["Decommission", decommission > 0 or self_decommission or unplayable],
		["Discard", discard_hand or discard > 0], ["Evoke", evoke > 0]]
	for pair: Array in has:
		if bool(pair[1]):
			out.append(String(pair[0]))
	return out

## Derived from `describe()`, so two strings that must agree are one string with a transform.
## Longest term first, as 'Brace from heat' contains 'Brace'. `live` stops the face double-counting.
## Why: docs/why/CardData.md#rich-description
func describe_rich(live: int = -1,
		hot: PackedStringArray = PackedStringArray(), lit: String = "") -> String:
	var terms: Array = []
	for raw in keywords():
		terms.append(String((raw as Array)[0]))
	terms.sort_custom(func(x: String, y: String) -> bool: return x.length() > y.length())
	var out := describe(live)
	# Each term is its own hover target (`[url]`, T2): the one under the pointer (`lit`) goes the
	# game's highlight colour, a paying one green, the rest ICE.
	# Tokens first, markup second, so a short term never rewrites inside a long one's tags.
	for i in terms.size():
		out = out.replace(String(terms[i]), "\u0001%d\u0002" % i)
	for i in terms.size():
		var t := String(terms[i])
		out = out.replace("\u0001%d\u0002" % i, keyword_markup(t, hot.has(t), t == lit))
	# The value goes green with its keyword, up to the next period, or the number looks still owed.
	for t in hot:
		var tag := keyword_markup(t, true, t == lit) + " "
		var i := out.find(tag)
		if i < 0:
			continue
		var from := i + tag.length()
		var j := out.find(".", from)
		if j < 0:
			j = out.length()
		var val := out.substr(from, j - from)
		out = out.replace(tag + val, tag + "[color=#7fb89a]%s[/color]" % val)
	# Coloured after the keywords, not in `describe`: a silently changed number confuses.
	# Safe in this order, as no keyword is 'Deal' or a digit.
	# Why: docs/why/CardData.md#rich-description
	if live >= 0 and damage > 0 and live != damage:
		var col := "#7fb89a" if live > damage else "#" + UITheme.LEAVE.to_html(false)
		out = out.replace("Deal %d" % live,
			"Deal [color=%s]%d[/color]" % [col, live])
	return out

## A keyword's markup: a hover target round an underlined, coloured word.
static func keyword_markup(t: String, hot: bool, lit: bool) -> String:
	var col := UITheme.MARK.to_html(false) if lit else ("7fb89a" if hot else "c3d2e2")
	return "[url=%s][u][color=#%s]%s[/color][/u][/url]" % [t, col, t]


## Default -1 prints the card as authored: in a shop you compare cards, not lock-on figures.
## Why: docs/why/CardData.md#describe
func describe(live: int = -1) -> String:
	var bits: PackedStringArray = []
	_attack_bits(bits, live)
	if damage_equals_heat:
		bits.append("Damage from heat")
	if heat_scale > 0:
		bits.append("Heat scaling per %d" % heat_scale)
	if flashpoint > 0:
		bits.append("Flashpoint +%d" % flashpoint)
	if charge_turns > 0:
		bits.append("Charge %d" % charge_turns)
	if is_feed():
		bits.append("Guns get Salvo +%d until next turn ends" % salvo)
	elif salvo > 0:
		bits.append("Salvo +%d" % salvo)
	if adapt > 0:
		bits.append("Grows +%d" % adapt)
	if brace > 0:
		bits.append("Brace %d%s" % [brace, _plus_scrap(pile_brace)])
	elif pile_brace > 0:
		bits.append("Brace 1" + _per_scrap(pile_brace))
	if spend_brace > 0:
		bits.append("Brace %d for each" % spend_brace)
	if brace_from_heat:
		bits.append("Brace from heat")
	if block > 0:
		bits.append("Block %d%s%s" % [block, ", +1 per %d heat" % block_heat_scale if block_heat_scale > 0 else "",
			_plus_scrap(pile_block)])
	elif pile_block > 0:
		bits.append("Block 1" + _per_scrap(pile_block))
	if feedback > 0:
		bits.append("Feedback %d" % feedback)
	if negate_next:
		bits.append("Negate next attack")
	if vent > 0:
		bits.append("Vent %d" % vent_total())
	if vent_all:
		bits.append("Vent all")
	if heal > 0 or heal_scale > 0:
		# A word plus its floor, as Brace and Salvo: the face guarantees, the keyword has the rule.
		# The face phrase and the `keywords()` key must be one string, or nothing underlines.
		# Why: docs/why/CardData.md#heal-scale-text
		if heal_scale > 0:
			bits.append("Emergency repair %d" % heal)
		elif heal_heat_scale > 0:
			bits.append("Repair %d, +1 per %d heat" % [heal, heal_heat_scale])
		else:
			bits.append("Heal %d" % heal)
	if discard > 0:
		bits.append("Discard %d" % discard)
	if discard_hand:
		bits.append("Discard your hand")
	if decommission > 0:
		bits.append("Decommission %d" % decommission)
	# The bare keyword, no number: this card is what goes (Jon, Oct 15: "change
	# ... decomissions itself to just DECOMISSION"). A number means you choose.
	if self_decommission:
		bits.append("Decommission")
	if fused:
		bits.append("Fused")
	if hand_damage > 0:
		bits.append("Corrode %d" % hand_damage)
	if hand_heat > 0:
		bits.append("Smolder %d" % hand_heat)
	if cut_more > 0:
		bits.append("Your Cuts pay %d more this turn" % cut_more)
	if draw > 0:
		bits.append("Draw %d" % draw)
	if lock_on > 0:
		bits.append("Lock on +%d" % lock_on)
	if energy_gain > 0:
		bits.append("+%d energy" % energy_gain)
	if scrap_gain > 0:
		bits.append("+%d scrap" % scrap_gain)
	# 'Attack drone' and 'Screen drone': keywords stay manufacturer-neutral.
	# 'Wasp screen' was Heskard's.
	if drone_damage > 0:
		bits.append("Attack drone %d" % drone_damage)
	if drone_brace > 0:
		bits.append("Screen drone %d" % drone_brace)
	if evoke > 0:
		bits.append("Evoke %d per drone" % evoke)
	if unplayable and not self_decommission:
		# Just the verb: the cost gem and type line already say the rest, so the word is the news.
		bits.append("Decommission")
	return ". ".join(bits) + "."


## The face's opening: a Spend first (a price is read before what it buys), the hit, its Cut and
## the fight's Cut bonus. Why: docs/why/CardData.md#scrap-fields
func _attack_bits(bits: PackedStringArray, live: int) -> void:
	if scrap_cost > 0:
		bits.append("Spend %d scrap" % scrap_cost)
	if scrap_spend > 0:
		bits.append("Spend up to %d scrap" % scrap_spend)
	if damage > 0:
		var n := live if live >= 0 else damage
		bits.append("Deal %d%s" % [n, "" if hits <= 1 else " × %d" % hits])
	elif pile_damage > 0:
		bits.append("Deal 1" + _per_scrap(pile_damage))
	if spend_damage > 0:
		bits.append("Deal %d for each" % spend_damage)
	if cut:
		bits.append("Cut")
	if cut_more_fight > 0:
		bits.append("This fight, your Cuts pay %d more" % cut_more_fight)


## " per 3 scrap you hold, up to 15": a pile clause that is the whole number.
func _per_scrap(per: int) -> String:
	return " per %d scrap you hold%s" % [per, ", up to %d" % pile_cap if pile_cap > 0 else ""]


## ", +1 per 6 scrap you hold": a pile clause on a printed number; nothing when there is none.
func _plus_scrap(per: int) -> String:
	return ", +1" + _per_scrap(per) if per > 0 else ""
