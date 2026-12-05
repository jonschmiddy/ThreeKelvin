The reasoning behind `tkg/scripts/sim/TradeTest.gd`; each heading is referenced from the code by a `Why:` line.

## Trade test

Co-op gives (Jon, Dec 1; PROTOCOL 21; totes PROTOCOL 24): a part, a scrap tote or credits handed to a partner
on the PARTY screen. `-- sheet=TradeTest`, headless, in the merge gate.

Three parts:

- THE WIRE: `NetSession.give_row_ok`, what the host holds a given row to. A part
  as a save writes it and an amount pass; an extra field, an id past the cap, too
  many affixes, a cell that is not two numbers, a credit chit, a bad amount, fail.
- THE PARTY: three sessions on loopback, as `-- nettest` builds them, each with a
  `Purse` (its own credits and parts, totes among them), because the sessions share one `Run`
  and a give from one to another would otherwise be a give to itself. Credits guest
  to guest, a scrap tote from the host, a part to the host; then every refusal: HOLD FULL
  (said by the receiver after the drop, the thing comes back), NOT HERE (said before
  anything moves, and said by a receiver that jumped before the host heard), IN A
  FIGHT both ways, NOT ENOUGH, LOST, a give to yourself; then the host held to the
  rules when a guest skips its own (a repeated serial, a stranger, a bad amount, a
  yes from a ship that was not asked). Credits are summed at the end and the tote is in one hold only: none
  made, none lost.
- A SHIP LEAVES WITH A GIVE IN THE AIR (`hold_offers` keeps the receiver from
  answering): the receiver leaves, the giver gets it back; the giver leaves, the
  receiver still gets it; the host leaves, the give is lost and never doubled
  (docs/why/PartyGive.md#link-loss).
- THE SHIP SIDE on the real `Run`: the last free cell held for one give so a second
  in flight is HOLD FULL, a part this build does not know refused, a hold that filled
  between the yes and the final puts it on the pad, a refused part back in its own
  cell, credits out and back, a give in the air when the link goes counts as given,
  and scrap totes on the real Run: a small one poured into a pile with room, a big one
  placed whole in a hold with no pile, one onto a full hold refused HOLD FULL, and two in
  flight that the piles can take only one of.

What it cannot show: two machines over a real network, NAT, or the relay. The PARTY
screen's drag and drop is a windowed check (`-- sheet=TradeShots`), not here.

## Trade shots

`-- sheet=TradeShots` (windowed, through `render.sh`): the PARTY screen against a fake
party (1, 2, 5 and 6 partners: here, in another system, fighting here, destroyed) with a
stocked hold, credits and a scrap tote. A part is held over a partner who can take it and
one who cannot, each card's own drop check (`_can_drop`) called with the drag's data to
light it: the viewport asks a control only for a mouse it saw enter the window, and a
hidden desktop's never does. Then the CREDITS picker, the flash a HOLD FULL answer makes,
your own hold at 6 x 6 and 4 x 2, and the star chart for its plates. PNGs at 2x.
