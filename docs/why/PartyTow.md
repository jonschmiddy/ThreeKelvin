The reasoning behind `tkg/scripts/systems/PartyTow.gd`; each heading is referenced from the code by a `Why:` line.

## Ship side

The co-op tow (Jon, Dec 2) touches two runs on two machines: the tower's and the wreck's.
`NetSession` carries the host's word (docs/why/NetSession.md#tows); this class is what that
word does to this ship: which wreck it tows (`Run.towing`, the 2x fuel), where the wreck now
is (`Run.towed_to`), the free repair at a station (`Run.tow_repaired`, then the station's map),
and the party lost (`Run.give_up`, then the death letter).

It is an object and not a set of statics so `-- sheet=ReviveTest` can hand each of its sessions
a record of its own: the test runs several sessions in one process, and they share one `Run`.
The same reason as `PartyGive` (docs/why/PartyGive.md#ship-side).
