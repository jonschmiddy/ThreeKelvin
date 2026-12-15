The reasoning behind `tkg/scripts/ui/MeltdownFx.gd` and its two shaders (`tkg/shaders/meltdown_heat.gdshader`, `meltdown_haze.gdshader`); each heading is referenced from the code by a `Why:` line.

## Meltdown takes

Jon, Dec 15, on the proof film of Meltdown firing as you die: "Needs a better animation. Like a
heat wave ... not bullets. Should have a sound too?" Until then a Meltdown hit was any hit with no
card resolving: `SectorScreen._on_hit` read it as BALLISTIC and `_fire_q` sent `CombatFx.fire` a
tracer from your muzzle to each enemy, 0.22 s apart, each landing with `CombatFx._spark` (eleven
cold motes and a small glow), the white two-frame `_flash_hit`, the shake (`_on_shot_landed`) and
its numbers. In a held turn those hits also came after the enemy's turn (`_turn_steps` puts every
non-player hit last), though `Combat._overheat` runs them before it.

Three takes for Jon's pick, behind `-- meltdownfx=1|2|3`; without the switch nothing here is made
and the screen is pixel-equal to before. `Combat.melting` marks the hits (true only inside
`_meltdown`), `_on_hit` carries it on the queued hit, and `_fire_q` hands a marked hit here instead
of to `CombatFx`. In a held turn `lead` fires them together as the burn shows and waits for them,
then the turn goes on (the beat, the enemy). Each hit still lands through the screen's own
`_on_volley_landed`, so its numbers, Block, kill, sound (`Audio._on_hit_landed`) and the fight's end
wait for the heat to reach its enemy, as they waited for the shot.

1. A ring of haze leaves your ship: the sky inside a 26 px band behind its front is read back
   (a BackBufferCopy and `hint_screen_texture`, over the sky and under the ships) and shifted
   sideways row by row, in whole steps of the sky's two-pixel grid, with a faint warm rim. An
   enemy's hull lights from the side the ring reaches it, its hit lands, a small gathered light.
2. A rolling wall: the same haze as a 40 px band behind a front whose rows run a cell ahead or
   behind, warmer. Each hull lights from the edge the wall hits and stays hottest there; smoke
   rises after.
3. No wave: your ship flares white-orange (its own pixels and the big gathered light), and 0.1 s
   later every hull lights from inside, brightest at its middle, embers drift off, cooling over
   about a second.

Light on a hull is drawn on its own pixels: a TextureRect over the hull's picture through
`meltdown_heat`, added, its level held then stepped down (`COOL`) and dithered 4x4 down the warm
ramp EnemyArt uses for anything that emits; its grain, the haze's rows, the embers and the smoke
change shape ten times a second. The overlay hides with the hull (a breakup clears the picture by
its alpha). Reduced motion: the hit lands at once, as every hit does without motion, and its hull
glows for about a third of a second; nothing travels and nothing ripples.

Co-op: no wire change. A partner gets the host's push (`Combat._adopt`), which carries only the
last hit's numbers, so on a partner's screen a Meltdown is a partner's hit as before: a tracer from
the partner's own muzzle and the number.
