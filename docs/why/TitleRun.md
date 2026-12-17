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
were meant to be hidden while it shows and to come back whenever anything is
over the title (`covered`: a popup or the settings), since the canvas is drawn
over everything in the frame; round seven found them still drawn under the
glide's (see there). The canvas holds the game's frame of the same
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

TAKE 3, A SLOW GALAXY, ONE STEP (removed in round seven: Jon keeps today's
turn): the galaxy turned 400 times slower, one turn in 33 hours against today's
five minutes, and every mark was held until one would show a change, then all
moved at once, 2 s after the last step at the soonest (a line lying almost flat
had 13 dots crossing blocks one at a time, three a second, for four seconds).
                       slower   one step every (300 s)   longest hold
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

## Round seven

```text
JON (Dec 16, on round 6's take 1): "WAAAY BETTER. Still a lil jitter." The
galaxy keeps today's turn (take 3 is gone). Two takes behind `-- titlefix=4|5`;
take 1 stays as round six made it, the Before. With no switch the title is
still Sharp dots' line, and take 1 still round six's (each 0 px apart on all
240 frames of both runs).

WHAT STILL MOVED IN STEPS, take 1 at a real 1920x1080 window (k = 2), middle /
long runs, 8 s:
  THE GAME'S OWN MARKS, STILL DRAWN. Take 1 hid them with an alpha of 0, but
    their canvas is premultiplied, so its colour was added all the same: every
    dot and stamp showed twice, the frame's copy moving by blocks (4 screen px)
    under the glide's. It showed beside the glide's on 1,479 / 3,125 px a frame,
    a third of the marks' pixels, and 470 / 710 of those changed every frame;
    where the two overlapped a dot was 184 bright, against the title's 134.
  THE GLIDE'S MARKS, a screen pixel at a time: each line dot 12.6 / 8.7 steps a
    second, each system 10.4 / 8.5.
  THE SKY'S SPARKLES (`chart_b_stars`): 126 / 119 stars each hopping its whole
    block (4 screen px) 1.5 / 1.4 times a second, those near the line 2.6 / 2.9.
    With the sparkles off (`skydiag=16`) the stars left hop 0.28 times a second;
    the plane's own stars (32) do not show on the title.
The doubled marks are the likeliest lil jitter: they sit on the line the eye
follows, in every frame. The sparkles come next, the only things left that
jump their whole width.

TAKE 4: each mark once (`TitleRun.own_tint`: all four channels 0 under the
glide), and drawn where it truly sits with its edge pixels lit by how much of
them it covers: a dot's block, and a stamp's 5x5 blocks, as textures with a
clear pixel round them drawn at their fraction of a pixel, filtered. Size,
colour and light are the title's own (at their brightest dots 135 and systems
192, the title's 134 and 192; take 1 showed 184 and 208).

TAKE 5: take 4, and the sky's sparkles glide too. Their pass (`chart_b_stars`,
`title_glide_stars.gdshaderinc`) is drawn twice more in the screen-size canvas,
under the marks, with the sky's own settings copied in each frame after the
sky's late push (`frame_pre_draw`): 1 covers each sparkle's blocks with the
darkest sky beside it, 2 draws it where it truly sits in its block, each
screen pixel lit by how much the sprite's blocks cover it, in the frame's own
colours. A sparkle glides only where the frame shows it plainly (its middle
0.07 brighter than the sky a knight's move round it and no neighbour brighter,
none under the wordmark or the menu); a part shows where it beats that sky by
0.03. The sky's picture sits on half a pixel, so its block b is the frame's
pixels 2b-2 and 2b-1. SIMPLIFIED and RADIANT draw their sparkles with
`chart_c_stars`, which has no glide: take 5 is take 4 there.
  LEFT: stars still hop 0.15 times a second each (1.43 in takes 1 and 4),
  those at the edge of those tests; over bright gas a covered block sometimes
  takes a neighbour's colour for a frame.

Measured off the frames, middle / long, against where each mark truly is (the
dump); a mark as it shows, over the game's frame with no marks in it (take 4's,
the same clock), so take 1's own copy counts (first 120 frames):
                 line dots              systems             sky's stars
                 off          jerk          off          jerk          hops a second
  take 1    0.67 / 0.69  0.48 / 0.33   0.28 / 0.27  0.20 / 0.18    1.43 / 1.44
  take 4    0.00 / 0.03  0.00 / 0.02   0.22 / 0.25  0.10 / 0.13    1.43 / 1.44
  take 5    0.00 / 0.08  0.00 / 0.06   0.23 / 0.27  0.11 / 0.15    0.15 / 0.15
(off: how far a mark is drawn from its true place, screen px; jerk: how much
its move differs from its true move, frame to frame. The systems' measure takes
in the sky round them and take 5's the stars gliding by, so neither reaches 0.
A star hops when it moves over 1.5 screen px in a frame: 4 px, its whole block,
in takes 1 and 4; in take 5 99% of moves are under 0.8 px.)
  COST, long run, 600 frames, two passes each, COST_LOCK held (Dec 16):
                    GPU, game view   GPU, glide canvas   draw calls   wall a frame
    no switch        0.072 / 0.070         -                 62        3.00 / 2.77
    take 1           0.073 / 0.071    0.061 / 0.059          66        3.01 / 2.92
    take 4           0.065 / 0.064    0.056 / 0.055          66        2.72 / 2.88
    take 5           0.066 / 0.071    0.100 / 0.102          68        2.79 / 2.87
  Take 5's two sparkle passes cost 0.045 ms of GPU a frame at 1080p; the wall
  time is noise. Only while the title shows a run.
```

## Round eight

```text
JON (Dec 16, picking take 5): "Yes, and have it be a solid line instead";
"Movement looks good, but make it a line like a constellation." Behind
`-- titleline=1|2`, with take 5 (or 4); take 5 itself is the Before.

THE LINE (`TitleGlide._draw_line`, `title_line.gdshader`): each piece of each
line a strip in the glide's canvas, over the sky's stars and under the marks,
one call for all. Each corner carries how far it is from the piece's nearer end
and from its middle, so each screen pixel is lit by how much the line covers it,
along and across: it moves as the dots did, a fraction of a pixel at a time.
The dots' colour and light (`TitleRun.LINE`). It stops `LINE_CLEAR` (1.5 px)
further from a system than the dots did, so the stars stand clear; an end at a
cut (the wordmark, the menu) does not. 1 is a screen pixel wide, 2 a game pixel
(2 screen px at 2x).

THE CRAWL. The canvas blends in sRGB, so a line between two pixels, each half
lit, shows less light than one on a pixel: unlifted, a 1 px line's light swings
by half as it moves (52 to 65% over the sky under it, sRGB 13 to 26; a 2 px
line's 22 to 27%), and on a slant that swing ropes along it and crawls. A
part-lit pixel's light is raised to 1 / 1.8 (`LINE_GAM`, `gam`), which holds
the swing within 3 to 8% (1 px) and 1 to 4% (2 px) over sky from 13 to 45 (the
sky under the line: half 26, nine in ten under 43).

Measured off the frames as the dots were (first 120 frames), middle / long: each
piece over 40 px read a screen column at a time (a row if steep), clear of its
ends, the systems and bright sky; off how far its middle sits from where it
truly is, jerk how its place moves differently from its true place frame to
frame, ripple how its light varies along it in one frame, pulse how its light
varies frame to frame:
                     off           jerk            ripple          pulse
  1 px, unlifted   0.02 / 0.02  0.002 / 0.004   12.8 / 24.4%    2.0 / 4.1%
  1 px (built)     0.06 / 0.07  0.004 / 0.008    5.9 / 14.7%    1.4 / 2.9%
  2 px, unlifted   0.02 / 0.01  0.003 / 0.006    5.4 / 11.1%    0.7 / 1.7%
  2 px (built)     0.06 / 0.06  0.006 / 0.010    3.4 /  8.4%    0.6 / 1.5%
(unlifted: trials over the same first 120 frames; a lift of 3 measured no
better than 1.8. The ripple left is mostly the sky under the line: the long
run's lines cross gas, which takes the same line's light differently.)
With no switch the title is still 0 px from round seven's (so from ec00217d),
and take 5 too, on all 240 frames of both runs.
WHICH: 2, a game pixel. It is the size of every other pixel on the screen
(the art is drawn in 2 px pixels at 2x; a 1 px line is the only thing finer),
it weighs what the dots did, and its light holds about twice as steady (ripple
3.4 / 8.4% against 5.9 / 14.7%, pulse half). 1 is the finer chart line, but at
1080p a hairline that dims over gas.
  COST, long run, 600 frames, two passes each, COST_LOCK held: the glide's
  canvas 0.102 / 0.109 ms of GPU a frame with take 5's dots, 0.108 / 0.108 with
  the 1 px line, 0.104 / 0.104 with 2 px; wall 3.4 to 4.3 ms a frame in all
  three (noise: the machine was busier than round seven's). One draw for every
  line.
```

## Round nine

```text
JON (Dec 16, on round 8's line): "The line is perfect. and I love that it
doesn't jitter....... but it's too smooth and vector-like. it needs to be
pixelated like the rest of the scene." The path, the gap at systems, the colour
and the light stay; only how the line is drawn changes, to game pixels, one
wide (`title_line_px.gdshader`). Three ideas behind `-- titleline=3|4|5`,
and 6, 5 in the sky's blocks; round 8's 2 is the Before. Each piece's strip
carries where each corner is in game px, and its number in the colour's alpha;
its ends go to the shader.
  3, SOFT PIXELS: each game pixel of the screen's grid lit by how much a line a
    game pixel wide covers it (8 x 8 samples), lifted as round 8's (1.8).
  4, WHOLE PIXELS ON THE SCREEN'S GRID: in each column (row, if steep) the one
    pixel the line crosses at the column's middle, whole or none: the staircase
    a pixel artist draws.
  5, WHOLE PIXELS ON A GRID THAT RIDES WITH THE LINE: 4's staircase, but its
    grid's corner set by the line itself (a pixel's middle on the middle of its
    two systems), so the staircase glides with the line, its pixels' edges lit
    by how much of a screen pixel they cover (4 x 4 samples). It changes only
    as the line turns, and a pixel hands over to the next row within 0.2 px of
    the row's edge (`PX_BAND`), its ends fading over as much.
  6, 5 IN BLOCKS OF 2 x 2 GAME PIXELS (`cell`), the sky's and the stars' size:
    the same staircase a block wide, each piece's ends half a block shorter so
    the gap at a system is 5's.

Measured off 240 frames of the middle and long runs at 2x, as round 8's (first
120 frames for off to pulse), middle / long. POPS: game pixels along a line
whose light jumps by more than 0.6 of the line's in one frame (the lift undone
first; clear of the ends, the systems and bright sky), a second for every 100
game px of line, and the frames with none:
                 pops       none      off     jerk    ripple       pulse
  2 (round 8)    0 / 0      all/all   0.06    0.006   3.4 / 8.4%   0.6%
  3 soft         0 / 0      all/all   0.26    0.010   3.7 / 8.9%   0.8%
  4 screen grid  134 / 82   none      0.47    0.052   1.8 / 7.1%   1.5%
  5 riding grid  1.2 / 0    98%/all   0.31    0.112   3.1 / 8.6%   1.6%
  6 5 in blocks  2.1 / 0.1  96%/94%   0.72    0.112   2.4 / 10.9%  1.6%
(off, jerk and pulse on the middle run, off and jerk in screen px; the long
run's off and jerk within 0.03, its pulse about 1% more; 6's within 0.1. 6
read twice as wide, as its blocks are, and its pops in game pixels, 4 a
block; 5 read that wide measures the same on the middle run.)
  3 does not step and does not jitter: it moves as 2 does, but where the line
    sits between two rows both are part lit, so it reads as pixels with a soft
    second row: the least "pixel art" of the three.
  4 steps: as the galaxy turns, each column's pixel jumps a whole row when the
    line crosses a row's middle, about a pixel a second for every pixel of line
    (a 100 px line has 80 to 135 jumps a second). Crisp in a still, a crawling
    staircase in motion: the jitter round 8 took away.
  5 does not step: its staircase rides with the line and re-forms only as the
    line turns, which a title's slow turn almost never does (1.2 pops a second
    per 100 px). Its pixels glide a fraction of a screen pixel at a time, edges
    part lit; the whole staircase sits on one fraction, so its place wobbles
    together by about 0.1 screen px (jerk 0.11 against 2's 0.006), too small
    to see in the 2x films. Flat lines are one row, crisp; a slant a staircase.
  6 does not step, as 5 (about half a block a second per 100 px), and moves
    as 5 does (jerk the same). Its staircase sits up to a game pixel off the
    true line (off 0.72), half a block. It reads as heavy as the sky's blocks,
    which a game pixel line does not.
WHICH: 6 if the line is to be pixelated as the sky is (his words; the dotted
line he loved was in those blocks too); 5 if it is to stay as fine as 2. Both
are the pixel artist's staircase without 4's crawl.
COST, long run, 600 frames, two passes each, COST_LOCK held, glide canvas GPU
a frame: 2 0.099 / 0.099 ms, 3 0.103 / 0.104, 4 0.100 / 0.101, 5 0.108 /
0.104; wall 2.75 to 2.94 ms a frame in all four. 6, timed later against 2
again: 0.107 / 0.109 against 0.100 / 0.100, wall 2.88 to 3.03. At most a
hundredth of a ms over 2, about noise. One draw for every line, as round 8's;
the shader works only inside each piece's strip (a 3 game px band and 2 px
ends; 6's twice that).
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
      `titlefix=1|4|5` films the glide's takes off the shell's canvas, in a
      window the harness sizes to 1920x1080, `views` saving the game's own
      frame beside each, and `cost` times that canvas too. `skydiag=N` sets
      the sky's tuning switch (`ChartSky.diag`: 16 no sparkles, 32 no plane
      stars), to tell which of the sky's stars hop. `titleline=1|2` films the
      line (3 to 6 in game pixels); `linegam=G` lifts its part-lit pixels by another G
      (`TitleGlide.line_gam`); `dump` writes each piece's line (`ids`) and the
      ship's mark (`here`) too.
      Films and stills step in two frames at true speed first, so the dots know
      their speed (a dot with none is drawn soft).

Windowed runs go through tools/dev/render.sh with --resolution 960x540.
```
