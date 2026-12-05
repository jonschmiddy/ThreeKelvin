The reasoning behind `tkg/scripts/sim/ReviveTest.gd`; each heading is referenced from the code by a `Why:` line.

## Revive test

Jon, Dec 2: the co-op revive. `-- sheet=ReviveTest`, in the merge gate (`unit_revivetest`).

Three sessions on loopback, each with its own `Ship` record in place of `PartyTow` (they share
one `Run`), and the host fed presences directly (`_apply_presence`), the way a guest's would
arrive: a lost ship is dead in every session's roster and nothing ends; HITCH is same system
only, one tower to a wreck, never yourself or a flying ship; the wreck goes where its tower
goes and a late presence from it does not move it back; UNHITCH leaves it where it is; towed
into a station's system it is repaired there and the line goes, and hitched at a station it
is repaired at once; a tower lost or leaving lets go; the last ship flying dying, or leaving,
ends the run for every wreck, and a plain death is not told twice.

Then the ship side on the real `Run`: a towed jump costs 2x and one the tank cannot pay is
not offered, though short of a tow is not adrift; a wreck is offered no jump and cannot die
again; towed, only `at` moves; repaired at a station it is at 1/4 hull, credits and hold
untouched; given up it ends as a death. Last, the decision itself: offline `Run.die` ends the
run as before (solo unchanged), and with the game's own `Net` hosting a loopback guest that
is flying, it makes a wreck.

## Revive shots

`-- sheet=ReviveShots out=<dir>` (windowed, `render.sh --path tkg --resolution 1920x1080`), the
pictures for Jon at 2x: the PARTY screen with a DISABLED partner; the map with the wreck (grey,
its name red) and HITCH on the row; the map and the chart while towing, the chart's FUEL row
at 2x; the wreck's own chart (DISABLED, IN TOW BY); the wreck towed into a station, 1/4 hull.
Stand-in partners on the game's own `Net`, the way TradeShots builds them; nothing asserts.
