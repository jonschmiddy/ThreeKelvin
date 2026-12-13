The reasoning behind `tkg/scripts/sim/HintTest.gd` (`-- hinttest`); each heading is referenced from the code by a `Why:` line.
The test of the 49-lesson tutorial it replaced is in git history before Dec 8.

## Test overview

The tutorial rebuild (Jon, Dec 8: "the ship shows you", look A, ignored-cue A, the fight change and the
hold's "fight treatment") is tested on the real screens with the hints' clock stepped by hand
(`Hints.poll` with `set_process(false)`), never a wall clock, so the six seconds are six seconds of
game time however fast the machine is.

What it holds:

- **The stall.** 5.7 s of nothing lights nothing; an input starts the six again; six after the last
  input the row lights, and it is still lit 30 s later (it never rests). Doing its thing puts it out
  and does not count toward retiring it.
- **One cue at a time.** A wreck with something in it and the bridge's tag both true: only the
  wreck's corners breathe.
- **Retirement.** Done twice before it lit: retired, kept across a reload of the hints file, and
  the row steps aside. REPLAY TUTORIAL unretires it.
- **Danger.** The fuel and hull tags, red, with their second lines; no stall cue under them.
- **The chart and the map.** PICK A STAR on the grey plate; DANGER and FUEL over the list; the star
  cue; the star's facts above the events (Jon, Dec 12; events came first from Dec 8); the event cue.
- **The hold's new part** and **the first fight's card**: not lit at 5.8 s, lit at 6, hopping, still
  lit 20 s later with nothing moved, aimed or played; out on any pickup; not back (the part: until
  your ship is opened again; the card: that fight). A second fight has no card cue.
- **END TURN's hull cost** past the cap, and the energy blink while a card is held.
- **TUTORIAL OFF.** No cue; the tags, the danger tag, END TURN's cost and the blink stay.
