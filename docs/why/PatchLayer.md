# PatchLayer

## The layer

Above `class_name PatchLayer`:

```text
PROBATE'S DAMAGE AND PLATES, DRAWN AS THE MOCK JON APPROVED (Dec 1, "patching
is great"; the patch mock's app.js, in tk-scratch, is the
source of every number here). One layer serves both places it shows:

LOCAL (SectorScreen's ship, `live` false): the spots and plates only, with the
ember glow in open holes and their smoke. No ring, no tag, no pointer, no
click: a click on the ship still opens the cutaway (Jon: patching "Should only
be in the cutaway").

The cutaway (`live` true): pointing at an open spot rings it in the game's mark
ink and tags it "+5 HULL  -5 SCRAP"; one that cannot be patched gets no ring
and says why (AT A STATION, NO SCRAP). A click asks `RunState.patch`, which
applies at once; the picture then plays it: the plate drops and thuds with a
puff of grit (0.1 s), a bead runs round its edge with sparks and torch light
(1.0 s), a short hold (0.35 s), and the seam cools white, orange, brown over
1.4 s. Clicks queue. HULL counts with the bead (`SectorScreen.shown_hull`).
Since Dec 2 there is no SCRAP on the HUD: scrap is piles in the hold, a patch
takes its 5 from them (small piles first), each pile shows its own count, and
NO SCRAP blinks the hold's piles red (`Sig.scrap_short`; the hold's edge when
there is no pile).

Under the view's parts (`attach` puts it first among the view's children), so
a part drawn over a spot covers it, and the cutaway asks its parts before a
spot: a press on a part lifts the part, never patches (Dec 1, the module
covers the hole). Nothing a player clicks moves.

The damage and plate pixels are an image built by `PatchArt` only when a spot
changes (a plate dropping, a spot opening or closing), never per frame. Light
is a child drawn additively, stepped and dithered as the mock's.

Your own ship only: a partner's view draws none (no PROTOCOL change).

ROUGH PLATES (Jon, Dec 1, "YES!" to the rough take over the mock's neat red,
bronze and white ones): three greys that do not quite match, a torn edge that
steps in 0 to 2 px a run at a time, a scorched bead all round with soot off
it, and 6 to 8 rivets not all in line. Every random choice is drawn from the
spot's own seed (`look`), so a plate is the same every frame, every rebuild
and after a load.

A MINIMUM SIZE (Jon, Dec 1, "Yes"): a hole's radius is at least 6 px on
screen, so a plate is at least 21x18. The heavy's cutaway opens at 1x and its
spots were half the size of the others'; the 2x views are already past the
minimum and do not move. The image is built in the sheet's pixels, so the
minimum depends on the zoom; the cutaway builds its layer before it pushes in,
so the layer rebuilds whenever the zoom moves the minimum (`_built_r_min`).
```
