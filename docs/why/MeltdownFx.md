The reasoning behind `tkg/scripts/ui/MeltdownFx.gd` and its two shaders (`tkg/shaders/meltdown_heat.gdshader`, `meltdown_haze.gdshader`); each heading is referenced from the code by a `Why:` line.

## Meltdown heat

Jon, Dec 15, on the proof film of Meltdown firing as you die: "Needs a better animation. Like a
heat wave ... not bullets. Should have a sound too?" Until then a Meltdown hit was any hit with no
card resolving: `SectorScreen._on_hit` read it as BALLISTIC and `_fire_q` sent `CombatFx.fire` a
tracer from your muzzle to each enemy, 0.22 s apart, each landing with `CombatFx._spark` (eleven
cold motes and a small glow), the white two-frame `_flash_hit`, the shake (`_on_shot_landed`) and
its numbers. In a held turn those hits also came after the enemy's turn (`_turn_steps` puts every
non-player hit last), though `Combat._overheat` runs them before it.

Three takes were filmed for him, behind a switch: a ring of haze from your ship, a rolling wall of
heat, and every hull heating at once as your ship flares. He picked the wall, with no notes; the
other two and the switch are gone.

`Combat.melting` marks the hits (true only inside `_meltdown`), `_on_hit` carries it on the queued
hit, and `_fire_q` hands a marked hit here instead of to `CombatFx`. In a held turn `lead` fires
them together as the burn shows and waits for them, then the turn goes on (the beat, the enemy).
Each hit still lands through the screen's own `_on_volley_landed`, so its numbers, Block, kill,
sound (`Audio._on_hit_landed`) and the fight's end wait for the wall to reach its enemy, as they
waited for the shot. A fight with no Meltdown never makes any of it, and draws as before.

The wall leaves your ship's front as the burn shows and crosses the field in 0.9 s, a little
quicker off the hull and easing as it goes. Behind its front, a 40 px band of the sky is read back
(a BackBufferCopy and `hint_screen_texture`, over the sky and under the ships) and shifted sideways
row by row in whole steps of the sky's two-pixel grid, with a warm rim in Bayer steps; the front's
rows run a cell ahead or behind, so the edge rolls. Your own hull glows faintly from inside as it
leaves. Each enemy's hull lights from the edge the wall hits and stays hottest there, and warm grey
smoke rises from it a moment later. Its hit lands as the wall is a little way into the pixels the
picture draws (`EnemyArt.ink_rect`), not into the picture's box: the box is 340 px wide round a
ship a third of that, and timed to the box the number came before the wall had touched the hull.

Light on a hull is drawn on its own pixels: a TextureRect over the hull's picture through
`meltdown_heat`, added, its level held then stepped down (`COOL`) and dithered 4x4 down the warm
ramp EnemyArt uses for anything that emits; its grain, the haze's rows and the smoke change shape
ten times a second. The overlay hides with the hull (a breakup clears the picture by its alpha).
Reduced motion: the hit lands at once, as every hit does without motion, and its hull glows from
inside for 0.4 s; nothing travels and nothing ripples.

Co-op: no wire change. A partner gets the host's push (`Combat._adopt`), which carries only the
last hit's numbers, so on a partner's screen a Meltdown is a partner's hit as before: a tracer from
the partner's own muzzle and the number. Only the burning player's screen shows the wall.
