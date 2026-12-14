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

## Round 2 light takes

Jon, Dec 14, on round 1 ("This is honestly perfect") picked four light ideas for round 2. Each is built
as three takes side by side, behind a harness switch, `-- onetake=sunlit:N,nebdepth:N,sunset:N,sunglow:N`
(N 1 to 3, 0 or left out: off; `OneStyle.takes`). With no switch ONE draws as round 1 did: no take
builds a pass or sets a shader value, so its cost is nothing.

- `sunlit`, the sun lights its own cloud (LOCAL and the map; the two must agree): a second light
  besides the core's, in the sun's own colour, so a red and a blue sun read differently. A pass
  after the one light (`one_light.gdshader`, `OneStyle.light_after`) on every sky with gas: LOCAL's,
  the map field's clouds (`NavField`, its sun where the map's stands, `field_lights`) and the map's own
  cloud in a nebula (`dress_map`, its sun kept each frame by `cut_map`). The light reaches
  `REACH_R` (14) of the sun's drawn radii in every view, so LOCAL and the map light the same share of
  the gas round the same sun. 1 a warm wash in three steps out from the sun, PAINTED's checker at
  each step's edge; 2 a lit rim on the gas edges that face the sun (read on the gas's broad shape, as
  the paint's own checker is no edge); 3 the side a cloud turns to the sun lit and its far side in
  shade, the one light's way with a second light.
- `nebdepth`, deeper nebulas (the map inside a cloud). The map's cloud had no one light at all (the
  one light is LOCAL's and the field's; the map's own cloud is painted over the field), so its paint
  showed as flat teal and pink plates. RADIANT's own lit cloud (the far picture B paints) is taken as
  the billows' height, lit from the core as LOCAL's one light lights its sky, in its four flat
  steps, over the paint's colours. Carrying RADIANT's light over as a plain brightness ratio was
  tried first: it set its strands as glowing teal veins, not billows lit on one side. 1 half
  strength, 2 full, 3 full with the folds (where RADIANT's light dips under its surroundings) deep.
- `sunset`, a sunset line on LOCAL's worlds (`planet.gdshader` `one_sunset`, in the painted cel
  bands, set by `SectorPainted.paint_world` through `dress_world`): the star's light pushed warm
  where the day meets the night. 1 a line a block wide; 2 that with a dithered warm step either
  side; 3 that and a warm glow in the air where the terminator meets the limb. The Exchange window's
  world is not this bake (`SpaceBackdrop` draws it on the CPU), so it has no take.
- `sunglow`, the sun's glow on LOCAL. Round 1 turned `local_far`'s glow off in ONE: banded, it set a
  dark dithered ring round the sun. The take draws it after the paint and the one light, unbanded,
  a smooth falloff in the sun's colour from its disc out to 2.6, 3.6 or 5 radii, so it has no rings
  and no rays; the stars are drawn over it and the sun's disc over that.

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
so it is on in ONE with no switch; `onetake=band:0` turns it off, for the 0 px check against round 1.
