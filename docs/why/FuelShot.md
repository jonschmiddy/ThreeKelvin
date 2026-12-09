The reasoning behind `tkg/scripts/sim/FuelShot.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Fuel shot

At the top of the file:

```text
THE FUEL READOUT AND THE FUEL LOW TAG, as the game draws them:
  tools/dev/render.sh ... --windowed --resolution 1920x1080 -- sheet=FuelShot out=<dir>

LOCAL at a system with a dock in reach, the tank at full, a third and near
empty (`hud_full`, `hud_third`, `hud_near_empty`: the whole window, and a 4x
crop of the readout beside each), then the tank at a third with the danger
tag on your ship, ENGINES: FUEL LOW and the dock it names (`tag_local`). The
tutorial is off while it runs, so no stall cue comes up. Needs a window.
```
