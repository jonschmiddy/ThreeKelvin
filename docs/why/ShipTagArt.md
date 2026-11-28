The reasoning behind `tkg/scripts/ui/ShipTagArt.gd`; each heading is referenced from the code by a `Why:` line.

## The desk tag and the result box

Jon, Nov 28, direction A on the Science Revisit page ("Finish materials, and show the pay before
you go"): a science site is a place, not an event with a buyer. On LOCAL it is one DESK bracket on
your own ship's bridge, and its tag shows the pay before you go: the flask and the site's name,
the game's one line (SCAN, THEN DIG.), the source's container (`MaterialArt`) and five tier pips
lit up to the ceiling this site can pay and dark past it. NOT NOW sits on the bow, as every event's.

His one change to A: no bottom bar for the result. The result is ONE box over the ship listing what
you got and what you paid ("HELIUM DUST · RARE", then "-2 HULL  -1 FUEL"), and the haul rises in its
tier's colour from the ship into the box and drops into the hold. The same box replaces stage 2's
floating "+38 CREDITS / +1 ITEM" rows for every event, so science and events read alike. Where the
result left things on the system's pile, the box is the way to them: it is pressed to open SECTOR
LOOT, and says TAKE on that row.

The box is laid where the old reward stack was (`ShipChoices._lay_stack`), off your ship's drawn box
as it is each frame, so it follows the ship wherever LOCAL puts it (stage 2 moves it 18 px on main);
nothing here knows the ship's height.
