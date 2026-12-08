The reasoning behind `tkg/scripts/sim/FirstRunFilm.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## First run film

At the top of the file:

```text
A NEW PLAYER'S FIRST MINUTES, filmed for Jon's Dec 8 tutorial picks (idea 1, the
ship shows you, and idea 2, the shakedown slip). Dev only: a window and the movie
writer, at true speed (one game frame a film frame):
  tools/dev/render.sh --path tkg --windowed --resolution 1920x1080 --fixed-fps 30
      --write-movie <dir>/film.avi -- sheet=FirstRunFilm scene=<s> out=<dir> [seed=N]

scene=first: a fresh profile from the title (the letter skimmed and shut) to the
first dock. The bot parks the pointer and sits still; when a cue lights it
watches LOOK_S, then does the lit thing (the bridge's tag, the chart's row, the
map's event, the first fight's card, the wreck, the hold's tag and its part,
the bay). With nothing to light after the fight it points at the slip's DOCK
line and jumps to a station.
scene=off: the same with TUTORIAL OFF: it waits as long and nothing lights.
scene=fight, heat, slip, hull: one moment each from a fast launch (the first
fight's card cue and the energy blink; END TURN's hull cost past the cap; the
slip's lines pointed at, JUMP ticked off LOCAL, three lines ticked by the
harness, DOCK and SIGNED OFF; your ship's stats and their HULL row).
Prints `mark <name> <frame> <game_s>` and writes `<out>/marks.json`. What the
harness does that a player cannot (a part put in the hold, lines ticked, the
ship moved to a station) is its own mark. The pointer is drawn (pushed events
move no hardware cursor).
```
