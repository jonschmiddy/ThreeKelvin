# ShipRoomOld

The Old hangar (Mothball racks): the room a locked manufacturer's three tarped ships wait in. Jon approved the
film `tk-scratch/shipselect/life2/old/A16.mp4` on Nov 24 and then asked for A17's lamp ("there is a bit of
light on the floor of old when the lights are off"). The film's code is the source of truth:
`life2/old/A5.py` (TK_VARIANT=A17), `oldbase.py`, `tarp_wind.py`, `gen/old7.py`, `gen/stands8.py`. Everything
static is exported from that code by `tk-scratch/shipselect/port/old/export.py`, so it matches the film exactly.

## two-layers

The hangar is lit as two layers. `amb.png` is the ambient light alone (the cool `(0.19, 0.19, 0.23)` with
its rise to the wall's foot); `lamp.png` is the lamp's own light (the cone up the back wall, the floor pool,
the glow at the mouth, the spill onto the side berths and the heavy tarp's shade under it), lamp on minus
ambient. Both are the film's stepped maps (6 levels, the film's 2x2 dither), stored x48 so each step is a
whole byte. A frame is `albedo x (ambient + lamp x level)`: with the lamp out (level 0) it is the ambient
frame exactly, with nothing lamp-shaped left. That was A17's fix: A16 dimmed each pixel by a "lamp share"
measured on a picture that had the A11 floor lift and a palette baked in, so a warm remnant of the pool stayed.

- The A11 floor lift (rows 378-439, the lamp-lit floor running down to the floor's own level over 56 rows
  instead of stopping dead at the berth lips) is the lamp's: it multiplies lamp-on light by `f`, so it goes
  on and off with the lamp. `f` (1 to 5.1) rides in `lamp.png`'s alpha as `255 - (f - 1) x 48`.
- The lamp's box (rows 0-30, x 459-500 since Dec 8's move, `centred`) has no ambient: its housing goes dark with the bulb. The bulb's
  pixels (`emissive.png`) are drawn times the level.
- The bulb's glow is the film's halo: 4 stepped levels round the mouth, the top 40 % of each step dithered,
  screened on in the sodium colour `(255, 208, 142)` times `min(1, level)`.
- Posts, hoses and anything standing in the room are lit as the room is at their pixels (they were albedo in
  the film). Tarps are lit as the film lit sprites: `rgb x (0.35 + 0.5 clip(L, 0, 1)) x rows`, rows 1.08 at
  the posed sprite's top to 0.78 at its foot, with the same blended light.

YardFront's fade into the band blends toward the room's near-black `(9, 8, 7)` over the room after this, so a
dimmed room fades with no edge.

## the-lamp

The lamp is A17's schedule on the film's 10 s loop (`A5.lamp`): two long outages (2.05 s for 0.75 s, 5.55 s for
1.30 s) at level 0, each stuttering back on frame by frame; five bursts of flickers; and a steady hum of
`1 + 0.018 sin(2 pi 3t/10) + 0.012 sin(2 pi 7t/10 + 1)`. Frames are 30 fps steps (`round((t - t0) x 30)`), so a
flicker lasts as long as it did in the film at any frame rate. The level multiplies after the stepping, so no
band edge ever moves. A launch's beat (`lamp_k`) multiplies it too.

Jon, Dec 5: "Can we have the light flashing and the water drips a bit slower for the OLD? It's just too busy for an
empty room. Maybe 1/3 as much. Both visually and audio-wise." The flashing a viewer sees is every drop of the lamp's
step: the outages, their stutters back on and the bursts (22 drops a lap), with the brownout as a slower sag. The
schedule is kept as the film's, in four bouts (`BOUTS`): the 1.30 s burst into the first outage, its stutter back
and the 3.10 s blink; the brownout at 3.25 s; the 4.70 s burst into the second outage, its stutter and the 7.40 s
burst; the lone 8.90 s flicker. Each bout starts SPREAD (3) times as far into the lamp's own 30 s cycle (`LAMP`) as
it did in the 10 s loop (`spread_at`: 3.90, 9.75, 14.10, 26.70 s) and plays frame for frame as before, so the flicker
still runs into its outage and only the calm between bouts is longer. Spreading every event three times apart
instead would have pulled each flicker 2 to 5 s away from the outage it leads into, which was the lamp's character.
The wind and the dust keep the 10 s loop (the dust's tracks are 300 frames). The sounds follow on their own: the
cues are read off `lamp_step` and `dip_at`, and the buzz is rebuilt on the 30 s cycle (`HangarSound.md#flicker-and-buzz`).
RoomAtmosTest counts the drops over 90 s (66, was 198) and the brownouts (3, was 9) and checks every frame of each
bout against the film's.

## dust

The dust is the film's own: A5's 700 far motes (behind the tarps), 400 mid motes (a quarter of them flakes that
glint once or twice a loop), 18 near motes with two dimmer halo pixels, and the dust a gust shakes off each tarp's
top as it reaches it (a kick up, a sink down the face, a drift outward). `export.py` runs the film's code and keeps
each mote's track: its pixel each frame (the film's slow ellipse, snapped with hysteresis so it never steps back
and forth) and its brightness there (how lit the air is at that pixel, its glint, its fade). A mote is never drawn
where the air is unlit. The game draws them all in one MultiMesh per layer; the shader reads the track at the
frame (30 a second on the 10 s loop, which the film made seamless) and screens the mote onto what is under it in
the sodium colour times the lamp's level, so the dust goes out with the lamp. On a dark frame (the lamp's drawn
level 0) the dust layers are not drawn at all, and the shader discards an unlit mote rather than writing back the
screen copy it read (Jon, Nov 25: "the dust particles should disappear when the light is off"; the copy can be
older than what was drawn over that pixel since, which left specks moving in the dark). HangarSoundTest checks it.

- The far motes are in `under`, so they pass behind the posts as well as the tarps (in the film they were drawn
  over the posts, which were painted into the room). They hang in the air behind the tarps, where the posts are.
- The near and mid motes and the shaken dust are in `above`: over the tarps and under the banners, so they pass
  behind the banners with no masking (the film masked the banner's silhouette by hand, A12).
- Overlapping motes: the film kept the brighter; here the later one is drawn. They rarely overlap.
- The shaken dust starts at Thalpyr's tarps' tops (the film's). Another manufacturer's tarp is the same size with a
  slightly different top edge, so its dust may start a pixel or two off the cloth.

## hoses

Old A's stands are Korvan's cradle gone old (rust ramp, flaked paint, dust on the top edges: the room's
`post.png`), and each post has a dead hydraulic hose off its ram, unplugged, sagging to the floor and lying there
with its open coupling (`gen/stands8.dead_hose`). The film painted the hoses into the room after the stands, so a
hose runs over its post and under the tarp. The game draws the posts itself (`YardStandSet`), so the room adds the
two hose sprites (`hose_l.png`, `hose_r.png`, drawn by the film's own function) into each stand set once the posts
are placed: 9 px out from the post's middle, 40 rows over its feet, after the posts and before the tarp, lit as the
room. A set is rebuilt on every `setup`, which frees them with it.

## wind

The tarps move in the film's air (`tarp_wind.py`, Jon approved it): a hold weight that is nothing where the hull
and the straps hold the cloth and grows down the drape to the hem (more at the loose ends), the gust's two waves
along the drape as it reaches each column (one gust a loop at 1.0 s from the left, 260 px/s, rising 0.35 s, falling
over 1.3 s), a slow breath between gusts, the loose corners flapping at 3.3 Hz, the skirt lifting and the centre
strap pulling up as the gust peaks. Each pixel takes the field's offset in whole pixels, and the fold faces re-shade
toward the lamp by the billow's slope (inside the cloth only, held to +-18 %, and to the cloth's own lightest and
darkest). The tarp's box never moves: only cloth inside its hold field ripples.

`export.py` writes each manufacturer's tarp, dusted as the film dusted Thalpyr's (`old7.dusty_tarp`), padded 6 px each
side and below, with the hold field (weight, loose-end share, strap pull, drape depth) and the cloth's phases and
lightness range in rows under it. `YardStandSet.Tarp.set_wind` draws that texture, and the room's tarp material
works the field out per pixel each frame.

- The film snapped each pixel with hysteresis (a pixel moves once the field is 0.75 past it, and back once it is
  0.25 short), which needs each pixel's last offset. A shader has none, so a pixel here steps at 0.75 both ways:
  the same still cloth when the air is calm, the same whole-pixel steps in a gust, a step back a little later
  than the film's.
- The wind takes nothing while the tarp drops and eases in over 0.6 s once it has settled (its draw colour carries
  it to the shader), so the cloth never jumps when the wind comes on.
- The game's old hem ripple (every 4.2 s) is what the film replaced; it stays for a tarp with no wind texture.

## centred

The film hung the sodium lamp where the PixelLab hall painted it, over its middle bay at x 483 (`oldbase.LX`), while
the floor's berth lines were painted round the stands at 480. Jon, Dec 8, asked for the banners centred on the
screen with the lamp, its cone and its pool over the middle banner, which is now at 480 (`YardBanner.md#centred`).
So the lamp moved 3 px left, with the wall it hangs on: `tk-scratch/yard-polish/tools/shift_old_lamp.py` moved the
back wall's rows 0-212 of `albedo.png` and `amb.png` (the housing, the wall's painted cone, the roller door, the
pipe, the shelves; the floor and its berth lines stayed), all of `lamp.png` and `emissive.png`, and each mote's
base. The shader's `LAMP`, `YardClothLight.SODIUM` and the air's Old scene (its lamp, the housing's heat, the pipe,
the door, the roof's rust) moved with it; the drips and puddles are on the floor and did not. `export.py` still
writes the film's 483: run the shift again after an export. The lamp's sounds still sit at x 483
(`HangarCues`): 3 px of pan, and moving them means a rebake.
