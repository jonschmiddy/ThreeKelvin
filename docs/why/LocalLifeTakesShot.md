The reasoning behind `tkg/scripts/sim/LocalLifeTakesShot.gd`; each heading is referenced from the code by a `Why:` line.

# Local life takes filmed

Jon's four Dec 14 LOCAL ideas (`LocalLifeTakes`, `docs/why/LocalLifeTakes.md`) are judged as films,
each take beside today on the same system and clock:

    render.sh --path tkg --resolution 960x540 --fixed-fps 30 -- sheet=LocalLifeTakesShot style=one
        reel=film idea=sats|plumes|launch|eclipse node=N body=B [frames=450] [t0=S] [ecl_in=S]
        [warm=3] [seed=N] out=<dir>

`reel=film`: every frame of the game is drawn four times, today and takes 1 to 3: the game steps
once as today, then each take is drawn with `Engine.time_scale` at 0, so no clock moves between
them (a forced draw does not run `_draw`, so the takes could not be swapped in one). Saved as
`<out>/v0..v3/f_####.png`. `t0=` sets the sky's clock first (the takes are worked from it alone, so
this picks the moment); for the eclipse `ecl_in=` puts the moon over the sun that many seconds in.

`reel=cost`: GPU ms a frame (the root and every shown viewport) and LocalLife's CPU a frame, today
and each take in turns, `reps=` turns of `frames=` frames, the medians printed as `LIFECOST`. The
eclipse is timed in its middle. Run alone (two renders share the GPU), without `--fixed-fps`.

`reel=scan` (headless is fine): every world of the run's systems a take could stand at, as `SCAN`
lines flagged S (settled ground in a settled system), I (ice) and E (a moon round it and the sun
in view clear of it), with whether the system lines up for the default eclipse.
