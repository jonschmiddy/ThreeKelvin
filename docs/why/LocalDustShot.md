The reasoning behind `tkg/scripts/sim/LocalDustShot.gd`; each heading is referenced from the code by a `Why:` line.

# Local dust filmed

LOCAL's foreground dust (`LocalDust`: fine grain and tumbling grit) judged as films on a fixed seed,
system and clock (the runs are deterministic: two runs were 0 px apart over 60 frames), so a film
of the dust before a change and one after differ by the change alone:

    render.sh --path tkg --resolution 960x540 --fixed-fps 30 -- sheet=LocalDustShot style=one
        node=N body=B reel=film|fight|cost [frames=300] [still=K] [warm=3] [dark=K]
        [dustonly] [motesall] [nodust] [reduced] [low] [seed=N] out=<dir>

`reel=film`: every frame of the window (`f_####.png`) after `warm=` seconds parked by body `B`;
`still=K` saves frame K alone, with `motes_K.json` (each mote shown: kind, place, light,
visibility, glint, pose) for `motes.py` to crop; `dustonly` hides the view's other layers first,
for the flip-back measure; `nodust` films the same frames with no dust (the dust alone is the
difference); `reduced` and `low` turn on reduced motion and low graphics; `dark=K` holds the
eclipse's dimming of the view at K (`LocalEclipse.dim_view`, 1 is totality), to see the dust go
dark with it. `reel=fight`: a fight on LOCAL's layout, a card played
every half second, every frame saved, and the dust's boxes against the ships' pictures and the
labels printed as `dustshot:` (as `LocalShot dustcheck`). `reel=cost`: the dust's `_process` timed
with the engine's stopped, and the game view's GPU, drawn and hidden in turns, as `DUSTCOST` lines;
the keep-out search timed alone. Machine load moves it a lot: time a before and an after back to
back, in turns.
