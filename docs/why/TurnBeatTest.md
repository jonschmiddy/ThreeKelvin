The reasoning behind `tkg/scripts/sim/TurnBeatTest.gd`; each heading is referenced from the code by a `Why:` line.

## Test overview

Jon, Dec 8, after the tutorial films: "Once you press end turn. Give a short beat before the enemy ships
attack." The beat is the screen's, not the fight's (`SectorScreen.TURN_BEAT_S`, in `_play_turn`), so
this drives the real screen with the animations on, headless, at a fixed 60 frames a second, and counts
frames rather than time:

- **Solo.** Junk in hand (Dead Cell: 1 hull, 1 heat) and heat past the cap. On the first frame after
  END TURN the screen shows your costs, exactly what the button said (`end_turn_hull`, `end_turn_heat`);
  the first enemy shot flies `TURN_BEAT_S` later, not before; hull and heat on screen do not move again
  until that shot lands.
- **Shared.** The same fight made shared by hand (`Combat.shared`), with the host's half played by the
  harness: END TURN charges you at once and waits; the swing arrives (`Combat._on_swing`, the hull
  already taken in `Run`) and the screen holds it from there, showing the hull as it was; the turn moves
  on; the beat, then the shot, then the hull. Nothing crosses a wire: a real two-machine fight is
  `tools/cofight.sh`.
