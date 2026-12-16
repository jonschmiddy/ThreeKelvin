The reasoning behind the on-ship gun pictures (`tkg/scripts/data/ShipGun.gd`, made by `tkg/art/tools/ship_guns.py`); each heading is referenced by a `Why:` line.

## Pyrath guns

Pyrath's seven guns (Nov 20) are drawn in the hulls' lit bronze: brass highlights, and
thin orange glows in coils, muzzles and vents. Two of `ship_guns.py`'s Graevor steps broke
them, so a gun's entry in the artist's guns.json can turn them off:

- `"own_colours": true`: after the area shrink each pixel takes the drawing's own nearest
  colour, weighing saturation (`shrink_own`), instead of a 24-colour median cut, which
  merged the glows into the bronze round them. The lamp stamp (`lights`) is skipped: on
  bronze, every bright warm brass highlight read as a lamp and came back as a white speck.
- `"relight": false`: the belly copy is a plain vertical flip. The faces relight splashed
  orange across the breeches (plasma, ventcan, heliostat, sunspot); Jon, Nov 20: "The flipped
  versions' colorations are really weird and don't make sense".

`ship_guns.py SRC --keep` installs a folder's guns alongside the ones already installed,
so Pyrath's guns go in without reinstalling Graevor's from their sources.

## Manufacturer-drawn yard guns

The three unbranded yard guns (Mining Laser, Slug Thrower, Cutting Torch) stand on any hull,
so on a Graevor or Pyrath hull they are drawn in that manufacturer's colours (Jon, Nov 23: pick B of
A palette map, B map plus manufacturer detail, C PixelLab redraw; the decision sheet in tk-scratch). In play
the gun stays unbranded: same rules, name, hold icon and card. Only the picture on the hull
changes.

- `art/tools/manufacturer_guns.py` makes each manufacturer's copy in code from the installed plain gun, at 0
  generations: every pixel goes to the manufacturer's ramp at its own brightness, then the manufacturer's detail
  is drawn at whole pixels. Graevor gets a steel collar, rivets and a hazard stencil in the hull band's
  colour. Pyrath gets brass bands, a furnace vent, muzzle soot and a warm lens. The detail is
  placed per gun (`GEO`) and lit from above on both sides. `ship_guns.py` runs it after every
  install, so the copies follow the plain gun.
- Each manufacturer's copies sit in their own folder, `art/sprites/guns/<manufacturer>/`, with a `guns.json`
  laid out like the plain table: same files, same canvases, same anchors. The plain table
  stays exactly as `mount_placer.py` and the tests read it, and a manufacturer without copies (the
  other five, for now) needs no entry.
- `ShipGun.of(id, side, manufacturer)` tries the manufacturer's table, then the plain one. `MountPoints.gun_for`
  passes the hull's manufacturer only for an unbranded weapon, so a branded gun keeps its own
  picture on any hull. An unbranded gun with no manufacturer copy falls back to the plain
  picture, or to none: the Singing Core, a precursor relic, has only its hold icon.

## Orvaken parts

Orvaken's pictures (Nov 30) come from Jon's picked module drawings, exported with a manifest
(the picks export in tk-scratch, `art/modules_final`: key, cells, facing, mount point in drawn pixels).
`art/tools/orvaken_parts.py SRC [CARDS]` installs all 25 parts (Dec 4, plan step 5; the first seven
Nov 30), and with CARDS (`art/cards_final`, the locked card pictures and their manifest) the 44 card
pictures, each copied as it is to its card's art key. `PARTS` maps a drawing's key to a module id:
three keys, `torch`, `keel` and `bulkhead`, are other parts' ids, so those parts are `breakertorch`,
`keelsaw` and `donorbulkhead` and nothing is installed by key.

- Every picture is shrunk from the big drawing, never redrawn (Jon, Nov 19, the hold icons). Each
  pixel takes the drawing's own nearest colour (`ship_guns.shrink_own`), so the weld glow and the
  green LEDs survive the shrink, as Pyrath's glows did.
- The guns go through `ship_guns.install(..., keep_others=True)` as Pyrath's did: `own_colours`
  and a plain vertical flip for the belly (`relight: false`). Each is scaled to stand as long as
  a Graevor gun of the same cells (0.6 of 52 px a cell). The manifest's mount is the foot's own
  row; the install's anchor is the row past it.
- The yard guns' Orvaken copies (`manufacturer_guns.py`): the hull's warm grey steel, a lapped
  rust patch riveted over the housing with an orange-hot weld bead down its seam, and a
  faded-red clamp band on the barrel, all sampled from the three Nov 29 hulls.
- On a belly mount the Tear-Down Rig is its top picture flipped upside down, like every gun (Jon,
  Dec 1, in the Mount Placer: "it needs to be upside down"). A Nov 30 round hung it upright from its
  top edge instead; that rule (`"belly": "hang"`) is gone.
- The launch gun rests on solid hull, as the yard's posts do: nothing past its contact row over
  air, its foot at the mount within a row of the hull (GunOverlapTest, and the Mount Placer's red
  tint). The Breaker Cannon was first stood with its blade hanging under its body onto the hull,
  which hung over air on every Orvaken nose; a Nov 30 round sank the light's front mount 9 rows to
  seat it. Jon, Dec 1: "The blade should sit away from the ships". The cannon is now drawn blade out
  on every mount (`orvaken_parts.py` BLADE_OUT: the drawing is its belly picture, the top its flip),
  its body on the hull, so the sunk mount, the "seat" option and the pending list are gone.
- Jon sets the mounts himself (Nov 30) on the Mount Placer he used for Graevor and Pyrath
  (`art/tools/mount_placer.py orvaken`, https://claude.ai/artifact/UwYwoecGpsQc7pZiHanj88). The
  yard guns there wear the manufacturer's paint, and a gun is tinted red where it hangs over air by
  GunOverlapTest's seat rule. The rule's foot is the gun's contact row at the mount (the anchor
  column and one either side): a barrel reaching past the nose is no fault, as Jon approved on
  Graevor and Pyrath; the first rule took the whole row and tinted every long gun on a nose. Its saves (db collection `rigs`, or rigging-orvaken.json) go in through
  `art/tools/apply_mounts.py SAVED --check`, not `read_rig.py --apply`: Orvaken's mounts live in
  orvaken_hulls.py's MOUNTS, which re-splices HULL_MOUNTS, so they are written there (weapons as
  column, side, row) and the seat, mounts and stands tests run after.
- The five guns of Dec 4 (Breaker Torch, Pry Jaws, Scrap Driver, Hopper Gun, Keel Saw) are each
  drawn facing the nose and standing on their base, so the drawing is the top picture and the belly
  its flip, as the rig. Their anchor is the manifest's mount, which is their seat on any mount, but
  the Keel Saw's (below). They
  stood on Jon's Dec 1 mounts, placed for the cannon and the rig, until he placed Orvaken's mounts
  again with all seven in the Mount Placer (Dec 4): both of the light's guns hang under it now, the
  medium's three moved a few pixels, the heavy kept its four. Each alone on every mount of the three hulls
  (`GunClipTest manufacturer=orvaken ids=<one>`) found two older faults, fixed beside them: the
  refit page's window left no room for the ship's bob (ShipScreen.md, Bob room), and the ship-loss
  picture ran through the Wrecker's nose, its canvas's last column (ShipLoss.md, A clear edge).
  `GunSheet ids=breakertorch,pry,bailiff,hopper,keelsaw every` draws each on every mount.
- The Pry Jaws' boom ends in the round pivot hub of the r6 inpaint, which the shrink keeps (Nov 30:
  the chopped end looked bad). The Keel Saw's disc is at its nose end, so it cuts ahead of the ship;
  the disc is as tall as its spine, from the deck line up, so no flip puts it on the far side of the
  spine the way the cannon's blade is: over the hull, its lowest teeth reach the deck line, past the
  bow they are clear. Where it stands is the Mount Placer's, Jon's.
- The Keel Saw stands on two legs, and its seat is the middle of the gap between them (Jon, Dec 4, in
  the Mount Placer: "center the center of the mounting point for keel haul on the space between the
  two legs"). The manifest's mount was right of it, by the right leg, under the disc's hub. Its feet
  are x 25-47 and 92-108 on the drawing's row 50; `SEAT` gives (69, 52), which the shrink puts at
  (52, 39) on the 125x39 top picture, x in the gap between the shrunk feet (19-35, 70-82), and the
  belly's (52, 0). The y is the row past the picture's last row, as the manifest's was: the disc's
  lowest teeth are a row below the feet, and a seat on the row under the feet (52, 38) put them past the
  contact row, so the placer's tint read them over air wherever the hull dips under the disc and a
  hull-edge mount was only valid sunk into the hull (Jon, Dec 4: "way closer to the ship"). The feet
  stand a pixel off the hull, as before. The foot check looks at the anchor column, the gap, so it
  reads no foot there: the Keel Saw seated on the hull's edge (the placer's E) is valid at every mount.
- The 20 px sprite runs to its box's edge, but the Scrap Chute's pipe end fills the top-right corner
  the AUGMENTED wedge is drawn on (AttrTest: 5.2% of its art hidden at 1x, against 5%), so that one
  keeps a clear pixel round it (`SPRITE_MARGIN`).

## Sharp guns

The refit view draws your ship at 2x. Every other part there is drawn at one game pixel a
pixel, from its 40 px storage picture, so it looks sharp. A gun was its ship picture doubled,
every pixel a 2x2 block, and looked blocky beside them (Jon: "They're blurry compared to the
rest of the high res modules"). Jon approved the fix on Dec 15 from renders of all three
manufacturers' heavies: each gun has a second picture, about twice its ship picture, drawn
wherever the ship is at an even scale of 2 or more.

- Why exactly 2x: the gun has to stand where it stood and be the same size. At 2x the sharp
  picture is drawn at half the scale (one of its pixels is one game pixel), so its box on
  screen is the old box. Hover, pick-up and the leaders use `MountPoints.part_rect`, which
  gives the sharp box at those scales, so they all agree. At an odd or fractional scale the
  half-scale picture would land on half pixels, so 1x (LOCAL, the map, the yards) keeps the
  ship picture.
- Where they come from: 16 guns were redrawn by hand at exactly twice the ship picture's ink,
  from the drawing Jon picked (the brief and the review sheets are in tk-scratch/guns_big).
  Each stands on a canvas twice the ship picture's, so its anchor is twice the ship anchor.
- Seven drawings are used as drawn: Pyrath's Ember Lance, Heliostat Lance, Overpressure Cannon,
  Plasma Lance and Thermal Purge Cannon, and Orvaken's Breaker Torch and Pry Jaws. Each was
  already within about 5% of twice its ship picture (0.947 to 1.024 of its width), and
  resampling it that little would blur every column. Its anchor is the drawn anchor (the ship
  anchor over the shrink), so it lands within a few pixels of where the ship picture did.
- `art/tools/ship_guns_hi.py [SRC_DIR]` installs them after `ship_guns.py`. SRC_DIR (default
  tk-scratch/guns_big/src) holds the big picture of the side each gun was drawn for and a
  guns.json saying how it was made. The other side is made as `ship_guns.py` makes it: relit
  or a plain flip, the lettering stamped back upright (its boxes scaled from the drawing), the
  outline closed and the lights stamped back. It writes `art/sprites/guns/hi/` and, for the
  yard guns, `art/sprites/guns/<manufacturer>/hi/` (`manufacturer_guns.manufacturer_gun_hi`:
  the same recipe, each detail twice as big). Each folder's `guns.json` is laid out like the
  ship picture's, its anchors in the sharp picture's pixels.
- `ShipGun` loads the sharp picture with the ship picture, from the `hi/` folder beside the
  table it came from, so a manufacturer's copy gets that manufacturer's sharp copy. A gun with
  none keeps `hi` null and is drawn from its ship picture at every scale.
- GunOverlapTest checks every gun side and copy has one, twice the ship picture (the seven
  drawings within 6%), and that `MountPoints` draws it only at 2x and 4x.
