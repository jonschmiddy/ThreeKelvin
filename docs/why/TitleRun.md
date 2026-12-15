The reasoning behind `tkg/scripts/ui/TitleRun.gd`; each heading is referenced from the code by a `Why:` line.

## Takes

At the top of `TitleRun.gd`:

```text
JON'S IDEA (Dec 14): "For the title screen, i think it would be cool to have it
be a spiral galaxy at the start. IF a player has a current run or whatever...
the title screen would show THAT galaxy in particular... maybe with a
constellation-like display of their current run? IDK."

Built as takes for him to pick from, behind developer switches; with neither
switch the title is today's (a random kind and seed each launch,
`LauncherScreen._roll_sky_galaxy`).

-- titlespiral=fixed|new   with no run, a spiral. `fixed` is the same
                           Grand-Design Spiral every launch (FIXED_SEED);
                           `new` is one of the spirals a first run can fly
                           (`Ladder.kinds_of(0)`), a new one each launch and
                           kept while the process lives, as today's is.
-- titlerun=A|B|C          with a saved run, that run's galaxy (kind, params,
                           seed, arm angle, as the run flies it), turning as
                           today, and the systems it flew:
                           A  a constellation: thin lines in flight order;
                           B  the stars alone, no lines;
                           C  A's constellation, the camera closer over it.
                           Your current stop is the brightest mark in each.
                           With no run, the spiral (`new` unless
                           `titlespiral=fixed` is given too).

THE SAVE IS ONLY READ (`SaveGame.flown`): the galaxy and the trail's systems
off the file, nothing consumed and nothing written into `Run` but the galaxy
the title already writes there. A dead run has no save; the won run's last
save (`core_won`) counts as none. Without the run's map the gas takes the
title's one tint rather than each region's, and a remnant's pulsar sits at its
centre: today's title draws every galaxy that way.

THE MARKS sit on the sky's 2 px blocks, lines 1 px wide with no halo or ray,
drawn each frame at the angle the sky turns to (`MapChart.sky_px`, through
the solid camera where the sky is). They never pass under the wordmark or the
menu: A and B move the galaxy right just far enough that the ring the path
reaches clears both at every turn. C holds the middle of the last six systems
(C_RECENT) in the box right of the menu, as close as lets them turn inside it
(C_MIN to C_MAX times the title's framing); a long run's older systems run off
the screen. Whatever of a line or a star would still fall under the wordmark
or the menu is not drawn (C's older systems, as the galaxy turns them past).
Dots, not glyphs: a visited star 6 px across, the current stop 8 px and
white; at the galaxy's own 2 px a star was lost among its stars.
```

## Proof harness

At the top of `tkg/scripts/sim/TitleRunShot.gd`:

```text
The takes on test saves, all in the harness's own throwaway profile (its save
is the per-process scratch file, `TestRun.scratch`):

  make=<file> jumps=N runseed=S
      a run flown N jumps toward the core at a player's pace (the rim to the
      core in about 22 jumps), saved, and the save copied to <file>. Headless.
  save=<file>|none out=<dir> [secs=8] [stills] [cost] [fixedseed=N]
  takes=A,B,C saves=name=<file>,...  (each take over each save, one process)
      the save copied in (or the scratch save removed), the title shown again
      with the switches, then 8 s of PNG frames at a true-speed clock
      (`MapChart.clock_override` a thirtieth a frame, so run it with
      --fixed-fps 30), or stills at three turns, or `cost`: the read of the
      save at the title's open and the game view's GPU time over 600 frames.
  smooths=0,1,2,3   with takes= and saves=: each of A's jitter takes too
                    (`-- titlesmooth`), into out/<take><smooth>_<name>.
  trace             a JSON line a frame: where the take put each mark and
                    where the sky has each system (`TitleRun.layout`).
  black parts=dots|lines
                    the sky dark and only the dots or only the lines drawn,
                    to measure the marks frame to frame.
  seeds=a,b,c out=<dir>
      `fixed`'s spiral at each seed, a still each, to pick one by eye.
  chart save=<file> out=<dir>
      that run loaded and its star chart zoomed out at the title's turn, to
      hold the title's marks against the chart's trail.

Windowed runs go through tools/dev/render.sh with --resolution 960x540.
```

## Smooth takes

```text
JON (Dec 14), on A: "I like the constellation, but it jitters kinda bad when the
galaxy rotates."

THE CAUSE, measured on the middle run (8 s, 30 fps): a system moves 0.14 px a
frame on average (0.30 at most), so A's dot, held on its 2 px block, stands
still for a while and then jumps 2 px, each at its own moment: 2.6 jumps a
second a dot, 29 a second over the eleven. Each jump re-slopes the 1 px lines
at that dot: 35 a second, up to 10.5 degrees at once. No mark ever steps
backward and no line pops in or out; it is the jumps alone.

THE TAKES, behind `-- titlesmooth=1|2|3` with `titlerun=A` (B and C are left
as they are). With no switch A is drawn by its own code, pixel for pixel.
  1  half steps: each dot on its own window pixel, lines 1 px between them.
     Jumps are half the size and twice as many (5.2 a second a dot, which is
     past the 4 to 5 a second where the eye stops seeing single hops).
  2  glide: no snapping. Antialiased lines and round dots where the system
     is, a fraction of a pixel at a time.
  3  soft blocks: the marks drawn antialiased at the sky's own 2 px blocks, in
     a half-size canvas shown block for block over the sky. It moves by
     blocks fading rather than jumping, and keeps the galaxy's pixel size.
Every take keeps a line by its true length and the two systems it joins, so
none can pop at the GAP test. Takes 2 and 3's line colour and sizes are set
so each weighs on screen what A's does (antialiasing adds about a quarter).

WHERE THE SKY SHOWS A POINT: the title's chart sits at a half pixel
(`chart.position` .5), and the sky's 2 px blocks show half a pixel up and left
of where `sky_px` puts them; A's dots, drawn at the half pixel, land on the
same pixels. The takes work from `chart.position.floor()`, so their dots sit
where A's do on average (measured off the frames).
```
