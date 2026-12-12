The reasoning behind `tkg/scripts/net/NetSession.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Session design

Above `const PROTOCOL: int = 20`:

```text
The party: who is in it, whether their builds agree, and what galaxy they
are about to share. Autoloaded as `Net`.

This is the session layer and nothing else. It does not move a ship, resolve
a card or own a run. That separation is on purpose and it is what makes the
thing testable before any of the co-op design in `docs/coop-design.md` exists:
the questions "can four machines find each other, agree, and start together"
and "what happens once they have" are independent, and the first one is the
one that is hard to change later.

Three rules hold the design up.

**The host is the authority.** There is no vote and no merge. The host's
roster is the roster, the host's seed is the seed. `Combat` is already a
plain RefCounted with no UI dependency and `HeadlessSim` already plays whole
runs headless, so the machine that decides is a machine that can already run
the game with nothing drawn — the expensive precondition for authority is
paid for.

**The handshake refuses before it connects.** A party whose builds disagree
does not fail at connect time; it fails forty minutes in, at the one node
where one player's build rolled a module the others do not have. So the
protocol number and a fingerprint of the content tables are checked in the
first message, and a mismatch is refused by name.

**Nothing here knows the transport.** See NetTransport. The code is the
seam.

What is NOT here yet, and is deliberately not here: any gameplay RPC. The
galaxy seed goes across and the dive starts; from that moment the two
machines are running the same generator over the same seed and nothing is
being kept in step. That is not a shipping model — it is the smallest thing
that proves the layer works, and it is the reason RNG determinism is listed
as a prerequisite rather than a nicety.
```

## Protocol versions

Above `const PROTOCOL: int = 19`:

```text
Bumped on any change to the messages below, or to the meaning of the fields
in them. Two builds with different numbers refuse each other immediately.
This is cheap to raise and very expensive to have forgotten.

2: a roster slot carries `build` — the ship that player is flying, as
   `ShipBuild.to_wire()`. A version 1 host would send slots without it and
   every partner would be drawn as an empty hull.
3: a roster slot also carries `at` — which system that player is in — and
   the host holds `claims`, the systems the party has consumed. A version 2
   host answers neither, so every wreck would be strippable four times.
4: a claim names an OPTION within a system rather than the whole system, and
   records WHO took it. A version 3 host would answer a request for one
   option by consuming the entire node.
5: fights are shared. The host owns the enemy — hull, block, brace and
   intent — and decides who it swings at. A version 4 host answers none of
   the fight messages, so two ships in one system would fight two private
   copies of the same frigate and both be paid for killing it.
6: a kill pays ONE bag rather than paying every ship privately, and the
   fight carries how many hands were in it when the last hull came apart.
   A version 5 partner would roll a bag of the wrong size and reach for
   parts nobody else believes are there. The roster's `build` also carries
   the hull's GRADE now, without which every partner is drawn as a C-class.
7: the hellbender. The host counts the party's jumps and owns the roamer's
   position, pushed whole through `_push_hellbender_to`. A fight can now open
   against an enemy already hurt (`cur` on `_open_fight_at_host`), and a
   fight can end because the enemy LEFT (`broke` on the fight wire, kind
   ESCAPE on an intent). A version 6 partner has no hellbender on its chart,
   would fight it at full health, and would sit in a broken-off fight
   waiting for a turn that is never coming.
8: a build names its manufacturer as `manufacturer` rather than `maker`,
   for the hull and for every part on it. A version 7 partner sends a key
   nothing reads, so `from_wire` falls to its `&""` default and the ship
   arrives as an unbranded frame with every part stripped of its
   manufacturer — and therefore of its set count.

   IT ARRIVES THAT WAY SILENTLY, which is why this entry is worth more
   than the rename that caused it. The keys moved in the vocabulary pass
   and this number did not, so the handshake matched. So did
   `content_fingerprint`, which hashes module ids, enemy ids, hull
   manufacturer/weight pairs and affix names — the TABLES, not the wire —
   and the rename touched none of them. Both doors opened on a protocol
   break. The `&""` defaults exist so a malformed build cannot take the
   sector screen down; here they turned a loud failure into a quiet wrong
   one, which is the trade they make and the reason the number matters.
9: the hello carries the BUILD (`BuildInfo.stamp()`: version and commit, or
   "dev" from source), and two exported builds that differ refuse each other
   by name -- "Your friend is on build X; you're on Y." A code-only change
   between two builds (combat, flight, UI) left the protocol and the content
   tables alone, so they connected silently and disagreed later. A version 8
   partner sends a hello one argument short, which this one cannot read.
10: the dive carries the HOST'S UNLOCKS (`_begin_dive`'s second argument,
   `dive_unlocked`). What a wreck, a shelf or a derelict can hold is drawn
   from the manufacturers the run has unlocked (`LootGen.can_appear`), and a
   party's world is one world, so every machine rolls it from the host's
   list. A version 9 partner receives a dive one argument long and would
   roll from its own profile instead: two ships at one derelict opening two
   different hulls, with nothing on either screen saying why.
11: fights opened by an option or an arrival are SHARED (Router.start_ambush),
   and a ship says where it is INSIDE its system (`report_spot`, pushed as
   `_spot_to`), so the SECTOR map draws partners flying round it. A version
   10 partner opens its option fights privately -- a JOIN that can never
   find them -- and sends no spot, so it is never drawn on the map.
12: a guest tells the host the galaxy it built (`_galaxy_at_host`), and a
   galaxy that differs from the host's is said on every screen
   (`_galaxy_differs`). A version 11 partner sends neither.
13: TWO SUNS (ruling 20). A system can have a second star, and a ship can be
   in a close orbit of it: a spot's `body` may be `SystemLayout.STAR_B`
   (-4), sent the way -1 is, since both stars hold still. `galaxy_print`
   hashes each system's `twin`, so two builds that disagree about which
   systems have two suns say their galaxies differ. A version 12 partner
   reads a -4 spot as nowhere and draws the ship at the edge, and lays every
   twin system out round one star.
14: THE PAIR TURNS (ruling 23, Jon, Nov 1: "Orbiting pair"). A binary's suns
   go round their balance point on each system's map clock, so a spot says
   the sender's map clock (`t`), and a spot in either star's close orbit, or
   settled round one sun, goes as the offset from that sun (`host`, the
   settle's `ShipFlight.f.cen_id`), as a world's always has; a ship round
   both suns, or flying, goes as the plane point it is. A system's map clock
   is the party's: a map or LOCAL opening it takes the farthest on a partner
   has said, run on since while that partner's map runs (`held` says it does
   not), `adopt_clock`. A version 13 partner sends a spot three numbers
   short, which this one cannot read, and would draw a ship at star B where B
   stood on another machine's clock.
15: HALF THE STATIONS, SPACED (Jon, Nov 3, S3: `MapGen._place_stations`).
   A version 14 partner builds twice the stations from the same seed, two
   of them often a jump apart, so its galaxy is not this one. `galaxy_print`
   hashes each system's type, so the dive would say so anyway; the version
   says it at the door.
16: ONE CUSTODIAN FOR THE GALAXY (Jon, Nov 4: "The custodian strength and
   icon should be the same for everyone in the galaxy, even if they join
   late."). It grows on the most jumps any ship in the dive has made. A
   presence says the sender's jumps (`_my_jumps`), the host keeps the highest
   (`galaxy_jumps`) and pushes it whole (`_push_growth_to`), at the door too,
   and a fight says the count its hull was grown at (`SharedFight.grown`),
   which the host raises to the galaxy's, mid-fight too (`_regrow`). A
   version 15 partner sends a presence one number short and grows the
   Custodian on its own jumps.
17: FAST TRANSFERS AND FASTER WORLDS (Jon, Nov 4-5). The worlds turn
   `SystemLayout.WORLD_PACE` times faster, so a version 16 partner's worlds
   stand somewhere else at the same clock. A flight lasts about 3 s and bends
   round the stars, and the spots (one every SPOT_EVERY_MS, eased) cut its
   chord, so the flier says the whole flight once, reliably, as it starts
   (`report_flight`: its path from the ride round to its departure to its
   spin-down onto the ring after, burns, place left and place to, on its own
   map clock), and a cancel if it lets go of it; every partner draws the ship
   on that path (`flight_of`), each end moved with its place to this
   machine's clock and held where the sender's clock holds
   (`SystemMapScreen.partner_points`, `sender_clock`); a ship joining while
   one flies is told it (`_tell_flight`).
18: JOINING A FIGHT LATE, AND THE PARTY'S SIZE (Jon, Nov 5). A ship that
   joins a fight after its first turn is STUNNED until that turn's enemy
   turn is over (`SharedFight.stunned`, `"stun"` on a fight's push): no
   hand, counted as ended, and it can be shot. Nothing grows when a ship
   walks in; every fight is built for the players in the game
   (`party_count`, `PartyScale`), and says the count it was built for
   (`SharedFight.party`, `"party"`). An ask says the asker's count, which
   the host scales to its own, and whether it only joins (`join_only`): a
   join that lands after the kill opens nothing and is told so
   (`_no_fight_to`). A version 16 partner would read no stun, deal itself a
   hand and wait on a turn that has moved on, and grow every fight it walked
   into.
   A version 17 partner (fast transfers, no stun) is turned away too.
19: the dive carries the host's ASCENSION level (`_begin_dive`'s third
   argument, `dive_ascension`), which decides whether the run has a
   Hellbender at all (`RunState.HELLBENDER_ASCENSION`, Jon, Nov 8). A
   version 18 partner would call `_begin_dive` one argument short and roll
   a run at level 0 beside a host whose chart carries the rival.
20: a presence carries `docked`, so partners at a station take a docked ship
   off LOCAL and show it dock and undock (docs/why/SectorScreen.md#partners).
   A 19 build sends none, and its docked ship would stand out on LOCAL.
21: GIVES BETWEEN SHIPS (Jon, Dec 1: co-op trading, before the alpha). Five
   new messages: `_give_at_host`, `_give_offer_to`, `_give_answer_at_host`,
   `_give_final_to` and `_give_done_to`, and `Sig.party_give_done`. A 20
   build answers none of them, so a give to it would sit in the giver's
   escrow until the party broke up, and count as given then.
22: A PRESENCE CARRIES A KIT (Jon, Dec 2, the PARTY cards "1A + HOLD"): fuel,
   tank, credits and the hold's shape, as `PartyKit.local()` packs it, a fifth
   argument to `_report_presence_at_host`. A 21 build sends a presence one
   argument short and its card would show no fuel, credits or hold.
23: SEVEN PLAYERS, NOT EIGHT (Jon, Dec 2: six partners, one PARTY panel each;
   `NetTransport.MAX_PLAYERS`). No message changed, but the meaning of a count
   did: a fight's `party` and `paid` are clamped to the cap on read, so an
   eight-seat build's fight of eight reads as seven here and its hull and pay
   disagree. Bumped so the two builds refuse each other at the door.
24: SCRAP IS A TOTE, NOT A PURSE (Jon, Dec 2; save VERSION 48): there is no
   scrap give by amount any more (`PartyGive.Kind.SCRAP` is gone), and a part
   give may carry a scrap tote's row (`kind` "scrap", `amount`, `big`). A 23
   build would send the old scrap give, which this one refuses, and would
   refuse a tote, which this one sends.
25: THE TOW (Jon, Dec 2: a lost ship in co-op is a DISABLED wreck a partner
   can tow to a station). Six new messages: `_hitch_at_host`,
   `_unhitch_at_host`, `_push_tows_to`, `_tow_moved_to`, `_tow_repaired_to`
   and `_party_lost_to`. A 24 build answers none of them: its wreck would
   never move or be repaired, and its last ship flying would never end the
   run for the wrecks.
26: ALL SEVEN MANUFACTURERS RENAMED (Jon, Dec 9 to 12: korvan, solari,
   probate, redline, cygnet, verity and calyx are graevor, pyrath, orvaken,
   rasken, heskard, elitaris and vitrene). No message changed, but the ids
   in them did: a hull's and a part's manufacturer, the dive's unlocks,
   every material named for a manufacturer. A 25 build would draw a
   partner as Graevor's hull and drop its parts. One raise for the whole
   rename.
```

## Take timeout

Above `const TAKE_TIMEOUT: float = 3.0`:

```text
How long a contested option waits for the host to say who got it.

Generous. A relay round trip is well under 200 ms and this only runs when a
player has clicked something, so the cost of being patient is nothing and the
cost of giving up early is a wreck the player watched themselves reach first.
If the host really is gone the session fails on its own and this refuses,
which is the right way round: refusing costs one wreck, assuming costs the
party's whole economy.
```

## Lead ship jumps

Above `var galaxy_jumps: int = 0`:

```text
THE LEAD SHIP'S JUMPS: the most jumps any ship in this dive has made, which
never goes down (PROTOCOL 16). The Custodian grows on it, for everyone
(`RunState.custodian_jumps`). The host's is the authority, folded from every
presence's jumps (`_fold_growth`); a guest's is the host's last push. A max,
so reports arriving in any order, or twice, give the same answer, and a ship
behind the lead, a late joiner or a rejoiner at jump 0 adds nothing. Here
rather than only on `Run` so `-- nettest`, whose peers share one Run, can
see each machine's copy. 0 until the dive; cleared with the session, while
`Run.party_jumps` keeps the figure for a ship that flies on alone.
```

Above `@rpc("authority", "call_remote", "reliable")`:

```text
THE LEAD SHIP'S JUMPS, from the host, whole (PROTOCOL 16). Adopted only in a
dive and never lower, so a push overtaken by this ship's own jump changes
nothing. `quiet` is the door's (`_hello`): the joiner counts the eye it is
shown as already seen, as a loaded save does, so its first screen has no
arrival for jumps it never saw. The session's copy always takes it; the run
only on the dive's galaxy (`_on_dive_galaxy`), so a pilot who died and
pressed NEW RUN keeps the old dive's count off the new galaxy. A run started
on the dive's seed after the push takes it in `_on_run_started`.
```

Above `func _regrow(f: SharedFight) -> bool:`:

```text
A fight grown at less than the lead ship's count grows to it now (decision
2: its hull bar rises, damage done stays done; `SharedFight.regrow`). Every
crew machine adopts the numbers and says so in its log (`Combat._adopt`).
True when a hull moved, for the caller to push; a count that grows nothing
(asleep, or past the cap) raises the fight's `grown` and the next push
carries it.
```

## Build cache

Above `var _builds: Dictionary = {}`:

```text
Everyone's ship, resolved from the wire and kept until the wire changes.
Keyed by peer id, holding `[fingerprint, ShipBuild]`.

The fingerprint is what makes this a cache rather than a delay. A roster
arrives as a whole and REPLACES every slot, so four ships are new objects
every time one player vents a point of heat — and a partner's build being a
new object is what a view uses to decide it has to repaint. Repainting a hull
is fifteen thousand pixels of GDScript, three times over, several times a
turn. So the wire is fingerprinted and an unchanged ship comes back as the
same object it was.
```

## Claims

Above `var claims: Dictionary = {}`:

```text
What the party has used up: `{node index: {option id: peer id}}`.
Host-authoritative and pushed whole.

THE MAP IS ONE INSTANCE, NOT FOUR COPIES. This is the line that decides it,
and it is worth being explicit because the seed alone implies the opposite. A
shared seed gives four machines an identical galaxy: the same systems, the
same fights, the same wrecks holding the same modules, because everything a
node holds is drawn from `Rng.derive(tag, node.index)` and therefore depends
on WHERE it is rather than on who asked. What a seed cannot say is whether
somebody has already been there. Without this list four players strip the
same derelict and each keep the Legendary, and `docs/coop-design.md` §3's closed
per-dive economy is paid out four times.

Whole rather than incremental. A dive consumes tens of systems, not
thousands, and a list that is rebuilt from scratch on every push cannot drift
— which an append-only stream of deltas can, the first time one is dropped
or arrives twice.

AN OPTION, NOT A SYSTEM. A system that offers three or four things to do is
not one resource: one ship strips the wreck and another still wants the
fight, so the unit has to be the option. `MapGen.OPTION_WHOLE` is the id for
an encounter that consumes the system entirely, which is every encounter that
exists today — so a node with one thing to do carries exactly one entry.

AND WHO TOOK IT. The peer id is not bookkeeping: arriving at a wreck that
says "Mercer stripped this" is the whole social texture of flying together,
and it is the difference between a system that is empty and a system that
somebody emptied.
```

Above `@rpc("any_peer", "call_remote", "reliable")`:

```text
"I have used this up." Only the host keeps the list.

The message is a NODE INDEX and an OPTION ID and nothing else. What was in
the system does not travel, because it never had to: `Rng.derive(tag,
node.index)` already puts the same modules in the same wreck on every
machine. This says the wreck is empty now, which is the one fact a seed
cannot carry.
```

Above `func claim(index: int, option: int = MapGen.OPTION_WHOLE) -> void:`:

```text
Use something up, without waiting to hear whether you got it.

For the outcomes you cannot lose a race for: the fight you just won, the hail
you were already inside. Nobody else can arrive and take those out from under
you, so the round trip would buy nothing.

Safe to call in the solo game, where it does nothing at all — which is why
every call site could be changed without gaining a branch.
```

Above `func take(index: int, option: int = MapGen.OPTION_WHOLE) -> int:`:

```text
Ask for something only one ship can have, and wait for the answer. Returns
the peer id that owns it — yours if you won.

ASK, DO NOT ASSUME. This is the half `claim()` gets wrong on purpose and this
one has to get right. Two ships reach the same wreck in the same second; both
mark it locally, both roll the loot, and the flag agreeing a moment later
does not take the module back out of the loser's hold. One wreck, two
Legendaries, and `docs/coop-design.md` §3's closed economy paying out twice.

The host already resolves the race correctly by doing nothing clever:
`_apply_claim` ignores an option somebody already owns, so the first message
to arrive wins and every later one is told who did. All the client has to do
is wait to be told, and a click is exactly the kind of moment that can afford
a round trip.

A timeout refuses rather than assuming. See TAKE_TIMEOUT.
```

## Shared fights

Above `var fights: Dictionary = {}`:

```text
The fights the party is in, as `{node index: SharedFight}`.

THE ENEMY IS THE SHARED OBJECT. Nothing about your own ship is in here, and
that is not an omission — see SharedFight's header. A fight has exactly one
thing in it that several players touch at once, and it is the hull they are
all shooting at.

Host-authoritative like `claims`, and pushed one fight at a time rather than
whole: a fight changes several times a turn while claims change a few times
an hour, and four people in three different systems have no use for each
other's enemy bars.

Kept after `over` rather than deleted. A fight ends by the host saying so,
and the message that says so is the same push everything else arrives on —
dropping the entry would leave the last one with nowhere to land. They are
cleared with the rest of the session.
```

Above `func open_fight(index: int, ids: PackedStringArray, hp: PackedInt32Array,`:

```text
Engage at a system, alone or beside whoever is already shooting.

`hp` and `brace` are what the caller's own `Combat._spawn` produced. They are
passed in rather than worked out here so that danger scaling, boss exemption
and the pack split stay in the one function that has always owned them — the
session layer is not going to grow a second opinion about how tough a frigate
is.

Returns the shared fight, or null. NULL IS A NORMAL ANSWER AND MEANS "FIGHT
IT ALONE": it is what the solo game gets, what a party of one gets, and what
a client gets once the party is gone. All three want the same behaviour,
which is the fight the game has always had.

THE ANSWER MAY NOT BE WHAT YOU ASKED FOR. One fight per system, and the host
seats a second asker in the first: a ship that planned Y here can be handed
X, opened a moment earlier by a partner whose push had not reached it yet
(the same-second race). The caller takes it whole (`Combat.begin` builds
the enemy from its ids; `Router.start_combat` says whose fight it is).

NO PRIVATE FIGHT WHILE THE LINK IS UP (Nov 5). This waited TAKE_TIMEOUT and
then said null, though the host might already have seated the ship: its
private copy never sent END TURN or a leave, so the party sat on "WAIT", and
at the core it was a second Custodian it could win the run against. A
reliable message arrives unless the link drops, and a dropped link is
`party_failed`, which ends the wait. Past TAKE_TIMEOUT, `Router` says
"Waiting for the host."
`cur` is the enemy's CURRENT hull, which is `hp` for everything except a
fight that opens against something already hurt — the hellbender carrying a
previous engagement's damage.
`grown` is the count the caller's hull was grown at (`Combat.grown`, -1 for
a fight with nothing in it that grows).
`join_only` (PROTOCOL 18): the ask came from a JOIN door. It opens nothing:
when the fight has ended before the host hears it, the answer is that
ended fight, with this ship not in it, and the caller goes back.
The hull is built for `party_count()` players; the host scales it to its own
count if that differs (`_open_or_join`).
```

Above `func leave_fight(index: int) -> void:`:

```text
You are out of it — dead, fled, or done. Not optional: a crew list holding
somebody who will never press END TURN again is a fight that never takes
another turn.

A guest stops counting itself in its own copy AT ONCE. The host's push that
says so is a round trip away, and a ship that leaves and asks again (SAVE &
EXIT, then CONTINUE) checks this copy first: still listed, it was handed the
fight it left, joined to nothing, grown by nothing (review, Nov 5). The
leave is the host's own (`SharedFight.leave`): out of `ended` too, and a
fight with nobody left in it is over here at once, so the JOIN bar does not
offer an empty fight while the host's push is on its way. A push the host
sent before it heard puts this copy back as it was, until the next.
```

Inside `_open_or_join()`, above `f.join(by)`:

```text
Already somebody's fight. The second ship in is help, not a second
frigate — see SharedFight.join(), which stuns it past turn one. Its
`grown` is ignored, as its hp is: the fight's count is the galaxy's
already, and its hull was built for the game's players as it opened.
Its ids are ignored too: it planned its own enemy, and this is the
answer it takes. A ship already seated asking again is answered all
the same: an ask with no push behind it waits for one.
```

## Spots

Above `var spots: Dictionary = {}`:

```text
Where each ship is INSIDE its system, for the SECTOR map: `{peer id: {at,
body, x, z, ang, t, host, got}}`. The roster's `at` says which system; this
says where in it. A body >= 0 means "in orbit of / alongside that world" and
(x, z) is the offset from the world's centre, because a world's place on its
orbit is each machine's own clock -- an absolute position would put a
partner in orbit of nothing. Body -1 is the star (star A of two suns),
`SystemLayout.STAR_B` (-4) star B, -9 open space. A PAIR'S SUNS TURN
(PROTOCOL 14), so either star's close orbit is the offset from that star,
and so is open space settled round one sun (`host` -1 or STAR_B); open space
round both suns' balance point, which holds still, or flying (`host` -9) is
the plane point itself. One sun stays at the plane's origin at every t, so
there each is the very point it always was (`spot_anchor`,
`SystemMapScreen._report_spot`, `partner_points`). `t` is the sender's map
clock for the system as it said it (-1: none, as an arrival says), `held`
whether that clock had stopped (its map put away or held for a move), `got`
this machine's ticks (ms) when it came (`party_t`). -10: just arrived. An
empty entry: arrived, at the edge.

NOT on the roster. It changes several times a second while a ship flies,
and the roster is whole, reliable and rebuilt on every machine per change;
this is one small unreliable message, relayed by the host, last one wins --
except the one saying a map's clock stopped or started (`held`), which goes
reliably (`_spot_at_host_sure`): it is the last a map put away ever sends.
A partner's row goes when it leaves the party, on every machine
(`_push_roster_to`), not only the host's.
```

Above `func report_spot(at: int, body: int, p: Vector2, ang: float, force: bool = false, mt: float = 0.0, host: int = -9, held: bool = false) -> void:`:

```text
Where this ship is in its system, from the SECTOR map. Throttled here, so
the map can call it every frame: sent when it moved and SPOT_EVERY_MS has
passed, or at once when the system, the body or the sun it is said off
changed, and again every SPOT_BEAT_MS though it did not move (its clock runs
on). `body`, `p` and `host` as in `spots` (`spot_anchor`); `mt` this
machine's map clock for the system as `p` was measured, `held` whether that
clock has stopped there (sent at once, and reliably, when it changes).
```

## Galaxy check

Above `var galaxy_mine: Array = []`:

```text
THE GALAXY EACH MACHINE BUILT, as `[seed, systems, fingerprint]`.

The seed is the only thing about the galaxy that crosses the wire; every
machine builds the rest itself. Two machines that build DIFFERENT galaxies
from one seed -- a sine one bit apart on a Mac and a PC, a table a mod
changed -- agree on every index and disagree on what is at it, and nothing
else in the session can see that: a partner's `at` is a number that means a
different star. So each guest says what it built, the host compares it with
its own, and a mismatch is written to godot.log on both machines and said on
both screens (`PartyNotice`). Written before the Win<->Mac playtest of Oct 23,
when it was the only way to tell this apart from a network bug.
```

## Presence

Inside `_ready()`, above `Sig.ship_changed.connect(_mark_presence)`:

```text
Your ship, whenever it changes, so the party can draw it.

This is the one place the session layer reads run state, and it is worth
being explicit about why it is not a breach of the rule at the top of this
file. It does not move a ship or resolve anything: it forwards a picture.
The roster has carried `hull` since the first version for exactly the same
reason — what somebody is flying is a fact about the PARTY.
```

## Null multiplayer

Above `func is_host() -> bool:`:

```text
Both guarded on `multiplayer` itself: it is null while this node is out of
the tree, which is the frames a quitting game spends tearing its screens
down -- and a screen asking who it is then threw (`-- cojoin`, Oct 22).
```

## Content fingerprint

Above `static func sorted_ids(table: Dictionary) -> PackedStringArray:`:

```text
A table's keys as STRINGS, in alphabetical order. Sorted as Strings, never as
the StringNames they are: an Array of StringNames does not sort by its text,
so its order came out of how each process happened to start, and the same
exported build refused itself (one copy windowed, one headless) and the
editor refused the export ("Your content does not match the host's"). Found
Oct 20 testing two exports through the relay; `nettest` runs one process, so
it holds this order to the text itself.
```

Above `func content_fingerprint() -> int:`:

```text
A number that must match across the party, standing in for "we are playing
the same game". It covers the content tables rather than the build, because
two players on the same commit with different mods is the case that actually
happens, and a version string would call that a match.

Deliberately cheap and deliberately coarse. It cannot tell you WHAT differs,
only that something does — the message it produces sends the player to
compare builds, which is the only useful action anyway.
```

Inside `content_fingerprint()`, above `parts.append(GalaxyGen.table_fingerprint())`:

```text
THE GALAXY TABLE, because two peers whose kinds differ lay out DIFFERENT
MAPS from the same seed -- ring populations and every system's position
read it. They would otherwise agree on the fingerprint, connect, and then
disagree about where the galaxy is. Added in the same commit that added
the fields, which is the rule ENCOUNTER_REBUILD 9 states for this class of
bug. GalaxyGen owns the description; see its `table_fingerprint`.
```

Inside `content_fingerprint()`, above `var opt_ids: PackedStringArray = []`:

```text
AND THE OPTION TABLE, for the same reason and by the same rule. What a
system holds is derived POSITIONALLY off `Rng.derive(&"options", index)`,
so two peers whose pools differ roll different lists at the same node --
and would otherwise agree on the fingerprint, connect, and disagree about
what is in front of them. Ids only: the prose is copy and may be edited
without splitting a party, while adding or gating an option may not.
```

And the material table (Nov 19, materials draft 2): an outcome pays `MaterialTable.roll`
off `Rng.derive(&"material", index)`, picking by position in its source's list, so two
peers with different lists hand different things over at one node. Id, source and tier
per row, for the same reason the options give ids only: a material's name and line are
copy, its place in a list is not.

## Failed join

Inside `_process()`, above `var peer := multiplayer.multiplayer_peer if multiplayer != null else null`:

```text
A peer that has gone away while we were still joining is a failed join,
whatever the engine did or did not emit about it. Watching the status
directly rather than waiting for a signal is what makes a refusal
immediate: the relay answers "the party is full" in milliseconds, and
without this the player sat through the full ten-second handshake timeout
before being told — an instant answer, delivered late, reads as a hang.
```

## Handshake

Above `@rpc("any_peer", "call_remote", "reliable")`:

```text

Host side is `_hello` and nothing else: one message in, a decision, and
either a roster broadcast or a refusal. Everything the host needs to refuse
is in that one message, so a client that is going to be turned away is turned
away before it has been told anything about the party.
```

Above `_member_sender()`:

```text
THE HANDSHAKE IS NOT A DOOR. Godot's peer has no auth step here, so a client
that never sends `_hello`, or that was refused and did not close itself, is
still connected and its messages are still delivered. Every message bound for
the host therefore asks first whether the sender is on the roster, and a
stranger's is dropped quietly. Not done: kicking the stranger. The relay's
`disconnect_peer` does nothing for a peer that is not this one, so that needs
a new relay frame and a protocol bump (review, Nov 8).
```

## Late joiners

Inside `_hello()`, above `if state == State.DIVING and dive_seed != 0:`:

```text
INTO A DIVE ALREADY UNDER WAY. The seed went out once, at LAUNCH, to
whoever was here then -- so a friend who joined after it (or whose game
fell over and who typed the code back in) was accepted, seated, and left
on "The host starts the dive." for good (`-- cojoin late`, Oct 22). Told
now, with everything else a seed cannot say: what the party has used up,
where the hellbender is, and the fights open.
```

## Presence relay

Above `@rpc("any_peer", "call_remote", "reliable")`:

```text
"This is my ship, and this is where it is." Through the host like everything
else, rather than peer to peer.

Client-to-client would be one hop shorter and it is not worth having: the
host is the authority, `_push_roster()` is already the tested path for
telling four machines one fact, and the relay transport routes through the
host anyway. One message shape, one direction, one place it can go wrong.

The ship and the position travel together because they change for the same
reasons and neither is worth a message of its own. A jump moves you and
cools you; a fight damages you and heats you.
`jumps` is the sender's own (`_my_jumps`, PROTOCOL 16), or -1.
```

## Hello handshake

Above `func _on_connected() -> void:`:

```text
Say hello, once, however the news arrives.

ENet makes SceneMultiplayer emit `connected_to_server`. A custom peer may
instead only produce `peer_connected(1)` — the host appearing — depending on
how the engine derives one from the other. Both are wired, and the flag makes
the second one harmless. A handshake that fires twice is a refused duplicate;
a handshake that never fires is a party that never forms, and the transport
it fails on is the one nobody has tested yet.
```

## Transport reasons

Above `func _why(fallback: String) -> String:`:

```text
What the transport says, if it knows something better.

A MultiplayerPeer has nowhere to put a sentence — it can report that a socket
closed and nothing about why — so a relay that politely answers "the party is
full" and then hangs up arrives here as an ordinary disconnect, and the
player is told to check a port that has nothing to do with it. The transport
keeps the real reason; this is the only place that asks for it.
```

## Party map clock

Above `static func spot_anchor(L: SystemLayout, body: int, host: int, t: float) -> Vector2:`:

```text
WHAT A SPOT IS SAID OFF (PROTOCOL 14), on layout L at map time t: the world
for body >= 0; star A or B for either star's close orbit; for open space
(-9), the sun it is settled round (`host` -1 or STAR_B), else nothing (the
plane's origin: a ship round both suns, or flying, is the plane point it
is). The sender takes it off at its own clock (`SystemMapScreen._report_spot`)
and every other machine adds it back at its own (`partner_points`), so a
partner on a sun's orbit is drawn on that sun wherever the pair stands
there. One sun: its star is the origin at every t, so a star's spot is the
point it always was.
```

Above `func party_t(at: int) -> float:`:

```text
THE PARTY'S CLOCK FOR SYSTEM `at` (PROTOCOL 14): the farthest on of the map
clocks its partners there have said, each run on by the time since it came
while the sender's map is up (map time is wall time there, the sender's as
this one's) and not once it said its clock holds (`held`: its map put away,
or held for a move), or -1.0 when none has said one. Run on regardless, a
partner gone to LOCAL or a fight kept a clock that ran on with nobody
watching, and the next map here jumped the pair by the whole time (review
1). An arrival's spot says none (-1). Only a partner in the party and in
that system counts, as `SystemMapScreen.partner_points` draws only those: a
leaver's last row stayed on every guest (only the host erased it) and ran
on there for good (review 2).
```

Above `static func clock_to_open(own: float, party: float, keep_own: bool) -> float:`:

```text
THE CLOCK A MAP OPENS AT (PROTOCOL 14): its own, or the party's when that is
further on -- never back, which would undo what both machines have seen,
and not where its own ship was put away coasting (`keep_own`: a free ship
not settled is put back at the very plane point it was, and the suns moved
on under it). Anything else is put back relative to what it circles (a
place by its offset, a flight left on its way at its end, a settle round a
sun with that sun, `adopt_clock`), so a jump moves it all together. (It
guarded a flight once, but a flight left on its way is never flown again:
the ship is put down where it was going, `SystemMapScreen._restore_ship`.)
```

Above `const CATCH_CUT := 20.0`:

```text
THE CLOCK A MAP HANDED ITS PAIR BY LOCAL OPENS AT (`Router.pair_handed`):
the kept one, the angle LOCAL showed, while the party's is less than
CATCH_CUT on from it, and the map catches up from there
(`SystemMapScreen._catch_up`). Further behind, the party's at once
(`adopt_clock`): LOCAL holds the clock for its whole visit while a
partner's map runs, so the gap is the time spent there, and caught up a
little faster than time it took four times that (40 minutes after 10 in
LOCAL), the pair at another angle on each machine and a partner flying drawn
off it all the while (review 2). One cut at the swap instead.
```

Above `func adopt_clock(at: int) -> float:`:

```text
A MAP OR LOCAL OPENING SYSTEM `at` takes the party's clock (`clock_to_open`):
kept in `Run.map_clock`, so whatever opens next opens on it too. The clock
to open at; its own, alone or offline. A ship parked settled round one sun of
a turning pair goes with that sun to where it stands at the new clock, so the
map (`ShipFlight.restore_free`) and LOCAL (`LocalSky._situate`, which reads
the parked point as it is) put it in one place, on its circle round that sun.
```

Above `static func carry_parked(L: SystemLayout, d: Dictionary, own: float, t: float) -> void:`:

```text
A PARKED FREE SHIP SETTLED ROUND ONE SUN of a turning pair (`d`, a
`ParkedShips.spots` record), its plane point carried with that sun from
where it stood at map time `own` to where it stands at `t`. LOCAL reads the
point as it is; the map put it back on its circle round the sun along the
line to it, so with the clock moved on under it the two disagreed about how
far it was from its sun and which sun lit it (review 1).
AND A SHIP PARKED ON A RING, its point and its motion carried with its
place (a world, or either star's close orbit), so the map puts it back at
the very offset it rode at (`SystemMapScreen._restore_ship`, review 2).
```

## Seat order

Above `func seat() -> int:`:

```text
Which ship in the party this machine is: 0 for the host, then arrival order.

ZERO WHEN FLYING ALONE, and that is what makes it safe to salt a solo run's
streams with — see `Rng.seat`. The order is assigned once by the host and
travels with the slot, so it does not shuffle when somebody reconnects the
way a peer id would.
```

## Enemy turn

Above `func _swing(f: SharedFight) -> void:`:

```text
The enemy turn. The one moment in a shared fight that is not free-running,
because it is the one moment a shared object acts on several private ones.

Each hull swings at ONE ship and the message goes to that ship alone. What
happens next — dodge, block, brace, hull, feedback — is resolved on the
victim's machine against its own `Run`, because those numbers live nowhere
else and no other player has any use for them. Mirroring three partners'
block values across the party would be a lot of wire for something nobody
reads.
```

## Foe block and heal

Above `func _foe_acts(f: SharedFight, i: int) -> void:`:

```text
BLOCK AND HEAL ARE THE ENEMY'S, SO THE HOST KEEPS THEM. `Combat._act_one` adds
them to the victim's own copy only, and the host's next push overwrote that on
every machine, so a "Gain 4 block" or a heal did nothing in a shared fight
(review, Nov 8). The host grants them as the foe swings, from the same scaled
intent list the victim reads (`Combat.scaled_for`, at the node's danger, which
every machine already agrees on), so nothing new crosses the wire.

Last turn's block expires as the foe acts again, as it does solo
(docs/why/Combat.md#block-expiry), so `SharedFight.advance` no longer clears
it: that cleared it in the same call that granted it.
```

## Target weighting

Above `func _who_gets_hit(f: SharedFight) -> int:`:

```text
Who it swings at. Weighted by heat, and heat is already on the wire.

THE FIELD REACHES INSIDE THE FIGHT. `docs/coop-design.md` §6 makes signature the
dial for flying together, but every consequence it lists happens on the map —
ambushes on arrival, a Stealth penalty, the overheat burn. This is the same
rule one level down: the loudest ship in the room is the one being shot at.
It gives the Graevor line a job it can do for the party (soak, run hot, hold
the attention) and it makes venting a thing you do FOR somebody rather than
only to survive your own reactor.

The floor is the point. 0.5 base against a ceiling of 0.5 + 1.7 means a
redlining ship draws roughly four times the fire of a cold one and a cold one
is still never safe — a target rule with a zero in it is a party that solves
the fight by electing a victim.
A STUNNED SHIP IS IN THE POOL (Jon, Nov 5: "Can a stunned ship be shot?
Yes."): it is in the crew, so it is weighted by heat like anyone, and it has
no block or brace yet.
```

## Party count

Above `func party_count() -> int:`:

```text
THE PLAYERS IN THIS GAME, for the enemy's hull and the pay (`PartyScale`,
Jon, Nov 5; PROTOCOL 18): the host's roster as it stands, pushed whole to
everyone, so every machine counts the same ships. 1 alone, outside a dive,
on a NEW RUN's galaxy, and once the party is gone. A pilot who died is not
counted (its build says `dead`), nor one whose last presence in the dive
said no jumps here (`away`: a NEW RUN's galaxy, or a late joiner not yet
in this one): the ship left flying alone meets one ship's hulls, not the
party's (review, Nov 5).
```

## Partner flights

Above `var flights: Dictionary = {}`:

```text
EACH PARTNER'S FLIGHT UNDER WAY (PROTOCOL 17): peer id -> {at, from, to, t0
(its first point, on the sender's map clock), dt (s between points), pts
(PackedVector2Array, plane), burns (PackedByteArray), said (the sender's clock
as it said it), got (this machine's msec as it came), host (the sun the
place left goes round, for an orbit round one sun of a pair: -9 none),
dep_s and arr_s (s from t0 to its departure and its arrival: the ride before
and the spin-down after are its places')}. Dropped with the partner's spots.
```

## Flight point

Above `static func flight_point(fl: Dictionary, L: SystemLayout, t: float, now_ms: int, sp: Dictionary = {}) -> Array:`:

```text
WHERE A PARTNER'S FLIGHT HAS IT NOW (PROTOCOL 17), on layout L at this
machine's map clock `t`: its path at the sender's clock now (`sender_clock`,
its spot `sp`), each end moved with its place to this clock (the place left,
round its sun `host`, as it rides round to its departure; the place gone to
from its arrival and its spin-down onto the ring; blended by smoothstep
along the flight between), so a flight said from a clock seconds apart
still leaves from its world here and lands on its target. [point, screen
angle, burning], or [] when it is not flying now.
```

## Sender clock

Above `static func sender_clock(fl: Dictionary, sp: Dictionary, now_ms: int) -> float:`:

```text
THE SENDER'S MAP CLOCK NOW for flight fl (as this machine's msec now_ms),
its spot `sp` beside it: run on from when the flight was said; held where a
spot said since that its clock holds (a zoom move, LOCAL); and by the spot's
own clock where that is a quarter second or more off the flight's (its
clock held and let go since), so the partner is not flown on by the wall
clock while the sender's ship stands still, and snapped back after (the
code review, Nov 5).
```

## Report flight

Above `func report_flight(at: int, key: int, from: int, to: int, t0: float, dt: float, pts: PackedVector2Array, burns: PackedByteArray, said: float, shape := PackedFloat64Array()) -> void:`:

```text
A FLIGHT LEAVING (PROTOCOL 17), said once as it starts to fly, reliably: its
path decimated to `dt` apart (about 60 points a second), its burns, where it
left from and goes to, and its first point's time on this machine's map
clock `t0` and the clock as it is said `said`. `to` -9 lets go of the last
one said (W off it). Throttled by the plan (`key`): the same flight is said
once.
(`shape` [host, dep_s, arr_s]: the sun the place left goes round, -9 none;
the seconds from t0 to its departure and to its arrival. It is said from the
ride round to its departure on, and its spin-down onto the ring after: a
twin's 17.6 px ring at pace 8 goes 2.4 rad between two spots, and the
partner drawn by them cut across it, the code review, Nov 5)
```

## Claim caps

Above `const CLAIMS_PER_NODE`, `var _claims_held` and the check in `_apply_claim` (Nov 14):

```text
The claims table is pushed whole, so its size is every guest's cost on every
push. Three rules keep that cost what a real dive makes it. None changes
what a ship in play sees.

ONE SYSTEM holds at most CLAIMS_PER_NODE claims: sixteen containers full to
`MapGen.JETSAM_STRIDE` (64, the most ids one container can number), 1,024.
What a system really holds is far less. Its own things are a few: the
system itself (`RunState.take_whole`), a shelf of at most eight parts and
the hull on the rack (`StationScreen._stock_up`, `SHOP_COLS`), four rolled
sites and the odd reading or quest (`OptionTable.TIER_PLAN`). The rest is
wrecks. A wreck holds 25 things at most in a party of eight
(`Combat.roll_wreck`: a purse, and 1.3 parts x 2 in lawless space x
`PartyScale.loot(8)` = 21 parts, or 24 exotic for fauna, or 24 parts for the
Hellbender), and a fight leaves four (`FIGHT_FOES_MAX`). So one fight
stripped bare by a full party is 100 claims, and the cap is ten of those at
one system. It was 2,048.

THE WHOLE TABLE holds at most CLAIMS_MAX, 16,384: sixteen systems at their
cap. A galaxy is about 290 systems at ordinary density (`MapGen.ring_count`;
the one `-- nettest` builds has 344). A full party that finished every one
of them, resolved every site, bought out every shelf and filled its holds
from wrecks at every stop would make about 7,500 claims (an estimate: 344
systems, six sites each, eight ships taking some 600 things apiece), so the
cap is about twice a galaxy stripped bare. Before, the table had no cap of
its own.

A claim over either cap is dropped where it arrives: not kept, and no push
sent for it. The ship that asked hears nothing and `take()` refuses after
TAKE_TIMEOUT, which is what a lost race already does.

ONE PUSH A FRAME. `_apply_claim` marks the table dirty and `_process` sends
it once, however many claims the frame brought. A guest's `take()` polls
every frame for three seconds, so an answer one frame later costs nothing.
`_hello` still sends a joiner the table directly.

`-- nettest` holds each number to the code it was derived from, so a change
to the loot tables or the party's size that outgrows a cap fails there.

Still true: the push is one message, and the relay link carries messages up
to `RelayPeer.BUFFER_BYTES` (64 KB), about 3,900 claims. A table past that
does not reach a relay guest. Sending the table in parts would change what
is on the wire, so it waits for the next protocol number.
```

## Kept builds

Above `kept_build` and its call in `_apply_presence` (Nov 14):

```text
The host kept the build a presence said exactly as it came and sent it on
to everyone with every roster push. Every machine already reads a build
through `ShipBuild.from_wire`, which takes what a ship is drawn from and
ignores the rest; the rest still travelled. Now the host reads it the same
way first and keeps `to_wire()` of the result, so what is stored and sent
on is only what would have been drawn anyway.

For a real ship the kept build is the build said, field for field
(`-- nettest`: "a real ship's build is kept as it was said"). Nothing reads
the roster's build except `build_of`, which calls `from_wire`, so every
reader sees the ship it saw before.

What is cut:
  - `pilot` to NAME_MAX. It is not shown as text; it seeds the hull's wear
    (`ShipView`), so it is cut, not cleaned, and a real name seeds what it
    did. The lobby's name field holds 14 characters.
  - a part that is not shaped like `ShipBuild.part_entry` writes one: a
    field no part has, a field of the wrong kind, or text over WORD_MAX
    (48; the catalogue's longest part id or manufacturer is 12, and
    `-- nettest` fails when one passes 24). A part past
    `ShipBuild.MAX_PARTS` was already dropped by every reader.
  - the whole presence, when the build has a field no build has or one of
    the wrong kind (hull points that are not a number). The roster keeps
    the last good build and the ship's place does not move.

`_like` compares against a build and a part made by the sending code itself
(`ShipBuild.new().to_wire()`, `ShipBuild.part_entry`), so this file names no
wire key and cannot drift from the format.

An empty build stays empty: a slot exists before its ship does.
```

## Flight checks

Above `const FLIGHT_POINTS_MAX`, `_flight_ok` and the guard in `flight_point` (Nov 14):

```text
A flight a ship says is kept by the host, sent on to everyone, and drawn
every frame from its numbers (`flight_point`). So the host keeps one only
if it can be drawn:
  - its system is a place (`_is_place`);
  - its start, its step and the clock it was said at are numbers, and the
    step is more than nothing;
  - its `shape` is at most the three numbers a ship sends (host, dep_s,
    arr_s), each a number;
  - every point is a number;
  - it has no more points or burns than FLIGHT_POINTS_MAX.
A flight that fails is ignored: the ship is drawn by its spots, as it is
for a peer that says no flight. A flight let go of (`to` -9) keeps nothing
and reads none of these, so only its size is checked; a real one says a
step of 0.

FLIGHT_POINTS_MAX is 14,400: four minutes at the 60 points a second a
flight is said at (`SystemMapScreen.FLIGHT_SAY_DT`). The longest flight
the planner makes arrives within `FlightSolve.T_CAP_WIDE` (40 s) of now,
after a ride of at most `LEAD_MAX` (4.4 s) or a hold of `KEEP_HOLD` (1 s),
and is said with its tail (`ShipFlight.TAIL_S`, 1 s): 46.4 s, 2,785
points. The cap is five times that. It was 100,000. `-- nettest` fails if
the cap is ever under four times the planner's longest, or over ten.

`flight_point` checks the step again on the drawing machine, and asks its
questions so that a value that is not a number fails them (`not (dt > 0.0)`,
`not (s >= 0.0 and s <= dur)`), then holds the index inside the path. A
guest draws what its host sends, so a row with a bad step draws nothing
there too.

`_apply_spot` checks its place the same way a presence does. A spot at a
system past the map could not be seen by anyone: `party_t` and the map
draw a partner only in the system the roster has it in.
```

## Silent peers

Above `var hello_timeout` and `_drop_silent` (Nov 14):

```text
A joiner gives up if the host has not answered within HANDSHAKE_TIMEOUT.
The host had no such limit the other way.

Now the host notes when each peer connects (`_unseated`) and lets go of
one that is still not on the roster after `hello_timeout`, ten seconds, so
the link's spare sockets (`DirectTransport.CONNECTION_SLACK`) are free for
a friend arriving later. A
real client says hello the moment it connects, and its own ten seconds
started earlier, when it began to connect, so a client the host lets go
of has already given up by itself. A peer on the roster is taken off the
list and never timed.

On the relay link `disconnect_peer` does nothing for a peer that is not
this one (see Handshake above), so there the timer runs out and only
stops counting. Letting go of a relay peer needs a new relay frame, which
is not this change.
```

## Lobby names

Above `clean_name`, `_known_hull` and the roster check in `_hello` (Nov 14):

```text
What `_hello` puts on the roster goes to every machine and onto their
screens, so it is tidied once, on the host.

THE NAME loses square brackets and control characters, then is cut to
NAME_MAX; one with nothing left is PILOT, the lobby's own word for a blank
field (`LobbyScreen._callsign`). A name is shown as plain text wherever it
is shown, and the log already escapes brackets (`LogPanel`); taking them
out at the door holds that for every label a name may reach later. A
player who typed brackets in a callsign sees it without them, on every
machine alike.

THE CHASSIS (`hull_id`) is kept only if the catalogue has a frame by that
manufacturer (`DB.hull_frames`); anything else is none, which is what the
lobby and the bot send today. `_apply_hull` holds a later choice to the
same rule. The join is not refused for it: nothing reads the field yet.

A SECOND HELLO from a peer already on the roster is ignored. It used to
make a fresh slot: the ship lost its ready flag and its build, and went to
the bottom of the lobby list.
```

## Turning away

`_turn_away` sends the refusal and then waits for the refused ship to hang up, up to
`TURN_AWAY_GRACE` (3 s), before it shuts the socket itself. Until Nov 14 it waited "one frame",
but the hello is read in the host's poll and the tree emits `process_frame` after the polls of
the same frame, so the socket was shut in the very frame the refusal went out. A guest that
polled after that held the refusal and ENet's disconnect in one read; ENet's disconnect resets
the peer's queues, the refusal was dropped, and the player was told "The host left." instead of
why. nettest saw it once under load (sweep 2); `NetTest._refusal_read_late` makes it certain.
A refused ship is not on the roster, so its messages are dropped meanwhile (`_member_sender`).

## Gives

Above `func give(to: int, kind: int, item: HoldItem = null, amount: int = 0) -> String:`:

```text
A part from the hold, or some credits or scrap, handed to a partner in the
same system (Jon, Dec 1). The PARTY screen calls it when something is
dropped on a partner's ship.

ONE PATH, THE SHAPE OF A CLAIM. Like `_claim_at_host`, the giver asks and
the host answers: nothing is decided peer to peer. Unlike a claim it takes
two ships' say: the host checks what the roster can tell it (both on it,
both alive, same system, neither in a fight, a row it can read), and only
the receiver can tell whether a part fits its hold, so the host offers it
and waits for a yes. Five messages:

  giver   -> host      _give_at_host(serial, to, kind, row)
  host    -> receiver  _give_offer_to(gid, from, kind, row, at)
  receiver -> host     _give_answer_at_host(gid, why)
  host    -> receiver  _give_final_to(gid)              on a yes
  host    -> giver     _give_done_to(serial, to, why)    always

The giver's thing is already off its ship when the first leaves
(`PartyGive.take_out`, saved); the receiver takes it in only at the final,
and saves. Who keeps what when a link dies in between is
docs/why/PartyGive.md#link-loss: every case the host sees is exact, and the
one it cannot see loses a give rather than making two.

NO DUPES FROM REPEATS. Each giver numbers its gives, and the host drops a
serial it has seen from that sender, or an older one. A give id is the
host's, and the receiver answers only an id it was offered, from its own
seat: a third ship cannot answer for it.

WHAT THE HOST DOES NOT CHECK: whether the giver really had it. Every
machine owns its run, as it owns the build its presence says, so the host
holds the row to the shape a save writes (`give_row_ok`) and no more. A
hacked client could mint a part; it could edit its own save just as well.

BOTS NEVER GIVE. BotPilot has no call to `give`; a bot is a player and
takes gives like any other ship.
```

## Tows

Jon, Dec 2 (the co-op revive brief): when a ship dies in co-op it becomes a DISABLED wreck
in the system where it died. A partner flies there, presses HITCH on the map, and tows it.
Each jump with a wreck in tow costs the tower 2x the fuel, and a jump it cannot pay for is
not offered. The tower can let go at any time and the wreck stays where it is. Towed into a
station's system, the wreck is repaired to 1/4 hull, free, and its pilot is back in the run.
If every ship in the dive is a wreck, the run is over for all of them, as a death is.

THE HOST OWNS THE TOW, as it owns claims and fights. `tows` is `{wreck id: tower id}`,
pushed whole (`_push_tows_to`) on every change. A hitch is an ask (`_hitch_at_host`), checked
again on the host by `can_hitch`: both on the roster, the tower flying and the wreck dead in
its build, both in the same system, the wreck not in tow and the tower towing nothing.

THE WRECK MOVES WITH ITS TOWER'S PRESENCE. Every presence the host applies runs
`_tows_after_presence`: a line whose wreck is flying again or whose tower is lost is let go;
the tower's wreck takes the tower's `at` in the roster at once (pushed, so partners see it
move with the tower) and is told (`_tow_moved_to`), so its own `Run.at` follows and its next
presence agrees. A late presence from the wreck is overruled by the tow while it is in tow.
A towed wreck's moves are not jumps: they never tick the Hellbender, and the wreck's own
`Run.jumps` and fuel do not change.

A STATION REPAIRS IT. When the wreck's new place is a station's system (by the host's map,
the dive's galaxy), the line is let go and the wreck is told `_tow_repaired_to`; a hitch made
at a station repairs at once. The wreck's machine does the repair on its own `Run`
(`RunState.tow_repaired`): hull to `TOW_REPAIR` of the max, free; past that the station's
repair is paid as usual.

THE PARTY LOST. `_check_party_lost` runs after every presence and every peer leaving: when
every ship in the dive (not away) is dead in its build, each is told `_party_lost_to`, once.
A wreck ends its run as a death (`RunState.give_up`, the death letter); a ship that died
plainly, as the last one flying does, ignores it.

A PEER LEAVING takes its wreck with it, and a wreck it towed stays where it was. The session
going (`leave_party`, `_drop`) ends this machine's wreck too: nobody is left to tow it.

The ship side is `PartyTow`, an object so `-- sheet=ReviveTest` can give each of its
sessions a record of its own (they share one `Run`).
