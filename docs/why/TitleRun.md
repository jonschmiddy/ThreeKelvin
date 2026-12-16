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
                 in flight order, and a white dot is where you are (the lines
                 dotted since Dec 16: Dotted line, Sharp dots). He did not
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

## Dotted line

```text
JON (Dec 16, on the finished title): "The motion is right and it's good. Just a
visual thing. Could the line be more pixelated? It looks almost like vector art
here." The soft blocks drew the line antialiased, a soft grey stroke. Three
takes went behind `-- titleline=1|2|3`: 1 a hard 1 px line (as the star chart
draws its trail), 2 a hard line on the sky's 2 px blocks, 3 dotted: one 2 px
block, then two empty, along the line, counted from its start as the chart's
`_dotted` counts its routes (alpha 0.6). He picked 3: "I love the dotted... but
it jitters?" The soft line, takes 1 and 2 and the switch are gone; the dotted
line is the title's in every style (nothing in it depends on the style).

THE CAUSE, measured on take 3's own frames (8 s at true speed, 30 fps, the
harness's `dump` beside them; the marks put every lit dot pixel where it is,
none lit that they did not put; tk-scratch/title-run/round3 has the tools):
  middle run, 64 dots    a dot's point on its line moves 0.21 px a frame (0.30
                         at most); its block stood still in 88% of frames and
                         jumped a whole block (2 px, 2.8 diagonally) in 12%:
                         3.6 jumps a second a dot, 233 a second over the line,
                         each dot on its own frame.
  long run, 146 dots     still 92%, jumped 8%: 2.3 a second a dot, 337 a second.
  A dot also came or went at once at the far end of a line as its length on
  screen changed: 9 in the 8 s (middle), 15 (long). No line was cut by the
  wordmark or the menu in either, and the dots were counted from each line's
  own start, so none was counted again from somewhere else: the jitter is the
  dots holding their blocks and jumping, as A's dots did on Dec 14 (Soft blocks).

THE FIX is his soft blocks again (`dots`, `cells`):
  each dot drawn where its point is: its one block shared out over the blocks
    of the sky's grid it overlaps, by how much of it each holds, so it slides
    across them by fading. Measured on the frames, middle / long: it moves
    every frame (0.23 / 0.17 px on average, at most 0.45 / 0.41), never a
    block, and its light is centred 0.04 / 0.07 px from its point on average
    (take 3: 0.77 / 0.76 px).
  shared by light, not by colour value (alpha x share^0.6, `LIGHT`): the screen
    blends in sRGB, so shared by value a dot split over four blocks gave under
    half its light (at its dimmest 44% of its brightest, the median dot), and
    every dot pulsed as it crossed blocks, a jitter of its own. By light 88%
    (middle) and 86% (long); take 3's held blocks 96% / 96%. No dot came or
    went at once in either run.
  each dot at 1 + 6k px from its line's start (the system's gap), so it rides
    with the sky; a line's end or a cut fades a dot by how much of its 2 px is
    left, and a line no longer than its two gaps fades its last dot out with it
    (it used to stop at a pixel longer, and a piece of a cut line under a pixel
    long was left out: either would drop a dot at once).
At rest on a block a dot is take 3's block exactly. Between blocks it is
softer: on the middle run the dot's biggest block holds a median 54% of it,
three quarters or more in 13% of frames. He found that too soft: Sharp dots.

WHY NOT DOTS FIXED IN THE GALAXY: a line's length on screen changes as the sky
turns (the disc is tilted to 0.38, so a line runs from its whole length to 38%
of it in half a turn, 2.5 minutes at the title's speed). Dots held at fixed
places of the galaxy would close up as the line turns end on, under 2.3 px
apart, and the dotted look would go. Held at fixed distances from the line's
start, the farthest dot of the longest line slides against its far system by
1.9 px a second at most, while the sky carries it 6.
```

## Sharp dots

```text
JON (Dec 16, on the soft dots above): picked "Too soft, make it sharper". A
soft dot is between blocks nearly all the time: whole on one block (90% of its
light or more) in 1% of frames, each crossing 40 to 57 frames long.

THE DIAL (`CROSS`, `cells`): a dot holds the block its centre is in, whole, and
crosses to the next over `CROSS` seconds, fading across as the soft dots did.
On each axis the dot's place inside its block is pressed toward the block's
middle: only the middle `x` of the way is a crossing, and `x` is how far the
dot moves in `CROSS` (its speed, from its place last frame, `speed`), so every
crossing takes the same time at any speed. x near 0 is take 3's held block; x
of 1 block or more is the soft dot. At least 0.02 blocks, so a dot that barely
moves still never jumps; a dot new on screen has no speed yet and is drawn
soft for its one frame.

Filmed at 2, 4 and 8 frames (30 fps, the harness's `cross=`), the same 8 s of
the middle / long runs, measured as in Dotted line:
                 whole on one block   crossing, frames    biggest move a frame
  take 3              100 / 100%           0 (a jump)      2.84 / 2.86 px
  2 frames             79 / 84%          1.7 (longest 5)    1.44 / 1.46
  4 frames             59 / 69%          3.4 (longest 11)   0.77 / 0.96
  8 frames             29 / 41%          7   (longest 20)   0.49 / 0.94
  soft (round 3)        1 / 1%          40-57               0.45 / 0.41
Every one at its dimmest 86 to 90% of its brightest (take 3: 96%), none came
or went at once. 2 frames ships: it looks most like take 3 (the 4x crops are
hard to tell apart at rest) and never moves a whole block in one frame.
```

## Hop takes

```text
JON (Dec 16, on the sharp dots): "I like the sharpness... but it's still tooo
jittery." Two takes behind `-- titlehop=1|2`, both drawn hard (each dot whole
on the block its centre is in); with no switch the line is Sharp dots' crossing.

TAKE 1, RIDE THE GALAXY (`sky_dots`): each dot fixed at a k-th of the way along
its line in the galaxy and put where the sky has that point (`sky_pxs`, the
camera the sky's stars go through), on the block its centre is in, as the
sky's stars are (`chart_b_stars`: `floor((scr - vp_origin) * 0.5)`). A line has
as many parts as are 6 px apart on the screen the first time it is drawn
(`parts`), kept so no dot pops; as the sky turns its dots close up or open out
(to between 0.38 and 1 / 0.38 of that over a turn, five minutes).
TAKE 2, ONE BEAT (`drawn`): every mark (the dots, the systems, the ship) is
held from one beat to the next, `beat` a second (8, or 4 with
`-- titlebeat=4`), and all of them step at once on it.

THE SKY'S OWN STARS hop as the dots did: on the same 8 s with no line, each
bright star on dark sky (131 followed, middle run) holds its block and hops a
whole block (2 px) at its own moment, 1.5 times a second a star; a frame with
none hopping is 2 to 3% of frames. So the galaxy's stars already move as take
1's dots do; what differs is that the dots stand in rows, evenly spaced.

Measured off the harness's dump (the dots as drawn), middle / long runs, 8 s:
                     hops a second   frames any   dots moving on   slides along its
                     over the line   dot moves    such a frame     line against the
                                                                   galaxy, px a second
  Before (crossing)    229 / 328      100 / 100%    35 / 22%         0.31 / 0.22 (1.6 at most)
  take 1               226 / 320      100 / 100%    11 / 7%          0.02 / 0.01
  take 2, 8 a second   215 / 313       27 / 27%     43 / 28%         as Before
  take 2, 4 a second   187 / 289       13 / 13%     75 / 52%         as Before
Take 2 holds its marks behind where the sky has them by 0.29 / 0.19 px on
average and 0.9 at most at 8 a second; 0.68 / 0.43 and 2.1 (a block) at 4.
(A hop is the block holding most of a whole dot changing.)
```

## Round six

```text
JON (Dec 16, on round 5): "MUCH better, but still jittery", then "they all 4
jitter". Two takes behind `-- titlefix=1|3`, measured below (a third, the galaxy
still, he turned down before it was built: "no, i want the galaxy to move").
With no switch the title is Sharp dots' line: 0 px apart on all 240 frames of
both test runs.

TAKE 1, THE SCREEN'S OWN PIXELS (`TitleGlide`). The game is drawn into a
960x540 frame (`GameShell.view`, a SubViewport) and the shell shows it k times
over through the glass (`_glass`, the screen filter), k the biggest whole number
that fits the window; the project's stretch mode is off. Nothing in the game's
frame can be finer than its pixel, so the take draws a second canvas the
screen's size (960x540 times k): the game's frame k times over, block for block,
and the marks over it, each placed to the screen pixel. The shell shows that
canvas in the game's place (`GameShell.cover`, as the desk shows its 1920x1080
canvas), through the same glass. The marks keep their size and look: a line dot
a block square, a system and the ship a 5x5-block stamp lit as the marks' canvas
lights a circle (`_stamp`); only where they sit is finer. The game's own marks
are hidden while it shows (`self_modulate`) and come back whenever anything is
over the title (`covered`: a popup or the settings), since the canvas is drawn
over everything in the frame. The canvas holds the game's frame of the same
moment (the harness's `views`: about 1,000 px apart from it, the marks
themselves, against 7,500 to 8,600 from the frame before), so the marks drawn
are this frame's.
  COST, not timed: one more canvas the screen's size (8 MB at 1920x1080), the
  game's frame drawn into it once more a frame (2 million pixels at 1080p), the
  marks as rects and stamps. Only while the title shows a run. At k = 1 (a
  960x540 window) a step is a game pixel, half a block.
  NOT CHANGED: the sky's own stars still hop by blocks, and a mark's blocks no
  longer sit on the sky's, so up close a 1 px sliver of sky shows at a stamp's
  edges.

TAKE 3, A SLOW GALAXY, ONE STEP: the galaxy turns `SLOW` times slower from where
it stood when the title placed it (`settle_turn`), and every mark is held until
one would show a change (`_key`: each dot's block and its light in sixteenths,
each system's and the ship's block); then all move at once, `STEP_GAP` s after
the last step at the soonest. The gap is there because a line lying almost flat
has its dots cross blocks one after another: on the long run 13 dots of one line
crossed one at a time, three a second, for four seconds; with the gap they move
together. 400 is the speed where a step comes every 2 to 3 s: one turn in 33
hours, against today's five minutes.
                       SLOW   one step every (300 s)   longest hold
  no gap                800        3.13 / 1.84 s        22.7 / 11.4 s
  2 s gap               800        4.48 / 3.19 s        21.0 / 11.4 s
  2 s gap               500        3.33 / 2.63 s        13.8 /  7.3 s
  2 s gap (built)       400        2.68 / 2.31 s        10.7 /  6.1 s
At that speed the turn cannot be seen: what still changes is the sky's own life
(296 px a frame on the middle run, against 8,101 today).

Measured off the harness's dump, middle / long runs, 8 s, take 1 at a 1920x1080
screen (k = 2):
                     moves a second      frames any   each move
                     over the line       dot moves
  Before (crossing)    229 / 328          100 / 100%   a block (2 game px)
  take 1               858 / 1259         100 / 100%   0.52 / 0.51 game px (0.71 at most)
  take 3               2 / 3 steps in 8 s 0.4 / 1.3%   a block
(Before's moves are hops: the block holding most of a whole dot changing.
Take 1's are a dot's square moving a screen pixel or more. Take 3's steps: on
the middle run a fading dot's light, then 1 dot; on the long run 13 dots, then
4, then 1; no system moved.)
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
      `dump` writes marks.json beside the frames: each frame's line pieces,
      systems and the line's dots (`TitleRun.dots`), to measure the frames by.
      `cross=N` films the line's dots crossing blocks over N frames (`CROSS`).
      `titlehop=1|2` and `titlebeat=4` film the hop takes as the game reads them; `dump`
      writes the dots as drawn and where the sky has each system (`sys`).
      `titlefix=1|3` films round six's takes; take 1 is filmed off the shell's
      canvas in a window the harness sizes to 1920x1080, `views` saving the
      game's own frame beside each. `stepcount=S` counts how often the marks
      change over S s of clock (take 3), no frames drawn.
      Films and stills step in two frames at true speed first, so the dots know
      their speed (a dot with none is drawn soft).

Windowed runs go through tools/dev/render.sh with --resolution 960x540.
```
