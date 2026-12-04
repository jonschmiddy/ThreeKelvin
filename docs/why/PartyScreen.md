The reasoning behind `tkg/scripts/ui/PartyScreen.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Party page

Above `var _back: Callable = Callable()`:

```text
Everyone you are flying with, on one page.

The convoy strip answers "who is in this room", which is the right question
while something is shooting at you and the wrong one the rest of the time. It
is also a fixed column with a fixed height: three partners plus separations
is 362 rows against the 378 the arena leaves, so it was measured for a party
of four and silently drops everybody past that. Photographed at seven, the
fourth ship is cut in half by the quiet strip and the last three are not
drawn at all.

So the strip keeps its job — presence, at a glance, in the room — and this
takes the one it was never able to do: the whole party, however many that is,
with the numbers you would actually plan around. It scrolls, so it does not
care how many there are.

EVERYTHING HERE IS ALREADY ON THE WIRE. A roster slot carries the ship, the
hull points, the heat, the heat cap and the system that player is in, because
`netcode.md`'s presence message has carried all five since the convoy strip
needed them to draw a gauge. Not one new message was added to build this
page, and that is the test of whether it deserved to exist: a screen that
needs a new channel is a feature, and a screen assembled out of facts the
party already agrees on is a view.
```

## Party rows

Above `func _row(slot: Dictionary) -> Control:`:

```text
One ship, and the four numbers you would plan around: how much hull is left,
how hot they are running, where they are, and whether they are in a fight.

Not a stat dump. `ShipBuild` deliberately carries what is DRAWN rather than
what is played — no cards, no affixes, no rolled numbers — so those are not
available to print here and should not be: what another player is holding is
their business, and `coop-design.md`'s first pillar is that the wallets stay
separate. What the party shares is exposure, and exposure is exactly these
four.
```

Since Dec 1 the wallets are still apart but a partner can hand you something
from theirs (see Giving). The rows still print only the four numbers: what a
partner holds stays theirs to show.

## Giving

Jon, Dec 1: "Why not use the party screen/button as it is now?" then "Yes. Only
same-system. before the alpha." Co-op had no way to hand a partner anything; the
only sharing was first-come loot claims.

YOUR HOLD OPENS UNDER THE PARTY. Drag a part from it onto a partner's ship row and
it is theirs. DRAGGING IS THE CONFIRMATION, the sell counter's rule
(docs/why/TradeCounter.md#counter-design): nobody gives away a rare by twitching,
because the thing has to be carried there. So there is no GIVE button.

MONEY IS A FIGURE YOU CARRY. CREDITS sits beside the hold (SCRAP sat there too, until
scrap became totes in the hold on Dec 2: a tote is now carried like a part, see
docs/why/PartyGive.md#scrap-totes). Drag it onto a ship and a small picker asks how
much: 10, 50 or ALL (`GivePicker`). That click is the give. A step you cannot afford is
greyed; a click off the picker or Esc gives nothing. The picker is its own layer and is
built once per drop, so the rows rebuilding under it (every presence) cannot eat the
click.

THE ROW ANSWERS WHAT IS HELD OVER IT, like the counter's lit edge: a mint edge when it
will take the drop, red when it will not. Why not is already on the row: NOT HERE
(another system), IN A FIGHT, LOST. A refusal only the receiver can know, a full hold,
comes back after the drop: their ship flashes and the thing is back in your hold
(`Sig.party_give_done`). Flashing, not moving: nothing that can be clicked moves.

The rules, the wire and what a lost link does: docs/why/NetSession.md#gives and
docs/why/PartyGive.md.

## Card weights

Dec 2 (Jon, "1A + HOLD", after "it feels like a lot of wasted space" and "I don't
want a lot of EMPTY space"): the scrolling list of rows became cards that split the
space, and the screen no longer scrolls. Your own ship is no longer a row: it is the
column on the left, with your hold (its scrap totes in it), CREDITS, your gauges and LEAVE, and your
ship takes whatever height the hold leaves (a 4 x 2 hold gives it most of the column, a
6 x 6 hold still leaves it about a hundred pixels).

Cards are sized by what you can do with each partner: a ship in your system or in a
fight here gets weight 3, one in another system 1.5, a lost one 0.6. The area is split
by those weights, each time along its longer side (`tiles`), so the cards always fill it
with no gap, a lost ship never gets the big card, and with one partner the card is the
whole right side. Partners are laid out with the ones you can give to first.

The rows' DROP TARGET became the card: `PartyCard` takes the drop and asks this screen,
which still owns every rule (`_refusal`, `Net.give_rule`). The lit edge, the red
refusal, the flash and the 10 / 50 / ALL picker are as before; the card also outlines,
in mint, the gap in their hold where the part in your hand would land.

## Six panels

Dec 2, later (Jon): "Six equal panels for the other players, a fixed grid." The weighted
split above is gone: every partner gets the same size card wherever they are, and where
they are is said on the card (the edge: green here, red in a fight, plain away, dim red
lost; and the words under the name), not by its size. A seat nobody is in is drawn as
nothing at all (Jon: "empty seats are just empty space"); the grid keeps its size, so
the partners' panels never move or grow as others join or leave.

THE GRID is three across and two down (`GRID`), fixed: Jon approved it ("the grid stays
3x2"). It was first picked by which of 3 x 2 and 2 x 3 gave a 6 x 6 hold bigger cells,
but that choice flipped with a few pixels of area or a change to the card's spacing.
At the game's 960 x 540 the panels are about 222 x 240.

SIX PARTNERS AT MOST: the game holds seven players (Jon, Dec 2, `NetTransport.MAX_PLAYERS`),
so the six panels always hold every partner.

YOUR COLUMN no longer lists your fitted parts (Jon): the freed height goes to your ship,
which takes whatever the hold leaves.

## See-through panels

Jon, Dec 3: the partner panels and your column let the stars through at the same
strength as the star chart's plates. Both use `NavField.PLATE_A` (0.80) for the panel's
fill, the star chart's own constant, instead of `UITheme.PANEL_A` (0.88); your column
takes `NavField.plate_style()` itself. The PARTY screen already sits over the game's
starfield (`SpaceLayer`, behind every screen), so the change shows. The hold cells, the
purse boxes and the text stay solid: only the panels' backs are see-through.
