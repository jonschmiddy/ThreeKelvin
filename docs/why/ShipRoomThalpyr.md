# ShipRoomThalpyr

Thalpyr's ship-select room, the Casting bed, ported from Jon's approved film (Nov 24: `tk-scratch/shipselect/
life2/thalpyr/r14/show18.mp4`, drawn by `show18.py` and its imports). The film's code is the source of truth;
`tk-scratch/shipselect/port/thalpyr/export.py` imports it and writes everything static into
`art/sprites/station/shiprooms/thalpyr/`.

## light

show18 lights the room as `engine.Lights` does: every light is a field on a 2x2 cell grid (480 x 270). A cell sums
field x weight x colour (l3), the weights (s0) and the weights x breath (s1). The sum is stepped into sixths (below
1.5 steps it runs smooth), what passes 1 is kept as a little extra brightness, and the breath multiplies after the
stepping, so a breathing furnace never makes its band edges creep. The room is `albedo x m x 1.7`, the burning layer
over it unlit.

No light casts a hard floor shadow (show23, Jon three times: "guy still has his weird shadow"): the pours, the roar,
the arc, the grinder and the lamp tech's lamp light the floor with no cut-outs. The only floor shadows are each
thing's contact shadow and each walker's one soft shadow from the wall (see walker-shadows). The posts keep their
backlit faces from the wall's light.

The static fields are baked by the exporter from the film's own functions (`fields.png`, 32 channels, 4 to a layer):
the lamps, the bed and front-lane lights and the ring band's steady fill as one RGB+weight layer; each furnace's
wall, foot and floor glow; each pour's floor fan with the posts', hulls', lift's and fettler's shadows in it (an
area light, `shadows13.area`); the posts' backlit faces; the roar's flood out of furnace 2 at five openings, which
is where the long ship shadows on the floor come from; the arc at the welder's three torch positions; the grinder's
and the lamp tech's spills; the tired lamp; the ring band and the inner lips. The pools that move (a pour's wall
glow and landing, a mould's heat, the jib lamps, a carried plate, the beacon's sweep, the drone) are computed in the
shader from a list set each frame, with the film's own pool shapes: on the wall round 14's soft bump (never a box),
on the floor the ellipse. The people walking through a pour's or the roar's light cut their shadows out of it
analytically (`shadows13.point`).

The shadow fields were baked round the GAME's posts, not the film's: the game moves the posts off the belly guns
(Korvan's gun rule), so Thalpyr's posts stand 13 to 51 px from where the film's stood. The posts the bake used are in
`layout.json` (`thalpyr.game_posts`); if a hull's kit ever moves them, run the exporter again.

The hulls are lit as `show18.light_hulls`: core2's warm key from the furnace wall, shaded toward the belly; the room's
hull lights (the furnaces, the pours, the cooling moulds, the roar, the arc, the grinder, the lamp tech's lamp);
the floor's light under the hull bouncing up into the belly with a steady warm fill; the rim stepped in three and
only where the outline faces one of those lights (Jon, round 10: "the outer glow on the Solari ships is odd"); the
brass catching more as the fire flares. The hull's own furnace is the game's (`ThalpyrFurnace`), drawn over it.

## cycle

No conveyor: six moulds sit still under the six taps, and one tap opens every 5 s in the order 2 5 3 6 4 1, so the
light jumps across the hall. A bay's clock u runs from its tap opening: the pour 0-2.73 s (white-core stream,
splash, sparks, the fill rising), the full mould white-yellow to 5 s, a crust and the cooling bands to 15 s, the
quench 15-17 s from the fixed nozzle on the bed's lip (spray and round steam puffs), the jib 19-25.5 s lifting the
plate onto the bay's stack, then the mould waits empty. Every state is a pure function of the clock, as in the film,
so the loop wraps without a seam.

## crew

Round 13 (Jon: "The people here doing jobs here... makes no sense") replaced the lever tappers and the bellows hand
with plate handlers whose every move has its effect in front of you: per bay, out of the nearest wall-foot door with
an empty trolley; last cycle's chalked plate slid off the stack onto it; the new plate steadied down onto the stack as
the jib lowers it, and chalked; the trolley pushed out through the door. Round 14 (Jon: "all the people working in
the background are floating") put every wall-foot figure, stack and trolley wheel on the floor line, row 212, where the
wall's skirting meets the tiles, each with a contact shadow, and walked the handlers at their own sprite's pace and
step (t_loader 7.8 px/s, 1.5 px), so their feet stay planted. Arms are 1 px lines, level or plumb, and reach up only to
a plate already down at chest height. Bay 1's stack is out of the picture, so nobody works there.

In front of the hulls: the lamp tech walks the heavy's belly, stopping at three spots to shine his lamp up on it
(Korvan's flashlight: a raised arm, a cone that ends where it meets the plating, a stepped spot there); the fettler
grinds on his ladder at the light hull's nose in bursts; the welder works on his lift under the medium, its arc a
small area light; two carriers cross the front lane. Each casts its shadow in the pours' and the roar's light, and has
a contact shadow on the floor.

## fx

The film's particles are deterministic: each is born at a time on a hashed schedule that wraps the loop and is
simulated from its birth (`show.Emitter`, 90 Hz; `engine.Particles`, 120 Hz). The game steps the same births and the
same physics incrementally each frame, so a particle is where the film's would be give or take a frame's step; it
never simulates a particle twice. The pours throw splash sparks off the metal's surface; the hot moulds and the
furnaces drift embers up; furnace 2's roar throws embers and spill; a plate landing on its stack clanks dust off it.
The quenching plate's steam rolls up the wall in round, lobed puffs with a denser core and a thinner rim (round 15: never the old dither squares), lit warm from the
plate below and by the room.

## fx-cost

Dec 9: the room ran near 30 fps on an RTX 3070 because its air cost about 23 ms of GDScript a frame (the steam
13 ms, the motes 7, the smoke 2.5). Every change since keeps the film's pixels exactly: a 900-frame film of the
whole loop (`ShipRoomShot room=thalpyr frames=900`) is byte-identical before and after (`tools/dev/golden_diff.py`).

- **Hashes once.** A puff's or mote's hashes hang only on its index, so `ShipRoomThalpyrFx._tables` works them out
  once with the same `hash1` calls, kept as doubles (a float32 table would round them). The steam's puff loop runs
  only over the puffs born by now and younger than the longest life (5.6 s); the tests inside are unchanged. The dust
  keeps only the motes its own position test could ever pass.
- **The puffs keep Godot's triangulation.** A puff is a 20-gon `draw_colored_polygon` triangulates. Drawing it as a
  fan from its middle covers the same polygon in theory, but 6 of 900 frames came out different by a few pixels:
  the ear-clipper's thin triangles rasterise a pixel twice or not at all here and there, and the film has those. So
  each puff is triangulated with `Geometry2D.triangulate_polygon`, the same call, and only the drawing changes.
- **One draw for every puff.** A polygon each was a command each, with its own vertex buffer made and freed every
  frame (about 7 µs a puff, some 530 puffs a frame). The steam's and smoke's puffs go into one triangle array in
  their drawing order, each vertex carrying its puff's colour: triangles in one draw blend in order, and a colour
  the same at every vertex of a triangle is that colour, so each pixel blends as before.
- **`l3_at` without `get_pixel`.** `_f` read a pixel per channel and built an Array each time (about 25 µs a call,
  500 calls a frame). The fields are RGBA8, so their bytes are read straight, through a table of each byte's value as
  `get_pixel` gives it (made by `get_pixel` on an image of every byte) times `fscale[k]`: the same doubles. A cell's
  sum through the furnaces' terms is kept until `_pour_w` changes (only as a pour steps up or ends). The pools are
  banded by 64 columns and a pool skipped where every column is a radius or more off its middle, which is exactly
  where `_pool_at` gives 0 (and adding a zero vector changes nothing).
- **The bed's burning runs.** A burning pixel (alpha `GLOW`) is drawn its own colour wherever it is
  (`ship_room_thalpyr.gdshader`, BACK), so a run of one burning colour along a plate row is one rect, the same pixels.
  The lit pixels stay one rect each: they read the light at their own interpolated position.
- **The crew's still things worked out once.** A contact oval hangs only on its arguments, the fettler's ladder on
  nothing, the lamp tech's beam light on where he stands and faces: each is worked out once and its rects drawn again
  in the same order. The beam's light is added under the plain canvas shader, so a run of one colour along a row is
  one rect there too.

## walker-shadows

Round 20 (show20, Jon: "This guy's shadow is weird"): the front-lane walkers had thrown a hard cell-grid wedge from
every pour and from the roar at once, long and at odd angles. Now each walker throws one shadow from the furnace wall
behind him: his current pose's silhouette, flipped and flattened onto the floor toward the camera (0.4 of his height),
its top row on his feet, leaning away from the nearest furnace (at most 0.5 px a row), x0.5 on its near half and x0.72
on its far half, as strong as the floor's light at his feet (a dim floor, a faint shadow). The pours' and the roar's
light fields carry no walker shadows any more; the arc keeps its own point shadow, only while it burns.

## hull-colour

A canvas item's COLOR in fragment() is already its texture times its vertex colour, so reading the texture again
squared every sprite's colour: the hulls came out at half the film's brightness (x0.47 of their albedo where the film
has x1.5 to x1.8). The game's hull canvas at grade C is the film's albedo exactly (heavy 23833 px, mean luma 39.9
both; medium 40.9; light 44.8), so the film's light was right and the read was wrong. A canvas item takes no
instance uniforms here either, so each hull's rows and floor bounce go to the shader as a small array found by its
columns.

Show23 then took the arc's point shadow away too: no light casts a floor shadow. Each walker has a firmer contact
shadow (4 rows, x0.6 at its heart, a dithered rim) and his wall shadow never fades below about half strength.

## atmos

Show21 (Jon: "can we also get some atmospherics ... just some smoke/haze/motes of dust etc."): a warm haze under the
roof in three pair-dithered levels lit by the furnace glow below each column; thin lobed smoke wisps off each pour and
each quench drifting right with the hall's draught; a 1 px heat shimmer of 2-row bands over every furnace's top and
over a pouring bed, 3 changes a second; ember and soot motes rising slowly, seen only where a real light falls on
them, a few of them in the front lane's air over the hulls.
