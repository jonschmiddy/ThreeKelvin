The reasoning behind `tkg/scripts/sim/LocalDustShot.gd`; each heading is referenced from the code by a `Why:` line.

# Local dust filmed

LOCAL's foreground dust (`LocalDust`) and its takes (`LocalDustTakes`, `-- localdust=1|2|3`) judged
as films, one run a take on the same seed, system and clock (the runs are deterministic: two runs
of one take were 0 px apart over 60 frames):

    render.sh --path tkg --resolution 960x540 --fixed-fps 30 -- sheet=LocalDustShot style=one
        node=N body=B [localdust=1|2|3] reel=film|fight|cost|scan [frames=300] [still=K]
        [warm=3] [dustonly] [motesall] [nodust] [reduced] [seed=N] out=<dir>

`reel=film`: every frame of the window (`f_####.png`) after `warm=` seconds parked by body `B`;
`still=K` saves frame K alone, with `motes_K.json` (each mote shown: kind, place, light,
visibility, glint, pose) for `motes.py` to crop; `dustonly` hides the view's other layers first,
for the flip-back measure; `nodust` films the same frames with no dust (the dust alone is the
difference). `reel=fight`: a fight on LOCAL's layout, a card played every half second, every frame
saved, and the dust's boxes against the ships' pictures and the labels printed as `dustshot:`
(as `LocalShot dustcheck`). `reel=cost`: the dust's `_process` timed with the engine's stopped, and
the game view's GPU, drawn and hidden in turns, as `DUSTCOST` lines; the keep-out search timed
alone. Run it with nothing else rendering. `reel=scan`: each system with a world, how many of
today's round motes show over 4 s, and a still of the moment most did.
