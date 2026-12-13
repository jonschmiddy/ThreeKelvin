# THREE KELVIN — Netcode
*Companion to `coop-design.md`. That document decides what four players do to each other. This one decides how their four machines are joined, and what it costs to join them. Draft v0.1 — the session layer is built and tested; the transport under it is a decision, not a fact.*

---

## The short answer

**No, you do not need Steam.** Steam is one of four ways to get a host, a code and three friends who can reach it, and it is not the cheapest one to start with. It is, however, probably the one you ship on.

Those two sentences are not in tension. The transport is swappable; the session layer above it is not, and the session layer is where the bugs that ruin an evening live. So the session layer is built first and once, and the transport question stays open for as long as it can.

**What is built and passing today:** a host opens a party, gets a code, and up to seven friends join it by typing that code (`NetTransport.MAX_PLAYERS` is 8). The roster reaches every machine, mismatched builds are refused by name before anybody wastes forty minutes, a ninth player is turned away in words rather than by silence, and a launch puts the same galaxy seed on every machine. A full party, one process, no hardware:

```bash
godot --headless --path . -- nettest
```

**The transport:** a D code carries an IP address, so the host needs an open port; an R code goes through the relay (`relay/`, a Cloudflare Durable Object), so nobody does. See §2 and §4.

---

## 1. The four transports

Every answer to "how do a host and three friends find each other" is one of these. They differ in what they need from the world, not in what the game does with them.

| | Needs | Costs | Player friction | Ships on |
|---|---|---|---|---|
| **Direct** | A forwarded port on the host | Nothing | Very high | Anywhere |
| **Rendezvous** | A machine that is always up | ~$5/month, forever | None | Anywhere |
| **Steam** | Steamworks, and everyone owns it on Steam | $100 once | None | Steam only |
| **Epic Online Services** | An EOS app, and an account per player | Nothing | One account | Anywhere |

### Direct — built, tested, and not shippable alone

ENet straight at the host's address, with the address folded into the lobby code. `DirectTransport`.

This needs no service, no account, no bill and no dependency that anyone can switch off. It also asks the host to forward a port, which most players cannot do and some cannot do at all — carrier-grade NAT is now common enough that "forward the port" is not always available advice.

It earns its place anyway, for one reason: it is the only transport that can be tested on one machine with no external parts. Every rule above it — the roster, the handshake, the version check, the launch — is already proven through it. A relay arriving later inherits a session layer that has been made to work, instead of being the thing that has to prove it.

**Verdict: keep forever as the LAN and the fallback path. Never the only one.**

### Rendezvous — a room number and a small server

A machine on the internet hands out room numbers and either introduces the two peers to each other (hole punching) or carries their traffic (relay). The lobby code becomes a room number instead of an address, which is why `LobbyCode` already has both kinds and tells them apart by the first character.

This game is an unusually good fit and it is worth being specific about why. Three Kelvin is turn-based. The session layer sends a roster and a seed. Even a full co-op build sends card plays and jump commits — events, not state, and at human speed. **A relay for this game is measured in kilobytes per party per minute.** One $5 virtual machine carries hundreds of simultaneous parties, and the bill does not move until the game is a success.

Hole punching is cheaper still and fails on some networks, so a relay fallback is not optional. Existing options rather than writing one: **noray** (Foxssake) is a Godot-focused hole-punch-and-relay coordinator and is the closest fit; a plain WebSocket relay is a weekend of work if you would rather own it.

**There does not have to be a persistent server.** See §2 — a Cloudflare Durable Object is a rendezvous that exists only while a party is playing, and the numbers are better than a virtual machine's.

**Verdict: the right first choice if the game ships anywhere other than Steam, or before it ships on Steam.**

### Steam — free, excellent, and a fence

Steam Datagram Relay does the hard part for nothing: peer-to-peer with hole punching, relay fallback over Valve's own backbone, no port forwarding, lobbies and invites through the friends list, and a join that costs the player one click instead of a typed code. There is no NAT problem left to solve.

The catch is exactly one thing, and it is not the $100: **it only works between people who own the game on Steam.** No itch build, no demo build, no press build, no key you handed a friend outside Steam. In a game whose selling point is four friends in one evening, that is a real constraint.

Integration is **GodotSteam** — a GDExtension or a custom engine build — plus `SteamMultiplayerPeer`, which slots in under the same `NetTransport` interface as everything else.

**Verdict: add it when you have a Steam page. Do not let it be the only transport, and do not build the session layer around it.**

### Epic Online Services — free, and no fence

EOS gives the same relay and lobby service for nothing, on any store, on any platform, including builds you hand out yourself. The price is that every player needs an Epic account, which is a real cost paid at the worst possible moment: the first time three friends try to play.

**Verdict: the answer if the game ships off-Steam and the recurring bill for a rendezvous is unwelcome.**

---

## 2. Cloudflare — serverless, and the numbers say yes

**A Durable Object is the rendezvous. There is no persistent server, no virtual machine and nothing running while nobody is playing.** Figures below are from Cloudflare's own documentation, read rather than remembered.

### The shape

A Durable Object is a single-threaded actor addressed by name. `env.PARTY.idFromName(code)` means **the lobby code IS the object's address** — no room registry, no allocation service, no database. The `R` code kind in `LobbyCode` already exists for exactly this. The object is created on the first player's connection and ceases to cost anything when the last one leaves.

The object is a **pipe, not an authority**. The host is still a player's machine, exactly as §4 describes. Nothing about the game runs in JavaScript, and nothing should ever be tempted to.

### The two hard constraints

**No UDP. Anywhere.** Workers accept HTTP, WebSocket and HTTP/3 inbound. `connect()` opens outbound TCP only, and inbound TCP is documented as "coming soon". Two consequences, and the second is the one people miss:

1. ENet cannot pass through Cloudflare. The transport becomes WebSocket over TCP. **For this game that costs nothing** — head-of-line blocking is irrelevant at human speed, and the design already commits to the jump tick rather than the frame.
2. **Cloudflare cannot be a hole-punch coordinator.** Punching requires the coordinator to observe each peer's public UDP endpoint and echo it back. No UDP means no punching, which means Cloudflare is a relay or it is nothing. That is fine here, because a relay for a turn-based game is nearly free — see below — but it rules out the noray-shaped design entirely.

**Hibernation is mandatory, not an optimisation.** A Durable Object is billed for wall-clock duration while it is in memory and *not eligible to hibernate*. Accept a WebSocket the ordinary way and you are billed for every second it stays open. Accept it with `ctx.acceptWebSocket()` and you are billed only for the milliseconds you actually spend executing — Cloudflare bills idle-but-hibernatable time at zero, before the runtime has even hibernated the object. `setTimeout`, `setInterval`, alarms and outbound sockets all defeat this. So the relay must be event-driven and hold no timers, and per-connection state goes in `serializeAttachment()` (16 KB cap) rather than in a field.

How large that gap is depends on how long the handler runs, and it has not been
measured — at 1 ms a message it is ~900×, at Cloudflare's own illustrative 10 ms
it is ~90×. The ratio is the wrong lens anyway. What matters is which limit
binds: **hibernating, duration stops being the constraint and requests cap the
free tier at ~490 dives a day. Not hibernating, duration binds at ~28.**

### What a dive actually costs

One party, four players, one hour. Generously: 4,000 inbound messages for the party over the dive, and one millisecond of relay work per message.

| | Per party-dive | Free plan | Paid plan |
|---|---|---|---|
| **Requests** (WebSockets bill 20 incoming messages as 1) | ~204 | 100,000/day → **~490 dives/day** | 1M/month included, then $0.15/M |
| **Duration, hibernating** | ~0.5 GB-s | 13,000 GB-s/day → ~26,000 dives/day | 400,000 GB-s/month included |
| **Duration, NOT hibernating** | ~450 GB-s | → **28 dives/day** | ~$5.60 per 1,000 dives |

Requests are the binding limit and **the free tier carries roughly 490 four-player hour-long dives per day** — well past any playtest, and into the range of a small launch. Durable Objects have been on the Workers Free plan since April 2025, SQLite-backed only.

One thing to know before launch day: free-plan limits are per account, reset at 00:00 UTC, and **exceeding one fails operations with an error rather than throttling them**.

### What it costs to build

The catch is on the Godot side, and it is real.

`WebSocketMultiplayerPeer.create_client()` expects a server that speaks Godot's own multiplayer framing — peer-id assignment and packet headers defined in engine source, not in a specification. A Durable Object could reimplement that, and would then be reverse-engineering an engine internal that is free to change between Godot versions.

The better answer is to own both ends: a **`MultiplayerPeerExtension` written in GDScript** over the core `WebSocketPeer`, with the Durable Object as a protocol-agnostic relay that assigns ids and forwards frames. Roughly 200–300 lines of GDScript and a Worker of similar size.

The important part is what it does *not* cost. `MultiplayerPeerExtension` **is** a `MultiplayerPeer`, so it returns from `NetTransport.create_host()` like any other, and `NetSession` — the roster, the handshake, the version refusal, the launch — does not change by one line. That is what the seam was for.

### The risk worth naming

**A Durable Object can restart mid-dive.** A code deploy, an eviction or a failure drops every WebSocket on that object. A dive is 30 to 60 minutes, which is long enough for this to happen to somebody. The mitigation is that the code maps to the same object, so clients can reconnect and the host can re-sync — but that is real work and it is ruling N6 below, not a footnote.

### Built

`relay/` — the Worker and the Durable Object. `tkg/scripts/net/RelayPeer.gd` —
a `MultiplayerPeerExtension` over Godot's core `WebSocketPeer`, so `NetSession`
did not change by one line. `tkg/scripts/net/RelayTransport.gd` — the
`NetTransport` that mints and consumes `R` room codes.

Joining never asks which kind of party it is: `NetTransport.for_code()` reads
the first character of the code and picks the transport. A `D` code carries an
address, an `R` code carries a room. The player only has to get the code right.

**Deployed and live** at `wss://threekelvin-relay.james-e09.workers.dev`.
Four separate Godot processes through it, zero engine errors, one galaxy —
and a party that survives the object hibernating under it after 45 seconds
idle, which is the property that would otherwise fail only for real players:

```
peer0 err=0  galaxy PGC 6834 (The Salt Silence) — 148 systems
peer1 err=0  galaxy PGC 6834 (The Salt Silence) — 148 systems
peer2 err=0  galaxy PGC 6834 (The Salt Silence) — 148 systems
peer3 err=0  galaxy PGC 6834 (The Salt Silence) — 148 systems
fifth: failed: The party is full.  (~1s)
```

See `relay/README.md` to deploy it, and for the rules about not waking the
object up.

**The door has limits (Nov 14).** The relay still opens no payload, but it holds
a socket to five numbers, each copied from the game: the form of an `R` code
(`LobbyCode`), the 65,536-byte buffer (`RelayPeer.BUFFER_BYTES`), a frame rate
far above a party of eight's (`NetSession.SPOT_EVERY_MS`), and fifteen seconds
for a guest to say its hello (`NetSession.HANDSHAKE_TIMEOUT` is ten). None is a
timer. `relay/README.md` lists them, and `node --test relay/test/*.test.js`, in
the gate, fails when the game's number moves and the relay's does not.

### Verdict

**Yes, and it is the recommended second transport.** Free at playtest scale, no machine to keep alive, and the lobby code doubles as the room address. Pay for it in one GDScript peer class and a reconnect path.

Not WebRTC. Cloudflare would serve that shape well too — Worker and Durable Object for signalling, `stun.cloudflare.com` free and unlimited, Realtime TURN at $0.05/GB with 1,000 GB free — but it needs the WebRTC GDExtension, which is a native dependency to build and ship per platform. It buys real peer-to-peer UDP, and this game has no use for it.

---

## 3. The recommendation

1. **Now — direct.** Built. It is the test harness for everything above it, and it is the LAN path forever.
2. **Before any playtest with people outside your own home — a Cloudflare Durable Object relay.** Room codes already exist in `LobbyCode`, and the code is the object's address. Free at this scale, nothing to keep running. This is the smallest thing that makes the game playable by four friends who have never heard of port forwarding, and it is independent of where the game ships.
3. **At the Steam page — add Steam.** One more `NetTransport`. Prefer it when Steam is running; fall back to the rendezvous when it is not.
4. **Only if shipping off-Steam matters and the bill does not — EOS instead of step 2.**

Steps 2, 3 and 4 are each one class. That is the whole reason `NetTransport` exists.

---

## 4. What is built

```
scripts/net/LobbyCode.gd        the string a player reads out
scripts/net/NetTransport.gd     the seam: how machines find each other
scripts/net/DirectTransport.gd  ENet at an address in the code
scripts/net/NetSession.gd       autoload `Net` — the party
scripts/net/RelayPeer.gd        a MultiplayerPeer over one WebSocket
scripts/net/RelayTransport.gd   a room number at the Cloudflare relay
scripts/data/ShipBuild.gd       one ship, small enough to send
scripts/sim/NetTest.gd          a full party (eight peers) in one process
scripts/sim/ConvoyTest.gd       the party display, without a party
```

### The lobby code

Two kinds, told apart by the first character. `D` carries an address (12 characters). `R` carries a room number (7 characters). Both end in a check character.

Crockford base 32 — no `I`, `L`, `O` or `U`, because a lobby code is read aloud over voice chat more often than it is pasted. Parsing folds those four onto the digits they look like, ignores case, and ignores dashes, so a player who hears "oh" and types the letter joins anyway.

**The check character catches 100% of single-character typos** — all 372 of them, measured by the test rather than assumed. This matters more than it sounds: without it, a typo produces a valid-looking address that times out thirty seconds later, and the player cannot tell a typo from a firewall. The two have opposite fixes.

```
DFW0-000C-5M8M     a host at 127.0.0.1:34210
```

### The session

`NetSession` is autoloaded as `Net` and does nothing until somebody hosts or joins. Three rules hold it up.

**The host is the authority.** No vote, no merge. The host's roster is the roster and the host's seed is the seed. `Combat` is already a plain `RefCounted` with no UI dependency and `HeadlessSim` already plays whole runs headless, so the machine that decides is a machine that can already run the game with nothing drawn — the expensive precondition for authority is already paid for.

**The handshake refuses before it connects.** A party whose builds disagree does not fail at connect time. It fails forty minutes in, at the one node where one player's tables rolled a module the others do not have. So the first message carries a protocol number and a fingerprint of the content tables, and a mismatch is refused in words:

```
Different game version. Host is protocol 6, you are 99.
Your content does not match the host's. Compare builds or mods.
The party is full.
The host did not answer. Check the code, and whether the port is open.
That code has a typo in it.
```

Every one of those strings is asserted by the test. A refusal that arrives as a bare disconnect is the same failure as no refusal at all.

**Nothing in it knows the transport.** `host_party()` takes a `NetTransport` and gets back a code. That is the entire coupling.

### The first thing above the seed: everybody's ship

A roster slot carries a `build` — `ShipBuild.to_wire()`, which is a hull's manufacturer and weight class, the `{slot, mount, manufacturer, id}` of every fitted part, and hull points and heat. That is enough to draw somebody else's ship exactly as they assembled it, and it is deliberately not enough to do anything else with: no cards, no affixes, no rolled numbers. It is a picture, not a game state.

Four decisions are worth recording, because each of them is the cheap version of something expensive.

**It rides the roster rather than a channel of its own.** `_push_roster()` was already the tested path for telling four machines one fact, and the roster already carried `hull` — what somebody is flying has always been a fact about the party. So a new gameplay channel was not needed, and the message that arrives is the message that was already arriving.

**It goes through the host.** Peer to peer would be one hop shorter and would mean a second direction for a message to go wrong in. The host is the authority, and the relay routes through it anyway.

**Nothing calls it.** `NetSession` listens to `ship_changed`, `resources_changed` and `player_combat_state_changed`, coalesces to one send a frame, and drops the send when the description fingerprints the same as the last one. A player fitting a gun is what happens; the party seeing it is a consequence, not a call somebody remembered to add.

**Identity travels as ids.** Both machines already agreed on the content tables at the handshake or there is no party, so sending a `HullData` would be sending a copy of something already agreed. A looted hull is a `duplicate()` of a catalogue frame with its numbers rolled up, so manufacturer plus weight class names its appearance exactly — which is why tier is not on the wire.

`-- nettest` sends a ship in both directions and checks what arrives: the manufacturer, the weight class, the hardpoint each part sits on, who built each part, the damage, and an overheat that has to arrive as an overheat rather than clamped on the way. Those are the fields whose loss is invisible — a build that comes back with every mount at zero draws every gun on the spine and looks like a rendering decision.

**Protocol 2** was this change. A version 1 host sends slots with no build in them, and every partner would be drawn as a bare hull.

### One map, not four copies

A shared seed gives four machines an **identical** galaxy. It does not give them a **shared** one, and the difference is the whole of this section.

Everything a system holds is already drawn from `Rng.derive(tag, node.index)` — what is waiting at a fight, what an event offers, what is in a wreck — so it depends on WHERE it is rather than on who asked or when. Four players therefore find the same two modules in the derelict at index 214, which is exactly right and exactly the problem: each of them can strip it, and `coop-design.md` §3's closed per-dive economy pays out four times for one wreck.

So the host holds one more thing: **`claims`, the list of systems the party has consumed.**

```
claim   client -> host   one node index
claims  host -> everyone the whole list
```

Four decisions, and the first is the one that made the rest small.

**A claim is a node index and nothing else.** What was in the system does not travel because it never had to — both machines already agree about that. The message says the wreck is empty now, which is the one fact a seed cannot carry. Determinism paid for this: without `Rng.derive()` the same message would have had to carry the contents.

**The list is pushed whole, not as deltas.** A dive consumes tens of systems. A list rebuilt from scratch on every push cannot drift; an append-only stream of deltas drifts the first time one arrives twice or not at all, and it drifts silently — a wreck that quietly refills is not a crash.

**There is one door in the game code.** `RunState.consume_node()` sets `cleared` and tells the session. Every place that used to write `n.cleared = true` — the derelict, the fight, the hail, the pulsar, and the simulator — goes through it. A new way to finish a system is shared by construction rather than by somebody remembering to add a line. `Net.claim()` returns immediately when there is no party, which is why every call site changed without gaining a branch.

**Positions ride the presence message.** A roster slot carries `at`, the system that player is in, beside their ship. The two change for the same reasons and neither is worth a message of its own: a jump moves you and cools you, a fight damages you and heats you.

The star chart draws the party from that — a diamond and a name per partner, **outside** the visibility filter that hides systems you have not been to. That is deliberate. The filter is right for a place and wrong for a person: a partner four shells coreward is the piece of information you most want and can least reach, and `coop-design.md` §7's leash — everybody's danger tracking the deepest ship — is only a leash if you can see how deep they are.

`coop-design.md` §9 rules that this should be gated on sensor range, with a last-known position and an age stamp outside it. There is no fog in the game yet. When there is, it gates the position going **onto** the wire rather than coming off it, and nothing on the drawing side changes.

**Protocol 3** was this change, and it answers `coop-design.md` ruling 13: the party shares one galaxy instance.

### An option, not a system — and asking instead of assuming

A system that offers three or four things to do is not one resource. One ship strips the wreck and another still wants the fight, so the unit a claim names has to be the **option**, not the node. `MapGen.OPTION_WHOLE` is the id for an encounter that consumes the system entirely, which was every encounter that existed at protocol 4 (today every rolled option is claimed on its own, as `OPTION_SITE + i`) — so a node with one thing to do carries exactly one entry and nothing reading `cleared` had to change.

A claim also records **who**. That is not bookkeeping: arriving at a wreck that says *Mercer stripped this* is the difference between a system that is empty and a system somebody emptied, and it is most of the social texture of flying together.

The important half is the timing.

**Fire and forget is right for some things and wrong for others.** `RunState.take_whole()` marks the node locally and tells the party without waiting, which is correct for the outcomes nobody can take out from under you — the fight you just won, the hail you were already inside. It is wrong for a wreck. Two ships reach it in the same second, both mark it, both roll the loot, and the flag agreeing a moment later does not take the module back out of the loser's hold. One wreck, two Legendaries, and §3's closed economy paying out twice.

So `RunState.take_option()` **asks and waits**, and returns whether you got it. Every caller has to read the answer, which is why it returns a bool rather than quietly doing nothing.

Three things make that cheap:

- **The host resolves the race by doing nothing clever.** `_apply_claim` ignores an option somebody already owns. First message to arrive wins; there is no clock to trust and nothing to compare.
- **There is no reply message.** The host broadcasts the whole claim list on every change anyway, so the answer is already on its way. The client waits for the option to appear in `claims` and reads the owner off it.
- **A click can afford a round trip.** Well under 200 ms on the relay, and it only runs when a player has pressed something. A timeout refuses rather than assumes: refusing costs one wreck, assuming costs the party's economy.

At protocol 4 exactly one encounter took the contested path — salvaging a derelict, the only thing two ships can genuinely race for. Everything else uses `take_whole()`. When a system starts offering a menu, each option picks its path by what it consumes.

**Protocol 4** is this change. Save version 5 carries `MapNode.taken`, so a resumed run remembers which options are gone — which `cleared` alone cannot say.

### One enemy, several ships

Joint combat is smaller than it looks, and the reason is an accident of how `Combat` was already written.

**Your side of a fight is already private.** Deck, hand, energy, block, armor, heat and hull live in `Run` and in `Combat`, on your own machine, and no other player targets them, spends them or reads them. **The contested object in a fight is the thing being shot at.** So the host owns the enemy and nothing else — `SharedFight` carries hull, block, armor and which intent, and that is the entire shared surface. No `Run` refactor was needed to build this.

**Every attack in the game funnels through one function.** `Combat.damage_enemy()` has five call sites, three of them in `CardResolver`. That is the seam, and it is why the change is a field on `Combat` rather than a rewrite of it.

The two directions are deliberately asymmetric.

- **You → enemy.** Your card resolves locally and instantly, so the number appears the moment you play it, exactly as it does alone. The **raw** amount is then sent, and the host redoes the mitigation against the block it actually has — the copy your machine just spent may already have been spent by somebody else. Its push is authoritative. **Death is host-only:** a client that called `_victory()` off its own optimistic view would pay itself for a kill the host has not seen, which is §3's closed economy paid out four times in the easiest place to do it by accident.
- **Enemy → you.** The host picks the target and sends the intent **to that machine alone**. Dodge, block, armor, hull and feedback all resolve there, against numbers that exist nowhere else. Mirroring three partners' block values across the party would be a lot of wire for something nobody reads.

**A partner's shot has to be drawable.** Their card was played on a different computer, so without help their hits land silently and the hull bar drops for no visible reason. The push carries `[who, foe, total, serial]`; you skip your own and draw everyone else's. The serial is what makes "once" mean once — every push carries the last hit, including the ones that are about something else entirely.

**The enemy aims at heat.** Weight is `0.5 + heat_ratio`, so a redlining ship draws about four times the fire of a cold one and a cold one is still never safe — a target rule with a zero in it is a party that solves the fight by electing a victim. It costs nothing on the wire: `ShipBuild` has carried heat since the convoy strip needed it to draw a gauge. This is `coop-design.md` §6's field one level down, and it is the first place heat is a threat inside a fight rather than only on the map.

**One barrier, in one place.** Everybody draws and plays at their own pace, immediately. What cannot happen concurrently is the enemy swinging, because that is one object acting on several private ones — so `SharedFight.end_turn()` collects END TURN from each ship and the enemy acts when the last one is in. That is §5's *do not gate the tick* applied to the turn. `coop-design.md` §5 asked for simultaneous face-down lock-in instead; that needs cards to become deferred effects, and the ones that draw, gain energy or block-then-attack do not survive resolving out of order. The barrier gets the same "nobody waits on a phase" property for no card changes at all.

**Leaving is not optional.** A crew list still holding somebody who will never press END TURN again is a fight that never takes another turn. Dying, fleeing, winning and disconnecting all call `leave()`, and a disconnect that closes the barrier takes the turn immediately. Losing the host mid-fight drops the fight back to local resolution rather than hanging on a button that will never light up.

**The enemy scales, and everyone gets paid.** (As built in Protocol 5. Protocol 18 replaced `CREW_SHARE` with `PartyScale`, below.) Each extra ship adds `CREW_SHARE` (0.6) of the enemy's solo value, the same number `Combat.start()` already uses to split a pack — three hands of cards against one intent is an advantage, so a linearly scaled enemy would make the party fight *easier*. Joining at 10% health still grows it, which is the price of arriving late. Everyone still in it when the last hull came apart is paid, and fleeing already paid nothing.

**What is not shared:** an ambush, because `_roll_ambush` draws from `Rng.foe` — a stream, precisely so four ships at one system do not all get jumped, which means two players' ambushes at the same node are different events sharing an address. Nor an event that drops you into a fight, for the same reason. Reinforcements and pacification are off in a shared fight rather than wrong in one; both need the host counting something it does not count yet.

**Protocol 5** is this change.

### One seed, four holds

The first two-client playtest found something the protocol had nothing to do with: **both players were paid the same modules.**

A shared seed gives four machines an identical galaxy, which is the whole point — and `Rng.loot`, `Rng.event`, `Rng.foe` and `Rng.fight` are **cursors, not derivations**. Four machines that have made the same number of draws are sitting at the same place in the same sequence, so two ships that kill the same frigate on the same turn get handed the same two parts. It is worse than plain duplication, because the moment the cursors drift apart it silently stops, which makes a seeding bug look like a network one.

The split is the same one `Rng.derive()` already draws, one level up. **A thing that has a PLACE must agree** — the wreck's contents, the shop's shelves, what is flying at node 46 — and those were already positional. **A thing paid to a PLAYER must not**, and those are the streams. So `reseed()` takes the ship's seat in the party and salts everything except `world`, which builds the galaxy and has to be identical.

Seat 0 is a deliberate no-op rather than a salt of zero, so every solo run still replays bit-for-bit from `-- seed N` and no seed in an old bug report changed meaning.

Neither process can check this about itself, so `tools/cofight.sh` checks it from outside: it compares the two logs and fails if the seats match, if the loot seeds match, or if one kill paid two ships the same part.

### One shelf, four buyers

The same playtest found the shop, and it is a different bug wearing the loot bug's clothes.

**The stock being identical on both machines is correct.** A station's shelf belongs to the station: it is rolled from `Rng.derive(&"shop", n.index)` precisely so four ships docking in four different orders see one shop rather than four. That part was right.

**Buying it was not.** `n.shop.erase(m)` emptied the local copy and told nobody, so two players standing in the same shop both bought the same Legendary. One shelf, two copies, and §3's closed economy paid twice — the wreck bug, at a different address.

It is the first contested thing that is a **list**, which is what `MapGen.OPTION_SHOP + i` is for: a wreck is taken whole, a shelf is taken a part at a time. That forced one change to how the shelf is stored. **The array must not shrink**, because erasing renumbers every slot after the one sold and two machines stop agreeing about what "slot 2" means. So a sold part stays on the shelf and is hidden by `n.taken` — which is the field's whole purpose.

Ordering matters here more than at the wreck, because money is involved: **ask, then pay.** A purchase that charged first and lost the race would take credits for a part somebody else is carrying home. Fixing that also closed a solo bug of the same shape — buying into a full hold used to take the credits, erase the part off the shelf, and then log "left behind", so the module was gone from both places and paid for.

`tools/cofight.sh` checks the pair from outside: the two shelves must MATCH, and exactly one ship may walk away with the part.

### One kill, one bag

The second two-client playtest found the thing the first one's fix had hidden.

**Seat salting stopped two players being handed the identical module. It never
addressed the actual problem, which is that one frigate paid the party twice.**
`Combat._victory()` ran on every machine in the fight and each one rolled its own
drop off its own stream — different parts, yes, but two ships walked away from a
single kill with two full payouts. `coop-design.md` §3 runs the dive economy as a
closed loop, and a kill that pays per head is not closed. It is the wreck bug and
the shelf bug for the third time, at the one address nobody checked because the
fix for the *previous* bug was sitting on it.

So a shared kill leaves a **bag at the node**, and the bag is the third contested
thing in the game.

```
bag       rolled locally    Rng.derive(&"bag", index) — never sent
OPTION_BAG + i              the i-th part, claimed like a shelf slot
```

Four decisions, and three of them are the shelf's, reused without change.

**It is a list, so it is the shelf's shape rather than the wreck's.** A wreck is
taken whole; a bag is taken a part at a time, which is exactly what
`MapGen.OPTION_SHOP + i` was built for. `MapNode.bag` therefore must not shrink
either — a taken part stays in the array and `taken` says it is gone, or two
machines stop agreeing what "part 2" is.

**Nothing about the bag crosses the wire.** It is rolled from
`Rng.derive(&"bag", node.index)` on every machine independently, so four ships
look at one pile for the price of one integer. Deliberately not `Rng.loot`: that
stream is salted by seat *precisely so* that what is paid to a player differs per
player, and a bag is paid to the party.

**Its SIZE is the one thing a seed cannot say**, because it came from how many
ships were in the fight. `SharedFight.paid` is that number, frozen by the host in
`hurt()` at the moment the last hull came apart — not read from `crew.size()` at
payment time, because winning makes every ship call `leave()` and each machine
would sample the crew list at a different point in its unwinding. Two ships
disagreeing about how many parts are floating is worse than either answer.

**Reaching in asks and waits**, like the wreck and unlike the fight. And the hold
is checked *before* the claim, not after: claiming a part you have nowhere to put
would burn it for the whole party — gone from the bag, in nobody's hold — which
is "ask, then pay" seen from the other end.

Solo is untouched and that is deliberate. One hand reaching into a bag is a menu
between a player and their own loot, so a fight nobody else was in still stows
straight to the hold.

`tools/cofight.sh` checks the pair from outside, because neither process can see
the other's: the two bags must MATCH, neither hold may have been paid directly,
and exactly one ship may walk away with part zero.

### The core is a place you arrive at

The same playtest reported the core boss as solo, and the sharing was never the
problem. `tools/cofight.sh boss` puts two ships on the custodian, and
`tools/cofight.sh boss late` has the second one arrive at a fight the first has
already opened — the enemy grows from 120 hull to 192, both ships' cards land on
one copy of it, and the barrier holds. All of that worked before anything was
changed.

**What was wrong is that arriving at the core opened the fight, on the frame you
landed.** Two people never arrive at a system in the same second, so whoever
jumped first was already in the boss fight while the other was still three jumps
out. There was nothing to join by the time they got there. The run's one set
piece was solo by construction, and no amount of correct netcode underneath it
was going to show.

So `Router.resolve_current_node()` shows the sector instead, and the button says
ENGAGE. That wiring already existed for resumed runs — `_on_action` and
`_quiet_lines` both had the GOAL case — so this makes the restored path the
ordinary one rather than adding a path.

It also closed a second hole in the same branch: winning consumed the node, and
GOAL never checked `cleared`, so the next ship to arrive rolled a fresh custodian
and killed the galaxy's boss a second time. FIGHT has checked that since it was
written.

### A partner drawn as the ship they picked

`ShipBuild` carried a manufacturer and a weight class and, on purpose, not a
grade — the note in its header said an A-tier Graevor Frigate and a C-tier one
were the same picture. That was true when it was written and stopped being true
the day `DB.hull_sprite()` was keyed on the class letter as well as the weight.

From that commit every partner in the party was drawn as a C-class hull whatever
they were flying, and it is the worst kind of silent: the ship on the other
screen is a perfectly ordinary ship, just not the one that player picked.

The fix is one field on the wire and `DB.at_tier()` on the way off it. The lesson
is smaller than the bug and worth writing down: `ShipBuild` describes what is
DRAWN, so any field the renderer starts reading has to arrive there on the same
day.

**Protocol 6** is these three changes. Save version 6 carries `MapNode.bag`.

### The first thing on the wire with a position that MOVES

Everything shared before this was either fixed by the seed (the galaxy, what a
wreck holds) or a fact about the past (a claim, a bag). The hellbender —
`docs/coop-design.md` §18 — is neither: it is a rival ship with a node index
that changes, and this game deliberately has no shared clock for it to change
on. Four players jump at their own pace; there is no tick.

So the party's jumps ARE the tick, and the host counts them. Its own jumps
count in `RunState.jump_to()`; everybody else's are read off the presence
message, which already carries `at` — a presence whose `at` moved is a jump,
and no new client-to-host message was needed. Every `hellbender_stride()` of them the
host moves the hellbender one link and broadcasts the whole state — position, hull,
move counter — through `_push_hellbender_to`. Whole, like claims, so a dropped push
costs one update rather than a drift. WHERE it goes is still derived
(`Rng.derive(&"hellbender", move counter)`), so solo runs replay bit-for-bit from a
seed and the wire only exists to carry the one thing a seed cannot: when.

Three smaller things ride the same bump:

- **A fight can open against an enemy already hurt.** `_open_fight_at_host`
  gained `cur`, the current hull beside the capacity, because the hellbender
  carries its damage between engagements and both machines have to start the
  fight from the same number.
- **A fight can end because the enemy LEFT.** `SharedFight.broke` says the
  fight is over with nobody paid and nothing consumed, and intent kind
  `ESCAPE` names the spool-up turn — an intent in no template list, so it
  travels as a kind rather than an index and every machine builds the same
  card from it (`Combat.escape_intent()`).
- **The host keeps the map honest from outside the fight.** A host three
  systems away has no `Combat` to run `_victory()` in, so `_apply_hurt` and
  `_apply_leave` write the hellbender's death or its surviving hull back to
  `RunState` when its fight ends by kill or by everybody walking out.

**Protocol 7** is these changes. Save version 8 carries the hellbender and
`MapNode.eaten`.

### Protocol 11: every fight at a place is the party's, and the map shows where everybody is

The Oct 22 playtest (Jon and Kevin, over the relay) found three things, and none of them was in the wire layer. **Nobody could join anybody's fight**: since the three node types became one, an ordinary fight comes from a system's option or an arrival ambush, and both opened it with `share = false` -- a rule written when the system itself held the fight and arriving was the shared door. They are shared now; a ship that starts a fight where one is already open is put into THAT one, built from its ids (`Router.party_fight_here`), and LOCAL's bar and the SECTOR map's panel say JOIN FIGHT (`Router.join_fight`). **Partners were never drawn on the SECTOR map**: the roster says which system, nothing said where in it. `report_spot` does, a few times a second while the map is up, unreliable and relayed by the host, and it is said relative to the world a ship orbits because each machine's worlds turn on its own clock. **A friend joining after LAUNCH was seated and never told the seed**; `_hello` now sends the running dive, the claims, the hellbender and the open fights at the door.

`tools/cojoin.sh` flies all of it in two processes through the real screens, and failed every one of these before the fix (the chart check was added with its fix: the diamond sat on YOU, 0 px apart).

### Protocol 12: the galaxy each machine built, compared

Only the seed crosses the wire, so two machines that build different galaxies from it -- a sine a bit apart on a Mac and a PC -- agree on every index and disagree on what is at it, and no other message can see that. Each guest now sends `galaxy_print` of what it built (every system's type, layer, danger, region, sky facts, position to a tenth, links, and the galaxy's name) and the host compares. A match is a log line; a mismatch is a `GALAXY MISMATCH` warning in godot.log on every machine, with the seed and both fingerprints, and a line on every screen (`PartyNotice`) asking for that log. `tools/cojoin.sh skew` forces one.

### Protocol 16: one Custodian for the galaxy

Jon, Nov 4: *"The custodian strength and icon should be the same for everyone in the galaxy, even if they join late."* The Custodian grew on each machine's own `Run.jumps`, so two ships at the core fought one hull (the opener's) under two different badges, and a rejoiner at jump 0 who opened the core first fielded a 200 boss in a galaxy whose leader was at 33. Now it grows on **the most jumps any ship in the dive has made**, which never goes down (`RunState.custodian_jumps()`, the max of that and your own jumps).

It is the hellbender's pattern (Protocol 7). A presence says the sender's jumps, or -1 when it has nothing to say (`_my_jumps`: out of a dive, or on another galaxy's run, which a guest seated in a dive under way and a pilot who pressed NEW RUN both are). The host folds every report into a max (`_fold_growth`), keeps it as `galaxy_jumps` and pushes it whole (`_push_growth_to`, reliable), so reports in any order or twice give one answer. At the door it goes right after `_begin_dive`, on the same channel, marked quiet: the joiner's badge counts it as seen. A fight says the count its hull was grown at (`SharedFight.grown`); the host raises a new fight to the galaxy's count as it opens, and when the count rises it grows every open fight (`_regrow`): `max_hp` and `base` by `hull_at(new) / hull_at(old)`, `hp` by what `max_hp` gained, so damage done stays done and every join share keeps its proportion. Each crew machine adopts the numbers and logs "The Custodian grows stronger." The session's copy goes with the session (`_drop`); `Run.party_jumps` stays and is saved (save version 40).

A version 15 partner sends a presence one number short and grows the Custodian on its own jumps, so it is refused at the door. `version_guard.py` does not see RPC argument lists (the presence, `_open_fight_at_host`, the push); `SharedFight.gd` is marked `@guarded-by NetSession.PROTOCOL` now, for its wire. The same change keeps a guest's first presence from the dive's galaxy off the hellbender's clock: the stale ship it was seated with had an `at`, and the move off it was counted as a jump. `-- nettest` holds the wire and the rules; `tools/cofight.sh boss` flies two ships at 3 and 17 jumps into one Custodian (346 hull, grown at 17, S1 on both badges) and `tools/cojoin.sh late` checks the late ship has the count with no arrival replayed.

### The same-second race, and leaving a fight from the menu (Nov 5, still Protocol 16)

One fight per system, keyed by the node and owned by the host. A guest cannot know whether it is opening a fight or joining one, so it plans its own enemy and asks (`open_fight`), and the host seats a second asker in the first fight (`_open_or_join`). Two ships in one system starting different fights in the same second (A opens X, and B starts Y before the host's push of X reaches it) left B fighting X's numbers on Y's hulls: Y's attack names, Y's swings, a softlock when Y had more hulls than X (the extra one lived only on B, so the kill never came), an untargetable hull when X had more, a bag rolled from Y, and SAVE & EXIT writing Y. The host never showed it: its own open has no await between the check and the ask. Jon, Nov 5: *"Yeah you can fix it."*

One fight per system stays. **Every asker takes the host's answer**: `Combat.begin` builds the enemy again from the fight's ids when they are not the ones it planned (`replan_foes`: the hulls and their intent lists only, no second deck or shuffle, no intent rolled; the numbers and the host's picks come with the fight), before anything is dealt. `Router._take_answer` says whose fight it is ("VELA got here first. You join their fight."), takes the fight's door (`fight_door`, the same one JOIN FIGHT uses: which door, whether a win clears the system, the music cue) and rewrites `current_fight`, so SAVE & EXIT restarts the fight it is in. The ship's own contact is spent, as an option fight folded into a partner's always was. An arrival ambush folded into a partner's open fight says "VELA is already fighting here. You join their fight." and not "Contact."

Three holes the review found went with it, none of them on the wire:

- **The slow answer.** `open_fight` gave up after `TAKE_TIMEOUT` and the guest fought a private copy, though the host might have seated it: its fight never sent END TURN or a leave, so the party sat on "WAIT", and at the core it was a second Custodian it could win the run against. It now waits while the link is up (`_can_talk`), and null means the party is gone. Past three seconds the log says "Waiting for the host." A start whose fight was dropped while it asked (SAVE & EXIT, ABANDON) leaves the fight it was seated in.
- **SAVE & EXIT and ABANDON leave.** Both dropped the fight with no leave: the crew kept a ghost, partners sat on "WAIT <name>", the fight SAVE & EXIT dropped stayed on the signal bus and ran the party's next turn with no hull (five script errors, `MidJoinTest`), and CONTINUE was handed back the fight it never left, with no join and no growth. `Router.drop_combat` calls `Combat.abandon`: off the bus first, then `leave_fight`. A guest's leave also stops it counting itself in its own copy at once, so an ask straight after is answered by the host and not by the copy it left; a repeat ask from a ship still seated is answered too, with nothing grown.
- **A join answered on the kill.** The host can seat a ship and take the last hull in one frame, so the answer comes back already over, and no push follows. `begin` now ends it the way the push would have: a ship in the crew at the kill is paid (`paid` counted it) and goes to the win. (A join that lands just AFTER the kill still opens a new fight from the asker's ids; telling the two apart needs the wire, so it waits for the next protocol.)

The review of this (Nov 5) found four more, all on the same paths:

- **CONTINUE after the party's kill.** With SAVE & EXIT leaving for real, the partners can finish the fight while the ship is away, and CONTINUE restarted it: the fight here was over, so the ship asked to open one and the host opened a fresh enemy at full hull (a second Custodian; a dead Hellbender's reward again). `Router.resume_here` now asks `_saved_fight_over` first: in a party, the fight here with the saved ids killed or broken off (`paid > 0` or `broke`), a saved core fight with the core cleared since, or a Hellbender no longer here. Then nothing restarts and the log says "The fight ended while you were away." A fight everyone simply left (`paid` 0) starts again, as it always has. The same fight reached through ENGAGE or JOIN after the kill is still the open item below.
- **Nothing pressable while asking.** With no time limit, a fight planned and not yet begun is a real state, and `BotPilot` acts in it. END TURN there ran a private enemy turn the answer then wound back, and a fight that ended unbegun was attached on the late answer anyway, leaving a ghost. `Combat.asking_at` (the system asked about, set by `start_combat` around the await) shuts END TURN, FLEE, HAIL and every card, BotPilot waits on it as on `waiting`, and an answer to a finished fight is left. The fight up when a late answer lands keeps the seat only if it is the party's at that system (attached or still asking there); a solo one does not.
- **A guest's leave is the host's leave.** It ran `SharedFight.leave` on its own copy: out of `ended` too, and a fight left empty is over at once, so the JOIN bar does not offer it with no names. A push the host sent before it heard can still put the copy back, until the next.
- **A join answered with another fight.** The fight it meant ended and a partner opened a new one before the ask arrived: `begin` built the new one, but `current_fight` still named the old. `_take_answer` writes the answer's door whenever its ids are not the ones planned.

`-- nettest` (`_race_test`) and `-- sheet=MidJoinTest` hold it in one process; `tools/cofight.sh race` flies both orders in two and compares ids, intents and wrecks from outside.

### Protocol 17: fast transfers and faster worlds

Jon, Nov 4-5: *"transferring between planets looks SO good ... It's almost 4 times slower than feels good"*, *"Why is transferring between planets a straight line?"*, *"orbits could be faster"*. Two things on the wire changed.

**The worlds turn faster.** `SystemLayout.WORLD_PACE` (4, Jon's pick from the films, Nov 5) divides every body's period and multiplies the pair's turn. It is a game constant, not a setting: two machines at one map clock must put every world in the same place, so a version 16 partner, whose worlds turn at the old pace, is refused at the door. The map's clock itself is untouched (map time is still wall time, so `party_t`, `CATCH_CUT`, `RUN_ON_MAX` and `CATCH_S` keep their meaning), and so are the comets, the sun's breath and the ship's parked orbit.

**A flight is said whole.** A transfer now takes about 3 s and bends round the stars. Spots go every `SPOT_EVERY_MS` and a partner's ship is eased toward the last one, which cut a fast arc's chord by about 25 px. So the flier says its flight once, reliably, the frame it starts to fly (`NetSession.report_flight`, through `_flight_at_host` and `_flight_to`): the system, the place it left and the place it goes to, its path decimated to about 60 points a second on its own map clock (`t0`, `dt`), its burns, and its clock as it said it (`said`). Said again with the same plan, nothing goes; let go of before it lands (W, or another place picked on the way), a cancel goes (`report_flight_off`, the same message with `to` -9). Every other machine keeps it (`flights`, dropped with the partner's spots) and draws the ship on it while it lasts (`flight_of`, `flight_point`): at the sender's clock now (run on from when it was said), each end moved with its place to this machine's clock (the place left where it is here at the flight's start, the place gone to where it is here at its end, blended by smoothstep along the flight), so a flight said from a clock seconds apart leaves from its world here and lands on its target. While it is drawn the spots are not eased toward (`SystemOverlay._draw_partners`: on the path exactly, held in a zoom move as before). Each ship flies its own pilot's AUTOPILOT setting; a partner draws whatever path was said. `-- nettest` holds the message whole, the same key said once, the path within 1 px at the sender's clock, both ends on their places at a clock 10 s behind, the cancel, and a version 16 peer refused.

The code review of Nov 5 found four gaps, closed the same day:

- **The ride and the spin-down are in it.** A fast flight spins up round its ring before it leaves and spins down onto the new one after, and on a twin's 17.6 px ring at pace 8 the ship goes about 2.4 rad between two spots: drawn by them, it cut across the ring. The message is said the frame the ride starts (`SystemMapScreen._report_flight`, `ShipFlight.said_path`): the ride round the ring, the flight, and TAIL_S of the spin-down, with `shape` [host, dep_s, arr_s]. `flight_point` moves the ride with the place left (round its sun `host` for an orbit round one sun of a pair, which the message did not say before) and the spin-down with the place gone to, blended by smoothstep along the flight between.
- **A late joiner hears the flights under way.** A flight is said once, to the peers there then; the host now tells a ship joining a dive each flight it keeps and its own (`_tell_flight`, in `_hello`'s late-join push), the sender's clock run on to that moment.
- **A held clock holds the partner.** A sender whose map clock holds (a zoom move, LOCAL) had its flight run on by the wall clock at the partner's end, then snap back to the held spot. `sender_clock` reads the partner's spot beside the flight: held, the flight is drawn where its clock stopped; let go, by the spot's clock when that is a quarter second or more off the flight's.
- `-- nettest` holds all three: two flights under way told to a late joiner whole, its clock run on; a held clock drawn where it stopped and then by the spot's clock; the ride with world 0 and the spin-down with world 1 at a clock 10 s behind.

### Protocol 18: joining a fight late, stunned, and the party's size (Nov 5)

(17 was feat/fast-flight's, above. The two landed together, so 18 carries both, and a version 17 partner, with the fast flights and no stun, is turned away too in `_refusal_tests`.)

Jon, Nov 5: *"They would enter the fight with a stunned condition until the enemy's turn is over (even if they join right at the end of the enemy's turn)."* and *"If other players in co op join on the FIRST player's turn of a fight they are not stunned."* On the host the enemy's turn takes no time (the last END TURN swings and moves the turn in one go), so every join lands in some turn's players' phase. **Turn 1's never stuns**, however much has happened in it, which also covers the same-second race. **Any later join is stunned until that turn's enemy turn is over**, at its very start too. `SharedFight.join` puts the ship in `stunned` and in `ended`, so the turn never waits on it and `waiting_on` never names it; its own END TURN is refused; `advance` clears every stun at once; `leave` takes it out of all three lists. The list rides the whole-fight push as `"stun"` (read only for ships in the crew).

A stunned ship **can be shot** (J2 A): it is in the crew, so `_who_gets_hit` weighs it by heat like anyone, and it has no block or brace. That opened a race the review had found: counted as ended, the joiner can be swung at by a partner's END TURN in the same host frame as its seat, before its Combat is listening. `open_fight` marks the fight it is asking about (`_asking_at`), `_enemy_swings` holds swings for it (`_held_swings`), and `Combat.begin` plays them (`take_held_swings`, "Rustjaw Cutter hit you as you arrived.") before deciding between a hand and the stun. On the guest, a stunned `Combat` deals nothing and shuts END TURN, HAIL, FLEE and every card; the turn moving clears it, runs the overheat check once for the turn sat out, logs "Your turn." and deals the hand. A party lost while stunned is taken like a party lost while waiting: the enemy's turn here, then the hand.

**Nothing grows when a ship walks in any more** (J3, replaced by Jon, Nov 5: *"increase the difficulty of enemy ships globally depending on how many players are in the multiplayer game ... ship strength and loot pools are increased as the playercount increases."*). Every fight is built for the players in the game (`PartyScale`: hull x `1 + HULL_PER (n - 1)`, pay x `1 + LOOT_PER (n - 1)`), wherever they are. The count is the host's roster (`party_count`, pushed whole, 1 alone or off the dive's galaxy), less a pilot who died (its build says `dead`) and one whose last presence in the dive said no jumps here (`away`: gone to a NEW RUN's galaxy, or a late joiner not yet in this one), so a ship left flying alone meets one ship's hulls. A fight says the count it was built for (`SharedFight.party`, `"party"`), which a drop or a join mid-fight never changes; the next fight takes the new count. An ask says the asker's count, and the host scales its hull to its own if a roster push was still on its way. `CREW_SHARE` is gone.

**The numbers, measured** (`-- sheet=PartySize`, 150 runs a row, Graevor medium starter kits, the Custodian at 20 jumps with hull 160 ships). `HULL_PER` 1.1 keeps the party's fight length at the solo one (cutter 8.7 rounds alone, 8.5 for two, 8.3 for four; lancer 13.6, 12.4, 11.9; a lancer and cutter pack 11.7, 12.8, 12.2; the Custodian 18.9, 19.0, 18.8). Win rates do not come back down with hull alone: the enemy's fire is split across the party, so a pack that a lone starter beats 59% of the time, two ships beat 100% even at `h` 2.5 (21.8 rounds), and the Custodian goes from 69% to 100%. Matching the win rate needs more than hull, which the Nov 3 ruling rules out, so `HULL_PER` is set on length. The other side of the global rule: a ship fighting alone in a party's game meets the party's hull, and a starter kit loses a two-player pack every time (lancer alone for four: 3% won). `LOOT_PER` 1.0: one more share per player, so a party splitting every wreck and event evenly is each paid what a lone pilot is. Pay covers wreck credits, parts and exotics (`roll_wreck`), event money (`OptionTable.purse`) and parts (`OptionTable.pay`), materials (`Run.add_material`) and derelict salvage. The Custodian is still one per galaxy: `hull_at(galaxy count)` x `PartyScale.hull(n)`, the same for every pilot, late joiners too; the badge reads jumps only, so it is unchanged.

**A JOIN after the kill opens nothing** (the hole slice 1 left): a start that found a partner's fight here asks `join_only`, and a host that finds that fight over sends it back with `_no_fight_to`; the guest goes back to LOCAL with "The fight ended before you got there." A plain start there after the kill still opens a new fight, as it always has.

What this adds to `NetSession.gd`, for the merge with fast-flight's 17: the PROTOCOL header entry and `PROTOCOL = 18`; the fields `forced_target`, `_asking_at`, `_held_swings`, `_no_fight_at`; `party_count()`; `_open_fight_at_host` with two more arguments (`players`, `join_only`), `release_asks` passing them, and the RPC `_no_fight_to`; `_enemy_swings` holding and `take_held_swings`; `open_fight`'s `join_only` and its wait; `_open_or_join`'s `players`/`join_only` branches and `_scaled`; `PartyScale.solo_hull` in `_apply_leave` and `_swing`; and `forced_target` in `_who_gets_hit`.

A version 16 partner reads no stun, deals itself a hand and waits on a turn that has moved on, and grows every fight it walks into, so it is refused at the door. `-- nettest` (`_stun_rules_test`, `_stun_net_test`, `_party_scale_rules_test`, `_party_scale_net_test`), `-- sheet=MidJoinTest` (slice 2) and `tools/cofight.sh late` (the guest walks in on turn 2) hold it.

### Protocol 19: the dive carries the host's ascension level (Nov 8)

Jon, Nov 8: *"ONLY have the hellbender show up on Ascention 7+."* A run now has an ascension level (`Run.ascension`, 0 until the ladder is built), and the Hellbender spawns only at `RunState.HELLBENDER_ASCENSION` (7) and up. Whether the galaxy has a rival is a fact of the galaxy, so the level is the host's to say, like the seed and the unlocks: `launch_dive` reads `Run.ascension_for_new_run()` and sends it as `_begin_dive`'s third argument; `_apply_dive` keeps it as `dive_ascension`, the late-join door sends it too, and `ascension_for_new_run` returns it on every machine while DIVING. A version 18 partner would call `_begin_dive` one argument short, so it is refused at the door. The host starts a level-7 dive with `-- asc=7` (no picker yet). `-- nettest` checks every client and the late joiner get the host's level; `tools/cofight.sh hellbender` runs its host at 7 and checks the guest's rival came with it.

### Protocol 25: a lost ship is a wreck a partner tows (Dec 2)

Jon, Dec 2: in co-op a ship lost is DISABLED, a wreck where it stopped, while a partner is still flying (`Net.revive_open`). A partner in that system presses HITCH on the map; the host keeps `tows` (wreck to tower), moves the wreck with its tower's presence and tells it (`_tow_moved_to`), and when the tower reaches a station's system tells it `_tow_repaired_to`: 1/4 hull, free. The tower pays 2x fuel a jump (`RunState.TOW_FUEL`) and can UNHITCH at any time. When every ship in the dive is dead in its build, the host tells each wreck `_party_lost_to` and their runs end as a death. Six new messages, so a 24 build is refused at the door. The disabled pilot's run is held in its own process, unsaved, until the repair. docs/why/NetSession.md#tows; `-- sheet=ReviveTest`.

### Protocol 26: all seven manufacturers renamed (Dec 9 to 12)

Jon, Dec 9 to 12: every manufacturer was renamed, internal ids and all, after a license check before the Steam page (Korvan, Solari, Probate, Redline, Cygnet, Verity and Calyx are Graevor, Pyrath, Orvaken, Rasken, Heskard, Elitaris and Vitrene). No message changed, but the ids inside them did (a hull's and a part's manufacturer, the dive's unlocks, every material named for a manufacturer), so a 25 build is refused at the door instead of drawing a partner as Graevor's hull and dropping its parts. One raise for the whole rename. docs/why/NetSession.md#protocol-versions.

### Eight seats, flown before the number was raised

`NetTransport.MAX_PLAYERS` is eight. It was four, and the way it was raised is
the point: `tools/coplay.sh 6` put six windows in one party on one code before
the constant was called shippable. Six ships readied, one seed, the same 161
systems on every machine, no errors in any of the six logs.

**Nothing in the session layer had an opinion.** The seed is one integer however
many machines receive it. Seat salting is `_mix(base, seat)` for any seat.
Claims, the bag and `SharedFight.crew` are lists that got longer. That is what
the layer was built for and it is the least surprising result here.

**The interface had two, and both were the same bug.** The lobby roster had no
scroll, so at about six ships READY and LAUNCH DIVE walked off the bottom of a
540px viewport — the six-ship party above could only be launched because `auto`
pressed the button programmatically. And the convoy strip is a fixed-height
column: three rows of 118 against the 378 the arena leaves. Photographed at
seven, the fourth ship was cut in half by the quiet strip and the last three
were not drawn at all, silently.

The strip is now **three places rather than three ships** — when more ships are
here than there are places, the last place holds a `+N MORE` chip instead of a
hull. A counter beside three hulls does not fit; the block goes ten rows over
and, because the column is centred, spends half of that writing the first
partner's name across the name of the system.

**Two constants, and they must agree.** `NetTransport.MAX_PLAYERS` and
`MAX_PLAYERS` in `relay/src/index.js`. Both ends police the door independently,
so a mismatch is a player the relay admits and the host then turns away, which
reads to them as a random disconnect.

**What is allowed and not tuned:** `PartyScale` is linear with no ceiling and
was measured at two to four. An eight-player custodian is 200 × 8.7 hull early,
up to 400 × 8.7 (3,480) from jump 33, since it grows with the lead ship's jumps
and the party's size. That is against eight hands of cards. The cap permits that fight; nobody has played it.

And one cost worth naming before it is discovered on a bill: `_push_roster_to`
sends the **whole** roster to **everyone** on any change, and every slot carries
a full `ShipBuild`. That is O(n²) per presence change, and presence changes
whenever anybody's hull or heat moves. At four it is invisible. At eight it is
four times the traffic for twice the party, on a relay where Cloudflare bills 20
incoming messages as one request.

### The party page

`PartyScreen`, on the HUD beside SECTOR and STARCHART, hidden when there is no
party. Every ship in the party with its hull drawn, its hull points, its heat
against **its own cap**, the system it is in, and whether it is in a fight.

**Not one new message was added to build it.** A roster slot has carried the
ship, the gauges and the position since the convoy strip needed them, and that
is the test of whether a screen deserves to exist: one that needs a new channel
is a feature, one assembled out of facts the party already agrees on is a view.

It scrolls, so it has no opinion about party size — which is what lets the
convoy strip keep the job it is good at (who is in this room, at a glance,
without leaving the sector) and hand off the one it cannot do.

What it deliberately does not show is anything `ShipBuild` does not already
carry. No cards, no affixes, no fuel, no credits. `coop-design.md`'s first
pillar is that the wallets stay separate; what the party shares is exposure, and
exposure is hull, heat, position and contact.

### Two processes, one galaxy

The end of the chain, run for real rather than argued:

```
$ godot --path . -- lobby host auto
[lobby] code DR2M-08BB-TD49
[lobby] 2/4  PILOT-839* PILOT-228*
[lobby] dive on seed 1290740162
[lobby] galaxy ESO 1342 (The Burning Harvest) — 190 systems

$ godot --path . -- lobby join DR2M-08BB-TD49 auto
[lobby] connecting
[lobby] 2/4  PILOT-839* PILOT-228*
[lobby] dive on seed 1290740162
[lobby] galaxy ESO 1342 (The Burning Harvest) — 190 systems
```

Two operating-system processes, one code typed between them, and the same 190
systems on both. **Nothing about that galaxy was sent.** One 32-bit number
crossed the wire and both machines built the rest from it — which is the entire
reason the RNG work came before the netcode, and the thing that would have been
impossible to add afterwards.

What it was not, at that point: a game. There were no gameplay messages above the seed, so from
the moment both sectors draw, the two runs diverge the instant either player
does anything. See the table above.

### The test

The trick that puts every peer in one process is `SceneMultiplayer.root_path`. Each peer gets its own branch under the tree root and its own `MultiplayerAPI` rooted there, so every peer's `NetSession` answers to the same relative path while living at a different absolute one. Without it this needs one process per peer and cannot run in CI.

It proves: codes round-trip and refuse typos; a full party forms and the roster reaches every machine; both version refusals fire with readable text; the seat past the last is turned away in words; a launch puts one seed on every machine; and losing the host is reported rather than swallowed. The party size is read from `NetTransport.MAX_PLAYERS` rather than written down here, so raising the cap raises what the test proves.

It does **not** prove that any of it works through a NAT. Nothing that runs on one machine can, and pretending otherwise is how the direct transport gets shipped as if it were finished.

---

## 5. What stands between this and playable co-op

The session layer is the part that is hard to change later, which is why it is built first. It is not the expensive part. From `coop-design.md` §15, measured against `main`:

| | Why it blocks | Size |
|---|---|---|
| ~~**RNG determinism**~~ | ✅ **Done.** The seed `_begin_dive` sends is now honoured: `Rng` puts one galaxy, one map and one set of shelves on every machine that shares it. | Was the top item. See `Rng.gd` and `-- rngtest` |
| **`Run` is a singleton** | Over 2,000 references in 75 files (Oct 20). A host holding four ships needs four of it. | Largest single item; gates most of the rest |
| **Gameplay messages** | Several exist, among them these three. A roster slot carries the ship each player is flying and the system they are in; the host holds which OPTIONS the party has consumed and who took each one; and the host owns the enemy in any fight more than one ship is in. Still missing: the shared heat field on the map, the shared fuel tank, danger tracking the deepest ship. | Real work, but `Combat` is already UI-free and already headless. §7 is now cheap — every position is already on the wire |
| ~~**Lobby UI**~~ | ✅ **Done.** `LobbyScreen` — host, code, COPY/PASTE, join, roster, ready, launch. Reached from the title screen under **FLY TOGETHER**; the `-- lobby host` / `-- lobby join CODE` / `auto` flags exist to test it, not to use it. | Two processes have now formed a party and landed in the same galaxy. See below |
| ~~**§0's gate**~~ | Closed by ruling: `coop-design.md` §0 reversed its own conclusion, so heat is not required to gate reward. | None |

**Determinism is done.** It was the only item on that list that paid for itself before a second player existed, and it did: `-- seed N` replays a run exactly, and `-- sim seed=N` makes a whole balance sweep reproducible.

**The `Run` singleton is now the top item**, and the lobby screen is the cheapest.

---

## 6. Rulings still open

| # | Ruling | Blocks |
|---|---|---|
| N1 | Rendezvous, Steam, or EOS as the second transport | Nothing yet — that is the point of `NetTransport`. It becomes urgent at the first outside playtest |
| ~~N2~~ | ~~Does the host simulate all four ships, or does each client simulate its own and report?~~ — **ANSWERED, for combat: neither.** The host owns the CONTESTED object and each client owns its own ship. In a fight the contested object is the enemy, so that is all the host holds. It is the answer that needed no `Run` refactor, and it generalises: the shared fuel tank and the summed heat field are the same shape. | Closed for combat. Still open for anything a client could lie about — the game is trusted-peer today |
| N3 | Can a party survive the host dropping? | Migration is expensive; "the dive ends" may be the honest answer for a 30–60 minute session |
| N4 | Does a dropped player rejoin the same dive, and how? | Interacts with the wreck rules in `coop-design.md` §10 |
| N5 | Is the content fingerprint strict enough to block mods, or should it warn and continue? | Mod support, later |
| N6 | Reconnect after a Durable Object restart — does the client rejoin silently, or does the dive end? | §2. A 30–60 minute session is long enough that this will happen to somebody |

---

## 7. The ninth seat: a ship nobody is sitting in front of

`godot --headless --path . -- bot join ABC-123`, or `tools/bot.sh`.

A bot joins by lobby code exactly like a person: it reaches the relay, gets a
peer id, readies, waits for the dive and then rolls its own chassis on the
party's galaxy. From that moment it holds its own `Run` — its own hull, hold,
heat, credits and `Rng` seat. Nothing anywhere in the session layer knows or
cares that the pilot is a program, and that is not a flourish, it is the only
design available: `Run` is a singleton, so one process holds exactly one ship.

### Why not just read the relay

This is the obvious cheaper idea and it deserves a straight answer, because it
fails twice.

`relay/src/index.js` never opens a payload. The whole of its handling of a
gameplay frame is: check byte 0 is `T_DATA`, overwrite `from` with the real
sender id, forward. What is on that socket is Godot's binary multiplayer
serialisation and nothing else, so "read Cloudflare" means reimplementing the
engine's serialiser against a format that is an engine implementation detail.

And the relay holds no game state **on purpose** — see §2. The Durable Object
must hibernate or it bills for wall-clock time, so anything that keeps it awake
or accumulates state turns a free relay into a metered one. Adding a readable
mirror of the fight there is not a small change to a dumb pipe; it is a
different service with a different bill.

Even granting both, the relay cannot invent a peer. The result would be a
spectator with no ship, no hold and no cards — able to narrate a fight and not
to be in one. **The seat is the feature.**

### The price

`NetTransport.MAX_PLAYERS` bounds the party and the relay's door policy enforces
it, so a bot in the party means one fewer human. There is no spectator slot to
hide in, and adding one would mean the relay counting something it deliberately
does not count.

Deliberately without the number. This said "four" and kept saying it after the
cap became eight, alongside the same sentence in `BotPilot.gd` and a `NetTest`
that asserted a four-seat party in nine places. Prose that restates a constant
is a copy of it that nothing checks.

### Where the decisions come from

The brain is behind a mailbox: two files in a directory. Before every decision
the ship writes `board.json` — the fight, the hand, the enemy's telegraphed
intent, the systems in range and what each costs, the shelf and who has already
bought from it — and waits for `move.json` holding `{"seq": N, "do": "play 2"}`.
Every board lists the moves that are actually legal, so a brain never has to
infer legality and never has to spell an illegal move.

Files rather than a socket: Godot has no HTTP server, so a socket means
hand-rolling one and a protocol to talk to a process on the same machine. Two
files need neither, and **anything that can write a file can play** — a shell
one-liner, `tools/crew-mcp.mjs` (an MCP server, so a Claude session can play
without a shell), or a person with a text editor. The whole conversation is on
disk afterwards to read back.

`seq` is what makes an answer belong to a board. Every push carries a number and
every move must quote it; a move written about a hand that has since been played
is dropped rather than clamped, because it is not a wrong move, it is a move
about a different game.

### The shot clock

**`SharedFight.end_turn()` is a barrier.** The enemy does not swing until every
ship in the fight has ended its turn, so a bot that is still thinking is three
other people watching a static screen — and a brain with a language model behind
it answers in seconds and occasionally in minutes.

So: the board is offered, an answer is waited for, and when the clock runs out
`Policy` — the simulator's competent-player model, the one the merge gate
measures — plays the turn and the fight moves on. The bot is allowed to be slow.
It is not allowed to be slow at everybody else.

### Following, and holding

A bot with `follow` flies toward the party instead of off on its own dive. Both
halves of that rule were arrived at by flying it wrong first.

A headless ship plays a complete run in about forty seconds; a person takes an
hour. A bot that only ever moves *toward* the party therefore arrives at their
system, wins the fight, and is four jumps deeper before anybody lands — two
ships visiting exactly the same systems and never once meeting. So **holding is
a move**: a following ship does not leave a system somebody is in, and does not
jump anywhere that does not close the distance.

And two ships that both follow *the nearest partner* mirror each other exactly:
A leaves, B follows, A sees B gone and follows back, and the pair bounce between
two stars until the tank runs dry. Flown, at system 7, until both stranded. Seat
order breaks it — **a wingman follows the seats that arrived before it**, so
seat 0 leads and never follows, which is also the human who opened the party.

Holding expires, but on `patience` seconds of *nothing happening* rather than on
the wait itself: the clock resets on anybody moving, arriving, leaving, or
opening a fight. A person picking over a station shelf looks exactly like a
person who has closed the lid, and of the two mistakes, abandoning somebody
mid-shop is the worse one.

### What is proved, and what is not

Flown, not argued — two processes on a real lobby code:

- A bot joins a party, rolls a chassis on the shared galaxy at its own `Rng`
  seat, flies the map, fights, shops and dies of its own decisions.
- The mailbox round-trips: a board is offered, a move comes back, the ship obeys
  it, and the resulting board is the one that move produced.
- The shot clock fires and `Policy` takes the turn — seventeen boards, seventeen
  timeouts, one complete run.
- Two ships end up in **one** fight: the enemy grew from 18 hull to 29 when the
  second arrived, both ships named the other in the crew, and the same kill paid
  both.
- `tools/crew-mcp.mjs` drives all of it over MCP.

Not proved: any of it through a NAT, and none of it is in the merge gate — for
the same reason `tools/cofight.sh` is not. It needs two live processes and a
party, and the gate runs neither.

---
