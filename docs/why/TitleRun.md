The reasoning behind `tkg/scripts/ui/TitleRun.gd`; each heading is referenced from the code by a `Why:` line.

## What ships

```text
JON'S IDEA (Dec 14): "For the title screen, i think it would be cool to have it
be a spiral galaxy at the start. IF a player has a current run or whatever...
the title screen would show THAT galaxy in particular... maybe with a
constellation-like display of their current run? IDK."

He was shown takes behind developer switches and picked, Dec 14:
  no run saved   `new`: a new spiral every launch, one of the spirals a first
                 run can fly (`Ladder.kinds_of(0)`), kept while the process
                 lives so coming back to the title draws the same one. He did
                 not pick `fixed` (the same spiral every launch).
  a run saved    take A, the constellation: thin lines join the systems flown,
                 in flight order, and a white dot is where you are. He did not
                 pick B (the stars alone) or C (A with the camera closer).
  A's jitter     take 3, soft blocks: "It is pixellated and fits." He did not
                 pick 1 (half steps) or 2 (glide).
All three are the title with no switch, in every style; the `titlespiral=`,
`titlerun=` and `titlesmooth=` switches are gone. Before this the title
rolled any kind of galaxy at launch; that roll is gone too.

THE SAVE IS ONLY READ (`SaveGame.peek`), once as the title opens (about 30 ms
on a 260 KB save; never a frame): the galaxy and the trail's systems off the
file, nothing consumed and nothing written into `Run` but the galaxy the title
always wrote there. A dead run has no save; the won run's last save
(`core_won`) counts as none; a file that does not parse, fails the shape check,
or is from a version this build cannot load (`SaveGame._read`) is none too, so
each of those is the spiral. A save this build can still load, from an older
version, shows its run with the defaults CONTINUE would load it with. Without
the run's map the gas takes the title's one tint rather than each region's, and
a remnant's pulsar sits at its centre: the title draws every galaxy that way.

THE MARKS never pass under the wordmark or the menu: the galaxy moves right just
far enough that the ring the path reaches clears both (each grown by CLEAR) at
every turn, and whatever of a line or a dot would still fall under them is not
drawn. Lines are kept by their true length and the two systems they join, so
none pops in or out as the sky turns. No live run, no marks node at all.
```

## Soft blocks

```text
JON (Dec 14), on A as first built: "I like the constellation, but it jitters
kinda bad when the galaxy rotates."

THE CAUSE, measured on the middle run (8 s, 30 fps): a system moves 0.14 px a
frame on average (0.30 at most), so a dot held on its 2 px block stands still
for a while and then jumps 2 px, each at its own moment: 2.6 jumps a second a
dot, 29 a second over the eleven. Each jump re-slopes the 1 px lines at that
dot: 35 a second, up to 10.5 degrees at once.

THE FIX he picked (take 3): the marks drawn antialiased at the sky's own 2 px
blocks, in a half-size canvas (a SubViewport) shown block for block over the
sky. A mark moves by blocks fading rather than jumping, and keeps the galaxy's
pixel size. Measured: no dot jumps, no line pixel flips by more than half the
line's brightness, a dot at most 0.1 px off its system. The line's colour and
the dots' sizes are set so each weighs on screen what a hard 1 px line and a
3 px dot did (antialiasing adds about a quarter).

WHERE THE SKY SHOWS A POINT: the title's chart sits at a half pixel
(`chart.position` .5), and the sky's 2 px blocks show half a pixel up and left
of where `sky_px` puts them, so the marks work from `chart.position.floor()`.
The canvas's first block sits on the sky's block grid (`_vo`); the control
draws the canvas again only when that or its size changes.
```

## Pixel line takes

```text
JON (Dec 16, on the finished title): "The motion is right and it's good. Just a
visual thing. Could the line be more pixelated? It looks almost like vector art
here."

The soft blocks draw the line antialiased, so it is a soft grey stroke two
blocks wide that fades as it moves. Three takes behind `-- titleline=1|2|3`;
with no switch the line is today's. Each take draws the very same line (the same
ends, the same gaps, the same clip at the wordmark and the menu, worked out by
`marks()` at the same moment); only how its pixels are lit changes. The dots
are untouched.

  1 hard 1 px     the line on the game's own pixels (Bresenham, every pixel
                  full or empty), at A's first colour (alpha 0.7): the star
                  chart's trail is a hard 1 px line too. Drawn behind the
                  canvas in a control of its own (`_hard`).
  2 hard 2 px     the same on the sky's 2 px blocks, in the canvas, each block
                  full or empty: the galaxy's own pixel size.
  3 dotted blocks one 2 px block in every three along the line, counted from
                  its start, as the chart's `_dotted` counts its routes.

A hard line steps a whole pixel (1) or block (2, 3) at a time where today's
fades; the dots still fade. Each run of pixels is a width-1 quad edge to edge,
all in one `draw_multiline`.
```

## Cost

```text
Measured on the long run (23 systems), RTX 3070, vsync off, 600 frames, COST_LOCK
held, another builder's renders on the machine (Dec 16; two passes each):
                          GPU, game view   draw calls   wall a frame   marks() a frame
  no run (one-picks)      0.065 / 0.125       14        1.37 / 1.82        -
  take 3 as built         0.073 / 0.172       62        2.92 / 5.08     0.50 / 0.59
  as shipped              0.076 / 0.085       62        2.65 / 2.82     0.26 / 0.26
The GPU side is noise. Most of the marks' CPU was marks() itself, GDScript: a
projection call a system (`sky_px`), two array literals a step of every line's
clip (`_inside`) and an Array key a line. It now projects the path and the ship
in one call (`MapChart.sky_pxs`, the same arithmetic in the same order), clips
with no arrays and keys a line by a Vector4: half the time, the pixels the same
(0 px on the middle and long runs in ONE and SIMPLIFIED, 240 frames each). The
lines go to the canvas in one `draw_multiline` (0 px too), though the renderer
still counts a draw a line. Only while the title shows a run.
```

## Proof harness

At the top of `tkg/scripts/sim/TitleRunShot.gd`:

```text
The title on test saves, all in the harness's own throwaway profile (its save
is the per-process scratch file, `TestRun.scratch`):

  make=<file> jumps=N runseed=S
      a run flown N jumps toward the core at a player's pace (the rim to the
      core in about 22 jumps), saved, and the save copied to <file>. Headless.
  save=<file>|none out=<dir> [secs=8] [stills] [cost]
  saves=name=<file>,...     each save in turn, into out/<name>
  rollseeds=a,b,c           a launch at each seed of the global generator, so
                            the spiral's roll is the same run to run
      the save copied in (or the scratch save removed), the title shown again,
      then 8 s of PNG frames at a true-speed clock (`MapChart.clock_override`
      a thirtieth a frame, so run it with --fixed-fps 30), or stills at three
      turns, or `cost`: the read of the save at the title's open, the marks'
      own work a frame, and the game view's GPU and wall time over 600 frames.

Windowed runs go through tools/dev/render.sh with --resolution 960x540.
```
