The reasoning behind `tkg/scripts/systems/Science.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## The labs services

Above `const AUGMENT_DATA := 5`:

```text
THE LAB'S SERVICES (Phase 12, science; Jon's picks 1A 2B 3A, Nov 4): the
board's steps, AUGMENT and STRIP. No UI here; the Lab screen (plan S9) reads
these and draws them.

Static, like Fabricator, and for the same reason: every rule about what the
Lab sells and what it costs lives in one file the screen, the hints and the
sim pilot all call, so none of them can disagree about a price.

EACH SERVICE WRITES ITS OWN LOG LINE AND RETURNS IT, or "" when it refused
and nothing moved. The caller plays a sound on a non-empty line and logs
nothing, because `Run.buy_step` already logs the board's line itself and a
screen that logged it again would print every purchase twice. (Fabricator's
DEVELOP FILM and READ FOR DATA are bench recipes and keep the bench's way:
`Fabricator.make` returns the line and the caller logs it.)

EVERY SERVICE REFUSES WHILE `Run.science_off`, the sim's control cell
(`-- sim science=off`), so a pilot that wanders into a Lab there can spend
nothing a run without science could not.

WHAT AUGMENT IS (pick 3A): one more affix on a part you own, picked from
three, ONCE PER PART EVER. The part keeps its price (`scrap_value` is set at
the drop and nothing here touches it) and its cards (no affix moves a card;
see AffixData). STRIP takes any one affix off, the Lab's or a rolled one,
and leaves the AUGMENTED mark, so a stripped part can never be augmented
again (open call 10).
```

## The three affixes this lab offers

Above `static func augment_offer(m: ModuleData, n: MapGen.MapNode) -> Array[AffixData]:`:

```text
The three affixes this Lab offers for this part.

FROM `LAB_AFFIXES` ONLY: never Cryo-Lined (heat capacity is a thermal
module's job) and never Deregulated (contraband), and never one the part
already has. Drawn the way loot rolls them (`LootGen._roll_affixes`): an
even pick, with a scarce affix (Bus-Fed, weight 0.35) refused that often and
dropped from the draw rather than tried again.

THE SAME THREE EVERY TIME YOU LOOK (open call 11). Off its own derived stream,
keyed to the station and the part (its id and the scrap value it dropped
with, which nothing writes after), and stored nowhere: closing the Lab and
opening it again cannot reroll it, and drawing it moves no stream the world,
the loot or a fight draws from. Another Lab may offer a different three,
which costs a trip.

NOT KEYED TO THE AFFIXES THE PART HAS. The Lab ranks all of its affixes for
this part once (`_offer_order`) and offers the first three the part lacks,
so STRIP cannot buy a fresh three: taking an affix off can only let that
same affix back into the offer, in the place the ranking already gave it.
```

## Add affix a to part m

Above `static func augment(m: ModuleData, a: AffixData, n: MapGen.MapNode) -> String:`:

```text
Add affix `a` to part `m`. `a` must be one of this Lab's three for the part
(`augment_offer`), so a caller cannot hand in Deregulated.

A NEW ARRAY, never an append in place: the affix list may be shared with
the template it was duplicated from. `ship_changed` lets RunState move the
hull with a fitted part, so 40/40 with a Reinforced added reads 47/47 (the
damage carried, as fitting a plate does).
```

## Whether affix a can come off

Above `static func can_strip(m: ModuleData, a: AffixData, n: MapGen.MapNode) -> bool:`:

```text
Whether affix `a` can come off part `m` here and now. Any affix, the Lab's
or a rolled one, on any part of yours, as often as you pay (open call 10).

REFUSED WHEN THE REACTOR WOULD COME UP SHORT. Taking a reactor pip off a
fitted part (Bus-Fed, Deregulated) lowers the level the fitted parts are
measured against; a strip that left them drawing more cells than the
reactor has would run a ship `can_power` would never have let you build.
```

## Points

Jon, Nov 18 to 19, final: every material converts to plain points, rarer giving more, with no
bonus for a material whose source matches the upgrade ("This is sooo complex. IDK", then "Yes"
to dropping it). Every Lab tab is paid in materials only, never credits: AUGMENT's credit fee
and STRIP's went with DATA (Nov 28, direction A on the Science Revisit page).

The numbers are a first cut, not measured: common 1, uncommon 2, rare 4, epic 7, legendary 12,
exotic 10, contraband 3, artifact 20. The board keeps the DATA era's 4 / 10 / 15 as points,
AUGMENT 6 and STRIP 3. A run's science sites pay one material each and every other material
(wrecks, fights, mining) feeds the Lab too, so points come faster than DATA did; a material
spent here is also one not sold, which is the cost.

Paying is from the hold, with no stored balance (Jon picked 1, Nov 18): the screen collects the
materials you drop, and `pay` takes them only once they cover the bill. `cheapest` is for a
pilot that does not choose (the sim, the bot, tests): low grades first, so rare ones stay.

## The grade step

The RECIPES page is gone (Jon, Nov 18) and its place is the hull's grade, C to B to A to S,
paid in points: 12, 20, 30. "Artifact materials pay for a whole grade step. That will be a nice
surprise for players": on a grade step an artifact counts as the whole bill (`paid`'s `whole`).

The new hull is the catalogue's frame (`DB.hull_frames`, matched on manufacturer, weight and
name) at the next grade through `DB.at_tier`, never `at_tier` of the hull you fly: that one is
already scaled, and scaling it again would compound. The damage carries over (max minus hp),
so a step never heals.

Nov 28, Jon's 1B on the balance page: every material pays half again its base, rounded half up,
prices and ceilings unchanged: common 2, uncommon 3, rare 6, epic 11, legendary 18, exotic 15,
contraband 5, artifact 30 (and a whole grade step). "But let's call them something other than
points": the player reads `WORD` (SCIENCE for now, "COSTS 10 SCIENCE"), one constant, while the code
keeps "points" as its own name.
