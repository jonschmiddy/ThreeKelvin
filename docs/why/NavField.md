The reasoning behind `tkg/scripts/ui/NavField.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Navigation field

Above `const FAR := preload("res://shaders/local_far.gdshader")`:

```text
THE SPACE THE THREE NAVIGATION SCREENS ARE BUILT ON (Jon, Oct 18: "I just
want the swap to feel smooth and cohesive. Why don't we have stars fill the
entire panel edge-to-edge ... Let's have the panels built ON TOP of this
screen"). One field of stars and far galaxies across the whole screens' area,
behind LOCAL, the sector map and the star chart alike, that never cuts,
fades or changes when you move between them: a hop changes what is in front
of it, never it.

IT IS LOCAL'S OWN FAR SKY (`LocalSky`: `local_far.gdshader` on
`chart_bg.gdshaderinc`, the far galaxies and three depths of stars every chart
style keeps, toned by LOCAL's play tone and cut to the system's palette),
drawn the same way in the same frame -- a 480x270 picture of 2x2 blocks with
the window as its frame -- so on LOCAL, where the sky is drawn whole over it,
the stars LOCAL shows are this field's stars, pixel for pixel, wherever the
system's cloud and worlds are not. While a LOCAL sky is up its far sky's
settings are copied here (its camera's slide, its palette once cut), so the
field is LOCAL's far sky as it last stood when LOCAL goes. The one thing left
out is the clear sky's glow round the system's star: that is the star's light,
and it goes with LOCAL.

Above it: the map's and the chart's pictures with their own far stars off and
their empty sky keyed away (`nav_key.gdshader`), the panels and the toolbar
rows as glass plates. The ladder holds a screen's picture with this field
keyed out of it (`ZoomLadder`, `calm_ladder.gdshader`), so a move carries the
things in front and the stars stay where they are.

Router's, next above `SpaceLayer` (which the three screens hide), inert
headless but there, so the harness can hold it to the same instance.
```

## Glass plates

Above `const PLATE_A := 0.80`:

```text
HOW MUCH OF THE FIELD A PLATE LETS THROUGH (Jon, Oct 18: "Let's have the top
part also be a panel. Let's make both panels slightly see through like the
other panels"): the side panel and the toolbar row on the map and the chart,
glass over the stars at LOCAL's own event drawer's alpha
(`SectorScreen.DRAWER_A`, the plate already over this sky), a shade more
open than `UITheme.PANEL_A`.
```

## Toolbar plate

Above `const ROW_PAD_V := 5`:

```text
A TOOLBAR ROW ON ITS PLATE (Jon, Oct 18: "the size of that panel also
doesn't seem big enough... the border comes right up to the button's
edges"): the row inside a plate of the side panel's own look, its line as
far from the row's ends as the side panel's is from its contents (12 px),
and close above and below (`ROW_PAD_V`: "The row is good on the width...
but a bit excessive on the height"). The ladder's `ladder_bar`.
```

## Field drift

Above `var pan := Vector2.ZERO`:

```text
THE FIELD'S DRIFT (Jon: "Why is the parallax gone from the sector and
starchart views?"): its far layers slide by `pan` (`chart_bg`'s `u_skyPan`,
whole game px: the far nebulae 0.02 of it, the far galaxies 0.05, the three
depths of stars 0.04, 0.10 and 0.20) -- on the chart by the chart's own sky
pan (`MapChart.sky_pan`, exactly as its own far sky slid), on the map by the
map's (`SystemView._cam_pan`, at MAP_K: its old five fields slid 0.03-0.55
of it), on LOCAL by LOCAL's camera (copied, `feed`). Each screen moves it by
how far its own pan has gone since it came up, from wherever it stood, so a
hop never puts it back; and through a move it holds still (a move is not a
pan: `ZoomLadder.busy`).
```

## Radiant cloud edge

Above `const RADIANT_AREA_FADE := 4.0`:

```text
RADIANT IN A CLOUD, THE GAS RUNS ON TO THE AREA'S EDGE (Nov 8, before RADIANT
lands: "a flat dark strip down the picture's left edge"). `nav_ext` fades the
map's cloud out over the screens' area edges, into the field, over as much of the
gap to the picture as it has, up to `EDGE_FADE`: at the map's left that gap is
12 px, so the whole of it was a fade. In the other styles the field under a cloud
is a navy about the colour of the window's own margin, and the fade reads as a
soft edge. RADIANT's chiaroscuro (A+B+C, Nov 7) put LOCAL's palette, and so the
field's, down to a near-black (4,4,4), and the map's far gas to a dim navy
(about 17 levels, half of it keyed through to the field): the fade became a black
band 6-8 px wide between the margin (14) and the gas, down the whole left side.
Measured on seed 4242's cloud: the screen less the field, 4-7 px in from the
area's edge, 6.1 levels against the picture's first lines' 14.1 (a 12 px fade); 12.1
against 14.1 at 4 px. The gas meets the margin at little contrast, so 4 px (the
shortest any side takes) is enough. The top's fade lies under the toolbar plate
and the right's under the side panel; the bottom's goes from 24 to 4 px too.
Nothing else of RADIANT's look moves: the picture, its glow and its key are as
they were. The other styles keep their 24.
```

## Field zoom

Above `const STEP := 2.0` in `FieldZoom.gd`, and `shaders/field_zoom.gdshaderinc`:

```text
THE FIELD ZOOMS WITH THE CAMERA (Jon, Dec 10, after turning down three depth
looks, A, B and C on `field-depth`: "I just want a smooth transition from the
backdrop star/galaxy field as you zoom out from LOCAL > SECTOR > STARCHART ...
I want to have a zooming effect in the current view that fits what you would
see in that view"). One picture, one zoom: on a hop out every star, far galaxy,
far nebula and LOCAL's galaxy band moves toward your ship and shrinks at the
same rate, by STEP a distance (2.0) (LOCAL 1, the map STEP, the chart STEP squared);
coming back the same zoom runs the other way. No layer moves at its own rate,
nothing streams, no copy of a thing dissolves into another.

ON THE CAMERA'S CLOCK. The zoom is the calm move's own (`ZoomLadder.calm_zoom`:
its eased progress and your ship's place on the line it takes), so it starts
and ends with the camera and its centre is the camera's. The world point under
your ship stays under it, as the screens' own camera keeps it; where the field
stands after a hop (`b`) is kept, so the next hop sets off from it and nothing
moves at rest. The centre is your ship on the move's straight line from rest
to rest (`calm_zoom_end`), never its live place after the handoff: the ship
settling on LOCAL moved the sky a pixel after the camera had stopped. Into
LOCAL the world point under your ship eases, over the move, to where LOCAL's
sky always stands (`b` 0), so LOCAL's sky is the same every time you come back
to it (the ship orbits on the map: without it, the sky came back 76 px off). A
screen change with no calm move (reduced motion, a fade, a jump's arrival)
puts the step for the screen arriving at once, about the frame's centre,
under the cut.

EACH DISTANCE ITS OWN SKY, AND IT NEVER RUNS OUT (rounds 2 and 3, Jon: "I
don't really want to be seeing Galaxies in LOCAL... it should just be the
local star and the planets and the local stellar neighborhood. When you get to
the STARCHART... that's when you should only really be seeing galaxies (think
the hubble deep field)"; then "the galaxies in the starchart are kinda equally
distributed. Also no nebulae in the SECTOR map?"). LOCAL the stars, the map
the gas clouds, the chart the galaxies.

LOCAL and the map see the neighbourhood: three independent sets of stars
(today's deep, mid and near, cells 11, 24 and 52, a step of about 2.2 between
them), today's faint haze and LOCAL's galaxy band; no far galaxies. (The haze
and band stay to the map: they are cut to the palette, so a fade wears them
away from their edges in a sweep, and on the way out of LOCAL that sweep
showed; past the map it is lost in the bigger change.) Zoomed
out, a near star takes the size and light of a mid one, a mid one of a deep
one, and a deep one, shrunk below its own size, fades out over one depth step
(`FZ_FADE`) as it goes below a pixel; zooming in, the same stars fade in from
below a pixel and grow. Each star stays one block wide at every scale (a block
is `2 fz_s` world px), so one star never lights two blocks or none.

THE MAP'S CLOUDS (`field_deep.gdshader`) come in on the way out of LOCAL
(`fzClouds`, none at LOCAL's step; LOCAL's own sky draws them too, so the
picture held through the hop and the field agree) and go with the neighbourhood past the map. One site a
1100 world px cell, most cells with one, so a map sees none to three; a
system's seed moves its stretch of sky and sets how rich it is, so some sit by
a big bright cloud and some see only a faint edge (a thin layer of threads
over everything read as contour lines, and lone dark clouds on the dark sky
as stains: both cut). Each cloud glows red-pink or reflects blue: a warped
soft body with threads through it, a dark dust lane across some (which dims
the stars behind it too), a bright young star or two (a block and its cross)
in the bright ones. They add to the sky, so its stars show through, in
four stepped colours with a light ordered dither at the step edges, no smooth
airbrush and no glow.

Past the map (`fzNear`, steps 1 to 2) the neighbourhood and its clouds fade,
all but the brightest few stars, and the deep field comes in on the same zoom:
galaxies laid out in the chart's own px, so at rest on the chart they are
their own size and on the way in from the map twice it and shrinking. CLUMPED,
not one a cell (round 2's evenly spaced cells read as a grid): a slow density
decides how many galaxies a 22 px patch holds (none to three, jittered) --
rich clusters (a dense knot round a big elliptical), loose groups of a few
round a brightest one, faint filaments, empty voids, a thin scatter of lone
field galaxies, and one or two big nearer ones up front. Crowded places hold
more of the big ellipticals, the field more small blue spirals. Shapes:
ellipticals, near face-on spirals with a body under their arms, edge-on
streaks split by dust when big, irregulars and merging pairs; warm, white and
blue; faint red specks, none in the voids. They are drawn AFTER the field's
palette cut, in four steps of their own colours: cut to the system's palette
they came out grey dust. At LOCAL's own step with the band on, LOCAL's sky is
today's less its far galaxies.

THE BAND: ours, seen from inside, so Jon may count it as a galaxy in LOCAL;
on unless `-- fieldband=off` (`FieldZoom.band`), and gone with the
neighbourhood by the chart either way.

LOCAL's far sky is the same shader, so the same step is set on every LOCAL sky
up or coming (`_push`, after the ladder has moved its camera: process
priority 1000), and the held picture's key still finds the field in it.
PAINTED zooms the same way on the same clock: its far sky (LOCAL's and the
field's own painted sky, `_paint_field`) is the same shader under B's paint
pass, and the clouds and galaxies go over its painted picture (`_deep_after`)
in B's own tokens (`NEB_P`); the painted chart (`chart_b_place`'s `skyAt`)
leaves its little far galaxies and stars out on the field, as the other
styles' `u_bgOn` does, so the chart's deep field is the field's.
`-- fieldzoom=K` sets the step, `fieldzoom=off` is the field as it was.

EVERY RUN ITS OWN SKY (Jon, Dec 10: "I would like a LOT of variety in it...
I want it to be different every time... I want the backdrop to be
BEAUTIFUL"). The run's galaxy seed (`fz_run`, `FieldZoom.sky_seed`) and the
system's seed pick it, so it differs run to run, stays put all run, and every
co-op peer and film of a run sees the same. `fzRun` is the run's, `fzSys` the
system's in this run.

LOCAL, by system: denser or sparser stars; the band at its own angle and
strength; now and then a nearby open cluster (a few dozen bright stars,
`fzCluster`). Still no galaxies. (Warmer or cooler stars by system were
tried, by moving each star's colour and by thinning its warm or cool ones:
either way RADIANT's LOCAL no longer drew the field's own stars,
`FieldEdgeTest` 40% and 11% against 99%, so the stars keep today's colours.)

The map, by run and system: the run picks a colour pair (magenta and blue,
rose and teal, gold and violet and five more), the system how rich its stretch
is (some sit by a few big clouds, some see one at an edge). Each cloud is one
of six kinds: glowing gas with a hot heart in the pair's other colour (some
with a dark lane, the bright ones with a young star), a soft blue reflection
round its star, a dark cloud in front of its own glow and lit on one side,
pillars, a shell of threads round a dead star, a knot of young blue stars.
(A dark cloud's lit rim drawn alone was a contour line of its envelope: it
read as a snake. It now sits in front of a soft glow, so the rim is lit cloud.)
The ramps stay under 0.4, so no cloud outshines the orbits and markers, and
the red ones are pink and rose, never warning red.

The chart, by run: how many clusters and where, how old the mix is (red
ellipticals) or young (blue spirals), how many pairs merging, how many far red
specks, a big near galaxy up front or none (face-on spiral, edge-on with its
dust lane, giant elliptical), and in some runs the light of the galaxies
behind the rich clusters bent into blue arcs.

A FIX OR THREE (Jon on round 4's twelve runs): the chart's big near galaxy
fades out as it reaches the side panel or the bars (where it stands on the
screen now: run 12's sat under the panel); a system's map has the cloud it
sits by in view (its cell's site moved there), one system in ten quiet
(four of twelve maps were near empty); pillars and dust lanes are darker gas
with a lit edge, never cut to black (run 2's read as shards).

DEPTH, THREE IDEAS (Dec 10, on round 4: "the objects in the back seem
flat... is the depth? Is there parallax?"). Jon kept all three, B after
its fix below ("Yeah land this is fire af"): they are on in every style with
no switch (`FieldZoom.DEPTH_KEPT`). For films each goes on alone by
`-- fielddepth=A|B|C|all` (`FieldZoom.depth`, `fz_depth`), and
`fielddepth=off` is round 4:

- A, parallax in the zoom. On a hop each layer zooms at its own rate
  (`fzSL`, `FZ_A`, `NEB_A`, `GAL_A`): the near stars ahead of the hop, the
  mid less, the haze and band a little behind, the clouds more, the
  galaxies most (the big near one less, `FG_A`); how far ahead (`fz_lead`)
  is a sine of the hop's progress,
  so it is none at either end and each distance at rest is round 4's, on
  the same clock and about the same centre (`fz_p`).
- B, parallax when the view moves. Each layer slides by its own spread
  share of the pan (`fzF`), one set where a sun and planets stand (LOCAL
  and the map, `FZ_B`) and one on the chart (`FZ_BC`), eased between over
  the hop. LOCAL and the map: near stars 0.2, mid 0.12, deep 0.06, the band
  0.08, clouds 0.04, haze 0.03, galaxies 0.01, the farthest specks none.
  The chart: near stars 0.75, mid 0.45, deep 0.25, the band 0.3, clouds
  0.15, haze 0.1, the big near galaxy 0.12 (`FG_BC`), galaxies 0.02. The
  first B had the chart's set everywhere, and on the map the near stars went
  with the sun (which slides 1) so nearly that Jon read them as in front of
  it ("it looks like some stars are in the foreground"): a star light-years
  behind a system barely moves against its sun. The sun, its glow and the
  planets are drawn over the field, so no backdrop star shows on them in any
  style. PAINTED's map band slides at B's rate too: the field's own painted
  sky holds its camera, so its band took the pan only through `fz_b`
  (`FieldZoom.sky_on`). Still when the camera is still.
- C, depth in the things. A glowing cloud is lit on the side toward its
  young star, darker in its core and brightest at its rim; some dust sits
  in front of the stars and hides them, some behind; far clouds and small
  galaxies are fainter and a little bluer; the brightest near stars are
  brighter with a one-block cross (`fzCross`); the big galaxies fall off
  softly from a bright core in dithered steps. Its brighter stars changed
  LOCAL's picture enough that the palette cut lost its own near-black and
  the void fell to the sun's darkest brown on every screen, so under C the
  near-black goes into the palette as an extra (`LocalSky._build_palette`).
```

## Wheel parallax

Above `var sky_in: float:` in `NavField.gd`, and `uniform float fz_in` in `shaders/field_zoom.gdshaderinc`:

```text
THE WHEEL MOVES IN ON THE FOCUS (Jon, Dec 12: "when zooming in on the
starchart or sector views... the star parallax kinda acts really weird. All
the stars move in one direction, which is odd"). The field slid by the
screen's own pan (Field drift, above), and a zoom toward the cursor moves the
pan too: the chart's `sky_pan` pivoted about the cursor as a whole offset
(`SKY_ZOOM_POWER`, "no pixel is rescaled"), the map's `_cam_pan` is its pan
over its zoom. Either way a zoom anywhere but the picture's middle slid every
layer the same way, each by its share, and nothing grew: the whole field went
sideways as a block. Measured on seed 4242 (NavFilm `reel=wheel`, 6 notches
in at the picture's top-left): the map's slide went (0, 0) to (131, 81), so
the near stars moved 31 px down and right and the galaxies 1.5; the chart's
(39, 24). Wheeled back out, the map's stood 4 px off where it began.

Now the field reads each screen's camera, its zoom and where its zoom's
origin stands (`screen_view`), as a camera that has moved in on its zoom's
focus `w` (`sky_in`: its share of the way, `1 - 1/r` for a zoom `r` since the
screen took the field over) and slid `u` (where its zoom's origin stands now
over `r`, less where it stood then; a zoom by any amount about any point and a
slide, frame on frame, sum to just that). A layer sliding `f` of the pan sees
the screen point `sp` (px from the field's centre) at `sp (1 - f w) - f u`
(`fzM`, `layer_at`): the camera's own view of a layer that far behind the
picture. So:

  * the point under the zoom's focus stays put in every layer, whatever the
    layer's share (the old drift moved it by that share);
  * round it, each layer grows by its depth: near stars spread out from the
    focus most, galaxies hardly at all (on the chart from its least zoom to
    its most, about 3.3x, 1.7x and 1.3x for near, mid and deep stars, 1.02x
    for the galaxies); a layer never grows past 1/(1 - f times the share);
  * a pan slides each layer by its share at the zoom the screen took the
    field over at, as before (CalmLadderTest's drift); zoomed in from there a
    pan slides the far layers less, as a camera near the picture sees them;
  * `w` and `u` are where the camera is, not where it went, so wheeling in
    and back out puts every star back, and nothing moves at rest.

Each star stays one block wide at every zoom of the wheel as of a hop
(`fzStar`'s size takes `fzM`), and is lit as the depth its size is. The map's
share is its own sky's (`MAP_K` of `_cam_pan`, its pan at `PARALLAX_AT` over
its zoom), fixed at the zoom it took the field over at (1.3 at its usual
opening, 0.345), so its pans slide the field exactly as they did; the
chart's is whole. `w` is pushed rather than the zoom: past a share of 1 the
zoom's form went through infinity, and `w` never does. A screen takes the
field over only once its own view is set: the map, cut to, stands at zoom 1
for a frame while it frames up (`flight` still null), and taken over there
its opening zoom read as a wheel out (`w` -0.86, the near stars shrunk a
sixth, the field slid 116 px), so `screen_view` has none for it until then.

A HOP EASES THE WHEEL OUT: over a calm move `FieldZoom` takes `w` from where
it stood to 0 on the move's own clock, and the screen arriving takes the field
over at 0 with the slide where it stood (a cut sets it under the cut). LOCAL
lands on `b` 0 with `w` 0, so LOCAL's sky is still always its own. PAINTED's
band (`sector_b_state`) takes the same share (`sky_on`). `-- fieldzoom=off`
draws the old field, which has no zoom to take the wheel's.
```

## Title field

Above `var title := false` in `NavField.gd`, `var solid_sky` in `MapChart.gd`, and in
`LauncherScreen._make_sky`:

```text
THE TITLE DRAWS WHAT THE CHART DRAWS (Jon, Dec 12: "the title menu should
match the starchart, right?"). The title's galaxy is the chart's own MapChart,
but beside the chart at the same zoom it was another picture: behind it the
old far sky (`chart_bg`: three depths of stars and big soft galaxies) where
the chart since Dec 10 stands on the shared field (the deep field of small far
galaxies, clustered and different every run, the stars shrunk to the chart's
step); and the galaxy itself flat, where the chart sees it through the solid
camera (the near side nearer, the fluff, the terrain, the nebulae's bodies).

Now the title keeps a field of its own (a `NavField` in `title` mode, not
Router's, which is the run's screens') under its galaxy, the galaxy's empty
sky keyed onto it as the chart's is (`MapChart.on_field`), and the galaxy seen
through the solid camera (`solid_sky`; `ChartSky.solid_here`). The field is
the chart's step about the frame's centre, still: no hop, no wheel, no drift.
The title has no system, so no system's own sky (seed 0, no band, no sun's
light) and no system's palette, which on the chart cuts the void to one flat
colour: the title's void is set to that colour in each style (`TITLE_VOID`),
again when a style is picked in the title's own Settings, and its play
tone is off (no play under it). Its run seed is the title
galaxy's (`Run.galaxy_seed`, rolled by the title), so the deep field is that
galaxy's own. The field reaches the window's edges (no clip), as the galaxy
runs on past the screen's margin, its picture set at the window's corner
(`_place`: the title's inset is odd, and rounded to the field's 2 px texel
it left the window's bottom row bare).

Kept the title's own: its framing (`SKY_FILL`) and its turn (`TITLE_TURN`).

THE GRAPHICS PICK MEASURES THIS SKY (`GpuProbe`, on a profile that never set
GRAPHICS): it now times the galaxy through the solid camera, as the chart
draws it, with no old far sky under it; the field is drawn once and still, so
it is not timed and costs nothing a frame. Measured Dec 12 on the RTX 3070,
SIMPLIFIED, `-- gfxprobe`, three launches each with other Godot runs sharing
the card: before 4.21, 4.06, 2.51 ms; after 4.61, 3.36, 3.33 ms. No change
shows above that noise; both are under the 6 ms line (`LOW_MS`).
```

## Style field

Above `static var style_field` in `FieldZoom.gd`, `var _glow` in `NavField.gd`, and in
`shaders/field_style.gdshaderinc`:

```text
THE FIELD IN EACH STYLE (Dec 12, `-- stylefield=on`, off by default). The
field was one picture in every style: the same far stars, clouds and
galaxies, and only the tone after it differed (the palette LOCAL cut for the
system, PAINTED's tokens on its far stars, RADIANT's tone). The galaxies were
the same colours in all three, PAINTED's clouds were B's tokens with today's
dither, and RADIANT's LOCAL glowed its far stars (its whole scene is wrapped
in `RadiantGlow`) where the map and the chart did not, so stepping out of
LOCAL in RADIANT the stars lost their glow.

With the switch each style draws the same things in the same places in its
own hand:

  * PAINTED, a pixel artist's: the galaxies in B's tokens (warm on the old
    gold ramp, the chart's dim gold, so a warm one stays warm; white on the
    cool stars'; blue on the arms'),
    a big one's outer steps lit on the side toward one light, up and left, and
    shaded off the other, the hottest block of its heart its one near-white;
    the far specks in the red stars' two; every step's edge in the clouds and
    the big galaxies a 2x2 checker, as a hand dithers, not a 4x4 ordered
    pattern; the brightest near stars twinkle now and then, a held pose a
    frame at 6 a second (a cross one block, two, two with its heart lit, one),
    each on its own rest of 9 to 25 s, so one twinkles somewhere every second
    or two and never in step; out to the chart, where the shrunk field shows
    many more stars at once, only the brightest of them.
  * RADIANT, light through gas: the field's picture wrapped in LOCAL's own
    glow (`LocalSky.GLOW_LOOK`), so the stars and the galaxies' hearts bloom
    on the map and the chart as they do in LOCAL, and the void is LOCAL's
    (4, 3, 9), where it went to a grey (4, 4, 4) a step out; the brightest
    near stars throw four thin spikes as long as they are bright, fewer and
    shorter out to the chart (every one there made it a field of crosses,
    Dec 12 film; with none the glow alone lost its stars); a big galaxy's heart
    lit to bloom; the clouds' brightest steps lit to where the glow takes
    them, and the young stars' light bled into the gas round them in steps.
  * SIMPLIFIED is today's, untouched.

Nothing moves at rest but PAINTED's twinkles, each a star's own pose, held,
at its place, on the shader's clock (PAINTED's skies are drawn every frame;
the title's PAINTED field, drawn once, is drawn again as a pose steps,
`NavField._title_pose`). The title's PAINTED field is the field's own
picture with its deep layer in PAINTED's hand, not PAINTED's whole pass,
which needs a system. RADIANT's glow is drawn when the field is
(`NavField._redraw`), not every frame, so at rest it costs nothing.
```

## Sky takes

Round 2 of the style field (Dec 12; Jon on round 1: "push it further... let is fucking RIP"):
round 1 read as a small change on the full screen, so each style gets three takes that repaint
the whole sky, behind `-- stylefield=P1|P2|P3|R1|R2|R3` (one per style, comma between), off by
default. Round 1 stays as `stylefield=on`.

The takes are one pass, `sky_repaint.gdshader`, put in by `FieldZoom.deep_layer` right after the
deep layer: a back buffer copy and a rect that reads the sky as drawn so far (far sky, clouds,
galaxies, stars) and draws it again. It sits before the sun, the worlds and the marks, so it
never touches them. The same pass is in LOCAL's sky, the map's and chart's field, PAINTED's own
field sky and the title. With no take it is never built.

Nothing in the pass is a pattern fixed to the screen: no ordered dither, no halftone, no grain.
A screen-fixed pattern stays put while the sky moves under it, so it crawls on every drag and
re-forms on every zoom, which breaks the zoom rule ("zooming in should only make things bigger
and sharper; a patch keeps its shape") and is the shimmer that killed the tilting chart. Every
line, step, rim and halo is worked out from the sky's own picture, so it moves with its cloud.
The brushwork take that was first planned for P3 needed a stroke grain. Anchoring that grain in
the field's world space does not work from this pass: the band, the clouds and the galaxies each
slide and zoom at their own depth (`fzAtL`), so a grain fixed to any one of them slides across
the others on a drag. P3 became line work instead, which takes its lines from the clouds' own
edges.

- P1 cel: four flat tones, no dither; a darker line inside each tone's lower-right edge and a lit
  one on its upper-left; the stars drawn as sprites (a dot, a round 3x3, a 5x5 disc by brightness),
  the faintest left out.
- P2 print: three inks by hue (teal for blues and greens, violet for purples, straw for golds and
  reds, grey for no colour), each in four flat tones near the sky's own light, stars in two whites,
  the void the paper. Reds go to straw, as a red sky reads as danger; no ink is the chart's arm blue
  or bulge gold. The system's star's glow is printed as a burst of rays out of it, a tone up, between
  gaps a tone down, the rays thick where its light is strong: printed in flat tones it came out an
  ochre disc that read as a blob (and as danger). Gaps cut to the paper tore the gas round a sun
  that sits in a cloud into scraps. The rays are cut by the angle about the star, so they move and
  grow with it. A star is a pixel brighter than all eight round it: tested on its four sides only,
  each lit pixel of the gas's own dither checker printed as a white star beside a black hole, and a
  cloud's dithered edge came out torn. A checker now prints as the one field it stands for.
- P3 line work: inside each tone's edge a line every other pixel, out to 5 px in, the heart past
  them flat. On a zoom the lines keep to their edges, a pixel wide, as the cloud grows. Small things
  in the gas stay flat, as lines round them read as rings.
- R1 light through gas: lit from the system's star (the chart's core): edges facing it rimmed, thick
  hearts lifted a step or two, lanes with gas on both sides gone to silhouette, thin gas lit or
  shadowed in shafts by the gas between it and the light. Calm near the light and in the play, but
  for the star's own light in the thin dust round it: three hard pale steps out past its glow (to 3
  times its glow's reach, `light_r`), kept down in the play. A clear sky has no gas to light, and
  without them R1 changed nothing on the first screen of a run.
- R2 long exposure: the void black, colour fuller and pulled off red, filaments sharpened, dense
  knots glowing in two flat steps, and each bright star a disc in a ring sized by its light. No
  crosses.
- R3 one light: the core's light from one way; every cloud and galaxy shaded in four flat steps by
  the slope of its own light, shade cooler, lit side paler, and a cloud nearer the core shading the
  one behind it. The stars take the key light too: toward the core paler, warmer and brighter, away
  from it dimmer and violet (with the core far off, across the screen from its side; on the chart,
  round it). In a clear sky the stars are all there is, so this is what R3 is there.

THE CHART'S GALAXIES. On the chart and the title the sky is the deep field: far galaxies a few
pixels across, their clusters, now and then a big near one, and no gas. Each take's gas reading
barely touched them, so the chart and the title looked the same in every take. Each take now draws
them in its own hand too, from the pixels round each one (`gal_scan`: where its middle is, how far
in from its edge, its brightest), so the drawing moves with the galaxy:

- P1: flat bands by its light, a band up on its upper-left and down on its lower-right, a pale lit
  line along its upper-left edge, its core one pale band.
- P2: printed in its ink in three bright tones, its core in the warm white, and the violet plate a
  pixel off down and right, as a press out of register.
- P3: cut in rings that follow its edge, a line every other pixel in; past 4 px in (the heart of a
  big one) the gas's own line work.
- R1: lit from behind: its body a step darker, its edge toward the light rimmed pale, its core
  glowing out over its body in two steps, and a faint glow round a bright one.
- R2: emission's colours, a spiral rose at its heart going violet to its edge, an old one pale; its
  core white; round it two flat steps of glow.
- R3: lit on its side toward the core in the stars' warm key light and dark violet on the other, as
  a moon in its phase.

Their colours are kept off the chart's own: a far galaxy's blue is drawn toward slate and its gold
toward cream (`far_hue`), so none reads as the arm's blue or the bulge's gold, and none is brighter
than the chart's galaxy and its marks. The main galaxy is drawn after the pass and never repainted.
How far the deep field is in (`deep_k`) comes from the field's zoom (`FieldZoom.deep_from`), as the
deep field's own fade does, so the galaxies' hand comes in past the map with the galaxies.

Cost: a galaxy is read in full only at its own pixels (the 44 round each), and on the chart those
skip the gas's read; the void round one reads a 5x5 at most, and only where the take marks it. P1's
7x7 keeps only lumas: holding its colours too spilt the registers and cost 0.6 ms at LOCAL. The
GPU's clock moves the timings by half again between runs (a busy GPU clocks up), so the takes are
timed one render at a time, RADIANT's hands on PAINTED's sky (`takeset=R`): RADIANT's own timer
jumped between 1.5 and 3.9 ms with no take at all.

The light comes from `LocalSky._take_lights` at LOCAL and `NavField._take_lights` on the map, the
chart and the title (eased across a hop). LOCAL's palette is cut with the repaint hidden, or the
take would cut its own colours.
