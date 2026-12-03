The reasoning behind `tkg/scripts/ui/TowBar.gd`; each heading is referenced from the code by a `Why:` line.

## Tow bar

Jon, Dec 2: a partner hitches a wreck "with one press on the map", and the tower sees a small
mark that it is towing, with the doubled fuel shown where jump cost shows.

The bar sits on the toolbar row of the system map (SECTOR) and the star chart, beside VIEW.
On the map it offers HITCH <NAME> when a partner's wreck is in this system and nobody tows it
(`Net.wrecks_here`). While towing, both rows say TOWING <NAME> · FUEL X2 with UNHITCH; the
chart's FUEL row for a picked star reads FUEL X2 with the doubled cost, as do its hover tag
and its in-range tooltips (`RunState.fuel_cost_to`). On a wreck's own chart it says
DISABLED · WAITING FOR A TOW, or IN TOW BY <NAME>.

A fixed place on the row and not a button on the wreck itself: the wreck drifts with its
orbit on the map, and a button that moves is one that cannot be clicked
(dont-move-what-can-be-clicked). The words are not a button, so only HITCH and UNHITCH look
pressable.
