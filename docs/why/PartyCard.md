The reasoning behind `tkg/scripts/ui/PartyCard.gd`; each heading is referenced from the code by a `Why:` line.

## Party card

Jon, Dec 2, on the PARTY screen page: idea 1 "cards split the space", with A's facts
(hull, heat, fuel, credits, manufacturer · hull · grade, where they are) plus C's hold grid,
its ROOM count and the mint landing gap while you hold a part over them: "1A + HOLD".
Later the same day Jon dropped the ROOM label: the hold drawing and the landing gap
say it, and the label's line went back to the hold.
His rule for the round: no empty space. With one partner the card fills the right
side; with seven it is a seventh of it, and everything on it shrinks to fit.

DRAWN, NOT BUILT. The cards are laid out again whenever a partner moves or the window
resizes, and every presence redraws them. A card built from labels and containers would
be rebuilt each time, and a control that rebuilds under the pointer cannot be dropped on
reliably. So the card is one Control that keeps its ShipView and draws the rest; the
screen makes a card when a partner joins and frees it when they leave, nothing more.

CREDITS ARE ONE SWITCH. `SHOW_CREDITS`: Jon has not said whether partners see each
other's money. The kit still carries the number, as the cost is three bytes.

## Card plan

Where the name, the facts, the hold and the ship go, for any card size and any hold
from 4 x 2 to 6 x 6 (hold sizes are changing, Dec 2: Korvan and Thalpyr lose a row,
Probate is being chosen between 4 x 3..6 x 5 and 4 x 4..6 x 6).

Two arrangements are tried at every hold cell size from 20 px down to 6: BAND (the name
on top, facts and hold side by side along the bottom, the ship between) and SIDE (name
and facts down the left, the hold down the right, the ship the full height between).
The one kept shows the ship at the largest whole step (2x, 1x, the half sheet), then
the largest hold cell, then wastes the least space round the ship. SIDE is what fills
the blank either side of a 1x ship on a wide, short card.

`-- sheet=PartyLayoutTest` box-tests it: 1, 2, 5 and 7 partners in every mix of here,
away, fighting and lost, every hold from 4 x 2 to 6 x 6: no two parts overlap, all stay
inside the card, the cards tile the space, and no hold cell is under 6 px.

## Destroyed

Jon, Dec 2: a lost partner's panel shows DESTROYED in big red letters over their ship,
and the same word under the name in place of LOST. The size is the largest multiple of
the pixel font's 8 px that fits the panel with a margin, so it stays crisp and reads like
a stamp; it has a one-pixel dark shadow at its own scale. The wreck under it is grey and
faded (a small greyscale canvas shader, `grey()`, and alpha 0.45), so the red word is the
loudest thing in the panel.

Jon, Dec 2 (the revive): a lost partner in co-op is a wreck a partner can tow to a station,
so the stamp and the word under the name say DISABLED, with the same grey faded wreck. The
heading keeps its name so older pointers resolve.

## Guns on the ship

Jon, Dec 2: the party screen draws every ship's weapons, yours and each partner's,
with the same passive `MountPoints` the cutaway, the yard and the ship select use since
guns went on the ship (Probate's mounts included). A partner's fitted parts were already
on the wire in their build (`ShipBuild.parts`: slot, mount, manufacturer, id), so this
needed no new message: `fitted_of` turns them into copies of the catalogue's parts with
the sender's mount, never writing onto the shared entry. The mounts are rebuilt only
when the build is a new object (`build_of` hands back the same one while it is
unchanged). On a destroyed ship the guns take the wreck's grey material and its fade.

## Section gaps

Jon, Dec 2, with the ROOM label gone: more space between the ship and the facts, and
between the facts and the hold. In the stacked and banded arrangements the height the
ship at its whole step does not use is shared evenly into the gaps between the sections
(`_gap`), whole pixels and never under `GAP_MIN` (8 px), so a panel reads as ship /
facts / hold with clear gaps instead of the ship's box taking all the slack.
