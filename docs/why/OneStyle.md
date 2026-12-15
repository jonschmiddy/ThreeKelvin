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

SIMPLIFIED's own suns are not all clean: `SunView` rolls a look for each, and its glare (ordinary suns),
blinding and flicker (blue suns) looks draw eight diffraction spikes and faint wheeling rays out of the
disc (seed 4242's system 1, a twin). ONE keeps them (`#spike-takes`).

## Spike takes

The sweep (Dec 14) set those spikes and rays to 0 in ONE. Jon undid it ("Maybe we keep the diffraction
spikes less? And maybe intermittent? IDK."), so with no switch ONE's suns are one-picks' again, and a
test run's `onespikes=N` (ONE only; LOCAL's and the map's suns, never the panel's portraits) shows three
takes on the suns that roll spikes (`OneStyle.spikes_now`, from `SunView.step`):

1. Softer: the four long arms only (no diagonals), half as long and half as bright, no rays; always on.
2. Glint: today's spikes and rays, gone most of the time; once in each 7 s, at the sun's own moment in
   it, they flare up over 0.3 s and fade over 1.4 s (`OneStyle.glint`).
3. Rays: no hard spikes at all; the soft rays wheeling slowly round the sun, two and a half times as
   bright (a flicker sun, which rolls none, gets the glare's).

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

## The core

The core's black hole (`CoreLegacy`) stands where a sun would, so ONE turns its `painted` off at LOCAL
and on the map with the suns', and it draws a soft, blurred edge there, while the chart draws PAINTED's
banded hole. The sweep (Dec 14) gave it PAINTED's drawing at LOCAL and on the map too; Jon saw both and
kept the soft one (Dec 14: "Keep the Before"), so only the chart's hole is PAINTED's.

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

## Core map

The core's map (Jon, Dec 14, on the sweep's F4: "IDK what is even going on here?"). With the soft hole
back (`#the-core`) the map round it is still RADIANT's cloud as ONE lights every map's: lit from the
system's sun toward the galaxy's core. At the core that light has nowhere to come from, so the gas is a
dark brown sheet, lit only by a far point off the frame, with one hard white smear where the wash's edge
crosses the bright gas. A candidate for Jon, behind a test run's `onecoremap=1`: the gas lit by the hole's
disc. The light is the disc's orange (`CORE_LIGHT`) from the hole itself (its `core_at` on the hole, not
off past it), reaching `CORE_REACH` drawn radii, and the cloud keeps RADIANT's soft haze and floor of
before Nov 7 (`CORE_HAZE`, `CORE_FLOOR`) so the far gas is not black. Without the switch the core's map
is as the sweep left it.

## A giant on the map

A red giant's map in a clear sky (the sweep's F6, seed 4242 system 9): the field's far clouds round the sun
were lit in coarse lavender-blue plates. The field's far clouds (`field_deep`) take the system's sun as
their light (`_sun_of` on the field's `deep_mat`, set by `dress_local`), reaching 14 of its drawn radii; a
giant is drawn so big that the reach covers most of the frame, and `field_deep` lifts and half-tints the
dim navy gas toward the light, so the red sun's light came out lavender on the blue gas, in blocks the
size of the field's own. In ONE on a red giant's map the field's far clouds are not lit by the sun
(`cut_map` turns `os_on` off): they stay the field's dim navy, as at every other far cloud on the map. The
giant's own glow and the map's cloud, where there is one, are as before.

## A pulsar on the map

The pulsar's map (the sweep's F5, seed 4242 system 198, a neutron star in a cloud): a flat grey wedge lay
over the beam's shell. It was the map's glow's key-light rays (`radiant_glow`'s `rays`, read along the
line from each pixel to the star): a pulsar's beam is a bright line through the star, so every pixel off
the beam's middle read the beam on its way in and took its light, a soft fan with a flat edge where the
rays' reach ends (`ray_len`). Turning the sun's light on the gas off left it; turning the rays off took
it away. In ONE the pulsar's map has no rays; its halos, beam and cloud are as before. RADIANT shares
the look and was not changed.

## Bright cloud

An emission cloud round LOCAL (the sweep's F9, `sky=emission seed=1`): by its sun the cloud washed to
white, its teal and magenta gone. Three passes stack there: the one light (`sky_repaint`, RADIANT's),
whose lit side is the gas times up to 1.75 and paled toward grey by up to a third; the sun on the gas
(`one_light`, `sunlit` and `sunglow`); and the glow (`RadiantGlow`, its bright pass from 0.5). Each pushed
the bright gas further and each clipped every channel at 1, so a bright teal became white. Taking any one
pass away left the white; taking all three away left the teal and the sun. In ONE, in an emission cloud
round LOCAL only (`_bright_cloud`): the one light's lit side is not paled and, with the sun's added
light, keeps its colour (`keep_col` in both passes: past 0.62, or the picture's own brightest where that
is brighter, the brightest channel rolls off toward 1 and the other two are scaled with it, so the hue and
saturation hold), and the glow takes only the cloud's brightest gas (`BRIGHT_THR`, 0.85). The sun and its
own glow are as before. Other clouds, the field, the map and RADIANT do not change.
