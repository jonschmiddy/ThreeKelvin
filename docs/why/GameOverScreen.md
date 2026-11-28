The reasoning behind `tkg/scripts/ui/GameOverScreen.gd`, moved out of the code; each heading is referenced from the code by a `Why:` line.

## Death letter

Above `func _lost() -> void:`:

```text
SIMPLER UI PASS 8A (Jon, Nov 28). Every run ends on the death screen, and it
was a flat box with three equal small buttons: NEW RUN, TITLE and SAVE MY
LOGS, the logs button as loud as the way on. The win already had a letter
(`NoteCard`, the salvage popup's chamfered case). The death now uses the same
case: RUN ENDED in the BAD colour as its heading, the reason and the numbers
as its words, NEW RUN on the one amber plate, TITLE a quiet button under it.

SAVE MY LOGS went ("logs are saved automatically"). Godot writes
user://logs/godot.log on every desktop run (file logging is on for PC by
default, and project.godot does not turn it off) and keeps the last few;
the button only zips those with the save and settings. Settings' PLAYTEST
row keeps SAVE MY LOGS for when a friend has something to send. The win's
letter kept its own until Nov 29 (Jon: "If logs are saved automatically...
why does the button show up in the win letter?"); both letters are now NEW
RUN and TITLE alone. CoreWinTest checks godot.log is on disk at either one.
```

Nov 28, after the build (Jon): "the TITLE button can be bigger ... the whole box
can be quite a bit smaller, it has a lot of dead space." The letter is cut to
`LOST_W` 264 (the win's is 420) with a tighter case (12 x 16, `NoteCard.build`'s
`width` and `pad`) and its rows 8 apart (`tighten`); the numbers wrap to it.
TITLE is now a plain plate of the game's own button in the heading size
(Silkscreen is crisp at 8 and 16 only), NEW RUN's width (`PLATE_W`) and
`TITLE_H` tall, under the amber one. The win's letter is built with the defaults
and does not change.
