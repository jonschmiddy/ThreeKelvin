The reasoning behind `tkg/scripts/ui/LocalDust.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Local dust

Above `const SH := preload("res://shaders/local_dust.gdshader")`:

```text
LOCAL'S FOREGROUND DUST (Jon: "can we add some dust to the local? something
in the more frontal layer?"; of the first take, "it kinda pops in and out and
looks low res"; and of the second, with the chart and the map, "dust
disappearing, dust looking flat and not visually interesting"): dust drifting
between the camera and the fight, the nearest layers of all, in front of the
ships -- and held to one rule above the look of it: it never covers a ship, a
shot's line, a damage number, an intent or a name.

DEPTH: two kinds of dust at their own distances, each layer with its own
size, speed and slide with the camera (`LAYERS`) -- fine GRAIN, a pixel or a
pair along the drift, in four depths, the near ones brighter and faster; and
tumbling GRIT, shards 3 to 7 px long at two middle depths. The nearer, the
faster it drifts and the further it slides when the camera moves.

LIGHT: a grain is gathered light added over the sky (`local_dust.gdshader`),
brighter the nearer it hangs in front of the star in the picture (dust
scatters the light that comes past it toward you, a grain 1.8 times as much
as a chip, `GRAIN_SCATTER`: dust in a sunbeam), its core the star's colour;
now and then one SPARKLES as it catches the star, a sin^2 rise and fall over
0.45 to 0.8 s every 14 to 34 s, a faint cross at its height on a bright one.
A chip turns slowly in the picture (16 held steps) and end over end (seen
shorter and longer), in three tones: the side toward the star bright, its
middle grey, the far side dark. It is the one dust that also COVERS a little
of what is behind it (alpha 0.25 lit, 0.65 on the dark side), so it reads as
a stone in front of the world, not as light; when its broad face turns
square to the star it flashes the star's colour with short spikes.

NO ROUND BLOBS (Jon, Dec 16: "They're circular so they can kinda look like
planets in some instances"): the old near motes, out-of-focus discs and
clumps were round and, over a world, read as moons. Grain and grit were two
of three takes (the third, thin veils, was not picked), baked together as
the only dust.

ZOOM ONLY ADDS DETAIL (Jon: "zooming in causes artifacts like pixels missing
... dust disappearing, dust looking flat"): the dust is drawn per GAME PIXEL
whatever its own scale. Under the cutaway's push-in and the zoom ladder the
scene scales this control; the dust takes that scale out and draws each mote
again where the zoom puts it and at the size it puts it -- the nearer, the
more it grows (`s^(1 + DEPTH_ZOOM * z)`), so the dust parts round the camera as
it pushes in -- a grain growing into a short streak along the drift, never a
dot, a chip its corners. Pulled back
below LOCAL's own scale (the map's zoom, 2C) it fades out, as the map has no
dust.

NOTHING POPS: a mote's visibility (`vis`) eases toward what its place allows
-- fading out over a ship's margin, the shots' band or the view's top edge,
in over the clear sky -- a step of its dither at a time (`FADE_IN`,
`FADE_OUT` a second), worked out every frame; the motes wrap round a strip
wider than the view, so they come and go off screen; and a mote's place, its
light and its glint each move on only once they have moved a whole step past
where they were shown (hysteresis), so none of them goes A, B, A. Inside a
ship's picture, a label or a gauge no pixel of dust is ever drawn (`keep`, a
last guard). `LocalShot dustcheck` measures what it covers and how fast it
fades; `dustonly` films it alone.

BY STYLE: SIMPLIFIED light in dithered steps; PAINTED (and ONE) flat
hand-picked steps, the motes moved in held poses (eight a second); RADIANT
the star's light spilling softly round each grain and the lit edge of each
chip, and its dust scattering 1.8 times more. In an eclipse the dust goes
dark with your hull (`LocalEclipse.dim_view`, its `modulate`): a grain's
light and a chip's lit side to about a third, a chip's cover kept.
```

Inside `_process()`, above `var sx: float = m.sx`:

```text
ITS PLACE, held until it has moved a whole step on (whole px, centres),
and held at least two frames once moved: a mote with any texture (a
chip's tones; once, the old discs' lit rims) that stepped a pixel EVERY frame showed
each pixel under it a different part of it each frame, A, B, A -- read
as shimmer. A near mote faster than that steps two px at once instead.
(Not under a zoom or a fast camera: then it goes where it is carried.)
```

## Modulate

The engine multiplies a canvas item's modulate (its own and its parents') into a MultiMesh's
instance colour before the shader sees it, and the dust packs data there, not colour: its light, its
glint, its visibility, a grain's quad size or a chip's pose. So an eclipse's darkening
(`LocalEclipse.dim_view`, the modulate to about 0.3, a little cold) scaled the light by 0.3 and the
visibility by 0.37, and the stepped light then fell mostly to nothing: the dust in front kept about
2% of its light in totality, not a third (measured on grain and grit with `LocalDustShot dark=1`); a
fade of the modulate's alpha would have shrunk every quad and turned every chip. `_modulate_seen`
hands the shader the modulate, the vertex stage divides it back out, and the end multiplies the
light by it (and everything by its alpha): the dust in totality keeps about a third of its light,
as the hull does, and a chip still covers what is behind it.

## One step at a time

A chip has a pattern inside it that changes by itself: its pose (its turn and the length it is seen
at). Moved on every frame of its own clock, it changed the dither the frame after the chip's place
stepped a whole pixel, and some pixels went back to what they showed two frames before (a flip-back,
measured with `flipback.py` on a dust-only film). So a chip's pose moves on only in the frames its
place moves (`LocalDust._pose`): each change is one step, never two in a row. The takes round showed
the size of it on the veils, which had the most such pattern: 23.5 flip-backed pixels a frame in
SIMPLIFIED, 5.1 with this rule; grains and chips sit at the floor (about 1, the same as no dust).

## Cost

Jon, Dec 16: grain and grit together must cost no more than the round motes did. The dust is a
GDScript loop over its motes, and about a third of each mote's time was its search of the
keep-outs (every ship's picture, label and gauge, about 40 of them). The keep-outs are now sorted
once a frame into columns of the view 48 px wide (`LocalDust._columns`), each rect into every column
a mote up to 8 px across could reach it from, so a mote searches only its own column's: the same
answer, fewer rects. A mote far off the view's sides eases its visibility and skips its glint, the
search and the drawing (`_near_view`). With that, both takes whole (202 grains, 40 chips) still cost
1.0 to 1.9 times the old dust; at 178 motes 1.0 times; at 166 (the far grain thinned: 42 and 40 in
its two far layers, from 84 and 64 in the grain take) 0.95 to 0.97 times. Timed with `LocalDustShot
reel=cost` (ONE, node 1 of seed 4242, the median of 270 frames), three pairs back to back against a
checkout of the commit before: the old dust 1.35, 1.35 and 1.34 ms; the bake 1.28, 1.28 and 1.30 ms
(its 90th percentile 1.45 to 1.53, the old 1.52 to 2.25). Low graphics: 65 motes, as many as the old
dust's. The game view's GPU time is the same with the dust drawn or hidden (about 0.15 ms).
