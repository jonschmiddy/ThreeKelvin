The reasoning behind ONE (`OneStyle`, `DisplaySettings.ONE`); each heading is referenced from the code by a `Why:` line.

## One style

Jon, Dec 13: "What if we just had one rendering style? Painted's entire vibe and color scheme and
detail, with the stars of simplified and the light directionality / shadows of radiant?" Then: "The
color palette, design, and detail of painted. The stars in the sector map of simplified (look the
cleanest and don't have straight lines coming out of them or big halos around them). And the depth,
hard shadows, light etc of radiant." He picked the take with RADIANT's glow and rays in it.

ONE is a take for him to compare with the three styles, so it is a harness's alone: `style=one` sets
it in memory, as any harness style is set, and nothing else can. It is not in `STYLES`, so Settings
never lists it, `set_render_style` refuses it, and a file that says `one` loads as SIMPLIFIED; `save`
writes the file's own style under a harness style, so a ONE launch never writes it.

Each style's own builder draws ONE as PAINTED, with these changes:

- PAINTED: the palette (B's ramps), the band memory and paint, outlines and rims, the painted
  worlds' cel bands, the near things, the poses on twos.
- SIMPLIFIED: the stars and the suns. The suns are SIMPLIFIED's `SunView` (no four-point cross, no
  halo rings); a star is the far picture's own block, drawn over the paint (`#stars`).
- RADIANT: the cloud as RADIANT lights it (`sky_nebula` `radiant`, its shafts for the worlds'
  shadows); the one light (`sky_repaint`) on the sky; the worlds lit as RADIANT lights them (its
  light from a little behind, its backlit air rim) over their cel bands; and the glow (`RadiantGlow`)
  on LOCAL, the map and the chart, with no star and no sun in it.

Not taken: ChartRadiant's volume (the chart's galaxy is PAINTED's), RADIANT's haze and flares round
the sun, its palette cut.

## Order

The picture, back to front, where PAINTED's builder has its far picture and paint:

1. The far picture (PAINTED's `svp`): the sky as SIMPLIFIED draws it, the cloud as RADIANT lights
   it (no puffs), its grade with RADIANT's keep.
2. The band memory and the paint: B's ramps on all of it, every star a plain block, no halo rings.
3. The one light (`sky_repaint`) over the paint, its void B's (#070a12).
4. The far picture's stars over that (`one_stars`).
5. The suns (SIMPLIFIED's), the worlds (cel bands, RADIANT's light), the near things.
6. The glow over the finished picture, its bright pass blind to stars and to the suns' discs.

The one light was first put before the band memory, so the paint would band its light (the order
the brief guessed). The band memory took the light out again: B's sky has a few steps a ramp, so the
lit and shaded sides of a cloud fell to the same one or two blues, and the map read flat (seed 4242,
the start system). RADIANT itself lights after its palette cut, so ONE does the same after the paint:
B's colours, each lit or shaded in the light's four flat steps.

The cloud inside a nebula does feed the band memory: RADIANT's lit cloud is the far picture B paints.
Put on B's ramps in the cloud's own shader first, or handed to the band memory as it is, it came out
the same (0 px apart, seed 4242's nebula at LOCAL), so it goes as it is. Jon's depth picture (RADIANT's
map at the start system) is a clear sky: its depth is the one light on the field's sky, which ONE keeps.

## Stars

The band memory's own test finds a star: a block much brighter than the four round it. ONE keeps the
test, draws every star a plain block (no plus, no four-point sparkle) and no halo rings round the
sun, then draws over the paint the far picture's own pixel there, and its plus arms (a block beside
a star, brighter than the block past it): the star as SIMPLIFIED drew it. The glow's bright pass
leaves out the same blocks and the suns' discs (and their own glow, 1.8 radii), so no star or sun
gets a halo or rays; the gas and the worlds still glow.

LOCAL's far sky glow round the sun is off in ONE: banded, it set a dark dithered ring round the sun.
The sun keeps its own disc and glow. On the map the sky keeps SIMPLIFIED's small glow round the sun.
The map's stars are the field's (`NavField`), a field-only LOCAL sky drawn ONE. The chart's galaxy
keeps PAINTED's star sprites, a dot or a plus at most.

## Light

Jon, Dec 14, on round 1 ("This is honestly perfect") picked four light ideas for round 2, built three
takes each; his picks (Dec 14) are ONE's light now, with no switch:

- The sun lights its own gas: take 1, a warm wash in three steps out from the sun (`#sunlit`).
- Deeper nebulas, the map inside a cloud: take 1, half strength. The map's own cloud had no one
  light (the one light is LOCAL's and the field's; the map's cloud is painted over the field), so its
  paint showed as flat teal and pink plates. RADIANT's own lit cloud (the far picture B paints) is taken
  as the billows' height and lit from the core as LOCAL's one light lights its sky, in its four flat
  steps, over the paint's colours, at half the full take's strength. Carrying RADIANT's light over as a
  plain brightness ratio set its strands as glowing teal veins, not billows lit on one side.
- A sunset line on LOCAL's worlds: none. It is gone, with its shader code.
- The sun's glow on LOCAL: take 3, wide and strongest. Round 1 turned `local_far`'s glow off in ONE:
  banded, it set a dark dithered ring round the sun. This one is drawn after the paint and the one
  light, unbanded, a smooth falloff in the sun's colour out to 5 of its radii, so it has no rings and no
  rays; the stars are drawn over it and the sun's disc over that.

All three are one pass after the one light (`one_light.gdshader`, `OneStyle.light_after`), reading the
picture drawn so far, built only where it lights something. Where the sun lights the field's far clouds
instead, that is `field_deep` (below).

## Sunlit

A second light besides the core's, in the sun's own colour, so a red and a blue sun read differently:
a warm wash in three steps out from the sun, PAINTED's checker at each step's edge (`one_sun.gdshaderinc`).
It reaches `REACH_R` (14) of the sun's drawn radii in every view, so LOCAL and the map light the same
share of the gas round the same sun.

Round 2's take lit everything brighter than the void within that reach, after the picture was drawn.
At blue6's LOCAL (a clear sky) that lit the galaxy band round the sun in checkered steps: the band is
far stars, which the sun does not light. Only gas is lit now, in two places:

- A sky with its own cloud (LOCAL in a nebula, a pulsar's or the core's sky; the map in a cloud,
  `dress_map`): the pass after the one light, as before. Those skies draw no band (`band_w` 0).
- A clear sky (LOCAL, and the map's field, `NavField`): the field's far clouds are lit in `field_deep`
  as they are drawn, before the one light and over nothing else, so the band and the dark sky under
  them are never lit. The light is the same sum: lighting a cloud's own colour before it is added
  over the sky is lighting the picture less its void after.

The sun stands where the screen draws it: LOCAL's from its `SunView` (`LocalSky`), the map's from
`cut_map` each frame (the field's own from `field_lights`).

## The oval

PAINTED's worlds are lit in cel bands: the lit side's brightest band where the light also faces the
viewer (`lamF > 0.66`). On LOCAL's big worlds ONE lights from a little behind (RADIANT's light), so
that cap is a hard ellipse in the middle of the disc, square to the viewer, not to the light: it read
as a highlight oval painted on, and on the n172 giant as a hole through the world (round 2's
giantbug). In ONE on LOCAL (`one_lit`, set by `SectorPainted.paint_world` through `dress_world` on
LocalSky's worlds only) the lit side's bands are the light's own cosine (`one_band`: 0.4 and 0.7),
each edge PAINTED's checker, so the bands are crescents along the sunward limb, as SIMPLIFIED and
RADIANT light it. PAINTED's palette and its bands' colours are kept. The map's small worlds keep
their cap (it reads as a highlight there), and the Exchange window's world is baked on the CPU
(`SpaceBackdrop`), so neither changes; nor does PAINTED.

## Band edge

The galaxy band's checkered edge on LOCAL (round 1). PAINTED's paint sets the dark sky in a
one-block checker or a sparser lattice of dots where its far picture's grade dithers it, barely
above the void (#090c14 on #070a12). The one light read each dot as a faint star (a block brighter
than the four round it, no gas near) and lifted it toward its key light (#0e0f19), so the dots
showed as a field of specks. In ONE every star is drawn over the paint after the one light
(`one_stars`), so the one light lifts no star off the paint there (a faint block the stars' test
passes over stays as the paint has it, dimmer than round 1's lift), and the dark dither (two lit
blocks or more with none beside them side on, every tone under 0.075) is read as the flat tone it
stands for, the mean of the 4 x 4 blocks round it. The first test (no two lit blocks side on in the
4 x 4) left a two-block checker where the dither meets the band's solid tone (`sky_repaint` `one_band`, on LOCAL and the map, never the chart). It is a fix,
so it is on in ONE.

## Round 4 takes

Jon's notes on round 3 (Dec 14): the lit air "is a single line, but I think it could be better", and on
the title and chart, "Why do the distant galaxies look like rocks? They're totally flat and brown?"; then
"I want the galaxies in the background starfield of the starchart to look GOOD." Three takes of each,
behind a harness's switch, `-- style=one onesky=air:N,gal:N` (N 1 to 3; `OneStyle.sky_take`). With no
switch, and in every other style, `sky_take` answers 0 and ONE draws as Jon picked it.

## Lit air

LOCAL's big worlds in ONE (`one_air`, set with `one_lit` on LocalSky's worlds only): the air was
PAINTED's one-block lit rim on the day limb, with RADIANT's thin shell outside it, which the light's
six steps all but cut away. Three ideas, each in flat steps of the air's own colour with a block's
checker at each seam, the rim's line kept:

- 1, a band of lit air on the sunward limb, a few game px deep (4% of the radius, 2 to 6 px, more
  for a thick air), thinning to nothing past the terminator: pale air at the ground, its own colour,
  then thin. It covers the sky behind it (premultiplied), so it reads over a bright cloud.
- 2, backlit air: a ring right round the disc, a line on the full day side, deepest where the
  sunlight grazes past the world toward you (the terminator's limb) and carried round the night limb,
  brighter the more the sun is behind.
- 3, haze: the air thickening over the lit face toward the limb, the ground's colour shifted toward
  the pale air in three steps over the outer 11% of the radius, only where it is lit.

A world with no air gets none of them.

## Far galaxies

The cause of the rocks: the chart's and the title's far galaxies are the field's deep field
(`field_deep.gdshader`, `NavField.md#field-zoom`), drawn in their own warm, white and blue ramps. In
ONE the field gets RADIANT's one light (`sky_repaint`), and it relights each deep-field galaxy as a
moon in its phase (`one_light_gal`): its colour drawn toward slate and cream (`far_hue`), its side
toward the core a warm cream and the far side violet, and every lit pixel raised to a floor, so the
faint outskirts the other styles leave near the void came up as a grey-brown body round it, bigger
than the galaxy. With the one light leaving them as drawn (the probe, `one_keep`) they are PAINTED's
again. The glow is not it: the field is under the chart's glow viewport, not in it.

The takes are drawn in the deep field in B's ramps (`ChartPainted.RAMPS`: the arms' blue, old gold, a
cool white, the knots' pink, the billows' gas, and an elliptical's violet to cream, as B's old gold went
brown at its faint end), and the one light leaves them as drawn (`one_keep`):

- 1, a rich deep field: more galaxies (the density 1.6 times), each kind in its own colour and crisp,
  a spiral's heart gold, far small ones a step down, faint red specks.
- 2, few and grand, the sky still full (Jon: "not tooo tooo fewer": 0.85 of the density): the big
  nearer ones come often and in detail, blue arms over their body, pink knots, a gold bulge, a dust
  lane through the edge-ons, each lit a step up on its side toward the screen's middle (the chart's
  core) and down on the far side; the small ones quieter.
- 3, kin of the chart's own galaxy: every disc a spiral in its colours, its arms' blue over the
  billows' gas in puffs, a gold heart and pink knots; the round ones the chart's ball, warm at the
  middle.
