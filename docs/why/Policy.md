The reasoning behind `tkg/scripts/systems/Policy.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Pilot model

Above `var hot: bool = false`:

```text
The competent-player model, as a thing rather than as a loop.

This is `HeadlessSim`'s pilot, lifted out of it unchanged. It was extracted
for one reason: the party bot needed a brain, and a bot with its OWN brain
would be a second pilot model that nothing measures. The gate plays this one
two hundred times before every merge and reports its win rate; a second copy
in `BotPilot` would drift away from that number quietly, and the first sign
would be a bot that plays visibly worse than the simulator says the game
plays. One model, two callers.

Frame-free on purpose. Nothing here awaits, and nothing here touches a
screen, so it runs identically inside `HeadlessSim`'s tight synchronous loop
and inside `BotPilot`'s frame-driven one. That is the whole reason the split
lands on this line and not somewhere more natural-looking: the SIM's loop and
the BOT's loop cannot be shared — one must not yield and the other must — but
every decision inside them can.

It reads `Run` and a `Combat` and mutates them. That is not a layering
mistake, it is what a player does.
```

## Vent thresholds

Above `var vent_cold: float = 0.7`:

```text
When each model reaches for a vent card, as a fraction of heat capacity.

THESE TWO NUMBERS ARE THE TWO POLICIES -- and they are UNCHANGED after being
swept on 2026-08-25, because the sweep says they do not matter.

The suspicion was reasonable. They were chosen when a free point of heat came
off every turn, and deleting that shed should have made both models hold vent
cards too long. An unpaired sweep at 300 runs a cell appeared to confirm it,
with both old values landing worst in their own column.

THAT SWEEP WAS MEASURING THE GALAXY, NOT THE THRESHOLD. Every run rolls a
different galaxy and the kind alone swings win rate 33 to 38 points, which
is an order of magnitude more than this dial. Re-run PAIRED -- `seed=1000`,
so both configs face the same 500 galaxies -- it collapses:

    cold 0.50   win 27% (135)   cooked 52   fightsig 0.31   arrived hot 8.4%
    cold 0.70   win 26% (129)   cooked 53   fightsig 0.32   arrived hot 8.6%
    hot  1.00   win 26% (128)   cooked 65   fightsig 0.34   arrived hot 9.3%
    hot  1.15   win 26% (128)   cooked 62   fightsig 0.34   arrived hot 9.2%

Six wins in five hundred between the cold pair, none at all between the hot
pair, and every heat number the same. So the values stay where they are: a
change with no measured effect is a diff somebody has to read later for
nothing.

WHY THE DIAL IS INERT, and it is not a heat problem at all.

THE HOT POLICY IS MODELLING THALPYR, ON A KORVAN SHIP. `design-doc.md` has
them as mirrored heat philosophies -- Korvan MANAGES heat, Thalpyr SURFS it --
and Korvan is the starter kit and the only entry in ACTIVE_MANUFACTURERS. So
the model is asking the cold manufacturer to run hot, using the cold
manufacturer's loot. It loses because it should.

The three cards that want heat high are all Thalpyr: Plasma Lance
(`heat_scale`), Thermal Purge (`damage_equals_heat`), Heat Shroud
(`brace_from_heat`). Thalpyr is SEVEN modules of a targeted forty and does not
drop, so those cards are unreachable in a normal run.

This dial becomes meaningful when Thalpyr is written and switched on -- that
is blocker B4, already tracked -- and not before. Tuning it against Korvan is
tuning the wrong ship.

Sweepable from the command line -- `-- sim ventcold=0.5 venthot=1.0` --
and ALWAYS PAIRED with `seed=`, or the galaxy roll drowns the answer.
```

## Pilot rng

Above `var pilot: RandomNumberGenerator = RandomNumberGenerator.new()`:

```text
The pilot's own generator. One per run, seeded from the run's master seed, so
the model's choices replay with the run and drawing them does not move what
the world rolls next.

Assigned by the caller — `Rng.derive(&"pilot", 0)` — rather than seeded here,
because a bot in a party must NOT share it with the sim's convention. See
`BotPilot._brain_up()`.
```

## Cargo policy

Above `static func loot(n: MapGen.MapNode) -> int:`:

```text
WHAT A PILOT TAKES OUT OF A CONTAINER, and it is a design statement rather
than plumbing.

Until now nothing physical could fail to reach the sim: a kill called
`Run.stow` and the part was aboard. `MATERIALS_NOTE` 3.6 changed that -- every
payout is a place you reach into -- so without this the simulated pilot walks
past every wreck in the galaxy and every number the sim reports describes
somebody who picks nothing up.

The rule: take the most valuable thing that fits, and keep going until
nothing does. Not "take everything", because a hold is finite and the whole
point of the change is that room is a decision; not "take the first thing",
because nobody plays that way. What it does NOT do is scrap to make space --
that is the player choosing to destroy something, and a model that does it
automatically would be measuring a game nobody is playing.

The number this leaves behind is worth watching. It is the first time the sim
can fail to collect, and how much a competent pilot walks away from is now a
fact about the balance rather than zero by construction.
```

Above `func manage_cargo() -> void:`:

```text
Install what improves the ship; carry a few of the rest to the next market.

The model used to melt everything it did not install, the instant it picked
it up. That was correct when melting was the only thing you could do with a
part and it is not any more — a hold that is always empty means the simulator
can never once exercise the thing this economy is built around, and would
report a win rate for a game with no market in it.
```

SCRAP (Dec 3). Every kill now leaves a tote in its wreck, any ship may take
it, and any ship with a Probate part that Cuts earns scrap. A Probate pilot
values a tote at three times its scrap, kept over most crates and under
parts, and keeps it to patch with (`patch_hull`). Any other pilot values it
at what the Exchange pays (`Market.scrap_bid`), so it is the first thing shed,
and sells it at the next station (`sell_hold`, not counted as a trade). Left
as Probate's rule for everyone, a Korvan pilot would carry totes it can never
use, filling its four-thing hold in place of parts, and every non-Probate
number the sim reports would have moved for a reason no player has. When to
spend scrap on cards and when to keep it for patches is the balance step's
work (plan step 6).

Dec 7, the Probate balance study: a Probate pilot's piles no longer count toward
`HOLD_LIMIT` and are never shed to meet it (`_shed_to_limit`). The limit is a
behaviour about parts and crates. Counting piles in it, main's pilot threw about 66
scrap a run over the side and reached the Custodian with about 10, so Hoard and the
pile cards did nothing there. Without the count it threw 4 and reached the Custodian
with 103. Piles still take cells, so a full hold still turns scrap away. Other pilots
are unchanged: their totes still count and are still shed first.

## Human pilot

Above `var human: bool = false`:

```text
A PERSON HEADING FOR THE CORE, rather than the gate's farmer. `-- sim human`.

The gate's model picks forward stars AT RANDOM and farms a ring on a coin.
A person reads the chart: they go deeper, they go somewhere new, they divert
to a dock when hurt or low, and they notice the fuel price a little. That is
the player Jon is describing, and it is the one whose choice of star fuel can
be said to LIMIT -- the random model has no best star to be denied.
```

## Fuel policy

Above `const FUEL_TOPUP := 1.0`:

```text
Top up to a full tank at a station, and never below this many credits. It
was half, against a 279 tank with no top; against 45, half is ten jumps.

The reserve exists because hull loss kills more runs than fuel does: a model
that spends its last credit on fuel arrives at the next fight unable to
repair, which is a worse death for the same money.
```

Inside `shop()`, above `var want := int(float(Run.fuel_cap()) * FUEL_TOPUP)`:

```text
A COMPETENT PILOT TOPS UP; they do not coast to empty and hope for a
station. `Run.fuel < 8` was the old test, and it is a fault in the
INSTRUMENT rather than a fact about the game -- see the note on
RunState.FUEL_PER_DISC_RADIUS, which records the same lesson about the
jump policy. With a tank that starts at 279 that test fires about once a
run: the model sailed past twenty-one stations declining fuel and then
stranded when it finally ran low somewhere without one.

Measured before the change: 21.5 stations a run, 11 fuel bought across all
of them, and 20% of runs ending blocked by fuel while sitting on 125
credits of profit.

Tops up, keeping a credit reserve so refuelling never eats the repair
budget -- hull loss is the largest death cause and buying fuel instead of
a hull is not competence.
```

Inside `shop()`, above `var reserve := FUEL_RESERVE`:

```text
NO RESERVE WHEN THE TANK CANNOT MAKE THE NEXT JUMP, or the dock is
offering the way out (`Run.dock_rescue`). Keeping 40 back for repairs
there is not competence, it is the end of the run: the balance check
(Oct 18) replayed three strands that sat on docks with 23-46 credits
and refused a can.
```

## Jump policy

Above `const FARM_LIMIT := 3`:

```text
How many lateral hops the model will spend in one ring before descending.

Unbounded farming is not a strategy, it is a loop: the old rule moved
laterally on every unhealthy turn, so a damaged ship circled its ring picking
up more damage until something killed it. Three is enough to visit a station
and a couple of sites and still be going somewhere.
```

Above `func engage_hellbender() -> bool:`:

```text
Where to go from here, or -1 when there is nowhere legal to go.

Farm laterally while the tank allows it, then descend.

A COMPETENT PLAYER WATCHES THE TANK. This used to farm laterally on a 65%
coin whatever the fuel gauge said, and always when hurt — so the model
wandered until it ran dry, and the average run came out at 117 jumps. That is
not a fact about the game; it is a fact about this function. Tuning the fuel
economy to bring the number down would have been tuning the game against a
model artifact, and it would have made the real game punitive to fix a bug in
here.

Farming is what you do when you can afford it. With the tank low, the only
move that ends well is onward — and a player who has decided to descend
descends whether or not they are healthy, because sitting still does not heal
you.
Whether the model commits to the hellbender when it lands on one. Health-gated
rather than build-gated: the model cannot read its own deck quality, but a
player at full hull who has found a set piece engages it and a player at
half does not. Damage banked from a previous engagement makes the fight
strictly better, so the bar drops with the hellbender's own hull.
```

Inside `choose_jump()`, above `limited = false`:

```text
IN RANGE, NOT LINKED. `links` is the graph the chart DRAWS; it is not the
graph the ship flies. `can_jump_to` is `reachable_from` plus fuel, and
`reachable_from` is a radius that never consults `links` -- the chart's own
neighbour list is `in_range()`, which is what the player picks from.

Routing on links made the simulator play a narrower game than the one that
ships, and it showed: the policy running out of charted options was being
counted as the run ending, and 46% of those ships could still fly.
```

Inside `choose_jump()`, above `if not sideways.is_empty():`:

```text
NO WAY DOWN FROM HERE, so walk the ring until there is one. Since sparse
coreward links landed, most systems have no door and this is the ordinary
case rather than an edge one -- the old fallback picked at random from
every link including BACKWARD ones, which on a sparse map is a random walk
that ends when the fuel does. Measured before this: 70 jumps at an average
danger of 1.8, which is seventy hops without leaving the rim.

Prefers a neighbour that can itself descend, so the walk is toward
something rather than merely away. These hops are travel, not farming, and
deliberately do not count against FARM_LIMIT: a limit on how much you farm
should not also be a limit on how far you may walk to leave.
```

Inside `choose_jump()`, above `var doors: Array[int] = []`:

```text
ALSO IN RANGE RATHER THAN LINKED, for the same reason: "can this
neighbour get further in" is a question about what it can REACH.

This is the expensive branch -- a map-wide pass per candidate -- but it
now almost never runs. `forward` is only empty when nothing deeper is
in radius at all, which a radius reaching several rings rarely manages.
```

## Card scoring

Inside `score()`, above `if (c.heal > 0 or c.heal_scale > 0) and Run.hp < Run.max_hp() * 0.5:`:

```text
Repair, and it RISES AS THE HULL FALLS rather than sitting at one number.

The flat 75 modelled a player who repairs when convenient. It ranked below
brace and venting at every level of damage, so at three hull the model
braced against a hit it could not survive instead of buying the turn that
would let it. That is not a competent player, and the repair cards are now
scaled on hull missing — see CardData.heal_scale — so the card the model was
declining is the biggest one in the deck exactly when it declined it.

Below a fifth of your hull it outranks everything except a lock that is
already paid for. Between a fifth and a half it sits where it used to.
```

Nov 16, the Thalpyr audit's three pilot flaws, fixed in `best_card()` and `score()`:
the heat projection took off dissipation, but nothing sheds at end of turn now, so
it planned 1 heat short. The ceiling dropped whenever the enemy had 30 hull or less,
so a losing ship burned its last hull on cards that did not kill; it now lifts only
for a card that finishes the enemy (`_kills`). And every energy card scored 95
whatever the heat; one that would take you over the cap now scores as its other half.

## Hand choices

Dec 7, the Probate balance study (tk-scratch/probate-balance/STUDY.md, Jon's YES to
porting it). The sim and the bot answered a discard or decommission with
`Combat.best_choice`, which takes a malfunction and otherwise the card with the
highest energy cost: in most hands that is the best gun. A player gives up the card
they least want to play. `choice()` takes a malfunction first, then the card `score()`
ranks lowest right now, with energy cost as a small tiebreak.

It matters for the manufacturers whose cards decommission: Probate has four (Part Out, Bale
Out, Cannibalise, Gut the Deck), Thalpyr three (Melt Down, Render, Incinerate), Korvan
none of its own (the shared Scuttle has one). In main's shopper runs, Probate runs that
played Bale Out won 2.5% against 8.8%. Over 800 runs a cell the fix moved Korvan 5.0 to
4.6 and Thalpyr 2.4 to 2.1, inside the noise, and Probate up by 1.7 points.
`Combat.best_choice` stays as the harnesses' plain answer.

## Shopping

Above `func shop(n: MapGen.MapNode) -> void:`:

```text
Dock. Sell first, then spend — which is what a player does, and which is the
only order that lets a hold full of salvage pay for the repair.

The model deliberately does NOT buy stock to resell. Trade routes are a
strategy the player can find; assuming a competent player already runs one
would report a win rate for a game nobody has played yet.

THE LAB FIRST (science): film and relics the board still wants are read
before the counter can buy them, and the board's steps cost only DATA, so
they are bought there too. AUGMENT costs credits as well, so it waits until
the hull and the tank are seen to (`augment`, last).
```

## Risk policy

Above `var risk_averse: bool = false`:

```text
Whether this pilot declines long odds.

The second policy `ENCOUNTER_REBUILD.md` §8 asks for. A greedy model takes
every check it is offered, which overstates income and makes the shortfall
ladder look free; a risk-averse one refuses below `RISK_FLOOR` and pays for
the caution in what it never collects. Running both is how the exclusivity
dial gets argued with rather than assumed.
```

Above `var checks_avoided := 0`:

```text
How often caution took the safe line instead of the check.

`declined` counts walking away from an option ENTIRELY, and it measured
nothing: a cautious pilot almost never does that, it takes the unchecked
fallback instead. So the two policies differed by eight points of win rate
with an identical `declined` of 0.00, and the number that was supposed to
explain the gap could not see it.

This is what caution actually costs, and what it buys.
```

Above `const RISK_FLOOR := 0.45`:

```text
The odds a cautious pilot will not go below.

`SkillCheck.ODDS` is [1.0, 0.65, 0.40, 0.20, 0.05] by shortfall, so 0.45 sits
between one pip short and two: this pilot takes a check it is one under and
declines one it is two under. Not a ruling -- a starting point for the sweep
§8 asks for.
```

## Option taking

Above `var fight_cb: Callable = Callable()`:

```text
Runs a fight the way this harness runs fights, and reports whether we lived.

Injected because a policy has no Combat of its own and should not: the sim
owns the loop, the postfight sampling and the turn cap. Left invalid, fights
are counted and not run -- which is a measurement of a different game, so any
harness that reports a win rate must set this.
```

Above `func take_options(n: MapGen.MapNode) -> Dictionary:`:

```text
Take what this system offers, and report what was left behind.

GROUPS ARE THE POINT. Taking an option marks its group spent and every other
option in that group becomes unavailable -- so a grouped system is a system
where arriving rich means choosing what to leave. `forgone` counts exactly
that, and it is the number §8 says the model must be able to report.
```

Inside `take_options()`, above `if bool(res.get("fight", false)):`:

```text
AND NOW THE FIGHT, if the outcome opened one. This used to be counted
and skipped, which was defensible while FIGHT was still a node type and
the sim fought there instead. It is not defensible now: fights exist
ONLY as option outcomes, so skipping them meant simulating a game with
no combat in it -- 0.2 kills a run, and a win rate measuring the wrong
game. `fight_cb` is the sim's own `_fight`, handed in because Policy
does not own a Combat.
```

Above `func _choose_line(opt: Dictionary) -> int:`:

```text
Which line of an option to take, or -1 to walk away.

Prefers a check this pilot will pass over a flat effect, because the checked
bands are where the payouts are -- but only when the odds clear the floor. A
cautious pilot falling back to the unchecked line is the whole difference
between the two policies.

A science event goes to `_choose_science` first: its lines are a reading
that burns fuel and a buyer's credits, which this rule cannot weigh.
```

## Beeline pilot

Above `var beeline: bool = false`:

```text
THE BEELINE PILOT (`-- sim beeline`, balance/run-length, Oct 22). Kevin, the
first outside playtester, reached the core in seven jumps; the gate's pilot
farms rings on a coin and never does. This one always flies the deepest star
it can see, reach and afford (the core above everything), the cheaper of two
equally deep. Its one concession to fuel: below a third of the tank it flies
to the deepest dock in reach instead, if one is, and tops up there (`shop`).
`dash` (with `-- sim dash`) also walks past every option on the way in.
```

## Science

Nov 28 (DATA gone, direction A): false is a pilot that takes no reading and never spends at
the Lab. A reading is one line now, so there is no credits line to fall back to: off, the
pilot declines it. Everything below about DATA and the buyer's line is from before.

Above `var science: bool = true`:

```text
SCIENCE (Phase 12, Jon's picks 1A 2B 3A 4B, and "science costs fuel"). False
is a pilot that takes every reading's credits line and never spends DATA:
`-- sim science=off` (with `Run.science_off`, the world main rolls) and
`-- sim science=ignore` (the world keeps its readings; this pilot sells them).

EVERY SCIENCE RULE BELOW DRAWS FROM NO STREAM, `pilot` included. A reading is
taken or sold on what the ship holds, and the Lab is a list in a fixed order,
so a run with science off flies exactly the run main flew.
```

## What science did this run

Nov 28: `met` readings taken, `refused` readings the fuel gate shut, `fuel` burned on them;
`hauls` the desk's materials by grade (common to legendary) and `haul_points` their Lab worth;
`steps` / `step_points`, `augments` / `aug_points` and `grades` / `grade_points`, what the Lab
took for each. No DATA counters, no film or relic.

Above `var sci: Dictionary = new_sci()`:

```text
What science did this run, for `HeadlessSim._report_science`. Reset by
`begin_run`. `met` readings come to, and which line was taken (`careful`,
`risky`, `credits`); `refused` a reading's DATA lines the fuel gate shut;
DATA by where it came from (`data_careful`, `data_risky` out of the events,
`data_film`, `data_relic` out of the Lab's bench); `fuel` burned on readings;
`augments` and what they cost (`aug_data`, `aug_credits`) and put on
(`affixes`, name to count).
```

## The fitted part in slot a

Above `static func _worst_fitted(slot: ModuleData.Slot) -> ModuleData:`:

```text
The fitted part in `slot` a better find would replace: the cheapest.

AN AUGMENTED PART IS NEVER THE ONE, unless it is the only part in its slot.
The Lab's work on it (DATA and credits, once per part ever) is not in its
scrap value, which AUGMENT leaves alone, so measured by price alone the pilot
would melt what it just paid for. With science off no part is augmented and
this is the old cheapest-in-the-slot.
```

## The lab

Nov 28: the Lab is paid in materials (`Science`), never credits. At a dock: the board first
(`research`, cheapest step, as before, so routines come at the pace the DATA-era sim had),
then the grade step when what is left covers it (an artifact pays it whole), then AUGMENT with
what remains. The board first because a step is 4 to 15 points and the grade 12 to 30: a pilot
that saved for the grade would hold its points for several docks and buy no routine meanwhile.
The bench and its DATA recipes are gone.

Above `func lab(n: MapGen.MapNode) -> void:`:

```text
THE LAB, at a dock (science, plan S12). The one entry the bot and the sim both
call, so they stay one pilot: DEVELOP FILM and READ FOR DATA while the board
still wants DATA, then the board's steps (`research`). Both cost only DATA and
materials, never credits, so nothing here competes with a repair or the tank.

The bench's old matches (a hull patch, fuel cracking) went with their
recipes; RELIC ANALYSIS (40 credits for a part) is a build decision this
pilot has no opinion on, so a relic the board has no use for is sold.
```

## Augment

Nov 28: paid in points (`Science.augment_cost`), not DATA and credits, so the credit reserve
no longer gates it. It runs inside `lab`, before `sell_hold`, while the materials are aboard.

Above `func augment(n: MapGen.MapNode) -> String:`:

```text
AUGMENT, when no step of the board is affordable: one part a visit. The most
valuable fitted part not yet augmented (`Market.base_value`), and of the three
the Lab offers it the first in `AUGMENT_ORDER`. Never Lightened (-1 HUL) under
60% hull. Never below FUEL_RESERVE credits, the reserve the tank keeps. Returns
the line, or "" when nothing was done.

THE PART'S PRICE DOES NOT MOVE (pick 3A): `Science.augment` leaves
`scrap_value` alone, so this buys strength and never resale.
```

## A science events line

Nov 28: one line, taken whenever science is on and the fuel gate is open; refused (and counted
in `refused`) when the gate is shut, declined with science off. A material always sells or feeds
the Lab, so there is no point at which a reading stops being worth its fuel.

Above `func _choose_science(opt: Dictionary) -> int:`:

```text
A SCIENCE EVENT'S LINE (plan S12). Three lines: careful (`burns`, no check),
risky (`burns` and a check), and the buyer's credits (no `burns`).

Credits when this pilot has science off, when the board wants no more DATA
(`wants_data`), or when the fuel gate is shut (`OptionResolve.fuel_ok`, the
same gate the card greys: a reading never takes the tank under the way out).
Otherwise risky while the hull is above half (and, for the cautious pilot,
only at odds of RISK_FLOOR or better), else careful. Draws from no stream.
```

## The desks haul

The sim plays no mini game, so `desk_haul` stands in for the desk: right after a reading
resolves it pays `ScienceHaul.pay` at the grade `DESK_SCORE` (0.6) earns under the site's
ceiling, into the hold as a player's haul lands. 0.6 is a middling player: under a rare
ceiling it pays uncommon, under epic rare, under legendary rare. A fixed number, no stream, so
a run with science off still flies exactly the run main flew. The material row itself comes
off `Rng.derive(&"science_haul", index)`, as in the game.

## Materials kept for the lab

`sell_hold` sold every material at every dock, which was right while materials only sold. Now
the Lab is paid in them, so the pilot keeps the richest materials up to what the Lab could
still take (`lab_wants`: the rest of the board plus the grade steps left) and sells the rest.
With science off it keeps none, as before. A person does the same: they carry what the Lab
wants and sell the surplus.
