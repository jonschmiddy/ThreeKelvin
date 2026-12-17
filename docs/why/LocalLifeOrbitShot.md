The reasoning behind `tkg/scripts/sim/LocalLifeOrbitShot.gd`; each heading is referenced from the code by a `Why:` line.

# Local life round the world filmed

Jon's four Dec 14 LOCAL picks (`LocalLifeOrbit`, `LocalEclipse`) are judged as films, before and
after on the same system and clock:

    render.sh --path tkg --resolution 960x540 --fixed-fps 30 -- sheet=LocalLifeOrbitShot style=one
        reel=film idea=sats|plumes|launch|eclipse node=N body=B [frames=450] [t0=S|auto] [mid=S]
        [before=1] [noevent=1] [warm=3] [seed=N] out=<dir>

`reel=film` saves every frame (`<out>/f_####.png`). `before=1` builds none of the life, the
crossing moon included (`LocalLifeOrbit.off`): LOCAL as before. Run once with and once without, at
a fixed frame rate, for the two panels. `t0=` sets the sky's clock first (the life is worked from it
alone, so this picks the moment; `auto` the busiest start for the idea). `mid=S` puts the crossing
moon over the sun's middle S seconds after LOCAL opens (`LocalEclipse.mid_in`); `noevent=1` takes
the system's events so no subject stands and the moons go round.

`reel=cost`: GPU ms a frame (the root and every shown viewport) and LocalLife's CPU a frame, with
the life drawn and hidden (`LocalLife.hide` orbit) in turns, `reps=` turns of `frames=` frames,
the medians printed as `LIFECOST`. With `mid=` set so the moon is over the sun then, it times the
eclipse. Run alone (two renders share the GPU), without `--fixed-fps`.

`reel=scan` (headless is fine): every world of the run's systems the life could stand at, as
`SCAN` lines flagged S (settled ground in a settled system), I (ice), E (a moon crosses the sun)
and M (none of it: no moon, no ice, no settlement).
