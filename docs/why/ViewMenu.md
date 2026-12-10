The reasoning behind `tkg/scripts/ui/ViewMenu.gd`; each heading is referenced from the code by a `Why:` line.

## One view button

Above `class_name ViewMenu`:

```text
SIMPLER UI PASS 5B (Jon, Nov 28), plus part of A. The sector map had HIDE
NAMES and HIDE ORBITS on its toolbar, a [ ] LOCATION switch over its scale
bar and a key of eight beacons along the foot, most of them not on the map
in front of you. The chart had the same pattern: THRUSTER REACH and SENSOR
RANGE in its top corner, LOCAL REGION over its scale bar, a key of five
along the foot. All of it now sits in one drop-down off a VIEW button at the
right end of the toolbar: the switches first (each still saying [X] or [ ]
in its old colour), then the key, nothing pressable about its rows.

From A: each icon on the map names itself when pointed at, so the key is a
reference, not the only way to learn an icon.

"Dev mode can add extra buttons to the view drop down thingy": the chart's
dev buttons (HIDE SYSTEMS, SHOW REACH, SHOW ALL SYSTEMS, REGENERATE GALAXY)
go in the same drop-down under their own rule, built only in dev mode.

The drop-down is built once with the screen and only shown and hidden: the
screens keep their switch buttons and paint them as before, and a rebuilt
button cannot be clicked. A press outside it, or Esc, shuts it. The keys
(L for LOCAL REGION and LOCATION) still work with it shut.
```

Nov 28, after the build (Jon): "Needs the [ ] Location back above the scale."
The map's LOCATION is back on the picture over the scale bar, where it was,
and out of the drop-down, so it is one control in one place (every control
earns its place). The chart's LOCAL REGION stays in VIEW; he asked only for
the map's.

Dec 10, playing the build (Jon): "In the star chart... why is local gone?",
"where is the bottom panel for the SECTOR view?", "and where is the bottom
panel for the starchart?", then "I want it above the scale bar" and "I don't
want it in VIEW, I want the bottom panel there." So 5B is undone for the key
and for LOCAL REGION. The KEY band along the foot is back on both screens as
it was before Nov 28 (`SystemMapScreen.key_foot`, the chart's the same band:
same place, same size, sliding on the calm ladder and fading on the old one),
and LOCAL REGION stands over the chart's scale bar again, as the map's
LOCATION stands over its own. Neither is in VIEW, so each is one control in
one place. VIEW keeps what had no place on the band or by the scale bar: the
map's NAMES and ORBITS (once toolbar buttons), the chart's THRUSTER REACH and
SENSOR RANGE (once in the chart's top corner), and dev mode's chart buttons.
