The reasoning behind `tkg/scripts/ui/MaterialIcon.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Material icon

Above `var item: MaterialData = null`:

```text
A material sitting in the hold.

The counterpart to `ModuleIcon`, and deliberately NOT a variant of it. A
module icon draws the part -- a barrel, an array, a bay -- because the whole
reason it shares a silhouette with the thing on the hull is so you recognise
the gun you are about to bolt on. A material has no hull form to echo. It is
cargo: a crate, a spool, a drum, and what you actually need to read off it is
how much room it takes and how good it is.

So this draws a CONTAINER, sized to its footprint, coloured by its tier. Same
flat rectangles and same 40-pixel cell as the module icons beside it, so a
packed hold reads as one surface with two kinds of thing in it rather than as
two art styles sharing a grid.
```

## Plate scale

Above `var plate_scale: float = ModuleIcon.HOLD_K`:

```text
How big the picture inside is drawn. THE SAME NUMBER THE BOX WAS SIZED WITH,
which is not a free choice: the crate path below takes its dimensions from
`size` and would follow a rescaled icon while a hardcoded sprite scale did
not. That exact mismatch is what put a 3x box around a 2x sprite on the
module gallery -- see `ModuleIcon.plate_scale`, which carries the same field
for the same reason.
```

## Tooltip

Inside `setup()`, above `tooltip_text = tip_text(m)`:

```text
THE SAME SHAPE EVERY OTHER TOOLTIP USES: a name, a line of hard facts,
then the prose, wrapped by
`Widgets.tip` because Godot does not wrap tooltips at all -- a tooltip is
as wide as the longest line it was handed, so a paragraph given raw becomes
a banner across the screen.

The facts line carries what the crate cannot say by looking. Its tier is in
the colour and its footprint is in the shape, but what a station will PAY is
nowhere on the icon, and that is the number a packing decision turns on.
```

SUPERSEDED Nov 19 by Jon's ruling of Nov 18: the material tooltip lists NAME / TIER /
SOURCE, one per line (his example: Cable Loom / Uncommon / Mining), plus the one-line
flavour text, and shows no research points. Source is "just in the text", not a stamp or
a coloured tape on the crate. The facts line (TIER · SHAPE · SELLS FOR n) went with it:
the shape is the crate, and the price is on the station's counter, where a sale happens.

## Art or crate

Inside `_draw()`, above `if item.sprite != null:`:

```text
ART WHEN THERE IS ART, the crate underneath forever. The same door
`ModuleIcon.draw_body` opens and `ShipView` proved on hulls, and it is
deliberately the ONLY place that decides -- two places asking "does this
have a picture yet" drift the moment one of them is fixed.

The note above still stands for the forty rows of deck plate: cargo reads
as cargo, and a spool of wire does not need a portrait. What it did not
cover is the ARTIFACT tier, where the object IS the reason it is aboard.
Those get a picture; everything else keeps the container.
STOOD ON END WHEN IT IS TURNED, as a module's art is (`sprite_turn`), or
a turned 2x1 would draw its picture lying across the 1x2 box it occupies.
Both pictures tonight are 2x2, so this is for the next one.
```

## Tier colour

Inside `_draw()`, above `var tier := UITheme.tier_colour(item.tier)`:

```text
THE TIER IS AN ACCENT HERE, NOT THE WALL.

`rarity_colour` is the game's one grade ladder and it is a saturated set --
correctly, because everywhere it existed before it was an INK: a card's
name, a plate's edge, four readouts. A crate is not an ink, it is forty
pixels square of fill, and eight of those in the game's saturations turned
the container into the brightest object on a screen made of cold steel.

So the same colour is used twice at two strengths, which is the split
`rarity_ink` already admits exists. The BODY is the tier pulled most of the
way toward the ground -- enough to tell two crates apart, not enough to
shout -- and the EDGE and the pip stay full strength, because that is where
identity is read from down a row of them.
```

## Approved containers

Jon approved one container per source on Nov 18 to 19 (the Lab mockups' option B, then the
cosmic field bottle `cosmic_a` and the flight recorder `f3_a` for fight), tier by colour, sized by
cells; the set is the scratchpad's `grade_up/m/f3_set.png`, columns 1 to 6. The game never drew
them: the hold kept the banded crates below. Nov 28 they come in. The drawings are the approved
Python scripts themselves, copied unchanged into `tools/art_containers/` (`containers.py`,
`redo_containers.py`, `fight3.py`), and `bake.py` calls their `compose` to write each source,
tier and footprint (1x1, 2x1, 3x1, 4x1, 2x2) at the hold's 40 px cell, with its tray, ring and pip,
into `art/sprites/materials/containers/`. Baking rather than porting keeps the pixels exactly the
ones he approved (the hold render matches f3_set.png at 2x); re-run `bake.py` after a change to a
drawing.

The small reads (a tag, a reel, a row, the result box) are the same 1x1 drawing box-filtered to
16 px with its edge made whole pixels; drawn straight onto a 13 px canvas the scripts broke the
shapes into pieces. `MaterialArt` loads both. An artifact with its own picture keeps it.

Nov 28, Jon's review: "I don't really like the highly detailed ones in Science A Built. I like the
ones in Material Reveal Round 2." The hold's pictures were already the sheet's pixels (the bake
diffs to 0 of 79,200 pixels against `reveal_v2/img/containers.png` at its 1x): what he saw as
different was a 2x2 mining heap and an uncommon crate (a footprint and a grade the sheet does not
show) and the 16 px box-filtered reads in the tags and the result box. Those reads are gone; every
place a material shows draws the same 1x1 cell at the same size. (The Round 2 reveals drew a 13 px
line stand-in for the mining container; if that is what he meant, it is a different look again.)

## Line icons

Nov 29, Jon's pick "1A Everywhere": the Material Reveal Round 2 page's line icons (`srcIcon`)
replace the container pictures in every place a material shows: the hold, the reveals, the result
box, the DESK tag and the Lab's hologram. One a source: wreck a plate, mining two ore lumps on a
pallet, fauna a jar, event a box with a handle, cosmic a bottle, fight the recorder's grid; flat
outlines in the grade's colour, drawn in code at their native 13 x 11 px and scaled only by whole
pixels (2x everywhere: 26 x 22 game px, 52 x 44 on screen at the game's 2x).

In the hold each piece keeps the approved sheet's tray (a floor and a ring in the grade's colour,
the corner pip with its dark keyline), as the grade has to read at a glance in a full hold, and draws
one icon centred in each of its cells, as the sheet repeated a wide container: a 2x1 shows two, a 2x2
four. The baked containers and their bake are deleted: nothing draws them now.

Later the same day Jon split it: "the more detailed icons should be for the hold and for the result
box over the ship. Only on the terminal should we have the simplified icon." So the approved
containers (the bake and its pictures, back from 0678ffc0) are drawn everywhere outside the desk's
CRT: the hold and the shelf, the result box over the ship, the DESK tag on the bridge and the Lab's
hologram (the hold again). The line icons (`MaterialArt.line_icon`) are drawn only on the terminal's
glass: the reveals, their footer and the ladder. The hold's cells are the bake's again, not the
icons in a drawn tray.
