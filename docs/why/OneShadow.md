The reasoning behind ONE's shadows (`OneShadow`); each heading is referenced from the code by a `Why:` line.

## One shadow

Jon approved ONE round 1 (Dec 13, 131f4d63: "This is honestly perfect") and picked two shadow ideas
for round 2: worlds cast long hard shadows on the sector map, and eclipses (ring and moon shadows) at
LOCAL, built three takes each. His picks (Dec 14) are ONE's shadows now, with no switch: the world
shadows' take 2 (a band fading in four steps) and the eclipses' take 3 (hard, with copper). In every
other style nothing in `OneShadow` runs and every shader branch it adds is off (`sh_on` and `ecl`
false), so the three styles draw as before.

## World shadows

What a world's shadow can fall on is set by depth (the lesson of the Old hangar's banners and the
Korvan crane): only on what is behind it from its light, and only on what that light lights. On the map
that is the system's lit gas and dust, and the orbital plane (the grid and the orbits). It is not the
far stars or the galaxy's band: the sun does not light them, so no world can shade them. And it is
never a world, a sun, a moon or anything drawn in front.

Every shadow source on the map in ONE before this round, found first: the far picture's own shadows
(`map_shadows`, in PAINTED's two tones, inside the far picture the band memory paints), and in a cloud
RADIANT's shafts in the lit gas (`sky_nebula`'s `r_shafts`). Both went into the far picture before the
band memory, which painted them into the gas's own few steps, so a shadow read as more gas (seed 4242,
system 172). In ONE both are off (`_shadows` hidden, `r_shaft_k` 0) and this is the only shadow. The gas in a cloud
looks a little different from PAINTED's for that reason: the old shafts were broad and soft and
darkened gas well away from the worlds.

The shadow is drawn in two places:

- The gas: one pass in the map's half-size picture, after the paint and before the suns and worlds
  (`one_shadow.gdshader`), so it can only darken what lies behind them. It multiplies the painted gas in
  flat steps, as ONE's one light lights it. A caster's shadow there is its sphere's cylinder as the screen
  sees it: as wide as its disc, and as long as the cylinder, foreshortened by the plane's tilt (a shadow
  pointing toward you is shorter on the screen). Its length is in the world's true radii at the zoom, at
  least some drawn radii (the disc is drawn bigger than true when far out) and at most 24 drawn radii (a
  thin one longer read as a rod, as RADIANT's capped shafts found). A dark picture pixel the map's key lets
  through shows the field's void there, which is right: the gas is shaded, the far sky behind it is not.
- The plane: the grid (`map_fabric`) and the orbits (`one_shadow_lines`) fade only in the strip each
  world's shadow cuts through the plane (`sh_plane`), worked out in plane units, not across the shaft
  the screen shows. A line on the plane outside that strip lies in front of or behind the shadow, not in it.

Its shape (`sh_shape`, Jon's take 2): a band as wide as the world, in four flat steps from dark by the
world to nothing at its end, each seam a 2x2 checker. Its length is 20 of the world's true radii, at
least 10 drawn radii. Not taken: a hard dark wedge narrowing to a point, and that wedge with a lit rim.

Rings throw a fainter band as wide as their outer edge (half as dark); moons throw their own, short ones.
Pulsar systems keep their own light and get none.

## Bolder

Round 4: Jon, Dec 14, on three other takes of the world shadows (short, the plane only, soft) and none:
today's, "but maybe even more bold?" The shape is kept (the band as wide as the world, four flat
steps, the 2x2 checker at each seam, the same length); each step now takes 0.235 of the light, not
0.18 (`OneShadow.STEP`, the shaders' `sh_step`), so by the world the gas keeps 6% of its light, not
28%, and the last step before the end 77%, not 82%. The gas, the orbits and the grid take the same
step, so a shadow reads as one thing across them. Over clear sky there is nothing lit to shade: the far
stars and the band are not lit by the sun (`#world-shadows`), so only the grid and the orbits darken
there, as before.

## Eclipses

At LOCAL the world you orbit is drawn large and low (radius about 280 of the 960 x 540 view, its centre
about 465 down), lit from the upper left and a little behind. Its shadow runs down and to the right,
toward you, so it leaves the view through the bottom edge almost at once. Every eclipse there falls in
it or off the view: the rings' shadow on the world and the world's shadow on its near rings land below
or right of the frame, and a moon is in the world's shadow while on the view only for a few hundredths
of a turn, cut by the bottom-right corner (seed 4242: 2 of 12 ringed worlds with moons, systems 18 and
26; a moon crosses the face only low on it, and its shadow spot, further down and right, did not
show on the view in the pass filmed at system 28). So at LOCAL the eclipses change a
few pixels at most; that is the framing and the light. The same eclipses are set on the
map's worlds, where a world is drawn whole, and the world's shadow on its rings is where they read.
The Exchange window bakes its own world on the CPU (`SpaceBackdrop`), not this shader, so it has none
of this.

A world at LOCAL is shaded in its memory's pass (`WorldView._mem_setup`), which copies the screen
material's uniforms once and only `MEM_LIVE` each frame, so a moon's host (`ecl_host`, set each frame)
is set on both materials.

Before this round: the rings' shadow on the world (`ring_cast`), the world's shadow on its rings
(`dark_shadow`, in PAINTED the ring's darkest step), a moon's shadow spot on the world (`moon_sh`,
1.6 times the moon's size), and a moon in the world's shadow dimmed whole (`LocalLife`'s `kl`). In ONE a
moon is shaded where the world's shadow falls on it, pixel by pixel (`ecl_host`), so the edge of
the world's shadow sweeps across it, and is not dimmed whole.

The eclipses (`one_eclipse.gdshaderinc`, Jon's take 3): in a shadow there is no sunlight at all, so a
shadowed pixel is drawn as the night side is, with a hard edge, and the ring's thin ringlets and gaps
let light through (its own profile decides). Where a world's shadow lands on its moon or its rings, they glow a dim copper in two steps, lit
by sunlight its air bends into its shadow, as Earth's shadow reddens the Moon. Not taken: the night
alone, and an umbra with a checkered penumbra.

## Map eclipses

Round 4: Jon, Dec 14, on a film of a ringed world on the map, "Didn't we do eclipses differently
previously? What happened to those?", and of the eclipses, "make them show more... I guess I was just
more thinking about the STARCHART shadows on the planets": a moon's shadow on its world on the sector
map, not LOCAL. The map lights every style's worlds the same way (`SystemView.light_for_at`), and the
spot sits where the line from the moon along its world's light meets the world in every style
(`moon_sh`, the moon's place and depth about its world, set each frame from where the map draws it).
What differed was its size: PAINTED and SIMPLIFIED draw a dark spot 1.6 times the moon (`um`) with a
half-dark ring round it out to `um + 0.6 * pen` (`pen` grows with the moon's distance), while ONE's
hard eclipse (`ecl_sphere`) drew only the dark middle, about two thirds as wide, under half the area,
on worlds a few blocks across. So it showed less often and less.

On the map ONE's spot is now as wide as PAINTED's whole spot, ring and all, and all of it night, as
ONE's eclipses are (`ecl_moon_r`, on with `ecl_map`, which `OneShadow.dress_map` sets on the map's worlds
only): it shows whenever PAINTED's does, and darker. LOCAL's eclipses are as they were (its moons are
drawn large, `M.w` at least 3, and `ecl_map` is never set there).

## Moon shadow takes

Jon, Dec 16, on round 4's eclipse film: "It looks really big for the moon size? Can you zoom in as far as
you can and give a couple of options?", then "I really want to be able to see eclipses and such on planets
with moons in the sector map." Today's map spot (`#map-eclipses`) is 1.6 times the moon (at least 1.2 px)
plus PAINTED's ring, about two and a half times the moon's drawn radius, on worlds a few blocks across. A
test run's `onemoon=N` (ONE's map only, `OneShadow.moon_take`, the shader's `ecl_moon_take`; 0 is today's)
draws three takes, each night where it is dark (`ecl_moon_lit`):

1. Moon-sized: night out to the moon's drawn radius (`mrad`), hard, and never under 1.1 of the world's
   blocks (a px at the opening zoom), so the smallest moon still leaves a spot you can find.
2. Dark core, dithered edge: night only the moon's size, and round it out to a block and a half past it a
   ring dithered half night on the world's own checker, so it reads from further off without a solid blot.
3. Shrinks with distance: the shadow's cone. The dark middle shrinks and the dithered edge widens with the
   moon's distance from the face (`ECL_CONE`, 0.08 a px), so a near moon casts a crisp spot its own size
   and a far one a dithered ring with a half-dark middle.

The map's world is drawn in blocks (a px at the opening zoom, 2 px at the closest) and a moon at the
opening zoom is a dot a pixel or two across, so a spot only the moon's size would often fall between
block centres and not show: every take keeps the block the shadow's middle falls in dark (take 3 half
dark once its middle has shrunk away). LOCAL's eclipses never read the switch.

How often (seed 4242, every system's map at its opening zoom, measured by the line from each moon along
its world's light): 213 of 288 systems have a world with moons, 291 worlds, 422 moons. 226 of those worlds
get a moon's shadow on the face you see at some point in its orbit (157 of 188 plain, 69 of 103 ringed);
a moon-world shows one about 9% of the time. The first moon goes round in 25 s and its shadow crosses for
about 2 s a pass; the second and third (17 s and 13 s) about 0.7 s and 0.4 s. The takes change only the
spot's size, so how often is the same, give or take the frames near the limb.
