The reasoning behind `tkg/scripts/sim/TagClearTest.gd`; each heading is referenced from the code by a `Why:` line.

## Test purpose

Jon, Dec 8, on a Graevor medium on LOCAL: "Can there be a little more space btween BRIDGE: SCAN SECTOR
and the ship? It's blocking the ship lol". The tag stood `LEAD` over the hull's own ink
(`ShipView.ship_rect`), and the turret that rises above that ink was under it.

The harness flies every flyable manufacturer's light, medium and heavy (`Unlocks.CHAIN` with its own
hulls: Graevor, Pyrath and Orvaken today) on the real LOCAL, idle, and waits for the tags to fade in.
Then for 150 frames (two of the bob's swings) it measures every tag on a part against the ship as
drawn that frame: `fitted_rect_global` (the hull's ink and every part on it, where the bob has them)
merged with each engine's cruise flame box (`flame_reach`). It is measured independently of the
layout's own `ShipView.drawn_rect`, which takes the bob out. Every tag must stand `LEAD` or more off
it, and none may move with the bob. A tag lit by the tutorial's cue keeps its box (its outline is
drawn inside it), so it clears the ship as the tag does.

`shots=<dir>` in a window saves each ship at game scale, its first tag plain and lit.

With the layout measured off the hull's ink alone (before Dec 8) it fails on four of the nine: Graevor's
light (its BRIDGE tag 8 px into the turret), medium (3 px off), heavy (7) and Orvaken's medium (7). With
the fix the closest is 16 px (18 at rest, less the bob's 2).
