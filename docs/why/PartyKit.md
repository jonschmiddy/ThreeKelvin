The reasoning behind `tkg/scripts/net/PartyKit.gd`; each heading is referenced from the code by a `Why:` line.

## Party kit

Jon, Dec 2, on the PARTY screen ("1A + HOLD"): each partner's card shows hull, heat,
fuel, credits, manufacturer, hull name and grade, where they are, and their hold, with how
much room it has and where a part you hold over them would land.

Hull and heat were already on the wire, in the build. Fuel, credits and the hold were
not. They travel in this kit, beside the build in the same presence message, and not
inside the build: `NetSession.build_of` hands back the same `ShipBuild` while the
build's wire is unchanged, and `ShipView` repaints a partner's hull (about 15,000
pixels of GDScript for a procedural one) only when that object changes. Fuel and
credits move every jump and every sale; inside the build they would repaint every
partner's hull each time.

ONE PACKED ARRAY, ON CHANGE. `[fuel, tank, credits, cols, rows, x, y, w, h, ...]`,
one rect per thing in the hold. A 6 x 6 hold full of 1 x 1 crates is 149 ints. It
rides the presence message, which is already sent only when its hash changes, so a
kit costs nothing while nothing changes.

WHAT IS NOT SENT: what the things are. The card draws cells full or empty, which is
all the hold drawing and the landing gap need, and a partner's cargo stays theirs to show.

A HINT, NOT A CHECK. The receiver's own hold decides a give (`PartyGive.accept`); the
kit can be a moment stale, so a give the card said would fit can still come back
HOLD FULL, and their ship flashes as before.
