The reasoning behind ONE's shadow takes (`OneShadow`, round 2); each heading is referenced from the code by a `Why:` line.

## One shadow

Jon approved ONE round 1 (Dec 13, 131f4d63: "This is honestly perfect") and picked two shadow ideas
for round 2: worlds cast long hard shadows on the sector map, and eclipses (ring and moon shadows) at
LOCAL. Each is built as three takes for him to choose from, behind a harness's
`onetake=worldshadow:N,eclipse:N` (N 1 to 3), read only in `style=one` (`OneShadow.take`). With no take
nothing in `OneShadow` runs and every shader branch it adds is off (`sh_take` 0, `ecl` 0), so ONE and
the three styles draw as before.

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
system 172). With a take on, both are off (`_shadows` hidden, `r_shaft_k` 0) and the take is the only
shadow, so what Jon judges is the take alone. The gas in a cloud looks a little different with any take
for that reason: the old shafts were broad and soft and darkened gas well away from the worlds.

The take is drawn in two places:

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

The three takes (`sh_shape`):

1. A hard dark wedge: as wide as the world where it leaves it, narrowing to a point at its end, one flat
   dark, no penumbra.
2. A dithered shadow that fades with its length: a band as wide as the world, in four flat steps from
   dark by the world to nothing at its end, each seam a 2x2 checker.
3. The hard wedge with a lit rim: a game pixel of the gas just outside each edge lit brighter, fading
   along its length. Only gas is lit; the void is not (it would set the field's stars a line of the
   picture's own void).

Rings throw a fainter wedge as wide as their outer edge; moons throw their own, short ones. Pulsar
systems keep their own light and get no take.

## Eclipses

At LOCAL the world you orbit is drawn large and low (radius about 280 of the 960 x 540 view, its centre
about 465 down), lit from the upper left and a little behind. Its shadow runs down and to the right,
toward you, so it leaves the view through the bottom edge almost at once. Every eclipse there falls in
it or off the view: the rings' shadow on the world and the world's shadow on its near rings land below
or right of the frame, and a moon is in the world's shadow while on the view only for a few hundredths
of a turn, cut by the bottom-right corner (seed 4242: 2 of 12 ringed worlds with moons, systems 18 and
26; a moon crosses the face only low on it, and its shadow spot, further down and right, did not
show on the view in the pass filmed at system 28). So at LOCAL the takes change a
few pixels at most; that is the framing and the light, not the takes. The same takes are set on the
map's worlds, where a world is drawn whole, and the world's shadow on its rings is where they read.
The Exchange window bakes its own world on the CPU (`SpaceBackdrop`), not this shader, so it has none
of this.

A world at LOCAL is shaded in its memory's pass (`WorldView._mem_setup`), which copies the screen
material's uniforms once and only `MEM_LIVE` each frame, so a moon's host (`ecl_host`, set each frame)
is set on both materials.

Before this round: the rings' shadow on the world (`ring_cast`), the world's shadow on its rings
(`dark_shadow`, in PAINTED the ring's darkest step), a moon's shadow spot on the world (`moon_sh`,
1.6 times the moon's size), and a moon in the world's shadow dimmed whole (`LocalLife`'s `kl`). With a
take, a moon is shaded where the world's shadow falls on it, pixel by pixel (`ecl_host`), so the edge of
the world's shadow sweeps across it, and is not dimmed whole.

The three takes (`one_eclipse.gdshaderinc`):

1. Night: in a shadow there is no sunlight at all, so a shadowed pixel is drawn as the night side is,
   with a hard edge. The ring's thin ringlets and gaps let light through (its own profile decides).
2. Umbra and penumbra: a dark core and a checkered band round it, wider the farther the shadow falls.
3. Copper: as 1, but where a world's shadow lands on its moon or its rings, they glow a dim copper in
   two steps, lit by sunlight its air bends into its shadow, as Earth's shadow reddens the Moon.
