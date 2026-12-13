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
  where a tall hold (a heavy frame, a Orvaken frame's extra row) would push the deal off the panel.
- **Co-op:** anyone can open it and the first TAKE IT wins (`RunState.take_option`, today's claim race).
  `take_option` marks the option taken on every machine either way, so the panel reads the node: taken while
  this player is not mid-claim means somebody else has it, and it says GONE and who flies it
  (`Net.taker_name`), then backs out after `GONE_S`.
- **Getting back:** Esc, BACK, or a click off the ship and its panel; the camera runs back the way it came.

The names over both ships are off while it is open (`YardScene.names_off`), and the reflection of the ship for
sale with them (`hide_sale`), for the reason your cutaway hides yours: under the broken-up backdrop they ghost.

## The column

Jon, Dec 6, on the first film: the left panel came in as an empty dark box, its words only after. The box was
not the panel. The camera takes the elevator out in the first half of the push-in and brings the panel in in the
second (your cutaway's order, Jon's), and between the two the elevator's column stood empty: the yard is clipped
to its own box, so the zoomed hall stopped at the column's edge and the screen's dark showed there. It did the same
under your own cutaway. While either camera has the yard zoomed, `YardEdge` now lets the yard draw past its box
(as it already did when the elevator is away), with the elevator over it, so the column holds the broken-up hall
until the panel, already filled, slides over it.

That unclip let the zoomed yard draw over the strip between the elevator and the yard (the screen's dark and the
yard panel's frame line) from the push-in's first frame, while the elevator still stood: Jon saw the column's right
edge vanish before it slid. Now the elevator carries that strip while the yard is zoomed (`YardEdge._dark`, the
rects measured with the elevator at rest, `_measure_cover`): it draws above the yard (z 1), so the column looks
whole until it slides out, and the hall shows only where it has gone. On the way back it comes in with its strip
and the yard is clipped again on the frame the camera shuts.

## Perks say where from

Jon, Dec 6, on the panel: "The manufacturer module bonuses need to be more clear the requirements for them." The
perks listed there are the hull's own (`HullData.perks()`: the frame's `perk_id`, then the ones its tier deals,
`DB.TIER_PERKS`, B, A and S). They need nothing fitted and are always on, but stood bare under the gauges, so they
read as set bonuses with terms. Each now says where it comes from, under one muted line: COMES WITH IT, then the
perk's name with its source at the right, "GRAEVOR HULL" for the frame's own (THIS HULL for an unbranded one) or
"B TIER", "A TIER", "S TIER" for a tier's, the word the game's perk tooltip uses (`Widgets.perk_tip`). No YOURS TOO:
on a three-perk frame it crowded the name.

Dec 7: the set chip and "GRAEVOR SET · N" that stood at the right end of the COMES WITH IT line (Jon's B2, Dec 6)
went with the set bonuses. The manufacturer's bonus is now the frame's own perk, listed first under COMES WITH IT
("HOLD FIRE", "GRAEVOR HULL"), and the line holds its words alone again. Hold Fire's sentence takes two lines at
`PERK_W` where Baffled Vents took one, so a heavy grade S Graevor (four perks, the tallest panel) came out 492 px
of 491 even at 16 px cells and 4 px gaps; `_fit_hold` now tries 3 px gaps last, which fits it.

Dec 9: as on your own ship's panel (Jon: "Let's remove the descriptions of each of the perks to a hover"), each
perk's sentence is its row's hover (`Widgets.perk_row`), not a line under it, and `PERK_W` is gone. The name is
FS_HEAD, as yours is. The height the sentences gave back would have stood empty over the deal, so `_fit_hold` now
shares what is left over between the three ruled gaps (`YardBuyTest`: 13 px each on the tallest heavy). Then Jon
picked B for your own ship's panel (Dec 9: "panel shrinks to fit"), and the sale panel follows it: the gaps stop at
`CutawayView.GAP_CAP` (14 px) and the panel ends under TAKE IT (`_panel_h`).
