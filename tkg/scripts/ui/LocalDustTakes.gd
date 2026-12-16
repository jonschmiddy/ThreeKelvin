class_name LocalDustTakes
extends RefCounted

## Three ideas for LOCAL's dust behind `-- localdust=1|2|3` (Jon, Dec 16: round motes "can kinda look
## like planets"): 1 fine grain, 2 tumbling grit, 3 drifting veils. None draws a round blob.
## Why: docs/why/LocalDustTakes.md

## the kinds the takes add to `LocalDust`'s five (`local_dust_takes.gdshaderinc` draws them)
const GRAIN := 5
const CHIP := 6
const VEIL := 7
## Layer tables, far to near, as `LocalDust.LAYERS`: counts, kind, depth, size, light, drift, slide, sparkle share.
const LAYERS := {
	1: [
		[84, 34, GRAIN, 0.0, 0.25, 0.5, 0.5, 0.6, 0.85, 1.2, 2.6, 0.45, 0.6, 0.3],
		[64, 26, GRAIN, 0.25, 0.55, 0.5, 0.5, 0.75, 1.0, 3.0, 5.5, 0.65, 0.85, 0.3],
		[38, 16, GRAIN, 0.6, 0.85, 0.5, 1.0, 0.9, 1.15, 7.0, 10.5, 0.9, 1.05, 0.35],
		[16, 7, GRAIN, 0.85, 1.0, 1.0, 1.0, 1.0, 1.25, 12.0, 16.0, 1.1, 1.25, 0.4],
	],
	2: [
		[60, 24, GRAIN, 0.0, 0.3, 0.5, 0.5, 0.5, 0.75, 1.2, 2.8, 0.45, 0.6, 0.25],
		[26, 10, CHIP, 0.4, 0.7, 1.8, 2.6, 0.85, 1.05, 4.0, 7.5, 0.7, 0.9, 0.6],
		[14, 6, CHIP, 0.7, 1.0, 2.8, 3.8, 0.95, 1.15, 8.0, 12.0, 0.95, 1.15, 0.6],
	],
	3: [
		[50, 20, GRAIN, 0.0, 0.3, 0.5, 0.5, 0.5, 0.75, 1.2, 2.6, 0.45, 0.6, 0.0],
		[11, 4, VEIL, 0.2, 0.5, 50.0, 90.0, 0.55, 0.8, 2.5, 4.5, 0.6, 0.75, 0.0],
		[7, 3, VEIL, 0.5, 0.9, 70.0, 120.0, 0.7, 0.95, 5.0, 8.0, 0.85, 1.0, 0.0],
	],
}
## how much brighter the star's scattered light makes a take's dust in front of the star (today's is 1)
const SCATTER := {1: 1.8, 2: 1.0, 3: 1.4}
## a grain's sparkle: how long it lasts (s) and how often it comes round (s)
const SPARK_S := Vector2(0.45, 0.8)
const SPARK_EVERY := Vector2(14.0, 34.0)
## a chip's tumble: its turn in the picture and end over end (rad/s); its flash's half width (s)
const SPIN := Vector2(0.1, 0.3)
const TUMBLE := Vector2(0.25, 0.55)
const FLASH_HALF_S := 0.35
## a chip's poses: its turn in 16 steps, its length seen in steps of a tenth
const POSES := 16
## the step a veil's own clock (its flow and its change of shape) is held to (s)
const FLOW_STEP := 0.1


static func layers(t: int) -> Array[Array]:
	var out: Array[Array] = []
	out.assign(LAYERS[t])
	return out


static func scatter(t: int) -> float:
	return float(SCATTER.get(t, 1.0))


## A take's mote's vertical half reach and its own extra: a chip's tumble, a veil's height and flow.
static func extra(m: Dictionary, kind: int, h: Array[float]) -> void:
	match kind:
		GRAIN:
			m.ry = float(m.r) + 2.0
			m.gw = lerpf(SPARK_EVERY.x, SPARK_EVERY.y, h[0]) if float(m.gw) > 0.0 else 0.0
			m.gd = lerpf(SPARK_S.x, SPARK_S.y, h[1])
		CHIP:
			m.ry = float(m.r) + 3.0
			m.spin = lerpf(SPIN.x, SPIN.y, h[0]) * (1.0 if h[1] < 0.5 else -1.0)
			m.tb = lerpf(TUMBLE.x, TUMBLE.y, h[2])
			m.sph = h[3] * TAU
			m.fp = log(0.3) / log(cos(FLASH_HALF_S * float(m.tb)))
			m.pose = -1.0
		VEIL:
			m.aux = 9.0 + 7.0 * h[0]
			m.ry = float(m.aux) + 2.0


## Its sparkle or flash, 0..1, eased: a grain catching the star now and then; a chip's broad face square
## to the star once a tumble (only the chips with a face flat enough, `gw`).
static func glint(m: Dictionary, tt: float) -> float:
	match int(m.kind):
		GRAIN:
			var every := float(m.gw)
			if every <= 0.0:
				return 0.0
			var s := fposmod(tt + float(m.gph) * every / TAU, every)
			if s >= float(m.gd):
				return 0.0
			return pow(sin(PI * s / float(m.gd)), 2.0)
		CHIP:
			if float(m.gw) <= 0.0:
				return 0.0
			return pow(maxf(0.0, cos(float(m.gph) + float(m.tb) * tt)), float(m.fp))
	return 0.0


## The quad's half size round its middle (px): a grain's pixel and its sparkle's cross, a chip and its
## flash's spikes, a veil's half length and half height.
static func ext(kind: int, R: float, H: float, gl: float) -> Vector2:
	match kind:
		GRAIN:
			return Vector2(ceilf(R) + 2.0, ceilf(R) + 2.0) if R > 1.2 else Vector2(2.0, 2.0)
		CHIP:
			var e := ceilf(R) + (3.0 if gl > 0.0 else 1.0)
			return Vector2(e, e)
		VEIL:
			return Vector2(ceilf(R) + 2.0, ceilf(H) + 2.0)
	return Vector2(2.0, 2.0)


## What the shader is handed in COLOR.y and COLOR.w: a grain its sparkle and its quad; a chip its flash and
## its pose (turn step + length seen); a veil its height and its own clock (signed as its drift, so all
## that moves inside it moves the same way). Pose and clock move on only when its place does (`moved`).
## Why: docs/why/LocalDustTakes.md#one-step-at-a-time
static func pack(m: Dictionary, kind: int, tt: float, ze: float, ext_x: float, moved: bool) -> Vector2:
	match kind:
		CHIP:
			if moved or float(m.pose) < 0.0:
				var a := fposmod(float(m.sph) + float(m.spin) * tt, TAU)
				var fz := snappedf(0.45 + 0.54 * absf(cos(float(m.gph) + float(m.tb) * tt)), 0.1)
				m.pose = floorf(a / TAU * float(POSES)) + clampf(fz, 0.45, 0.99)
			return Vector2(float(m.gl_shown), float(m.pose))
		VEIL:
			if moved or not m.has("vt"):
				m.vt = floorf(tt / FLOW_STEP) * FLOW_STEP * signf(float(m.vx))
			return Vector2(float(m.aux) * ze, float(m.vt))
	return Vector2(float(m.gl_shown), ext_x)
