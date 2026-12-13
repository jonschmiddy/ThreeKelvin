The reasoning behind `tkg/scripts/sim/JumpShaderTest.gd`; each heading is referenced from the code by a `Why:` line.

## Jump shader test

Headless Godot has no renderer that compiles shaders: `shader_set_code` on it parses
nothing, so a jump shader with an error loads, its film plays on the clock, and JumpSeqTest
passes. That happened in slice 2 (a `return` in `vertex()`) and the film it broke drew
nothing. This sheet runs windowed: it draws every `shaders/jump/*.gdshader` on a 64 px rect
for three frames, then plays every landed film through `Router.begin_jump` to its commit,
and an engine logger fails it on any error (a shader that does not compile prints
`SHADER ERROR` and `Shader compilation failed`, which reach the logger). Two broken probe
shaders, the `return` and a `vec3` assigned to a `float`, each failed it.

The films play at the real clock (`--fixed-fps 60` with vsync off), every frame drawn: the
clock is `GameClock`, which `Engine.time_scale` did not speed up here. In the gate it is
`unit_jumpshadertest` (`docs/why/validate.md#unit_jumpshadertest`).

## The gun in the picture

The jump films draw a baked stand-in of the hull from the swap on (`JumpHull`), and the bake used
to crop to the hull's canvas: a gun standing past it was cut off at the swap on every film (the
Probate light's Breaker Cannon lost 27 rows; Jon, Dec 12, "the bottom of the ship disappears";
`docs/why/JumpHull.md#parts-off-the-canvas`). Only a renderer has the picture (headless bakes
the CPU canvas, which has no guns), so this is here: the Probate light with the Breaker on its
belly mount, the live view held still as a jump holds it, baked, and the picture read against the
game view. More than 400 of its opaque pixels lie under the hull's canvas (the gun has 1,808
there; the old crop had none), and every opaque pixel matches the live view on screen within
2/255 per channel, all but one in 200 (17 of 11,213 differed, Dec 12). It runs after the films,
a few frames, no film.
