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
same rate, by STEP a distance (LOCAL 1, the map STEP, the chart STEP squared);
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

EACH DISTANCE ITS OWN SKY, AND IT NEVER RUNS OUT. The field is a fixed world
of three independent sets of stars (today's deep, mid and near, cells 11, 24
and 52, a step of about 2.2 between them) and the far galaxies. Zoomed out, a
near star takes the size and light of a mid one, a mid one of a deep one, and
a deep one, shrunk below its own size, fades out over one depth step
(`FZ_FADE`) as it goes below a pixel; zooming in, the same stars fade in from
below a pixel and grow. Out on the chart the field covers STEP squared times
as much sky, so more and smaller stars; LOCAL, closest, has fewer and bigger
ones. Each star stays one block wide at every scale (a block is `2 fz_s` world
px), so one star never lights two blocks or none. A far galaxy's core is
spread over the block it falls in, so a small one dims rather than flickers;
its arms smooth away below a few px and it fades out between FZ_GAL_HI and
FZ_GAL_LO px across. At LOCAL's own step (`fz_s` 1, `fz_b` 0) the picture is
today's, `bgLight`'s, to the bit.

LOCAL's far sky is the same shader, so the same step is set on every LOCAL sky
up or coming (`_push`, after the ladder has moved its camera: process
priority 1000), and the held picture's key still finds the field in it.
PAINTED paints its own far sky and is left as it was (`zooming`).
`-- fieldzoom=K` sets the step, `fieldzoom=off` is the field as it was.
```
