The reasoning behind `tkg/scripts/sim/LocalEventTest.gd`; each heading is referenced from the code by a `Why:` line.

## Event band checks

Every authored option, opened and resolved through LOCAL's event (`LocalEventDrawer`, on your ship
through `ShipChoices`), the one place a choice is taken: `godot --headless --path . -- localeventtest`.

For every option in `OptionTable` and every one of its choices, on a fresh copy of one system: it opens
(its text, one label per choice), the choice resolves through `OptionResolve` (the one rule), and the
result shows how it went: the bridge's SCAN SECTOR, or LEFT ALONE with CHOOSE AGAIN for a walk-away,
or THEY ARE FIRING for a fight with something to read, or straight to the fight (`fight_now`), or the
game over. A science reading's result is never a fight. A choice you could not afford (credits, a
material you are not carrying) is given what it wants first, so every branch is reached. The screens a
fight or a death would open are not opened (`LocalEventDrawer.quiet`).

And what you end up with: each result's reward stack held to what the run actually moved
(`OutcomeCheck`: the ledger, the system's pile, the hold and the frame, diffed).

The heading keeps its old name (the band, until Nov 28) so the code's pointer stays put.

## What a reading burns is on

What a reading burns is on its label (`EncounterDrawer.choice_note`), on your ship, for every science
event. With a full tank each `burns` label's price line ends "· N FUEL" after its odds ("N FUEL" alone
on the careful line), N the reading's own `OptionTable.science_fuel()`, and it can be pressed; the
credits line says nothing of fuel. With exactly the way out plus the reading in the tank the label is
still live and still reads "N FUEL" (the gate's edge). One fuel short of that, each `burns` label reads
"NEEDS N FUEL + K TO LEAVE · YOU HAVE M" (K the way out `Run.fuel_floor()` keeps, M the tank), in
FLARE, and cannot be pressed; the credits line still can.
