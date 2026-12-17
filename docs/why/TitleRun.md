The reasoning behind `tkg/scripts/ui/TitleRun.gd` and `TitleGlide.gd`; each heading is referenced from the code by a `Why:` line.

## What ships

```text
JON'S IDEA (Dec 14): "For the title screen, i think it would be cool to have it
be a spiral galaxy at the start. IF a player has a current run or whatever...
the title screen would show THAT galaxy in particular... maybe with a
constellation-like display of their current run? IDK."

What he picked, Dec 14 to 16, all of it the title with no switch, in every style:
  no run saved   a new spiral every launch, one of the spirals a first run can
                 fly (`Ladder.kinds_of(0)`), kept while the process lives so
                 coming back to the title draws the same one.
  a run saved    its own galaxy turning at its own speed, the systems it flew
                 joined in flight order by a constellation line, a white dot
                 where you are.
  the motion     every mark at the screen's own pixels, gliding with the galaxy
                 rather than hopping block to block, the sky's sparkles too
                 (The glide; "Movement looks good").
  the line       a staircase of the sky's 2 px blocks that rides with the line
                 (The line; "6: staircase in the sky's blocks").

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

## The marks

```text
WHERE THE SKY SHOWS A POINT: the title's chart sits at a half pixel
(`chart.position` .5), and the sky's 2 px blocks show half a pixel up and left
of where `sky_px` puts them, so the marks work from `chart.position.floor()`.

THE TITLE'S OWN CANVAS draws the marks in the game's frame when the glide gives
way (a popup or the settings over the title, `covered`): antialiased at the
sky's own 2 px blocks, in a half-size canvas (a SubViewport) shown block for
block over the sky (Jon, Dec 14, on the first jitter: "It is pixellated and
fits."). Its first block sits on the sky's block grid (`_vo`); the control draws
the canvas again only when that or its size changes. The line in it is the
glide's (`TitleGlide.put_line`), its edges eased over the canvas's blocks. While
the glide shows, it is not drawn again, and its tint is all four channels 0.
```

## The glide

```text
JON (Dec 16): "they all 4 jitter", then on the first take of this "WAAAY BETTER.
Still a lil jitter", then "Movement looks good".

WHY. The game is drawn into a 960x540 frame (`GameShell.view`) and the shell
shows it k times over, k the biggest whole number that fits the window; nothing
in that frame can be finer than its pixel, so a mark there moves by whole 2 px
blocks, each at its own moment: the jitter.

THE CANVAS (`TitleGlide`): one the screen's size, the game's frame drawn k times
over in it block for block, and over that the sky's sparkles and the marks each
where it truly sits, their edge pixels lit by how much they cover (a system and
the ship a 5x5-block stamp as textures with a clear pixel round them, drawn at
their fraction of a pixel, filtered). The shell shows the canvas in the game's
place (`GameShell.cover`), through the same glass. It holds the game's frame of
the same moment, so the marks drawn are this frame's.

THE TITLE'S OWN MARKS DRAW NOTHING UNDER IT (`TitleRun.own_tint`): their canvas
is premultiplied, so an alpha of 0 alone still added its colour, and every mark
showed twice, the frame's copy hopping under the glide's (round seven found it:
1,479 / 3,125 px a frame on the middle / long runs).

THE SKY'S SPARKLES (`chart_b_stars`, `title_glide_stars.gdshaderinc`) were the
last things jumping their whole width (4 screen px, 1.5 times a second a star).
Their pass is drawn twice more in the canvas, under the marks, with the sky's
own settings copied in each frame after the sky's late push (`frame_pre_draw`):
1 covers each sparkle's blocks with the darkest sky beside it, 2 draws it where
it truly sits, each screen pixel lit by how much the sprite's blocks cover it,
in the frame's own colours. A sparkle glides only where the frame shows it
plainly (its middle 0.07 brighter than the sky a knight's move round it and no
neighbour brighter, none under the wordmark or the menu). SIMPLIFIED and
RADIANT draw their sparkles with `chart_c_stars`, which has no glide: there the
sparkles keep their blocks. Left: a star still hops 0.15 times a second.

At k = 1 (a 960x540 window) a step is a game pixel, half a block. Only while the
title shows a run.
```

## The line

```text
JON (Dec 16): "make it a line like a constellation"; on the smooth line: "The
line is perfect. and I love that it doesn't jitter....... but it's too smooth
and vector-like. it needs to be pixelated like the rest of the scene"; picked
"6: staircase in the sky's blocks".

WHAT IT IS (`TitleGlide.put_line`, `title_line.gdshader`): in each column (a
row, if steep) the one block the line crosses at the column's middle, the
staircase a pixel artist draws, in the sky's 2 x 2 game px blocks. Its grid is
the line's own: a block's middle on the middle of its two systems
(`line_pieces`), so as the galaxy turns the whole staircase glides with the
line, a fraction of a screen pixel at a time, each screen pixel lit by how much
of it the blocks cover (4 x 4 samples), and re-forms only as the line turns. A
block hands over to the next row within 0.2 game px of a row's edge (`BAND`),
the ends fading over as much. A part-lit pixel's light is raised to 1 / 1.8
(`LINE_GAM`): the canvas blends in sRGB, where two half-lit pixels show less
light than one whole one, so a line between pixels would dim and crawl.

Each piece is a rectangle in the canvas, wide enough for any block it lights
(`PAD_SIDE`, `PAD_END`), carrying where its corners are in game px and the
piece's number in its colour's alpha; every line in one call, up to 96 pieces
(the shader's arrays). The colour and light are the dotted line's
(`TitleRun.LINE`). It stops `LINE_CLEAR` (2 game px) further from a system than
the gap, so the stars stand clear; an end at a cut (the wordmark, the menu)
does not.

WHY NOT THE SCREEN'S GRID: a staircase held on the screen's grid (take 4) is
crisp in a still, but as the galaxy turns each column's pixel jumps a row
whenever the line crosses a row's middle: 82 to 134 jumps a second on 100 game
px of line, every frame. On the line's own grid: 2.2 game pixels a second on the
middle run (about half a block), 0.1 on the long; 96% and 94% of frames with
none.

Measured off the 2x frames, middle run, against where each line truly is, a
column at a time (round 9's tools, tk-scratch/title-run/round9):
                         pops a second   off     jerk    ripple   pulse
  smooth line (round 8)      0          0.06    0.006    3.4%     0.6%
  this line                  2.2        0.73    0.112    2.4%     1.6%
(off: how far the line's middle is drawn from where it truly is, screen px; the
staircase sits up to half a block off it. jerk: how much its move differs from
its true move, frame to frame: the whole staircase sits on one fraction of a
pixel, so its place wobbles together by about 0.1 screen px, too small to see at
2x. ripple: its light along it in one frame; pulse: frame to frame.)
```

## How it got here

```text
Dec 14  takes behind switches; picked: a new spiral each launch, the
        constellation (thin lines and dots), soft blocks for its jitter.
Dec 16  "Could the line be more pixelated?": a dotted line of 2 px blocks,
        "I love the dotted... but it jitters?"; dots sliding across blocks
        ("Too soft, make it sharper"); sharp dots crossing in two frames
        ("still tooo jittery"); dots fixed in the galaxy, or every mark
        stepping on a beat (`titlehop=`), and a slow galaxy (turned down: "no, i
        want the galaxy to move").
        Round six: the marks at the screen's own pixels ("WAAAY BETTER. Still a
        lil jitter"); round seven: the marks once, their edges lit, the sky's
        sparkles gliding (picked take 5).
        Round eight: a solid line, smooth ("too smooth and vector-like").
        Round nine: the line in game pixels: soft pixels (3), whole pixels on the
        screen's grid (4, steps), whole pixels riding the line (5), and 5 in the
        sky's blocks (6, picked).
All the takes and their switches (`titlehop=`, `titlebeat=`, `titlefix=`,
`titleline=`) are gone, with the dots, the smooth line's shader and every take
but the one picked; each round's films and measures are in
tk-scratch/title-run/round*/.
```

## Cost

```text
Long run (23 systems), 1080p (k = 2), RTX 3070, vsync off, 600 frames, two
passes, COST_LOCK held (Dec 17): the game view 0.073 / 0.068 ms of GPU a frame,
the glide's canvas 0.107 / 0.108, 68 draw calls, wall 1.92 / 1.87 ms a frame;
`marks()` 0.14 ms a frame. The glide's canvas is one more canvas the screen's
size (8 MB at 1920x1080), the game's frame drawn into it once more, the sparkles'
two passes (0.045 ms of GPU) and the line in one draw. While the glide shows,
the title's own canvas is not drawn again, which took the wall time from about
2.9 ms. Only while the title shows a run.
```

## Proof harness

At the top of `tkg/scripts/sim/TitleRunShot.gd`:

```text
The title on test saves, all in the harness's own throwaway profile (its save
is the per-process scratch file, `TestRun.scratch`):

  make=<file> jumps=N runseed=S
      a run flown N jumps toward the core at a player's pace (the rim to the
      core in about 22 jumps), saved, and the save copied to <file>. Headless.
  save=<file>|none out=<dir> [secs=8] [stills] [cost] [settings]
  saves=name=<file>,...     each save in turn, into out/<name>
  rollseeds=a,b,c           a launch at each seed of the global generator, so
                            the spiral's roll is the same run to run
      the save copied in (or the scratch save removed), the title shown again
      in a window the harness sizes to 1920x1080 (the shell at 2x), then 8 s of
      PNG frames off the shell's canvas at a true-speed clock
      (`MapChart.clock_override` a thirtieth a frame, so run it with
      --fixed-fps 30), or stills at three turns, or `cost`: the read of the save
      at the title's open, the marks' own work a frame, and the GPU of the game
      view and of the glide's canvas and the wall time over 600 frames.
      `settings` opens the settings over the title first, where the glide gives
      way to the title's own canvas. `views` saves the game's own frame beside
      each; `dump` writes marks.json beside the frames: each frame's line
      pieces and their place in the path (`ids`), the systems, the ship
      (`here`) and where the sky has each system (`sys`), to measure the frames
      by. `skydiag=N` sets the sky's tuning switch (`ChartSky.diag`: 16 no
      sparkles, 32 no plane stars).

Windowed runs go through tools/dev/render.sh.
```
