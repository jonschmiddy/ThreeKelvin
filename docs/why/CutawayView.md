The reasoning behind `tkg/scripts/ui/CutawayView.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Cutaway

Above `signal closed`:

```text
THE CUTAWAY (Jon: "THE CUTAWAY IS CLEANNNN."; scratchpad `local_role/cutaway`
and notes section 4). On LOCAL, out of a fight, click your own ship: the
camera pushes in on it -- the scene itself, LOCAL's or the yard's, zoomed onto
your ship (Jon: "can we actually just zoom into the scene?"),
every fitted part lifts off its mount on a dotted leader line to a labelled
tag, empty mounts show as rings, and the LEFT PANEL slides in: the ship's
name (and a pencil to rename it), its hold, its numbers, perks
and any malfunctions, the R and F keys, and DONE. Point at a module anywhere -- the hold,
the hull, the popup -- and the MODULES page's own popup for it shows beside
it. SECTOR LOOT on LOCAL's bottom bar (left showing under the cutaway) opens
this system's own pile in a popup beside it. A wreck is not opened from in
here: a click on it is a click on the sky. Drag between the
hold, a popup and the rings on the hull. Close with a click on the ship or
the sky -- anywhere that is not the ship, its parts, tags and rings, the left
panel or a popup; with a popup open, that click shuts the popup first -- Esc
(a popup first), or DONE. A drag let go of anywhere else puts the part back
and shuts nothing.

EVERY MOVE IS RUN'S RULE (`RunState.lift_part` / `fit_at_mount` / `stow_at`),
the same calls the refit screen makes, so the two cannot disagree; the loot is
claimed through `Run.take_item` / `take_from_jetsam`, the same calls the
map's SECTOR LOOT popup (`TransferView`) makes, so taking a thing in one shows
it gone in the other. Local only: nothing here is sent over the network
beyond what those calls already send.

The hull is drawn here at the push-in's scale (2x wherever the lifted parts
and their tags fit round it right of the left panel, else 1x: a 960x540 game
has no clean 1.5x), and LOCAL's own hull is hidden while it is open, so the
backdrop the shader breaks up is the sky and everything in it but your ship.
```

Above `var scenes: Array[Control] = []`:

```text
THE SCENE ITSELF IS ZOOMED (Jon, in the yard: "can we actually just zoom into
the scene?", and then "LOCAL should zoom the real scene too"): the pictures
your ship is drawn in -- the yard; LOCAL's ships, dust and shots -- are
scaled with the push-in, 2x onto your ship in the same whole-pixel steps, and
carried so your ship in them lands where the parts are lifted from. Your ship
there IS the ship here: this view's own hull is not drawn, only the parts
lifted off it, their lines and tags. `sky` is LOCAL's sky, zoomed layer by
layer by its own depth (`LocalSky.set_zoom`). All put back on close.
```

Inside `_measure()`, above `if _src != null and is_instance_valid(_src) and Router.animating() and _src._bob_amp > 0:`:

```text
THE SHIP KEEPS ITS IDLE BOB (Jon: "the ship and modules should still be
hovering slightly"), in art pixels, so at 2x it steps two screen pixels at a
time; the lifted parts, their lines, tags and rings ride the mounts, which
follow it. Where the scene itself is zoomed, LOCAL's own ship IS the ship,
so this one takes its step from it, frame for frame (`_process`), rather
than keeping a clock of its own a frame apart. None under reduced motion.
```

## Exploded layout

Above `func _layout(kk: int, room: Rect2) -> Rect2:`:

```text
THE EXPLODED LAYOUT, in sprite pixels at scale `kk`, inside `room` (screen
px, the hull centred in it). Each fitted part goes to the NEAREST place --
straight out first, sideways costing a little more -- where it and its tag
are inside the room, off the hull's own pixels and clear of every part, tag
and ring already placed; its tag beside it (toward the hull's middle first)
or above or below it, which is what lets parts stack in narrow columns off a
heavy's nose and tail. Then each empty mount's words: near its ring, or, where
there is no room near it, in the nearest clear space with a leader to it.
The boxes are the ones `MountPoints` draws (`tag_box`, `label_box`), so what
is kept apart here is what is on screen. Written into the mounts widget
(`lift`, `tag_side`); `_layout_ok` says whether everything found a place.
Returns the whole picture's bounds, in sprite px. Skipped when nothing it
reads has changed: a move in the hold is a `ship_changed` too (#34).
```

Inside `_layout()`, above `_words_ok = true`:

```text
AND WHERE THERE IS NO ROOM NEAR THE RING, THE NEAREST CLEAR SPACE, with a
1 px leader back to it (Jon: "There is no text for an empty utility, just
empty systems and empty weapons."). The ring used to keep itself alone
here, and "EMPTY UTILITY" -- the widest of the three words, on mounts set
deep in the hull's middle -- never once found room within the near reach,
so the utilities lost theirs on every hull and the heavies' inboard guns
and systems with them. Still never on the plating, another word, a part, a
tag or a ring, and the leader crosses none of them either. Kept out of the
bounds the picture is centred on, so no word set out here moves the ship
or anything on it; inside the room as it really lands.
```

## Balanced layout

Jon, Dec 15, on the Nova's refit view: "the coolant line and hull plating modules sit right on top of each other.
Having the hull plating positioned more on the bottom would be more balanced." Nearest-first put four of the
Nova's five parts above the hull (HULL PLATING stacked over COOLANT LINE) and one below. After every part has
its place, `_balance` counts the parts above and below the hull's middle row; while one side holds two more than
the other, the system or utility on that side mounted nearest the other side moves to its nearest clear place
there (`_spot_for` with a side, the same search and clearances), each part at most once. Guns never cross: a top
gun drawn under the hull read wrong (the Pyrath light's Ember Lance went 94 px down).

A part crosses only to a place at most `CROSS` (1.15) times as far out as where it was, by `_offsets`' own measure,
or the next part is tried. Without it the Picker's RANGING SCOPE, beside the hull at mid height, jumped over the
top and stacked on its COOLANT LINE, the fault Jon named. Measured on all 30 layouts that crossed with no bound:
the mirror moves (a part pushed far out on one side by crowding, with room as close on the other) all came in at
1.00 to 1.07; the bad ones at 1.30 to 2.04.

Measured on every startable manufacturer's light, medium and heavy, launch kit at C, B, A and S and every mount
full at C and S (126 layouts): 24 changed, every one to within one part of even; the other 102 are identical
(six stay uneven, nothing on the fuller side having a place close enough across). At launch that is the Nova and
the Pyrath medium (HULL PLATING below), the Orvaken light at C and B (SIGNAL BOARD above, beside the COOLANT
LINE), and Rasken's and Heskard's lights (COOLANT LINE below).

## Exhaust lanes

Above `func _exhaust_lanes(ink: Rect2, rs: Rect2) -> Array[Rect2]:`:

```text
NOTHING LIFTS OUT OVER THE FLAME (Jon, Nov 19, "Can you fix that?"): with his new
Graevor points, the medium's rear mid-height system mount at S lifted its HULL
PLATING straight back past the stern, onto the exhaust between the two nozzles,
its last letter in the flame's dither. The layout only knew the hull's pixels,
the room, and what it had placed; the coded flame is drawn on its own layer
(`ShipView._draw_flame`), so to the layout the space behind the stern looked
empty, and "straight out" from a stern mount is straight into the plume.

The rule: each engine's flame box (`ShipView.flame_reach`: every pixel any frame
of the loop lights, and the sparks, at CRUISE -- the burn LOCAL's parked ship
shows, which the cutaway's own ship takes from it -- and fixed at that, so no
part moves when the burn changes under an open cutaway) is run out sternward to
the room's edge and seeded into `placed`, so no part, tag, empty mount's words or
leader goes in it -- on the flame, between two flames, or past the tip in line
with the jet. A part on a stern mount then finds its nearest clear place above
the top or below the belly, whichever is nearer, the same search as every other
part. Every hull with engines, every manufacturer: the boxes come off the hull's own
rig (`HullData.thrusters` -> `ThrusterFx` nozzles), not a list. The lanes are
kept out of the picture's bounds, so they never move the ship.
`-- cutawaytest` checks every startable manufacturer's three hulls at S, fully fitted,
for a part or word on a flame box.
```

## Cutaway card

Above `func _show(m: Variant, at: Rect2 = Rect2()) -> void:`:

```text
THE CARD FOR WHAT IS POINTED AT: the MODULES page's own popup for it (Jon:
"Why don't we use the old module popup (the one that's on the module page)"),
built by the same function -- `ModuleIcon.tip_for` -- so the two cannot
drift; on the theme's tooltip plate, as Godot draws it there. Beside the
thing pointed at, right of the left panel, off any open popup, never on the
thing itself; placed once when what is pointed at changes, not every frame
(the hull bobs under it). Null hides it.
```

## Left panel

Above `func _build_left() -> void:`:

```text
THE LEFT PANEL, the cutaway's only one (Jon, in turn: "Maybe we can have the
hold in a panel to the left?", "The hold AND the stats can go in the left
panel maybe?", "maybe we don't need the bottom drawer?", "no right panel",
"the hold on top and the attributes on the bottom"): the ship's name, its
hold at the hold's own cell size -- every row of every hull's hold on screen
-- its numbers, then DONE. From the cutaway's top down to DONE, never past
LOCAL's bottom bar (whose SECTOR LOOT opens this system's own pile in a popup
here); it slides in from the left with the push-in.
```

Dec 9 (Jon: "Let's remove the descriptions of each of the perks to a hover.
That way all the sections get more space. Way more space to breathe." and
"double the size of the ship name and the ship renaming icon"):

- THE PERKS are rows only: name, where it comes from, and the rule on the
  row's own hover (`Widgets.perk_row`, `ShipScreen.fill_perks`). No rule is
  ever hidden for room any more, so `RULE_AIR`, `perk_rules` and
  `rule_height` are gone.
- THE GAPS: three now, `_gap_a` under the hold, `_gap_b` over the perks
  and `_gap_c` over DONE. `_fit_gaps` gives each a third of the panel's spare
  height, so the spacer over DONE takes only the 0 to 2 px a third leaves
  (capped at 14 px since, below).
- R TO ROTATE shows only while a part is in hand, picked up or dragged
  (Jon, Dec 9: "Just have it so when a player is holding and dragging a
  module have it show 'R TO ROTATE'"; `keys_now`). R still turns a hold part
  under the pointer too, with no line for it. The key is `Keys.describe`'s,
  so a rebinding shows. There is no flip key any more (Jon, Dec 9: "You can
  remove F actually. Since we have it coded in to flip."): parts are drawn
  facing the right way, and `ModuleData.flipped` stays only so old saves
  draw as they were. The line lies over the gap under the hold grid with
  the gap's rule hidden under it (`Rule.lay`, `_sync_cover`), so nothing
  moves when it comes. The toasts ("NO ROOM IN THE HOLD FOR ...", "STORED
  ...") use the same spot and win over it while they last.
- THE NAME is FS_HEAD, twice the panel's FS_BODY, and the pencil's mark
  is as tall as its capitals, ten pixels redrawn at that size
  (`NameEdit.follow`), its box 34x22 to hit. The widest hull name, MOONRUNNER, is 119 px of the panel's 260.
  A name of your own can be 24 letters (`ShipScreen.NAME_MAX`), wider than
  the panel at this size: `_fit_name` sizes the name to what the rest of the
  panel leaves beside the pencil and cuts it with dots, so the name never
  widens the panel.

A SAFETY NET for the perks (Jon, Dec 9: "if it gets SUPER long or busy .. we
can have a scroll section for the perks?"): the rows sit in a `ScrollContainer`
(`_perk_scroll`) as tall as all of them, so on every real hull (four perks at
most) nothing scrolls and no bar shows. Only where the rows would leave the
three gaps under `SCROLL_AT` px each does `_fit_gaps` shorten it; the rest then
scroll under the wheel with the theme's thin `VScrollBar`, every row still
there and still its hover. `-- cutawaytest perks` forces eight.

THE PANEL ENDS UNDER DONE (Jon, Dec 9, asked "Is it possible to dynamically
scale the sections so there aren't lots of dead space in between the
sections?" and shown three ideas, picked B: "panel shrinks to fit: tight 14 px
gaps, and the panel ends right under DONE"). The gaps share the spare height
up to `GAP_CAP` (14 px) each and `_panel_h` makes the panel no taller than
what it holds, so below DONE is the sky. In the game's type at LOCAL's 491 px:
Graevor light C 14 px gaps and a 331 px panel, medium C 14 and 371, the fullest
(Orvaken's heavy S, a malfunction lodged) 11 px and the view's full height, as
before. The two he passed on: A, the sections growing (taller gauge rows, perk
rows further apart), still left 29 px gaps on a light; C, the hold's cells at
60 px, only fits a light's four columns.

The ship for sale (`YardSaleView`) shares the perk rows, so its rules moved
to the rows' hovers too, its name is FS_HEAD beside FOR SALE, and its spare
height goes into its three ruled gaps up to `GAP_CAP`, the panel ending under
TAKE IT.

The panel is see-through at `UITheme.PANEL_A`, as every other panel is (Jon, Dec 15: "slightly
transparent (like the other panels)"); it was 0.98, nearly solid. The cutaway's popup keeps its own.

## Cutaway popup

Above `func open_popup(h: MapGen.Jetsam, beside: Rect2) -> void:`:

```text
A CONTAINER, OPENED BESIDE WHAT OPENED IT: this system's own pile, from
SECTOR LOOT on LOCAL's bottom bar. (A wreck's bay was one too, for a round;
Jon: "Just keep the original popup" -- wrecks open LOCAL's two-grid screen,
from outside the cutaway.) Its title,
its grid (four across, three rows shown before it scrolls), TAKE ALL and a
close. Drag out of it to the hold or straight onto a ring; drag from the hold
into it to put a thing down. One at a time.

A LIGHTER SHELL THAN `TransferView`, on purpose: that screen is a whole page
with its own copy of your hold beside the container, and here the hold is
already on screen. What it shares is everything that decides anything -- the
grid (`SalvageGrid`) and the calls (`take_item`, `take_from_jetsam`,
`put_in`) -- so the two cannot disagree about what is left in a wreck.
```

## Hull outline

Above `class Outline extends Control:`:

```text
THE AMBER OUTLINE IN THE HULL'S OWN PIXELS, while the pointer is on your ship:
every clear pixel touching an opaque one, so the line hugs the silhouette and
nothing else on screen gets one. A child of the ship's view, so it rides its
bob.

FOUND ON THE GPU, FROM THE SHIP'S OWN TEXTURE. It was traced here a pixel at
a time (`get_pixel` through a lambda, five per pixel of the canvas) every
time the bob stepped: 40 ms on the main thread, a stall about every quarter
second for as long as the pointer stayed on the ship -- the hitch Jon saw as
his ship came to rest under the pointer (Oct 13). The shader asks the same
question of the texture the hull is drawn from, so it follows every repaint
for nothing.
```

The class is now a name for `MarkOutline` (Nov 9, stripped-down UI C1): the
same GPU outline in the game's one highlight colour, 2 px, shared with the
aim targets and the wrecks. Kept under this name because `SectorScreen`,
`StationScreen` and six harnesses build it here. The reasoning above still
holds; the amber is gone.

## Ash band

Above the push in `_choose_scale` and `Ash.cutaway_band`:

```text
THE EXPLODED SHIP IS CENTRED IN ITS ROOM, then moved up, never past the room's
top, until A.S.H.'s cutaway line has the rows along the cutaway's foot. Her
line there (`AshTutorLines.CUTAWAY_LINE` and the key line under it) is 74 px tall and
stands EDGE off the foot (and EDGE off the picture's outline); her top corners on a station deck are usually taken
by the yard's drones and the ships' names behind the cutaway, so a bottom
corner is the one she gets.

Nov 17, feat/graevor-zero: Graevor's new light with its full-size guns and the
yard's stands under it laid out 539x350 at 2x on the station (main's hull:
635x310). Centred in the 475 px room, that left 62 px above and below; she
needs 80, so no corner was clear and the cutaway hint came as a card
(ashtutortest: "no hint came as a card ([&"cutaway"])"). Moving the picture
up 11 px keeps it whole inside the room and gives her the bottom corners.
A picture too tall to leave the band stays as high as the room allows.

Nov 18: the band is her box, an EDGE under it and an EDGE over it. With one
EDGE only, windowed stills of her line over medium and heavy Graevor on a yard had
the outline she draws round the picture ending on the very row her box began
(453 and 453): nothing overlapped, but the two touched. 6 px apart now.
```

## Popup reveal

Inside `open_popup()`, above `if TransferView.first_look(h):`:

```text
THE SWEEP AND THE LADDER, ONCE PER CONTAINER, as on the two-grid screen.
Jon, Nov 18: every grade plays its own sound when the loot is REVEALED, on
the loot screen and in the cutaway. The popup showed its things at once and
said nothing until you took one, and then played the grade's sound on the
take -- the one moment Jon wants the plain stow. So the popup now runs the
same reveal `TransferView` runs (`SalvageGrid.scan`: since Nov 18 one thing
a second in reading order, through SpectroReveal), and the grid's `revealed`
signal rings `TransferView.ring_reveal`; its `skipped` rings
`TransferView.ring_best` once. TAKE ALL skips the reveal first.

The same flag (`Jetsam.scanned`, set by `TransferView.first_look`) decides
both screens: a pile swept on the loot screen is quiet in the popup, and one
swept in the popup does not sweep again on the loot screen. A popup closed
mid-sweep stops the rings that have not played (the grid is their host).
```

## Backdrop

Above `func _build_backdrop() -> void:`:

The scrim is the Esc menu's backdrop (`pause_backdrop.gdshader`), which breaks up whatever the screen holds behind
it by reading the screen texture. Godot copies the screen for that the first time anything in a frame reads it,
and from Dec 5 the Shipyard halls' air (`YardAtmos`) reads the screen straight after each hall's picture, before
the stands, the ships' reflections, the crew and the drones are drawn. Zoomed into the yard, the backdrop then
broke up that early copy: under your cutaway, and under the ship for sale's (`YardSaleView`), the stands and
everyone on the floor were gone (found on the Dec 6 stills; with `atmos=off` they came back). A `BackBufferCopy`
just before the scrim takes a fresh copy of everything drawn under the cutaway.

The view is also unseen until `_measure` has placed it: for the one frame between its build and its first
measure, its left panel and its copy of the ship stood at the screen's corner, which a 30 fps film caught.

## The deck

Jon, Dec 8: a deck viewer on your ship's zoomed view. It is the yard's: the same
stack of three card backs in the manufacturer's colours (`DeckStack`) and the
same fan of cards at the hand's size (`DeckStrip`), moved out of `YardInfo` so
both screens draw one thing.

THE DECK BLOCK (Jon, Dec 9: "Maybe we get rid of R turns F flips? And we just
combine both of these into that section?"): under the gauges, `DECK_AIR` px
below them, the stack at the left and, `DECK_SEP` px beside it, the mounts
line broken into three short lines (MOUNTS 9 OF 9 / 19 CARDS / 4 CARDS A
TURN). The row under the hold grid that held the stack and the keys' line is
gone; its height went back into the gaps. Jon was shown two stacks and
picked B ("the emblem on the cards is tuff"): ship select's (24x34 backs, the
emblem, 41 px), without its own "N CARDS" line (`DeckStack.count` off), as the
lines beside it count them; A was the `small` look. At LOCAL's 491 px the
fullest panel (Orvaken's heavy S fitted, a malfunction lodged) keeps 11 px
gaps with it, every perk row shown. DONE
stands alone at the panel's foot. The count is
the mounts line's "N CARDS", the deck a fight deals from (`DeckBuilder.build`:
every fitted part's cards and one card per malfunction). It and ship select's
stack read one count, `Run.deck_size`. Since Dec 8 nothing in it is free: the
chassis's two Snap Shots are gone (Jon: "Only cards come from modules. None are
just given for free.").

POINTED AT, the deck fanned over the ship's picture, right of the panel at rest, until Dec 16. Thirteen cards
across the picture's 676 px stepped 43 px apart, each showing its left side and name, and it went when the pointer
left. Jon: "it just fans the cards and you can't scrub through them. Can we open a popup instead?" Now pointing
lights the stack and a click opens every card in a popup (`DeckPopup`, docs/why/DeckPopup.md); Esc shuts the popup
before the view. A part fitted fans its cards up and sweeps them into the stack; one dropped in the hold
plays that backwards, its cards off the stack and into it (`DeckFly`, docs/why/DeckFly.md).

IT FOLLOWS THE SHIP: `_refresh` runs on every fit, lift, store and take, and
hands the stack and the strip the deck again; the strip lays itself out again
the next time it shows (at once if it is showing). `-- cutawaytest deck` checks
it.

## Elevator held out

Jon, Dec 12: "If I remove my gun from my ship when refitting it in a station, the elevator and the screen kinda go
crazy." An Orvaken light (Breaker Cannon, Coolant Line, Ranging Scope) in an Outpost's Shipyard: lifting the gun left
4 cards against a hand of 6, so `Run.ready_to_fly` refused and `StationScreen._refresh_undock` (on `ship_changed`)
relabelled the door CANNOT UNDOCK. The elevator is a child of the station's row (an `HBoxContainer`), and the cutaway
held it out by its `position`, which the row owns: the label's change made the row sort, the sort stood the elevator
back at x 0, and `YardEdge` keeps it at z 1 and fully opaque while the yard is zoomed, so it drew over the left panel
(only the gauges' numbers, the perk's source and DONE showed past it). Any other sort of that row while the cutaway
is open would do the same. (The same day a short deck stopped holding the door, so the gun off no longer relabels
it; the guard stays for any other sort.)

So the cutaway listens to the row's `sort_children`, which Godot sends after the row has placed its children: the
place the sort gave the elevator is its rest now, and `_slide` puts it out again in the same sort, before anything
is drawn. Close lets go of the row and puts the elevator back at that rest. The other half of the report, the yard
sliding out from under your ship, was the door's words widening the rail (`docs/why/StationScreen.md#undock-gate`).


## Breaker length

Orvaken's heavy (the Breaker) was the one hull the refit view opened at 1x: its 362 px of hull at 2x is 724 game
px, and the room right of the left panel is 667 (960 less the panel and two margins). Jon, Dec 15: "I think the
breaker should be the same width as the korvan heavy", so its picture is cut to the Graevor heavy's 302 px and opens
at 2x (636 px wide). `art/tools/orvaken_hulls.py` takes four runs of plain columns out of the artist's final as it
installs it (`CUTS`: one of the two collar rings behind the cab, plain panel in front of it and behind the junction
box), so a rerun makes the same hull. Every hand-set x on the heavy (mounts, glass, lights, flight lights, the
magnet's seam) is in the cut picture's pixels; a point that stood on a removed column moved to the cut's edge. The
HullParts spots moved by the same cuts, and `anchors.py --splice` measured its lines again. HullGrade's C paint
darkens 12x8 blocks by where they fall, so the dark and light blocks moved with the cut.
