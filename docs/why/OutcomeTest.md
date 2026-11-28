The reasoning behind `tkg/scripts/sim/OutcomeTest.gd`; each heading is referenced from the code by a `Why:` line.

## Outcome test

What you end up with, on the real LOCAL with the real HUD and theme:
`godot --headless --fixed-fps 60 --path . -- sheet=OutcomeTest`.

The real outcomes `OutcomeCheck.find_cases` finds (Jon's lifepod, credits and a part, credits and
fuel, a part alone, nothing, credits alone, the most changes, a science reading's fuel alone), each played through LOCAL as the map's GO asks for it, the choice taken, the
result on your ship. The reward stack over the ship (`ShipChoices.result`) holds a row for each stat
the run moved, in the bill's order ("+60 CREDITS", "-5 HULL"), and nothing for a stat that did not
move; a "+N ITEM" to press when something landed on the pile (Jon, Nov 15: a count, not pictures);
and its rows and words keep off each other and off the event tag (`OutcomeCheck.check`).

History: until Nov 28 this tested the band's outcome table, look D (Jon, Oct 19), and before Nov 14
looks A, B, C and E with C's flights to the HUD. Stage 2 of the ship layout deleted the band; git has
the old test (51d2d5cc for the five looks).

## The lab sheets row

Nov 28: DATA left the bill, so the sheet's row is the reading's fuel alone ("-2 FUEL", the card
"FUEL -2"), and the widest case is the four stats left. The reading with a toll went with the
risky line: a comet's toll needs a caught spot, which `find_cases` does not fly. The note below is
from before.

The lab sheet's row (Jon's 2A, Nov 4: DATA a fifth stat in the result): the reading's result on the
real LOCAL, its bill made the sheet's own (fuel 40 to 38, DATA 16 to 21). The stack reads "-2 FUEL",
"+5 DATA", and the line the map's card keeps for it says "FUEL -2 · DATA +5". No reading pays exactly
this (fuel 2 is tier 3, which pays 8), so the real case's own rows are `_looks`'s. All five stats at
their widest (HULL -28, FUEL -2, CREDITS +72, DATA +28, HEAT +3) go through the same check.
