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

## Round 4

Jon, Dec 14, on round 3's film of n172's map wheeled in: "This is kinda weird. IDK." Three takes behind
a harness's `onemove=shadow:N` (`OneMotion.move`), and `shadow:0` for none at all (the old shadows stay
off), since he may drop it:

- **shadow 1, short**: today's band and four steps, gone within three of the world's widths as drawn
  (6 drawn radii), on the gas and the plane.
- **shadow 2, the plane only**: the grid and the orbits fade in each world's strip as today; the gas is
  untouched (no gas pass).
- **shadow 3, soft**: the gas a step down its own ramp, set in the cloud's own pass before the band
  memory (`oneShade` in `sky_nebula`), fading smoothly along its length and at its sides, so the band
  memory cuts its edge along the gas's own shading and there is no straight edge. Only in a cloud (a
  clear sky's far clouds have no such pass); the plane fades softly too, a fifth of its light at most.
