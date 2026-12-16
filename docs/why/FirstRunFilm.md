The reasoning behind `tkg/scripts/sim/FirstRunFilm.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## First run film

At the top of the file:

```text
A NEW PLAYER'S FIRST MINUTES, filmed for Jon's Dec 8 tutorial picks (idea 1, the
ship shows you). Dev only: a window and the movie
writer, at true speed (one game frame a film frame):
  tools/dev/render.sh --path tkg --windowed --resolution 1920x1080 --fixed-fps 30
      --write-movie <dir>/film.avi -- sheet=FirstRunFilm scene=<s> out=<dir> [seed=N]

scene=first: a fresh profile from the title (the letter skimmed and shut) to the
first dock. The bot parks the pointer and sits still; when a cue lights it
watches LOOK_S, then does the lit thing (the bridge's tag, the chart's row, the
map's event, the first fight's card, the wreck, the hold's tag and its part,
the bay). With nothing to light after the fight and a part fitted, it jumps to
a station.
scene=off: the same with TUTORIAL OFF: it waits as long and nothing lights.
scene=fight, heat, hull: one moment each from a fast launch (the first
fight's card cue and the energy blink; END TURN's hull cost past the cap; your
ship's stats and their HULL row).
scene=beat, salvage, deck, coop (Jon's Dec 8 changes): END TURN as the only
move (the ember plate, Jon's A of Dec 9), then
pressed with heat past the cap: your cost, the beat, the shots; a wreck's
parts taken one by one with LOCAL's tag gone for the whole view (the harness
puts the wreck and a pile there); your ship's deck stack pointed at and clicked, the deck
in its popup, Esc shutting it (the harness lodges a malfunction; Dec 16, it was spread over the picture); a shared fight whose host is the
harness (one window flies one ship): the swing held, the beat, the shots.
Prints `mark <name> <frame> <game_s>` and writes `<out>/marks.json`. What the
harness does that a player cannot (a part put in the hold, the ship moved to a
station) is its own mark. The pointer is drawn (pushed events
move no hardware cursor).
```
