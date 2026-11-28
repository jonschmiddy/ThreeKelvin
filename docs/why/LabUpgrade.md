The reasoning behind `tkg/scripts/ui/LabUpgrade.gd`; each heading is referenced from the code by a `Why:` line.

## The labs upgrade page

Jon, Nov 18: the RECIPES page (RELIC ANALYSIS, DEVELOP FILM, READ FOR DATA) was from the DATA era
and "we were doing something different"; it is replaced by a ship GRADE UPGRADE page, C to B to A
to S, paid in science points. "Artifact materials pay for a whole grade step. That will be a nice
surprise for players." Nov 19: every Lab tab is paid in materials only, never credits.

The page is laid out in the Lab's own hand, as AUGMENT is: the hull as the Lab's phosphor on the
left (`LabAugment._phosphor` of the hull's sprite at its grade), the grade you have and the next
in two rings joined by a dashed line (the board's own way of showing "next"), the numbers that
move under them (`DB.at_tier`'s deltas: max hull, heat cap, mounts, reactor, cooling, and any
perk the grade adds), and the strip with its UPGRADE key, whose bill is the step's points
(`Science.grade_cost`). The key opens the hold to pay (`LabPay`); the rule itself is
`Science.grade_up`, so the page holds no price of its own.

The words say the two things a player would worry about: the hull keeps its damage (a step is
not a repair) and the parts stay fitted (a step only ever adds mounts).
