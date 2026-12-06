The reasoning behind `tkg/scripts/ui/YardSaleView.gd`; each heading is referenced from the code by a `Why:` line.

## Open it like yours

Jon, Dec 6: "I kinda want to remove the TV for all the shipyards, and have it zoom into the ship when you click
it. Giving you the option to pay for it." On the corner it left: "just having the corner open there is fine. The
bottom left corner is empty, so it'll match." Of three mocked ideas he picked A, OPEN IT LIKE YOURS, with its
three answers as shown: the yard behind the panel broken up, the key says TAKE IT, the empty hold grid shown.

One rule for both ships in the yard: click a ship and it opens. Your own ship already opened (the cutaway: the
yard pushed in 2x onto it in 0.4 s, a panel sliding in over the elevator), so the ship for sale opens on the same
camera, not a second one. `YardSaleView` is a `CutawayView` with the parts taken out: it keeps the push-in
(`_measure`, `_apply`, `_finish_close`, the scrim), and swaps what is in it.

- **The ship** is the yard's own picture of the hull for sale (`ShipView.setup_preview`, engines dark as on its
  stands). No mounts and no patch layer: those read your ship (`Run.installed`, your damage). `_layout` is the
  hull's ink alone, so the push-in centres the hull right of the panel at 2x when it fits, 1x when it does not,
  as your cutaway chooses.
- **The panel** holds what the hover card (`StationScreen._offer_slab`) used to: both frames bare, its seven
  gauges against yours (`Run.hull_attributes` of each; a cell it has that yours lacks is white, one it lacks
  is slashed, `AttrBlock`'s own gain and loss), mounts, cards a turn, its perk. The hover card on the ship for
  sale is gone: pointing at it now shows the same four amber corners your ship shows (`MarkOutline`), and the
  card's numbers are in the panel a click away.
- **The deal** is the TV's, from the same calls `StationScreen._on_action("take_hull")` pays by:
  `Market.hull_price` less `Market.hull_bid` of your ship. TAKE IT is the front door's LAUNCH plate
  (`YardBand.LaunchKey`), dark when you are short (the net in red, SHORT and how much; a click on the dark plate
  thuds, `Audio.denied`). It calls `StationScreen._on_yard_take`, the TV's own handler, so the claim, the money
  and the move are what they were. On a win the camera shuts at once under the move (`close_now`).
- **The hold** is drawn empty at `HoldGrid`'s 40 px cell, as in your cutaway, and smaller (32, 24, 20) only
  where a tall hold (a heavy frame, a Probate frame's extra row) would push the deal off the panel.
- **Co-op:** anyone can open it and the first TAKE IT wins (`RunState.take_option`, today's claim race).
  `take_option` marks the option taken on every machine either way, so the panel reads the node: taken while
  this player is not mid-claim means somebody else has it, and it says GONE and who flies it
  (`Net.taker_name`), then backs out after `GONE_S`.
- **Getting back:** Esc, BACK, or a click off the ship and its panel; the camera runs back the way it came.

The names over both ships are off while it is open (`YardScene.names_off`), and the reflection of the ship for
sale with them (`hide_sale`), for the reason your cutaway hides yours: under the broken-up backdrop they ghost.
