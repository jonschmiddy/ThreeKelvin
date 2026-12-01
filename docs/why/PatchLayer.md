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
1.4 s. Clicks queue. HULL and SCRAP count with the bead
(`SectorScreen.shown_hull`, `HudBar.shown_scrap`).

Under the view's parts (`attach` puts it first among the view's children), so
a part drawn over a spot covers it, and the cutaway asks its parts before a
spot: a press on a part lifts the part, never patches (Dec 1, the module
covers the hole). Nothing a player clicks moves.

The damage and plate pixels are an image built by `PatchArt` only when a spot
changes (a plate dropping, a spot opening or closing), never per frame. Light
is a child drawn additively, stepped and dithered as the mock's.

Your own ship only: a partner's view draws none (no PROTOCOL change).
```
