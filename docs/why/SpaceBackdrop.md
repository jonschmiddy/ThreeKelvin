The reasoning behind `tkg/scripts/ui/SpaceBackdrop.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Sky rules

Above `enum Kind { DEEP, PLANET, GIANT, ASTEROIDS, STAR, FLEET, CORE }`:

```text
What is out there, behind the fight.

The void is never flat black — but until this existed every sector WAS the
same black with a different wash over it, so a shipyard in a capital and a
beacon at the edge of nothing looked like the same place. This paints one
large body per system, and a starfield whose density and colour follow the
same seed.

Two rules hold the whole file together.

**It follows from the place.** A station orbits something, so a station
sector has a planet in it. A beacon is put where there is nothing to put it
near, so an event sector is empty sky. Derelicts drift where the rocks are,
fauna follow the gas giants, and a fleet is only ever in space somebody
holds. Nothing is rolled freely: the roll picks between the things that are
true of that node, and the node's own axes — development, security, berths —
decide which list it rolls on. That is what makes the sky readable. If you
have learned that lit cities mean a settled world, an unlit one means
something.

**It is fixed for the run.** Everything derives from the node index, so a
system has the same sky every time you fly back to it and none of it is
saved. The planet texture is baked once into an Image on arrival; the rest is
a few hundred rectangles regenerated from the seed each redraw, which is why
nothing here is stored in an array.

It draws between the wash and the nebula gas, never over the ship, and it is
deliberately dim — this is depth, not subject matter. A planet you notice
more than the thing shooting at you is a bug, so every surface colour is
pulled toward VOID before it is written.
```

## Palette

Above `const HUES := {`:

```text
Palette anchors, in hue-sat-val, one row per world class:
[hue, hue jitter, saturation, value]. Not UITheme constants, because a planet
is the one thing in the game that is supposed to have a colour nobody chose —
the theme's job is to keep the interface coherent, and this is sky. What
keeps it in the game's register is the last step of _surface(): everything is
mixed toward VOID and lit cold.
```

## Framing

Above `var frame_in: Rect2 = Rect2()`:

```text
WHERE THE WORLD IS FRAMED, when something other than the sector draws this
sky. The Exchange hangs it behind a room whose counter and floor cover the
bottom third of the view, which is where most worlds sit: of 60 station
skies behind its five rooms, 8 showed any of their world through a window
(2026-09-27). Given a rect in view pixels, the world is drawn there instead:
whole and centred when it fits, its upper limb rising into the lower part of
the rect when it does not.

THE LIMB, NOT THE PICTURE'S EDGE. The baked world carries a margin of halo,
ring and moon round its disc, a fifth of its height on a big one, so placing
the picture's top put the planet itself below a hangar door's sixty-pixel gap
entirely. What is placed is the disc: `_disc_top` down the picture, `_disc_r`
across.
```

## Bake timing

Above `var _node: MapGen.MapNode = null`:

```text
The system whose sky this is, and the view height its world was baked for.

Both exist because of when setup() is called. The sector screen tells this
control where you are while it is still building itself, and a Control has no
size until the layout pass at the end of the frame — so a world baked inside
setup() is sized against a height of zero. The bake waits for a size instead,
and runs again if the view ever changes height enough to matter.
```

## Pick rolls

Above `func _pick_open(n: MapGen.MapNode, r: RandomNumberGenerator) -> int:`:

```text
FIGHT, and anything the map adds later: the axes decide.

One roll per question, not one roll re-read. A single number tested against
0.42 and then against 0.55 is not two independent chances — passing the first
test has already eaten most of the range the second one needed, and the
weights stop meaning what they say.
```

## World bake

Above `func _bake_world(n: MapGen.MapNode) -> void:`:

```text
Bakes the planet, its rings and its moon into one texture.

Baked rather than drawn, for two reasons that both matter. A lit sphere is
per-pixel work — normal, terminator, dithered ramp — and doing that in _draw
would redo it every time a card moves. And an Image lets the ring occlude the
planet at the top and the planet occlude the ring at the bottom by writing
pixels in order, which draw calls cannot do without splitting the ring in
half and hoping the seam lands somewhere invisible.
```

Inside `_bake_world()`, above `var want: float = maxf(40.0, frac * maxf(size.y, 240.0))`:

```text
Source resolution follows the size it will be drawn at, so a world is
about three screen pixels to the source pixel whether it fills the frame
or sits in a corner. Fixing the source instead would make big worlds mush
and small ones needlessly expensive.

The ceiling is measured, not guessed. A lit sphere costs about five
microseconds a pixel in GDScript, so radius 64 is roughly 95 ms of bake
and radius 78 is 140 — one frame you do not notice on arrival against
eight you do. Past that a world grows by drawing its pixels bigger.
```

## Composition

Inside `_bake_world()`, above `var shot := r.randf()`:

```text
Composition, in four shots, and `frac` is the RADIUS as a fraction of the
view's height — so 0.6 is a body wider than the frame with its centre off
the bottom edge, and 0.08 is a dot. Reading it as a diameter is how the
first pass ended up with corner accents three hundred pixels across.

A limb rising out of the bottom edge is the shot that reads as "in orbit",
so stations get it most of the time and everything else is further away.
The top-left is never used: the sector readout is written there, and text
over a planet is text you cannot read.
```

## Light direction

Inside `_far_sun()`, above `var at := size * 0.5 + _light * Vector2(size.x * 0.46, size.y * 0.44)`:

```text
Plus, not minus: _light points at the star, so the star is that way. The
sign matters more than it looks — with it wrong, every world in the game
was lit from the opposite side of the frame to its own sun.
```

## Asteroids

Above `func _asteroids(r: RandomNumberGenerator) -> void:`:

```text
Rock, in three depths, along a belt rather than scattered evenly. A field
with a direction reads as an orbit you are crossing; the same rocks spread
uniformly read as noise.

The near rocks are pushed to the edges deliberately: a boulder across the
middle of the frame sits between you and what you are shooting at, and the
backdrop does not get to do that.
```

## Galactic core

Above `func _core(r: RandomNumberGenerator) -> void:`:

```text
The core of the galaxy, from inside the disc: stars too dense to resolve,
the haze they add up to, and the dust that cuts across it. The one place in
the game where the sky is bright.

Everything here follows one line — same centre, same slope — so the stars,
the glow and the lanes read as one object seen edge-on. The glow is dithered
rows rather than filled rectangles, because a rectangle of translucent
colour over a starfield is a user-interface panel whatever colour it is.
```

## Sliced bake

Above `var bake_later := false`:

The Exchange's sky is the one world bake made for a room nobody is looking at yet: `RoomsAhead`
loads the Exchange while the dock is quiet, and the bake alone was 30 to 41 ms of one frame in a
window (Nov 14, `DeckRideBench mode=arrive`, the PC). With `bake_later` set, `setup` only takes
the rolls (`_bake_begin`) and `bake_step` paints whole rows, about `SKY_STEP_PX` pixels a frame,
until `_bake_end` makes the texture. Every pixel is a function of its place and the recipe alone
(`_surface`, `_halo`, `_ring_colour`, `_moon_px`, `_sieve` take no roll), so the picture is the
same bytes whichever way it is painted; `StationAheadTest` compares the baked bytes of a sky
painted ahead with one baked whole, and of one ridden into half painted. Every other caller leaves
`bake_later` off and bakes whole, as before. A sky whose bake is still in slices is not drawn:
the Exchange keeps its viewport on `UPDATE_DISABLED` until the last slice, and `finish_bake` (any
ordinary `_ensure_sky`) paints what is left at once. The texture is never made inside `_draw`.

## Fine bake

Above `var bake_in: Rect2 = Rect2()`:

The Exchange's sky was Jon's "way lower res than the ships that pass in the background" (Dec 12).
A world is baked at a third to a quarter of the size it is drawn at (`_bake_world`'s rule above,
made for the sector screen), so behind the Exchange's window one of its pixels was three or four
room pixels across, while a passing ship's is one. Given `bake_in`, the same world (every roll,
the box, the disc, its place) is baked `_body_px` times finer: each picture pixel samples the
world at its own centre, `(p - (s - 1) / 2) / s` in the world's own pixels, and the dithers and
sieves run on the fine pixels, so the planet is the same planet with its pixels the ships' size.
Only the window that falls inside `bake_in` is painted (`_fit_window`), as the room shows the sky
through one slot, so the bake costs about what the coarse whole world did.

Measured Dec 12 (headless on the PC with other builds running, both bakes timed in one process,
best of two, 40 station skies at each of the five levels, `ExchangeSkyTest` prints the same for 8):
the coarse whole world took 5 to 326 ms, median 126; the fine window takes 24 to 256, median 101.
Big worlds (radius 64, 125 of the 200) went from 157 to 124 at the median, as the window holds
less of the disc than the coarse box did; small ones from 12 to 59, still under the big ones'
worst. System 0, the one every station shot and bench docks at, went from 31 to 38 ms to 51 to
80. The older "22 to 47 ms" in `ExchangeScene.md#plate-ahead` was that system's world alone.

`DeckRideBench` the same day, two rounds each, before and after: a ride to the Exchange after
the dock's quiet half second (`mode=arrive`, the slices done) is unchanged, its worst frame 5 to
9 ms; the cold tour's `stock>hold`, which rides in before any slice has run and so bakes whole in
the first draw, went from 60 and 93 ms worst at the median to 91 and 141 at system 0. On the big
worlds that ride should be cheaper than it was, by the bake times above (not benched).

## Layers

Jon, Dec 12, on the Exchange's sky: "Just keep a note that it should match the renderer as well
(e.g., simplified, painted, radiant.)" Each style's sky is a pass over the far sky that runs
before the sun and the worlds and never repaints them: PAINTED's band memory and paint
(`SectorPainted`), RADIANT's one light (`sky_repaint`). So the picture splits in two along that
same line. `Layer.SKY` draws the stars, a far galaxy and the core's band and never bakes a world;
`Layer.FRONT` draws the far sun, the world, rocks, hulls and a near star over the pass. FRONT
still walks the stars' rolls without drawing them, so every later roll lands where `ALL` puts it,
and the two layers together are `ALL`'s picture. `ALL` is drawn exactly as before, as SIMPLIFIED's
window is today's (`ExchangeScene.md#style`).
`Layer.SKY_UNSTARRED` is `SKY` without its stars, under a take that brings its own (RADIANT's take
B, LOCAL's stars: `ExchangeScene.md#radiant-takes`).

## Radiant light

Above `var radiant_light := false`:

RADIANT's take A for the Exchange's window (`ExchangeScene.md#radiant-takes`): the world lit as
RADIANT lights LOCAL's near worlds (`planet.gdshader`'s RADIANT branch), in the bake, so it is
still painted once. Everything rolled is the same (`rec.light` is set after the last roll), so the
ground, its palette, craters, caps, storms, rings, moon and box are today's; only the light that
falls on them changes. The light comes from a little behind (`LocalSky.RADIANT_LIGHT_Z`), so the
terminator is hard and most of the face is night. Each pixel's ground colour is taken as an albedo
and lit with the shader's own weights (`R_WK`, `R_WRAP`, `R_LPOW`, `R_EDGE`), its night filled
with LOCAL's clear-sky fill and a backlit rim, washed by a near world's haze
(`LocalSky.NEAR_HAZE`), toned, stepped in twentieths on the window's 2x2 dither. Then RADIANT's
shade (`LocalSky.GLOW_LOOK`: a grey dark toward deep violet at its own brightness) and the
window's own pull toward the void, so it still sits behind the passing ships. The fill is the
clear sky's even in a cloud (LOCAL takes the cloud's colour there); not matched. The bake is about
30% longer than today's (median 135 against 104 ms over 40 seed-7 skies, headless).
