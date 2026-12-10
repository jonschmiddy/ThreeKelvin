The reasoning behind `tkg/scripts/ui/ChromeSlide.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Chrome slide

Above `static var live: Array = []`:

```text
THE CHROME SLIDES OFF LOCAL AND BACK (Jon, Oct 13: "when you move from
sector to local or starchart to local... the tooltip bar moves up and the
side bar slides to the right as the local image expands. the opposite
happens when you move from local to sector or local to starchart").

A piece of a screen's chrome as one solid thing: the toolbar's band, or the
side bar's column (the gap beside the picture's frame and the panel), at
`rest` where it stands and `off` away from there when it is gone -- up for
the band, right for the column. Into LOCAL it is the picture of the chrome
being left (`tex`, the held frame), sliding off as LOCAL's camera lands;
out of LOCAL it is the arriving screen's chrome, empty -- its ground and its
panel's plate (`plate`) -- sliding on as LOCAL's camera leaves, its contents
decoding in once it has landed (`SideSwap`). LOCAL is never scaled: it is
drawn whole underneath and the chrome uncovers or covers it, so its pixels
stay its own.

Moved in whole pixels and never drawn outside the screens' area (`clip`).
Takes the clicks on it until it has gone (`_has_point`): what is under it
is about to be, or has just stopped being, somewhere else.
```

## Carried chrome

Above `var carry: Control = null`, `func carry_off(c: Control) -> void:` and `ZoomLadder._chrome_off`:

```text
INTO LOCAL THE CHROME IS ITSELF, NOT A PICTURE OF IT (Jon, Dec 10, playing
main: "when the top panel dissapears when going from the STARCHART to LOCAL
it kinda glitches? Like it keeps the previous background image as it goes
up?").

The dive from the chart into LOCAL (every JUMP, since a departure is never
the calm move: `Router.begin_jump` sets `_post_depart`, `calm_hop` says no)
cut its pieces out of a capture of the whole window. The toolbar's piece ran
the screens' full width from their top to the side bar's, so it held the
chart's sky round the plate and behind its glass (the plates are
`NavField.PLATE_A`, 0.8), and carried that sky up over the dip to black and
over LOCAL coming up. It only showed where the galaxy was bright under the
bar, which is why it came and went. The calm move had no such fault: it
slides the panels themselves (`PanelSlide`).

Now the dive (and the old non-calm move) take the screen's own toolbar plate,
side bar and, in the dive, its KEY band off the screen into the pieces
(`carry_off`) and slide them: their glass is over whatever is live behind them,
the black then LOCAL. A stand-in of the same size is left where each stood, so
the screen going lays out nothing again (the chart would rebuild its field for a
new size). They are inert from there: no input, no process, and anything outside
connected into them (the signal bus) disconnected, as the screen they read is
freed at the swap; they are freed with their piece. The held picture's holes
(`side`, `side2`) are now exactly where the two stood.
```
