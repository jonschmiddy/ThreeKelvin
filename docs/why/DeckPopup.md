The reasoning behind `tkg/scripts/ui/DeckPopup.gd` and the deck's stack (`tkg/scripts/ui/DeckStack.gd`); each
heading is referenced from the code by a `Why:` line.

## The deck popup

Jon, Dec 16, watching the deck-fly mocks: "When you click the deck... it just fans the cards and you can't scrub
through them. Can we open a popup instead?" Until then pointing at the deck's stack laid the whole deck over the
screen at the hand's size (`DeckStrip`, gone): thirteen cards across the refit view's picture stood 43 px apart,
so each showed its left side and name and nothing more, and it went the moment the pointer left the stack. He
chose the popup on both screens with a stack: your ship's refit view (`CutawayView`) and the shipyard's ship info
(`YardInfo`, by LAUNCH).

It is the game's in-run popup: the dim over the screen (`Widgets.prompt`, `NoteCard.DIM` at 0.8) that eats the
pointer and closes the popup on a click, the panel case of the station's SYSTEM REPAIR picker
(`Widgets.panel_with`), a heading and a count over a rule, and CLOSE at the right as the fight's DRAW PILE listing
has it. Esc closes it and nothing under it (`_input` takes the key before the refit view's own Esc, which would
shut the view, and before Main's, which opens the menu).

The cards stand seven across at the hand's size, as the fight's pile listing lays them (`SectorScreen.PILE_COLS`),
in the order the deck is built: each fitted part's cards together, in fitting order, the malfunctions last. The
popup is as tall as its rows up to its host's height less 12 px top and bottom; a longer deck scrolls (the wheel,
or the bar). A card pointed at rises with its readout beside it, the CARDS page's lift (`CardLift`, moved out of
`CardGalleryScreen` so both draw one thing), so the words on a card and what its keywords mean can be read one card
at a time by moving along the rows: the scrubbing Jon asked for. Scrolling puts a risen card back.

## The stack

Pointing at the stack no longer spreads anything. The top back's outline turns the hand's mint (`UITheme.MARK`,
the colour a card you point at in the hand wears), the pointer becomes the hand, and the tooltip says what a click
does ("DECK / Click to look through every card."), as the fight's draw pile says "click to look". A left click
plays the game's click and opens the popup; the stack takes the click, or the shipyard would hear a click on nothing
and let the picked ship go (`ChassisSelect._gui_input`).
