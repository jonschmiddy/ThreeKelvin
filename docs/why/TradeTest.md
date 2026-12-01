The reasoning behind `tkg/scripts/sim/TradeTest.gd`; each heading is referenced from the code by a `Why:` line.

## Trade test

Co-op gives (Jon, Dec 1; PROTOCOL 21): a part, credits or scrap handed to a partner
on the PARTY screen. `-- sheet=TradeTest`, headless, in the merge gate.

Three parts:

- THE WIRE: `NetSession.give_row_ok`, what the host holds a given row to. A part
  as a save writes it and an amount pass; an extra field, an id past the cap, too
  many affixes, a cell that is not two numbers, a credit chit, a bad amount, fail.
- THE PARTY: three sessions on loopback, as `-- nettest` builds them, each with a
  `Purse` (its own credits, scrap and parts), because the sessions share one `Run`
  and a give from one to another would otherwise be a give to itself. Credits guest
  to guest, scrap from the host, a part to the host; then every refusal: HOLD FULL
  (said by the receiver after the drop, the thing comes back), NOT HERE (said before
  anything moves, and said by a receiver that jumped before the host heard), IN A
  FIGHT both ways, NOT ENOUGH, LOST, a give to yourself; then the host held to the
  rules when a guest skips its own (a repeated serial, a stranger, a bad amount, a
  yes from a ship that was not asked). Credits and scrap are summed at the end: none
  made, none lost.
- A SHIP LEAVES WITH A GIVE IN THE AIR (`hold_offers` keeps the receiver from
  answering): the receiver leaves, the giver gets it back; the giver leaves, the
  receiver still gets it; the host leaves, the give is lost and never doubled
  (docs/why/PartyGive.md#link-loss).
- THE SHIP SIDE on the real `Run`: the last free cell held for one give so a second
  in flight is HOLD FULL, a part this build does not know refused, a hold that filled
  between the yes and the final puts it on the pad, a refused part back in its own
  cell, credits out and back, a give in the air when the link goes counts as given,
  and scrap given shows the pile (2B).

What it cannot show: two machines over a real network, NAT, or the relay. The PARTY
screen's drag and drop is a windowed check (`-- sheet=TradeShots`), not here.

## Trade shots

`-- sheet=TradeShots` (windowed, through `render.sh`): the PARTY screen against a fake
party of four (one WITH YOU, one in another system, one in a fight here, one lost here)
with a stocked hold, credits and some scrap. A real drag (`force_drag`, mouse moves pushed
into the viewport, never the real cursor) is held over each row, and the row's own drop
check (`_can_drop`) is called with the same data to light its edge: the viewport asks a
control only for a mouse it saw enter the window, and a hidden desktop's never does; then the picker after CREDITS and after SCRAP (12, so 50 is
greyed), and the flash a HOLD FULL answer makes. Eight PNGs at the window's 2x.
