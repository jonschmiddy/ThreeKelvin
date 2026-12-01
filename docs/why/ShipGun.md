The reasoning behind the on-ship gun pictures (`tkg/scripts/data/ShipGun.gd`, made by `tkg/art/tools/ship_guns.py`); each heading is referenced by a `Why:` line.

## Solari guns

Solari's seven guns (Nov 20) are drawn in the hulls' lit bronze: brass highlights, and
thin orange glows in coils, muzzles and vents. Two of `ship_guns.py`'s Korvan steps broke
them, so a gun's entry in the artist's guns.json can turn them off:

- `"own_colours": true`: after the area shrink each pixel takes the drawing's own nearest
  colour, weighing saturation (`shrink_own`), instead of a 24-colour median cut, which
  merged the glows into the bronze round them. The lamp stamp (`lights`) is skipped: on
  bronze, every bright warm brass highlight read as a lamp and came back as a white speck.
- `"relight": false`: the belly copy is a plain vertical flip. The faces relight splashed
  orange across the breeches (plasma, ventcan, heliostat, sunspot); Jon, Nov 20: "The flipped
  versions' colorations are really weird and don't make sense".

`ship_guns.py SRC --keep` installs a folder's guns alongside the ones already installed,
so Solari's guns go in without reinstalling Korvan's from their sources.

## Manufacturer-drawn yard guns

The three unbranded yard guns (Mining Laser, Slug Thrower, Cutting Torch) stand on any hull,
so on a Korvan or Solari hull they are drawn in that manufacturer's colours (Jon, Nov 23: pick B of
A palette map, B map plus manufacturer detail, C PixelLab redraw; the decision sheet in tk-scratch). In play
the gun stays unbranded: same rules, name, hold icon and card. Only the picture on the hull
changes.

- `art/tools/manufacturer_guns.py` makes each manufacturer's copy in code from the installed plain gun, at 0
  generations: every pixel goes to the manufacturer's ramp at its own brightness, then the manufacturer's detail
  is drawn at whole pixels. Korvan gets a steel collar, rivets and a hazard stencil in the hull band's
  colour. Solari gets brass bands, a furnace vent, muzzle soot and a warm lens. The detail is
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

## Probate parts

Probate's pictures (Nov 30) come from Jon's picked module drawings, exported with a manifest
(the picks export in tk-scratch, `art/modules_final`: key, cells, facing, mount point in drawn pixels).
`art/tools/probate_parts.py SRC` installs the parts the game has: Breaker Cannon, Tear-Down Rig,
Salvage Claw, Slag Armor Kit, Field Refinery, Hull Reclamation Rig and Salvaged Trunk Line. The
other eighteen drawings wait for the parts' rules; `PARTS` maps a drawing's key to a module id
(some keys, `torch` and `keel`, are other parts' ids today, so nothing is installed by key).

- Every picture is shrunk from the big drawing, never redrawn (Jon, Nov 19, the hold icons). Each
  pixel takes the drawing's own nearest colour (`ship_guns.shrink_own`), so the weld glow and the
  green LEDs survive the shrink, as Solari's glows did.
- The guns go through `ship_guns.install(..., keep_others=True)` as Solari's did: `own_colours`
  and a plain vertical flip for the belly (`relight: false`). Each is scaled to stand as long as
  a Korvan gun of the same cells (0.6 of 52 px a cell). The manifest's mount is the foot's own
  row; the install's anchor is the row past it.
- The yard guns' Probate copies (`manufacturer_guns.py`): the hull's warm grey steel, a lapped
  rust patch riveted over the housing with an orange-hot weld bead down its seam, and a
  faded-red clamp band on the barrel, all sampled from the three Nov 29 hulls.
- On a belly mount the Tear-Down Rig is its top picture flipped upside down, like every gun (Jon,
  Dec 1, in the Mount Placer: "it needs to be upside down"). A Nov 30 round hung it upright from its
  top edge instead; that rule (`"belly": "hang"`) is gone.
- The launch gun rests on solid hull, as the yard's posts do: nothing past its contact row over
  air, its foot at the mount within a row of the hull (GunOverlapTest, and the Mount Placer's red
  tint). The Breaker Cannon was first stood with its blade hanging under its body onto the hull,
  which hung over air on every Probate nose; a Nov 30 round sank the light's front mount 9 rows to
  seat it. Jon, Dec 1: "The blade should sit away from the ships". The cannon is now drawn blade out
  on every mount (`probate_parts.py` BLADE_OUT: the drawing is its belly picture, the top its flip),
  its body on the hull, so the sunk mount, the "seat" option and the pending list are gone.
- Jon sets the mounts himself (Nov 30) on the Mount Placer he used for Korvan and Solari
  (`art/tools/mount_placer.py probate`, https://claude.ai/artifact/UwYwoecGpsQc7pZiHanj88). The
  yard guns there wear the manufacturer's paint, and a gun is tinted red where it hangs over air by
  GunOverlapTest's seat rule. The rule's foot is the gun's contact row at the mount (the anchor
  column and one either side): a barrel reaching past the nose is no fault, as Jon approved on
  Korvan and Solari; the first rule took the whole row and tinted every long gun on a nose. Its saves (db collection `rigs`, or rigging-probate.json) go in through
  `art/tools/apply_mounts.py SAVED --check`, not `read_rig.py --apply`: Probate's mounts live in
  probate_hulls.py's MOUNTS, which re-splices HULL_MOUNTS, so they are written there (weapons as
  column, side, row) and the seat, mounts and stands tests run after.
