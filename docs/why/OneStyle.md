The reasoning behind ONE (`OneStyle`, `DisplaySettings.ONE`); each heading is referenced from the code by a `Why:` line.

## One style

Jon, Dec 13: "What if we just had one rendering style? Painted's entire vibe and color scheme and
detail, with the stars of simplified and the light directionality / shadows of radiant?" Then: "The
color palette, design, and detail of painted. The stars in the sector map of simplified (look the
cleanest and don't have straight lines coming out of them or big halos around them). And the depth,
hard shadows, light etc of radiant." He picked the take with RADIANT's glow and rays in it.

ONE was first a take for him to compare with the three styles, a harness's `style=one` alone. Since
the bake landed (Dec 17) it is the game's only look: `DisplaySettings.STYLES` is `[ONE]`, the default,
and a saved old style loads as ONE (`docs/why/DisplaySettings.md#render-styles`). The other three are
drawn only under a harness's `style=`, until their code is cleaned up.

Each style's own builder draws ONE as PAINTED, with these changes:

- PAINTED: the palette (B's ramps), the band memory and paint, outlines and rims, the painted
  worlds' cel bands, the near things. Not its poses on twos: ONE moves every frame (`#smooth-motion`).
- SIMPLIFIED: the stars and the suns. The suns are SIMPLIFIED's `SunView` (no four-point cross, no
  halo rings); a star is the far picture's own block, drawn over the paint (`#stars`).
- RADIANT: the cloud as RADIANT lights it (`sky_nebula` `radiant`, its shafts for the worlds'
  shadows); the one light (`sky_repaint`) on the sky; the worlds lit as RADIANT lights them (its
  light from a little behind, its backlit air rim) over their cel bands; and the glow (`RadiantGlow`)
  on LOCAL, the map and the chart, with no star and no sun in it.

Not taken: ChartRadiant's volume (the chart's galaxy is PAINTED's), RADIANT's haze and flares round
the sun, its palette cut.

## Smooth motion

Jon on round 1's films (Dec 17): LOCAL "Why is the star in the back so laggy? Is should be smooth?"; the
map "Can the planet movement be more ... smooth?"; the fight "The movement of the planets and stars in the
background should be more smooth." ONE had kept PAINTED's held poses: `SystemView.pose()` and
`LocalSky.pose()` held the clock for the suns and their corona, the cloud, the moons, the glints, the
weather and the paint pass at 4 to 8 a second, and LocalDust held its dust at 8. Measured on the films
(pixels changed from the frame before), the LOCAL sun changed on 28 frames of 91 and the map's left sun on
33. Under ONE `pose()` now hands back the clock as it is, and the dust moves every frame, so they change
on every frame, as SIMPLIFIED's do. PAINTED keeps its poses under a harness's `style=painted`.

Things still sit on their grids: the sky and the belts are on the map's 2x2 block grid every style draws
them on (`docs/why/SystemView.md#block-grid`); the worlds and suns, still in 2x2 blocks, are placed on
single game pixels (`#map-worlds`). A world still turns a pixel of its equator at a time. The chart and the title keep theirs (Jon had no note on them).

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
disc (seed 4242's system 1, a twin). ONE keeps them, softer (`#softer-spikes`).

## Softer spikes

The sweep (Dec 14) set those spikes and rays to 0 in ONE. Jon undid it ("Maybe we keep the diffraction
spikes less? And maybe intermittent? IDK."), and three takes went behind a test switch: 1 softer, 2 a
glint (today's spikes gone most of the time, flaring up once in each 7 s), 3 soft rays only (no hard
spikes, the wheeling rays two and a half times as bright). Jon picked 1 (Dec 16), so it is ONE's spikes
with no switch, and the other two are gone. On the suns that roll spikes (glare, blinding, flicker),
LOCAL's and the map's only, never the panel's portraits (`OneStyle.spikes_of`): the four long arms only,
no diagonals, half as long and half as bright, no rays; always on (`OneStyle.spikes_now`, from
`SunView.step`).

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

THE SUN ON WATER (Dec 17): a pale oval on the aurora world at node 36, and on the tar of a carbon world,
was PAINTED's water glint: two flat colours wherever the glint passed a level, sized for the map's small
worlds, so on LOCAL's big ones it was a flat patch the size of a sea. In ONE on LOCAL it is light on the
water, tighter (the power 240, not 60), stepped in its own colour, brightest at its middle.

THE DIAMONDS (Dec 17, "Why is the planet sparkling like that?"): a carbon world's glints twinkled on a
4 rad/s clock, and each had a cross of light round it, gathered from the pixels beside it; as the world
turned, the cross's arms came and went every frame, on the night side too. In ONE on LOCAL the glints
hold steady (0.75 of full) and have no cross; the pale flecks are kept.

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

## Lit air

LOCAL's big worlds in ONE (`one_air`, set with `one_lit` on LocalSky's worlds only). Round 4 had three
bolder takes; Jon picked the second (Dec 16: "Holy shit this is GORGEOUS. This is EXACTLY what I meant."),
and it ships with no switch; the other two are gone, with their code.

BACKLIT AIR: ONE lights worlds from a little behind, so the air scatters the light forward right round the
disc: a ring on the night side as well as the day, wider toward the sun, in the air's colour on the day
side, a deeper one on the night side, and the sunset's orange where it crosses the terminator. It is drawn
in three flat steps of those colours with a block's checker at each seam, PAINTED's way; the rim's line is
kept. How lit the air is over a limb comes from where the sun's shadow falls at that height
(`one_air_lit`): past the terminator the ground is dark but the air above it still catches the sun, the
higher the longer. It stays within three tenths of the radius (and a px and a half) of the ground, so a
small far world's air is in step with its size and never fills its box. (A sunset band on the ground along
the terminator was tried and dropped: it read as a line drawn across the world.)

AS THICK AS THE WORLD'S AIR (Jon, the same note: "Gas giants would have the most. Earth like planets would
have a modest atmosphere. Moons or desolate planets would have either a thin atmosphere (mars-like) or
nothing at all (mercury-like)."). Each kind of world has a level (`OneStyle.AIR`, `one_air` 1 to 4), and
only the ring's depth and strength change with it (`ONE_AIR_D`, `ONE_AIR_S`): a thinner air is a shallower
ring, dimmer, its brightest step rarer; the colours, the backlight and the sunset are the same at every
level.

- 4, a giant's, the thickest (1.25 times round 4's ring, a little brighter): the gas giant, the ice giant,
  the storm giant, the violet giant, the hot Jupiter.
- 3, dense, a Venus or a Titan (about round 4's ring): the haze world (the one kind marked `thick`), the
  toxic world, the tar world.
- 2, modest, an Earth (0.7 deep, a little dimmer): the living, ocean, city and planet-city worlds, the
  hurricane, aurora and storm worlds, the glowing jungle, the swamp, the volcanic world, the eyeball world.
- 1, thin, a Mars (0.4 deep, dim, its top step never reached): the desert, the iron world, the ice world,
  the lava world, the cracked world, the crystal world, the evaporating world (its air goes into its tail).
- none, a Mercury: every kind with no air already (rock, barren moon, scorched, shattered, graphite,
  diamond, lined ice moon, rogue). No air was taken from a kind that had it.

ONE ADDS A WORLD'S LIGHT IN STEPS OF ITS BRIGHTNESS, in its own colour (Jon, Dec 17, on round 1's films:
fix the rings first). It was stepped per channel, as PAINTED steps it, so where the backlit air's rim
inside the disc faded, red, green and blue each crossed a step at its own height, and a giant wore rings
of red, yellow and green. The air's ring outside the ground, its width, its night-side ring and the sunset
where it crosses the terminator are as they were.

A belt's rocks close by are drawn as rock and iron worlds; they get no ONE air (`one_no_air`), as before.
`OneAirTest` holds the mapping.

## Far galaxies

THE CAUSE OF THE ROCKS: the chart's and the title's far galaxies are the field's deep field
(`field_deep.gdshader`, `NavField.md#field-zoom`). In ONE the field gets RADIANT's one light
(`sky_repaint`), and it relit each deep-field galaxy as a moon in its phase (`one_light_gal`): its
colour drawn toward slate and cream (`far_hue`), and every lit pixel raised to a floor, so the faint
outskirts came up as a grey-brown body bigger than the galaxy.

WHAT SHIPS (Jon, Dec 14, on round 4: "I like one, but some of the galaxies are misshapen? I want them to
be real shaped galaxies that are believable... with good parallax and depth and color. Not just grey
specks."): take 1, the rich deep field, worked to that note. ONE's galaxies are drawn alone in a pass of
their own (`one_gal.gdshaderinc`, `field_deep`'s `one_gal` 2) placed just after the one light, so
nothing relights them; the sky's own pass leaves them out (`one_gal` 1), and the stars under them are
lit as before. Every other style's deep field is untouched.

- KINDS A PERSON KNOWS, each with a heart (the one block that holds its middle, its brightest): smooth
  ellipticals, a cream and gold middle in a peach body with a violet halo; lenticulars, a bright bulge
  in a flat lens with a crisp rim; face-on spirals, a gold bulge and two blue arms on a log spiral
  (looser on the small ones, so the S still shows) with pink knots on the big ones, over the disc's own
  faint light, darkest past the middle, so the arms stand out and the whole still reads as one disc;
  barred spirals, a gold bar a block thick with the arms leaving its ends; edge-on discs, a blue line
  with a gold bulge and, on the big ones, a dust lane a block below the middle; and pairs pulling at
  each other, a spiral with a small round companion, a faint bridge and one arm torn out into a tail.
  A spiral too small for arms (under about three blocks across its radius) is a blue oval round its
  heart. No irregular blobs, no grey mergers, and nothing small with a gold cross round its heart:
  at 2x that read as the chart's own orange marks.
- COLOUR in B's chart tokens only (`ChartPainted.RAMPS`): the arms' blue, the bulge's gold, the knots'
  pink, the ball's ramp, the dust's brown-black. The farthest are dimmer and redder: their discs in the
  arms' deep blues round a violet middle, their ellipticals in the ball's violet and rose, both with a
  peach heart. Ellipticals are rarer out in the open and common in the clusters, as in the sky.
- DEPTH: three depths, each its own size, light and detail. The far, a crowd of small ones 3 to 4.5
  chart px across (a heart and a body, redder); the middle, 4.5 to 7.5 (their outskirts a step down,
  hearts gold); the near, 8 to 12 (every step, hearts cream, knots and dust lanes); the groups'
  brightest with the near, the clusters' giant ellipticals with the middle, and the big one up front
  some runs, now a spiral, a barred one, an edge-on or a giant elliptical, dissolving a block at a time
  as it nears the panel or the bars. Nearer hides farther.
- PARALLAX: each depth is its own layer of the field (`fzAtL`), zooming at its own rate on a hop (A:
  far -0.6, middle -0.5, near -0.4, the big one -0.25) and sliding its own share of a pan or a wheel
  (B on the chart: 0.02, 0.05, 0.09 and 0.12; all well behind the deep stars' 0.25). The wheel is the
  field's own (`NavField.md#wheel-parallax`): the point under the cursor stays put in every depth and
  the galaxies round it spread out by their depth, the near most; wheeled back out, every one is back.
  The title's field is still (no hop, no wheel, no drift: `NavField.md#title-field`), so the title has
  no parallax to show.
- FULL: about as many galaxies as take 1 in the chart's open sky, more of them big enough to show their
  kind.

## Gas edges

Jon on the far galaxies, Dec 16: approved ("Smooth."), but on the title: "They look........ like
crunchy... like hard almost? Does that make sense? Like they don't look diffuse or gassy... but more sharp.
IDK. Kinda weird. The colors, shapes, and distribution of galaxies are GREAT." Round 5 gave him three
takes, each a different idea, behind a harness's switch; he picked take 2, gas edges, on both the title and
the chart, and it ships with no switch. The other two and the switch (`onesky=`) are gone, with their code.
The chart and the title draw the same galaxies in the same pass, so it changes both, and nothing else.

GAS EDGES, no smooth light at all, B's own way: each seam between two steps and the rim is shifted by a
4 x 4 Bayer dither fixed to the galaxy (`ogGal`'s `j`; so it rides with it and never crawls), wider on the
big ones (up to two and a half half-blocks), so a step dissolves into the next as gas does. Past the rim
the body's outermost tone a step down (the arms' second blue round a disc, the ball's second violet round an
elliptical, the far ones' darkest) is dithered ever sparser out into the sky (`ogHalo`): at least a block
and a half wide across the galaxy's narrow side, never past the cell the field looks through. Every block
it draws is a whole token at full cover (the big one up front's fringe fades with it by the panel), so
nothing new is in the palette. The colours, the kinds, the shapes and the spread are as he approved them.

Not picked: 1, a smooth glow of the outermost colour round the solid body, and 3, the body see-through from
the heart out (0.38 at the rim) with a faint haze past it.

## Core map

The core's map (Jon, Dec 14, on the sweep's F4: "IDK what is even going on here?"). With the soft hole
back (`#the-core`) the map round it is still RADIANT's cloud as ONE lights every map's: lit from the
system's sun toward the galaxy's core. At the core that light has nowhere to come from, so the gas is a
dark brown sheet, lit only by a far point off the frame, with one hard white smear where the wash's edge
crosses the bright gas. A candidate went behind a test run's switch: the gas lit orange by the hole's disc
from the hole itself, with RADIANT's soft haze and floor of before Nov 7 so the far gas was not black. Jon
could not see a difference (Dec 16: "Yeah I couldn't see it"), so it and its switch are gone and the
core's map is as the sweep left it.

## A giant on the map

A red giant's map in a clear sky (the sweep's F6, seed 4242 system 9): the field's far clouds round the sun
were lit in coarse lavender-blue plates. The field's far clouds (`field_deep`) take the system's sun as
their light (`_sun_of` on the field's `deep_mat`, set by `dress_local`), reaching 14 of its drawn radii; a
giant is drawn so big that the reach covers most of the frame, and `field_deep` lifts and half-tints the
dim navy gas toward the light, so the red sun's light came out lavender on the blue gas, in blocks the
size of the field's own. In ONE on a red giant's map the field's far clouds are not lit by the sun
(`cut_map` turns `os_on` off): they stay the field's dim navy, as at every other far cloud on the map. The
giant's own glow and the map's cloud, where there is one, are as before. The lit dust a clear sky's map
draws for its shadows (`OneShadow.md#lit-dust`) is lit in the giant's own red, and reaches as far as the
orbits do, not by the giant's drawn size.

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

## Map worlds

Jon on round 2's map (Dec 17): "Still kinda jittery." Measured on round 2's film and on per-frame traces
of seed 4242's system 1 (a pair of suns, three worlds): every world and both suns moved by whole 2x2
blocks, 2 game px a step (4 px of the 1920 window), since they were drawn into the half-size picture,
which has no place between its blocks. A world on a slant moved x and y on separate frames, often 1 to 3
frames apart, so its path was a staircase; the fastest stepped 22 times in 10 s. Its moons, its ring,
its marks and the ship in orbit went with it. The belts and the stars did not move in 5 s.

In ONE (every system but the core's black hole, whose lens reads the half-size picture) the worlds and
suns are drawn in a layer of their own over the half-size picture (`SystemView.fine`, `_worlds`), at full
size and still in 2x2 blocks. Each block is sampled where the half-size picture sampled it
(`WorldView.set_half_px`; the shaders' `half_px` and `half_ph`, the pixel pair a block's two pixels fall
in, by where the box's corner sat on that picture's grid), so a world keeps its own blocks as it moves and
nothing is blurred or filtered. Round 3 placed each on the nearest game pixel, with a little hold so a
slant stepped once; Jon on it (Dec 17): "Still jittery... Can't they glide smoothly?" Where they are
placed now is `#map-glide`. A pulsar is drawn in the half-size picture, as before.

Not quite round 2's pixels in one case: a world with an odd half size sat half a block off the half-size
picture's pixels, so each of its blocks was read right on a pixel edge, and the GPU's rounding chose the
side row by row; its ring's thin, checkered parts came out a little differently from row to row. A probe
of every ring size found even half sizes the same pixel for pixel, and odd ones different only there.
Now that edge is read the same side every time. PAINTED and the other styles keep the worlds in the
half-size picture, on its blocks, as before; so does LOCAL, which turns the map's sampling off on the
world the zoom ladder hands it (`LocalSky.adopt_near`).

## Map glide

Jon on round 3's map (Dec 17): "Still jittery. Can't they glide smoothly?" Round 3 moved a world a game
pixel at a time; traced on seed 4242's system 1, the fastest stepped on 21 of 240 frames and sat up to
0.6 px off its true place between. In ONE every world (its rings, its moons' shadows on it and its cast
shadow), both suns, the moons, a shattered world's rubble and the ship in orbit now sit at their true
place, a fraction of a pixel included, the way pixel-art games scroll smoothly: the art keeps its pixels,
the same size and sharp, and only a pixel that lies across a seam between two of them is drawn as both,
each by how much of the pixel it covers. Nothing else is mixed, and nothing is blurred.

How: the map's own picture puts every node on a whole pixel (`snap_2d_transforms_to_pixel`), so a world's
node sits on the pixel below its true place and the rest, 0 to 1 a side, is drawn on by its shaders
(`WorldView.put_at`, `glide_f`; `SystemView._put_sun` for the suns). The shaders (`one_glide.gdshaderinc`:
`planet`, `planet_ring`, `shattered`, `sun`) work out which of the art's 2x2 blocks each pixel lies
across (`glide_w`, at most four) and add their colours by the share each covers. They draw with
premultiplied alpha, so an edge over the sky is part world, part sky, by the same shares. Moons, rubble
and the ship are drawn on the CPU (`MapGlide`): their pixels are laid out on whole pixels, then each is
spread over the four pixels it overlaps by the same shares, and every pixel is drawn once. The cast
shadow's sides take the same coverage in the gas pass (`one_shadow`), so the shadow moves with its world.

Measured on the 2x window: every world and sun moves a little on every frame (0.01 to 0.08 px), never
a whole pixel at once, and sits 0.000 px off its true place; a world's rendered edge, filmed at the
closest zoom, never moved more than 0.16 window px a frame (round 3: 10 jumps of 1.7 to 2.5). The finest
step is a game pixel: the game is drawn at 960 x 540 and scaled up whole, so the seam blend is 2 window
pixels wide at 2x and 1 at 1x. Labels, orbit lines, marks and the stars keep their whole pixels. LOCAL,
the fight, the chart and the title are not touched: `fine` is the map's alone, and LOCAL turns the
map's sampling off on the world the zoom ladder hands it (`LocalSky.adopt_near`), as before.
