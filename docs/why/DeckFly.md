The reasoning behind `tkg/scripts/ui/DeckFly.gd`; each heading is referenced from the code by a `Why:` line.

## Fan then sweep

Player feedback (Dec 16): fitting a part in the refit view changed only the "N CARDS" line beside the deck's stack,
so nothing said the part's cards had gone into the deck. Jon was shown three mocks on branch `feel-takes`
(`-- deckfly=1|2|3`, tk-scratch/feel-takes/deck): 1, each card flying from the part to the stack one after
another; 2, the cards fanned up over the part at full size, lit, then swept into the stack together; 3, the stack
opening into a row of the whole deck with the new cards dropped into their gaps. He picked 2: "I like this. Maybe
the animation can be a bit slower."

So it is the one animation, with no switch, half again as long as the mock. Going in, the mock fanned the cards by
0.16 s, held them to 0.52 s and landed them at 0.80 s (0.83 s for three cards); now 0.24, 0.78 and 1.2 s (1.24 s for
three). Taking a part off is the same play backwards (see Taking off). `DeckFly.length` gives the number for any
count.

The cards are real `CardView`s at the hand's size (112x160), lit mint (`UITheme.MARK`); a card shrinking into the
stack turns over into the stack's own back, in the hull's manufacturer's colours, and the stack flashes as they land
or lift off. The count line ticks as they land or leave, so the number and the cards agree.

When it plays: each time the view settles (`_refresh`), never while a part is in the hand, `CutawayView._deck_moved`
asks for one play at the frame's end, which compares the parts aboard with the last play's. Lifting a part and
putting it back plays nothing. One play a frame because a swap settles twice (the old part into the hold, then the
new one on its mount): played at each settle, the second play cut the first short and the old part's cards never
showed. The first settle after the view opens only remembers what is aboard. The overlay ignores the pointer and a new fit finishes the last play at once,
so nothing ever waits on it.

## Taking off

Jon on the first films (Dec 16): "Fitting a part looks good, taking a part off looks bad. Deck popup is GREAT." Two
ideas were filmed against the red fan the part's cards used to make over the hold: fitting played backwards (the
cards out of the stack, fanned over the part in the hold, shrunk into it) and quiet. He picked quiet, and said no to
making the stack's height follow the deck's size, so the three backs stay and the stack only dips.

That take was baked; "-N CARDS" rises right of the deck lines, level with "N CARDS", in the game's pop text
(`CombatFx.pop`, the cold colour). Centred on the stack, the words ran off the panel over the stats; just after
"N CARDS" they rose into MOUNTS.

Then: "When adding a part have + X CARDS too." A fit keeps its fan and sweep and says "+N CARDS" in the same place
in the gain colour as its first card lands. It is said on the play's own clock (`_say_at`), not queued with a delay
when the play starts: in a swap the "-N CARDS" is gone 1.05 s in and the "+N CARDS" comes at 1.65 s, and a queued
pop would have been stacked above the first one as if both were on screen.

Then, on the baked branch, "not yet": "When you drop the module in the hold... the cards should come from the deck to
that module. EXACLTY the same type of animation that happens when you add the module." So the quiet take went (the
stack no longer dips) and a part dropped in the hold plays the fit backwards: the same keys mirrored in time, the
eases swapped (into the stack was ease-in, out of it is ease-out), the same 30 px arc and mint light. Each card lifts
off the stack as a back (a card 0.02 s after the last, the count ticking down as each goes, the stack flashing),
turns face up and fans out by 0.42 s, holds to 0.96 s, and folds into the part's middle in the hold, shrunk and
faded, by 1.2 s: as long as a fit. "-N CARDS" rises as they lift off. The fan stands right of the part, not over it:
the hold is at the top of the screen, so a fan over a part there was pushed down onto it and hid the part its cards
were going into. A fit's fan is unchanged.

A swap flies the old part's cards to it in the hold first, then the new part's in, 1.3 s after (the old cards are
away at 1.2 s): never both at once. "-N CARDS" is said at once and "+N CARDS" at 2.5 s as the new cards land.

In the refit view a part leaves the ship only into the hold: dragged there, or pushed there by a swap. The hatch
(`JettisonBin`), a container's grid (`SalvageGrid`), selling and scrapping take only from the hold, and a part let
go anywhere else goes back on its mount.

## The films

`-- sheet=DeckFlyFilm what=fit|swap|deck|yard`, windowed through `render.sh --fixed-fps 30 --write-movie`, films the
deck with a drawn pointer (the OS pointer is not in a movie): `fit` fits a Graevor medium's weapon back from the
hold and takes it off again through the refit view's own drop handlers, `swap` drops another weapon from the hold
on it (its cards out to the hold, the new ones in), `deck` points at the refit view's stack and
clicks it, `yard` does the same on the shipyard's picked medium. It touches only what main has as well (the
handlers, the stack, a node named DeckPopup if one opened), so the same file copied onto main films the game before
the change. `measure=1`, without the movie writer, prints the window's render times at rest and while cards fly
(Dec 16, four other builders running, with the red fan: CPU 0.63 ms at rest, 1.03 ms fitting, 0.88 ms taking off;
GPU 0.23 to 0.31 ms; the take-off now draws as many cards as a fit).
The fly's own step is timed headless by cutawaytest (tens of microseconds a frame). `dross=N` lodges N malfunctions
first, a deck long enough for the popup to scroll.
