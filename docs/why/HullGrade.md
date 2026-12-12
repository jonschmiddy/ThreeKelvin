The reasoning behind `tkg/scripts/systems/HullGrade.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Hull grades

Above `enum Look { WEAR, PAINT, MARKS, LIGHTS, KIT }`:

```text
ONE HULL PER WEIGHT, FOUR GRADES DRAWN FROM IT (Jon, Oct 14: "Instead of
generating 12 ships per manufacturer. We just do Three... use shader code to
modify each ship at each heaviness to make them more shitty (C tier)" or new
looking at S).

A BAKE, NOT A LIVE SHADER: one pass per hull and grade, cached, so it costs a
frame nothing, and every operation ends on a colour the sprite ALREADY HAS (a
step along its own ramp, its amber turned to the grey of the same lightness,
its own lightest colour) -- the ruling that generated art may not drift the
palette holds by construction, as it does in HullWear, and `palette()` before
and after can prove it.

GRADE IS BUILD QUALITY, DAMAGE IS CONDITION. HullWear draws what the fights
did, off hull points; this draws what the yard did. The three looks below are
three ideas of what a C has that an S does not, on trial (Jon picks one):
  A  wear:   age -- grime in the panels, drips under the seams, the amber faded
  B  paint:  livery -- C in primer with odd panels, B chipped, S trimmed
  C  finish: light -- C flat and dull, S crisp with lit edges and lit ports
A is the one that leans on condition's register; that is a known risk against
the "a class is a SPECIFICATION, not a condition" ruling, and why B and C exist.
```

## Mixed looks

Above `static func bake_mix(src: Image, grade: int, looks: Array, seed_in: int = 7, hull: String = "") -> Image:`:

```text
More than one look on one hull (Jon: "the combinations of wear using A B and
C"). Always in the same order whatever order they are asked in -- the paint
the yard put on, then the age on top of the paint, then the light falling on
all of it -- and every pass steps along the ramps read off the SOURCE, so a
pass after the paint still knows the amber the paint took away.
`hull` is the hull's key in art/hull_grade.json ("korvan/hull_medium_a"): the
markings and the lights are placed by hand there, and a hull with no entry
gets neither.
```

## Manufacturer colour stays

Inside `_wear()`, above `if r.is_accent(c):`:

```text
the amber dulls in patches and wears through to the grey in a few:
the manufacturer's colour is always still there (Jon, Oct 14).
Soft patches, no speckle: on the band a checker of cells read as
pixelation, not as paint worn off
```

Inside `_paint()`, above `if r.is_accent(c):`:

```text
THE MANUFACTURER'S COLOUR STAYS (Jon, Oct 14: "there should be SOME COLOR even
at C class. The color of the bands is really important for
manufacturer identity"): a shade darker and worn through to the
grey in patches, never gone
```

## Manufacturer band

Above `const BAND_FROM := {"korvan": "res://art/sprites/hulls/korvan/hull_medium_a.png"}`:

```text
THE MANUFACTURER'S BAND IN ITS OWN AMBER on every weight (Jon, Oct 14: "can
we make the orange band ... as vibrantly orange as the medium?"). Today's
light and heavy sprites were generated apart and their band came out a
duller, browner orange, with its lower half in shadow. The band's colours
are the manufacturer's, so they are read off one sprite (the medium's) and
every other hull's band is put onto them by lightness. The palette lock
still holds, against the sprite's own colours AND the manufacturer's ramp.
```

## Markings

Above `const REG_LIFT` (it was above `static var reg_look`):

```text
MARKINGS: the registry painted straight on the hull where its entry puts it
(a plate behind it looked stuck on: Jon, "Can't we have it more integrated
into the ship?"), in a grey that reads on that panel. Scraped at C (a few
strokes left), faded through a dither at B, clean at A, fresh at S -- the
lightest ink -- with two amber chevrons on the nose.
THE REGISTRY'S LOOK, on trial (Jon, Oct 15: "THE TEXT PLACEMENT HERE LOOKS
BAD AND PRINTED ON", of the white number on L1 and H3): "" the white stencil
as it was; &"A" tone on tone, each stroke the panel under it two shades
lighter; &"B" the number alone, in dark paint across the band; &"C" no
number. Jon picked A (Oct 15), "a bit lighter, it's too faint": a fifth
lighter, up from a tenth. B and C were retired Nov 14 (sweep 2 ruling 5A), in
history at 51d2d5cc.
```

Inside `_marks()`, above the one-ink sum:

```text
LOOK A'S ONE INK: a fifth lighter than the panel under the whole number,
not under each stroke. Lifted pixel by pixel, a speckled panel gave a
speckled number that read fainter on one hull than another (Jon: "why are
all three of these letters different brightness?")
```

## Running lights

Above `static func _lights(img: Image, r: _Ramps, grade: int, at: Dictionary) -> void:`:

```text
RUNNING LIGHTS where the hull's entry puts them: its own dark glass (the
ports' panes, the bridge windows) and the nav lights. Dead at C; at B a third
of the panes and the white nose light; at A two thirds and every nav light; at
S every pane. Lit panes are warm, in the manufacturer's colour. A nav light is
2x2 with a glow round it: the hull a step or two lighter along its own ramp,
so the light spills without a colour the sprite does not have. Which panes
light is fixed by their order, never rolled.
```

Changed Nov 16 (Jon, on the Korvan renders: "The lights going black for C is
weird"): every grade keeps its window glow and its running lights, C included.
A C still shows its grade in the wear, the faded band, the trimmed kit and the
missing beacon and markers; its windows never go dark.

## Light glow

Above `const GLOW := [0.55, 0.28, 0.12]`:

```text
THE GLOW, which the bake cannot make: a light is brighter than any colour the
hull has, so it is a separate layer added over the hull where it is drawn
(ThrusterFx.add_material, the flames' own blend), the one thing here off the
palette, as a flame is. Three stepped rings round every lit pane and nav
light, pixel-sharp, fading out (two round a surface marker); a hull with no
entry gets none. `dy` moves it
with a bake that moved the hull. Jon: "The lights look just like rectangular
pixels."
```

## Live lights

Above `static func level(kind: String, i: int, t: float) -> float:`:

```text
THE LIGHTS LIVE (Jon: "Can the lights on the surface flicker?"). `t` is
the game clock in seconds; -1 draws every light at rest (a still, a test).
A surface marker strobes: a short flash every 1.2-1.6 s on its own beat, a
white one twice. The masthead beacon swells and fades once a second and a
half. A window is steady, but now and then dips for a moment, as if someone
crossed in front of it. Nav lights are steady, as a ship's are. A pulsing
pane (Thalpyr's bar strips: Jon, "softly pulsate... BACK to front") swells
and eases in turn, aft to fore by its order, one wave every 2.4 s.
```

## Kit

Above `static func _kit(img: Image, r: _Ramps, grade: int, seed_in: int, at: Dictionary) -> void:`:

```text
KIT. Every thin thing standing proud of the hull's top edge -- masts,
antennas, the small fittings on the roof and the nose -- is DETAIL, and the
grades take it away: S is the sprite exactly as drawn, A loses the top third
of each, B two thirds, C all of it. Nothing is ever drawn, only removed (Jon,
Oct 14: "I don't want you to DRAW pixels for S. I want you to remove details
towards C"). A thin thing: a column's top pixels while the row's run of
opaque pixels through them is three wide or narrower.
```


## Baked ahead

Above `static func bake_ahead(hulls: Array[HullData], seed_of: Callable) -> void:`:

```text
For the front door (Nov 12): a graded picture is 100 to 300 ms of GDScript,
seeded by the run, so a banner's three cost 0.6 s on its first click. The
bake reads two tables, `_band_ramps` and `_places`, filled here on the main
thread first so the workers only read them. Whose hull it is used to be a
static (`_manufacturer`) set at the top of each bake; it is now `_Ramps.mf`,
so bakes of two manufacturers can run at once. `-- sheet=YardPerfTest`
checks a worker's bake equals the main thread's, byte for byte.
```


## Quit drain

Above `static func drain() -> void:`:

```text
EVERY BAKE STILL OUT, WAITED FOR, as the game quits (`Router`'s PREDELETE,
beside `ShipFlight.drain`). For its first seconds the title sends the next
run's hulls to workers, one a frame (`YardAhead`), and a window closed then
left a bake's lambda running into the engine's shutdown: the process never
ended (2 of 2 window closes 2 s after the title came up, Dec 10, each killed
by its time limit). The window is moved off the screen before the quit now
(`GameShell.close_now`), so that hang would be a game nobody can see still
running.
```


## Held for the session

Above `static var own_held := true`:

```text
Jon, Dec 9: "lags a TON when loading a new manufacturer the first time". A
Thalpyr hull is the dearest bake (1.0 to 1.8 s on the main thread), nearly all
of it the heat and patina passes (`HullScars.scar`, `ThalpyrScars`). On Thalpyr
a chosen idea is the whole of the wear: paint and age are skipped, and the
kit and the scars read no seed. So everything up to the marks is the same in
every run and is kept for the session, keyed by hull, grade, idea, looks and
the source's bytes; only the marks and lights (a few ms) are made per run.
About 0.2 MB a hull. `own_held = false` bakes it all, and `-- sheet=YardPerfTest`
checks the kept picture equals a fresh one, byte for byte.
```


## Painted light

Thalpyr's Nov 20 hulls carry their light painted in: the furnace's glow disc, the line
of light from the furnace to the brass end cap, the cab windows and the cap's lens
(tk-scratch/hulls2/thalpyr/zero/final/README.md has the artist's boxes). Every warm,
saturated colour is on the accent ramp, so wear and the C primer would have stepped the
furnace's oranges toward grey and the scars would have patched over the line. `lit` in a
hull's placements (discs, lines as their core's top row, boxes) is put back from the
source after the paint, wear, scars and marks, so a C's furnace still burns as drawn,
and `HullScars._Mask` keeps scars off it. The live light over it is a separate design
(Jon, Nov 20: "the circle grate is a FURNACE").

## Thalpyr ramps

Korvan's ramps split a hull into greys and a warm accent (its amber). Thalpyr's Nov 20
hulls are warm everywhere: brass, bronze, rust and the orange band are all saturated and
warm, so Korvan's rule put the whole hull on the accent ramp, and a C's wear stepped the
brass ring to rust red and its panels into the furnace's near-white. For Thalpyr the brass
and bronze are the "grey" ramp (grime and panels step along it), only the deep orange
paint (saturation 0.75 and up, hue at or under 0.065) is the accent, and the furnace's hot
colours (value over 0.85, or over 0.78 and saturated) are on neither ramp, so nothing
steps into them or out of them.

## Probate ramps

Probate's Nov 29 hulls are three dead ships welded together: faded red paint, bronze and rust,
steel grey and off-white, with weld beads glowing orange where the pieces meet. Korvan's rule
put the red, the bronze, the rust and the welds all on the one accent ramp, so a C's wear would
have stepped the bronze into red paint and the welds into rust; and one grey ramp holding both
the steel and the bronze, sorted by lightness, steps a white panel's grime into tan. So Probate
has three ramps: the faded red paint is the accent (worn to grey at C, as Korvan's amber is),
the bronze and rust are a ramp of their own (`_Ramps.warm`, what `HullScars.rust` draws its rust
from), and the steel, white and outlines are the grey. The weld glow (warm, saturated, bright)
and the medium's teal cockpit glass are on no ramp, and `art/tools/probate_hulls.py` writes both
as `lit` boxes, so they come back as drawn after every pass and no scar lands on them (a
junker's torn plate took the medium's windshield for a panel and blacked it out). The S grade
is the drawing as made, as Thalpyr's is (Jon: build down from the full ship): no speck wipe, no
trim. Its greys hold blue-grey steel, off-white and the cockpit's teal side by side at every
lightness, so a step along one sorted ramp changed a plate's hue (Jon, Nov 29: a C's grey plates
bleached to blue-white with teal flecks): the teal is on no ramp, and each grey steps within its
own family, steel with the true greys, off-white with the true greys, a true grey among its own. Probate wears Korvan's junker scars (`HullGrade.DRAMA`), which suit a salvage yard.
The hulls are re-made by re-running the tool: the heavy's front (the magnet) was
still changing on Nov 29, so nothing is tuned to its pixels; the final one (Nov 29, later) moved the whole ship 30 px aft.

## No dither fills

Jon, Nov 20, on Thalpyr's wear sheet: "There is some weird dithering happening that's kinda
weird." An ordered dither used as a fill reads as a screen pattern, not as wear. Thalpyr's
wear dropped it (`docs/why/ThalpyrScars.md#all-three-and-no-dither`), and Korvan's four
followed: the soot's band edges (`HullScars._soot`), the scorch's outer ring
(`HullScars._scorch`), the band's chipping at B (`_paint`) and the registry's fade at B
(`_marks`). Each now cuts a smooth noise (`clump`) at the same threshold the dither did: the
same share of the area is worn, in solid clumps a few pixels across with ragged edges.
`clump` stretches the soft noise towards an even spread, so a threshold covers about the
area a per-pixel roll would. Thalpyr's bakes are pixel-identical (none of the four runs there).
