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
three). Coming out, 0.18, 0.46 and 0.70 s became 0.27, 0.7 and 1.05 s. A swap (a part fitted onto a mount that held
one) plays the leaving cards first and the new ones 0.45 s after (the mock's 0.3): 1.65 s for three cards in.
`DeckFly.length` gives the number for any count.

The cards are real `CardView`s at the hand's size (112x160), lit mint (`UITheme.MARK`) going in and red
(`UITheme.BAD`) coming out; a card shrinking into the stack turns over into the stack's own back, in the hull's
manufacturer's colours, and the stack flashes as they land. The count line ticks as they land or leave, so the
number and the cards agree.

When it plays: `CutawayView._deck_moved` compares the parts aboard each time the view settles (`_refresh`), never
while a part is in the hand, so lifting a part and putting it back plays nothing. The first settle after the view
opens only remembers what is aboard. The overlay ignores the pointer and a new fit finishes the last play at once,
so nothing ever waits on it.

## Taking off

Jon on the first films (Dec 16): "Fitting a part looks good, taking a part off looks bad. Deck popup is GREAT." Two
ideas were filmed against the red fan the part's cards used to make over the hold: fitting played backwards (the
cards out of the stack, fanned over the part in the hold, shrunk into it) and quiet. He picked quiet, and said no to
making the stack's height follow the deck's size, so the three backs stay and the stack only dips.

So no card flies when a part comes off. The stack's top backs sink toward the bottom one, a px a card and at most 4
(`DeckStack.sink`; 2 px a card flattened two cards' stack into one back), "-N CARDS" rises right of the deck lines,
level with "N CARDS", in the game's pop text (`CombatFx.pop`, the cold colour), the line ticks down a card at a
time, and the stack settles back by `OUT_END` (1.05 s). Centred on the stack, the words ran off the panel over the
stats; just after "N CARDS" they rose into MOUNTS.

Then: "When adding a part have + X CARDS too." A fit keeps its fan and sweep and says "+N CARDS" in the same place
in the gain colour as its first card lands. It is said on the play's own clock (`_say_at`), not queued with a delay
when the play starts: in a swap the "-N CARDS" is gone 1.05 s in and the "+N CARDS" comes at 1.65 s, and a queued
pop would have been stacked above the first one as if both were on screen.

## The films

`-- sheet=DeckFlyFilm what=fit|deck|yard`, windowed through `render.sh --fixed-fps 30 --write-movie`, films the
deck with a drawn pointer (the OS pointer is not in a movie): `fit` fits a Graevor medium's weapon back from the
hold and takes it off again through the refit view's own drop handlers, `deck` points at the refit view's stack and
clicks it, `yard` does the same on the shipyard's picked medium. It touches only what main has as well (the
handlers, the stack, a node named DeckPopup if one opened), so the same file copied onto main films the game before
the change. `measure=1`, without the movie writer, prints the window's render times at rest and while cards fly
(Dec 16, four other builders running: CPU 0.63 ms at rest, 1.03 ms fitting, 0.88 ms taking off; GPU 0.23 to 0.31 ms).
The fly's own step is timed headless by cutawaytest (tens of microseconds a frame). `dross=N` lodges N malfunctions
first, a deck long enough for the popup to scroll.
