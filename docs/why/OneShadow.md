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
  least some drawn radii (the disc is drawn bigger than true when far out) and at most 36 drawn radii (a
  thin one longer read as a rod, as RADIANT's capped shafts found; 24 till `#more-dramatic`). A dark picture pixel the map's key lets
  through shows the field's void there, which is right: the gas is shaded, the far sky behind it is not.
- The plane: the grid (`map_fabric`) and the orbits (`one_shadow_lines`) fade only in the strip each
  world's shadow cuts through the plane (`sh_plane`), worked out in plane units, not across the shaft
  the screen shows. A line on the plane outside that strip lies in front of or behind the shadow, not in it.

Its shape (`sh_shape`, Jon's take 2): a band as wide as the world, in four flat steps from dark by the
world to nothing at its end, each seam a 2x2 checker. Its length is 30 of the world's true radii, at
least 15 drawn radii (20 and 10 till `#more-dramatic`). Not taken: a hard dark wedge narrowing to a point, and that wedge with a lit rim.

Rings throw a fainter band as wide as their outer edge (half as dark); moons throw their own, short ones.
Pulsar systems keep their own light and get none.

## Bolder

Round 4: Jon, Dec 14, on three other takes of the world shadows (short, the plane only, soft) and none:
today's, "but maybe even more bold?" The shape is kept (the band as wide as the world, four flat
steps, the 2x2 checker at each seam, the same length); each step now takes 0.235 of the light, not
0.18 (`OneShadow.STEP`, the shaders' `sh_step`), so by the world the gas keeps 6% of its light, not
28%, and the last step before the end 77%, not 82%. The gas, the orbits and the grid take the same
step, so a shadow reads as one thing across them. A clear sky had nothing lit to shade (the far stars
and the band are not lit by the sun, `#world-shadows`), so there only the grid and the orbits darkened;
the system's own lit dust is what a clear sky's shadows fall on now (`#lit-dust`).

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

## Moon shadow by zoom

Jon, Dec 16, on round 4's eclipse film: "It looks really big for the moon size? Can you zoom in as far as
you can and give a couple of options?", then "I really want to be able to see eclipses and such on planets
with moons in the sector map." Three takes went behind a test switch (the moon's own size; a moon-sized
core in a dithered edge; a cone that shrank with the moon's distance). He took none: "I like today's view,
but it's too big when the planet is zoomed out."

So the spot is today's (`#map-eclipses`: 1.6 times the moon, at least 1.2 px, plus PAINTED's ring, all
night) at the map's closest zoom, 4.0, and narrows as the map zooms out, to the moon's own drawn radius
(`mrad`) at 0.345, the opening zoom of most systems (230 of 291 moon-worlds on seed 4242). Between, the
radius is `mix(moon, today, k)`, with `k` a smoothstep on the zoom's log (`OneShadow.moon_k`, `MOON_NEAR`,
`MOON_FAR`), set on each map world every frame (`step_map`, `ecl_zoom_k`) so it follows the wheel with no
step. Below 0.345 it stays the moon's size, above 4.0 there is no zoom.

The map's world is drawn in blocks (a px at the opening zoom, 2 px at the closest) and a moon at the opening
zoom is a dot a px or two across, so a spot the moon's size would often fall between block centres and not
show: the block where the shadow's middle lands on the face you see is always night (`ecl_moon_mid`). At
the closest zoom that block is inside today's spot, so the closest zoom draws as before. LOCAL's eclipses
never set `ecl_map`, so none of it reaches them.

How often (seed 4242, every system's map at its opening zoom, measured by the line from each moon along
its world's light): 213 of 288 systems have a world with moons, 291 worlds, 422 moons. 226 of those worlds
get a moon's shadow on the face you see at some point in its orbit (157 of 188 plain, 69 of 103 ringed);
a moon-world shows one about 9% of the time. The first moon goes round in 25 s and its shadow crosses for
about 2 s a pass; the second and third (17 s and 13 s) about 0.7 s and 0.4 s.

## More dramatic

Jon, Dec 17, on the map: "can we have the planet and moon shadows be a bit more dramatic?", then "Longer,
too." The idea is kept (`#bolder`'s band as wide as the world, four flat steps, a 2x2 checker at each
seam; `#moon-shadow-by-zoom`'s spot); each part is pushed a step, on ONE's map only:

- **darker for longer**: the steps fall by the square of the way along (`sh_shape`, `1 - f*f`), not
  evenly, so the darkest step runs a third of the length (it was an eighth) and the next one on to 60%
  (it was 38%): the shadow stays dark most of its way and fades near its end. Each step takes 0.24 of the light (`OneShadow.STEP`, was
  0.235), so by the world the gas keeps 4%.
- **crisper**: the checker at each seam is 0.3 of a step wide, not 0.5, so a seam is a narrow dither and
  not a wide grey; and the band's sides take each block's coverage (`#map-glide`), a clean edge that moves
  with its world in place of one that steps.
- **longer**: 30 of the world's true radii, at least 15 drawn (was 20 and 10), and at most 36 drawn radii
  (`LEN_MOST`, was 24). What caps it is that and the screen: the band is worked out for every pixel of the
  map's half-size picture (`one_shadow.gdshader`), not drawn into a texture with a margin, so it runs on
  to the picture's edge and stops there. Past 36 drawn radii a thin world's shadow reads as a rod.
- **the moon's shadow on its world**: in ONE's paint the shadow took the ground's own night step, so on a
  dark band it hardly showed. Now it is the ramp's darkest step whatever the ground, and the block where
  its middle lands (`ecl_moon_mid`) the outline's ink, darker than the night side; zoomed out it is 1.4
  times the moon's drawn radius (`ECL_MOON_OUT`; it was the moon's own), so it covers a block more often.
  At the closest zoom it is as before (`#moon-shadow-by-zoom`).

Moons' own cast shadows on the gas take the same length rule (they are short: their size gives it).
LOCAL's eclipses, the fight, the chart and the title never set `ecl_map` or draw this pass, so none of it
reaches them; PAINTED and the other styles draw no `OneShadow` at all.

## Lit dust

Jon, Dec 17, on a nebula system's map (172) beside a clear sky's (1): "I want THESE kinda shadows for
every sector map. Maybe we have to make them more or less intense based on whether it's clear sky or a
nebula... but I like the length and the dither." A shadow shows only on what the sun lights, and a clear
sky had nothing lit near its worlds. Of two ways offered he picked: "Give every system a faint glow of lit
dust around its sun, which real star systems have" (the zodiacal dust).

In ONE, on a map with no cloud (not round a hole or a pulsar, which has no shadow pass), the shadow pass
(`one_shadow.gdshader`) first adds the system's dust (`one_dust.gdshaderinc`): a thin disc in the plane,
as tilted as the orbits, lit by the sun (and a twin's star B, each in its own colour), brightest by the sun
and on a faint floor (0.15 of it) out to the last orbit, gone a little past it, so a far world's shadow
still lands on something. Its colour is the sun's paled a third toward white (added over the navy, the sun's yellow alone
went olive); a giant's is its own red, and its reach is set by the orbits, not by the giant's drawn size
(`#a-giant-on-the-map`, in `OneStyle.md`). It is in the gas's look: 2x2 blocks, four flat steps with a
checker at each seam, mottled, and the mottle drifts with the gas's drift (`one_drift`'s layer slide).

Then the shadow falls on it as on a nebula's gas, with the same length, steps and checker, over the dust
and over the sky the key shows behind it (the field's far clouds and the void): the same multiply as in a
cloud, so a clear sky's bands are as dark as a nebula's (the darkest step leaves 4%). The map's key lets
dim pixels through to the field and keeps near-black ones as black, so the pass works out the sky the key
would show (`key_field`, the field's picture, as the grid does), adds the dust, shades both and writes the
colour the key turns into that (`key_write`).

Two strengths for Jon to pick from, with no default for players until he does (`OneShadow.DUST`, the
harnesses' `dust=a|b`; with neither the dust is off and the map is as before): a, 0.06 at its brightest
(sRGB added), b, 0.12. Both lift the clear sky inside the last orbit a little toward a grey violet (the
map's glow grades what the picture holds, and the dust's pixels are the picture's now); at 0.1 and 0.18 a
first try washed the blue field clouds grey across the whole map, and a floor of 0.3 of the dust's light
did the same far from the sun, so the floor is 0.15. A pixel with no dust and no shadow is left exactly
as it was. The dust costs about 0.05 ms a frame. A nebula's map never draws it and is unchanged.
