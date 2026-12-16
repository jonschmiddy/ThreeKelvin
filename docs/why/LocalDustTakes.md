The reasoning behind `tkg/scripts/ui/LocalDustTakes.gd` and `tkg/shaders/local_dust_takes.gdshaderinc`; each heading is referenced from the code by a `Why:` line.

# Local dust takes

Jon, Dec 16: "the dust in the LOCAL view is ........... well it's old. And it's never been looked
at. They're circular so they can kinda look like planets in some instances. Maybe we can have
better... space dust drifting??"

Today's dust (`LocalDust`, `docs/why/LocalDust.md`) has two round kinds that read as worlds: the
out-of-focus discs (kind 1, 6 to 12 px across, a lit rim) and the clumps (kind 4), and the near
motes (kind 0) are round with a fall of light. In a LOCAL frame a disc shows as a grey circle
6 to 20 px across, sometimes over the world itself, where it reads as a moon.

Three IDEAS, not three tunings, behind the test switch `-- localdust=1|2|3` (no switch is today's,
0 px from it: checked over 60 frames of a ONE film). None draws a round blob, at rest or under a zoom.

1. FINE GRAIN (kind 5, `GRAIN`): about 200 specks, each one pixel or a pair along the drift, in four
   depths with their own drift and slide; the near ones brighter and faster. Dust in a sunbeam:
   the star's scattered light is 1.8 times today's (`SCATTER`), so grains in front of the star are
   up to about three times as bright as the rest, and now and then a grain sparkles as it catches
   the star (a sin^2 rise and fall over 0.45 to 0.8 s, every 14 to 34 s; a bright one shows a
   faint cross at its height). Seen closer under a zoom a grain grows into a short streak along
   the drift, never a dot.
2. TUMBLING GRIT (kind 6, `CHIP`): 40 shards 3 to 7 px long, five jagged corners round their
   middle, long and thin, plus 60 one-pixel grains far off for depth (a third of a strip 1560 px
   wide is off screen, and the shots' band is kept clear, so about a dozen show at once). Each turns slowly in
   the picture (16 held steps) and end over end (seen shorter and longer), shaded in three tones:
   the side toward the star bright, its middle grey, the far side dark. Unlike all of today's dust
   a chip also COVERS a little of what is behind it (alpha 0.25 lit, 0.65 on the dark side), so it
   reads as a solid stone in front of the world, not as light. When its broad face turns square
   to the star (once a tumble, on the chips with a flat face) it flashes the star's colour with
   short spikes, over about 0.7 s.
3. DRIFTING VEILS (kind 7, `VEIL`): 18 thin streamers 100 to 240 px long, stretched along
   the drift, their middle line and thickness slowly changing and thicker parts flowing along
   them a few px a second; lit on the edge toward the star and toward the star's end; plus 50 far
   grains. Faint: SIMPLIFIED dithers them in eighths, PAINTED and ONE in flat sixths with a
   checker between two, RADIANT in fine steps.

Everything the old dust gets right is kept, because the takes run through `LocalDust`'s own loop:
the keep-outs and the middle band, the eased visibility and its hysteresis, the wrap, the fade on a
pull back, PAINTED's held poses (ONE too), reduced motion stopping its clock, graphics_low's
thinner table, the colours from the sky and the star.

## One step at a time

A take's mote has a pattern inside it that changes by itself: a chip's pose, a veil's flow and
shape. Moved on every frame of their own clock, they changed the dither the frame after the mote's
place stepped a whole pixel, and some pixels went back to what they showed two frames before: in
SIMPLIFIED the veils flip-backed 23.5 px a frame (`flipback.py` on a dust-only film; today's
SIMPLIFIED dust 2.6). First every ripple and flow inside a veil was turned to travel the way the
veil drifts (its clock carries the drift's sign): no change, 23.5. Then a chip's pose and a veil's
clock moved on only in the frames its place moves (`pack(..., moved)`), so each change is one step,
never two in a row: 5.1. Grains and chips sit at the floor (about 1, the same with no dust).

## Cost

The dust is a GDScript loop over its motes, so the takes cost by their count. A take's mote far off
the view's sides (out of reach of any keep-out) eases its visibility and skips the rest
(`LocalDust._near_view`); today's dust skips nothing, so it is unchanged. Measured with
`LocalDustShot reel=cost` (the dust's `_process` timed with the engine's own stopped), ONE, node 1
of seed 4242, the median of 270 frames, two runs on a machine with five other builders on it, ms:
today (141 motes) 1.90 and 1.33; grain (202) 3.61 and 2.00; grit (100) 1.16 and 1.12; veils (68)
0.86 and 0.84. The game view's GPU time is the same with the dust drawn or hidden (about 0.16 ms).
Grain costs by its count: picked, it can be thinned toward today's.
