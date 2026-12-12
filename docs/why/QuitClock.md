The reasoning behind `tkg/scripts/sim/QuitClock.gd`; each heading is referenced from the code by a `Why:` line.

## Quit clock

At the top of the file:

```text
Jon, Dec 10, playing main: "When shutting off the game, the screen goes to
black... and it stays black for 2-3 seconds. The game should actually close
sooner than that, but after the TV screen goes to black.. if that makes
sense."

The close is three clocks end to end: the shader's switch-off (a picture
nobody can photograph in play), the timer that ends it, and the engine's
teardown with the window still up. Only the first two run on the game's own
clock, so they are what the gate checks (`part=checks`, headless at --fixed-fps
60, `GameShell.on_close` standing in for the close so the run goes on). The
dark points it checks against were read off a real window's pixels (`part=lit`):
a dot one pixel is 3/255 or brighter in the middle of the glass.

The rest is wall clock and needs a real window and a watcher outside the
game, so it is a measurement, never a gate step: `winwatch.exe` (its source
with the proof in tk-scratch/quit-fast/proof) finds the game's window on the
hidden render desktop by the token in its title, logs when it moves off the
screen (`GameShell.close_now`), when the engine hides and destroys it and when
the process ends, and for `via=x`
posts WM_CLOSE, as the X and Alt+F4 do, once the title says X. The game logs when the close
began, each `power_off` step, and when the tree is freed (`exit_tree`).
`at=local|map` starts a run, stands in the hull pick's hall (its rooms are
built and kept), then goes to LOCAL or the map; `via=menu` leaves by the
pause menu's SAVE & EXIT TO TITLE and the title's QUIT, the way out of a run
there is. `wait=N` stands N frames more first: the title sends the next
run's hulls to workers for its first seconds, and a close in them hung the
process until `HullGrade.drain` (`docs/why/HullGrade.md#quit-drain`).
```
