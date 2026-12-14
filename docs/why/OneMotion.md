The reasoning behind ONE's motion takes (`OneMotion`, `one_motion.gdshaderinc`, `one_map.gdshaderinc`); each heading is referenced from the code by a `Why:` line.

## Motion takes

Jon, Dec 14, on round 2's ideas for ONE: all four of the motion ones. The gas on the sector map
drifts and curls in held steps; the black hole's bright disc turns, glints going round it; the pink
star-forming knots in the arms brighten and dim; a supernova's light spreads through the gas round
it in ONE's steps, then fades. Each is built three ways for him to compare side by side.

They are a harness's alone, as ONE is: `-- style=one onetake=drift:N,coredisc:N,knots:N,supernova:N`
(N 1-3, any of the four). `OneMotion.take` reads it once and answers 0 unless ONE is on, so without
the switch every style, ONE included, draws as it did: the shader parts never run (`u_one` is 0) and
the map's clock is today's.

What the motion keeps to, from what Jon kept and cut before:

- Held poses, never a smooth slide. Below about four changes a second the eye reads steps; the disc
  and the drift run at 2 to 8 poses a second, as hand animation does, and anything living (the disc,
  like fire) may go faster than the gas.
- Light only where there is gas. A supernova's light lifts the gas a band or more up its own ramp
  and never paints the empty sky, so it is no halo; its star is a plus at most in the takes, as the
  stars are clean (no rays, no halo). The twinkling crosses and the light running out from the core
  were cut before, so none of this comes back.
- Each take is a different idea, not the same one faster.

The takes:

- **drift** (the map's cloud, `one_map.gdshaderinc`): today B's three sheets slide to and fro a few
  blocks over minutes, too slow to see. A take carries the whole cloud along its current (up to 70 px,
  to and fro over about four minutes, 2 px a second at most at take 1's pace) and curls it (a smooth
  field of offsets up to 6 px, turning), in whole blocks: 1 at that pace in 2 held poses a second, 2
  half again as fast in 4, 3 twice as fast in 8. It moves the point the cloud is read at, so the sun's
  light on it and the stars stay where they were (its weather goes with it). The clear sky's far
  clouds (`field_deep`) have no clock and stay still.
- **coredisc** (the chart's black hole, `holeAt`): the disc's own streaks on a faster, held clock,
  and over it 1 two broad bright arcs going round once in 12 s with a glint on each, 2 five glints
  each at its own ring's pace (inner ones faster), 3 one hot clump round in 8 s with a fading tail.
- **knots** (the chart's pink knots): 1 three poses a full band apart on a 6-12 s cycle, 2 five
  poses half a band apart on a 3-6 s cycle, 3 three poses on an 8-16 s cycle that light the gas
  round a knot a band up on its brightest.
- **supernova** (the chart, and the map in a cloud): 1 a lit bubble growing for 3 s, two bands up,
  then one, gone at 11 s; 2 a front three bands up running out for 6 s, the gas behind it lit two
  bands, then one, gone at 13 s; 3 the light falling off with distance in whole bands, its reach
  growing as it steps down from three bands to none at 12 s. On the chart a take replaces the light
  echo's ring (`u_echo`), and the star is drawn as a plus at most, never frame 2's four-point star.

## Map drift

See the takes above. The drift moves where the cloud is read, not the picture, so the band memory and
the paint band the moved cloud as they band the still one, and nothing past the bake's margin (48
blocks) is ever read: the slide, the curl and B's own drift together stay under 46.

## Map supernova

The map's distant supernova (`SystemView._Nova`) is drawn under the gas, so in a cloud it mostly
cannot be seen. A take lights the gas round it in the painted cloud's own pass (`paint_cloud`, beside
the weather's light), so the band memory bands it as it bands the rest: B's puffs (emission,
reflection, dark) whole steps up their own ramp; a shell or a remnant's strands, which keep their
own drawing, light in proportion to the gas there, so the bright gas brightens most and the empty sky
not at all. The star keeps its plus but loses its spikes and its tinted glow patch. The light
outlasts the star (`_Nova` lets its event go at 6.8 s), so `OneMotion` keeps the last one for 20 s.
