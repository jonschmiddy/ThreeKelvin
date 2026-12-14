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
