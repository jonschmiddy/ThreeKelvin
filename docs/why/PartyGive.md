The reasoning behind `tkg/scripts/systems/PartyGive.gd`; each heading is referenced from the code by a `Why:` line.

## Ship side

Co-op trading (Jon, Dec 1, before the alpha): on the PARTY screen you drag a part from
your hold (a scrap tote among them, since Dec 2), or your CREDITS figure, onto a partner's
ship, and it is theirs.
Same system only, never in a fight.

Every machine owns its own `Run`, so a give touches two runs on two machines and the
host stands between them. `NetSession` carries the messages and checks the rules it
can see (who is on the roster, where each ship is, who is in a fight). This class is
the part that touches the ship: what may leave it, what goes back on a refusal, and
what a give that lands does.

It is an object and not a set of statics so `-- nettest` can hand each of its sessions
a purse of its own: the test runs four sessions in one process, and they share one
`Run`, so a give from one to another would be a give to itself.

## Escrow

The giver takes the thing off its ship the moment it lets go, and saves. The thing then
lives only in `_out` until the host answers. A yes forgets it; a refusal puts it back
where it was (or in the first gap, or on the pad if the hold filled meanwhile) and
saves again.

Taking it off first is what makes a crash safe in the direction that matters. If the
giver's game dies with a give in flight, the save on disk no longer holds the thing, so
reloading cannot give it twice. The other order (keep it until the host says yes) puts
the thing in the giver's save while the receiver may already have it: a dupe for anyone
who kills the game at the right moment.

## Held cells

The receiver says yes or no when the host offers it a give, and only takes it when the
host says the give is final. Between the two it holds the cells the part will need, so
two partners giving it parts in the same moment cannot both be told yes for the last
gap in the hold. The room check counts `Run.cargo` plus everything held.

If the hold changed between the yes and the final (the player moved something in the
same few milliseconds), the part goes to the first gap, then to the pad: the repo's
overflow, which LOCAL and the station show and the save keeps. Never the floor of the
system: a dropped item there is numbered into the party's shared claims, and a give is
not something a partner should be able to pick up.

## Link loss

A give is sent, offered and answered in four messages, and a link can die between any
two of them. No order of messages makes both machines certain (the two generals). So
every case the host sees is exact, and the one it cannot see is biased toward losing a
give rather than making two of it:

- The receiver leaves before it answers: the host tells the giver GONE and the giver
  takes it back. The receiver had only held cells, never the thing.
- The giver leaves after sending: the host finishes the give to the receiver. The
  giver's run already let it go.
- The host leaves, or this machine's link drops, with a give unanswered: the giver
  counts it as given (`forget_out`), the receiver lets go of what it held (`let_go_all`).
  If the host had already said final to the receiver and that message was lost, the
  give is lost. Never duplicated.

Biased this way so nobody can pull a cable to keep a thing and give it too.

## Scrap totes

Jon, Dec 2: scrap is no purse but totes in the hold, a small one of one cell holding up to
10 and a big one of 2 x 2 up to 50 (`ScrapPile`, save VERSION 48), with no total on the HUD.
So the PARTY screen's SCRAP figure and its 10 / 50 / ALL picker went (CREDITS keeps its
own), and a tote is given exactly as a part is: carried from your hold onto their ship,
off your ship the moment you let go, a part give on the wire whose row is the tote's own
save row (PROTOCOL 24: `kind` "scrap", `amount`, `big`, held by the host to 1..10 or
1..50).

The receiver takes a tote the way scrap is stored there (`Run.store_scrap`): when the
piles already aboard have room for all of it, it pours into them and needs no cell;
otherwise it goes into the hold whole, in a gap its size, and with no gap it is HOLD FULL
and their ship flashes, as for a part. The room promised to the piles is held like a
part's cells (`_held_merges`), so two totes in flight cannot both be poured into the last
of it. If the piles filled in the moment between the yes and the final, `store_scrap`
does what it always does with scrap it cannot pour: new totes, then this system's SECTOR
LOOT, never lost.
