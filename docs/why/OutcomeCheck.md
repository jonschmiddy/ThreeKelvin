The reasoning behind `tkg/scripts/sim/OutcomeCheck.gd`; each heading is referenced from the code by a `Why:` line.

## Outcome check

What an event's result says you ended up with, checked against what actually moved. Shared by
`-- localeventtest` (every choice of every option, on a bare drawer) and `-- sheet=OutcomeTest`
(real outcomes on the real LOCAL, with the HUD).

The expectation is read off the run, not off the result's own words: the ledger either side of the
choice, the system's pile, the hold and the found frame, diffed here. A check that read what
`OptionResolve` put in the bill would agree with itself whatever the run did.

The numbers: the reward stack over your ship (`ShipChoices.result`) has a row for each of the five
stats that moved (credits, heat, hull, fuel, DATA, in `EncounterDrawer.BILL`'s order), its change
alone ("-5 HULL"), and none for a stat that did not move. A thing that landed on the pile is never a
row: it is the "+N ITEM" word you press to open the pile.

The boxes (fit means nothing overlaps): once the stack is laid out over a ship, every row and word
apart from every other, and none on the event tag. On the bare drawer `-- localeventtest` uses there
is no ship to lay it over, so only the words are checked there.
