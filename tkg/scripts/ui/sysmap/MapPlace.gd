extends RefCounted

## ONE's map: where each world and sun is shown, on the game's own pixels (`SystemView.fine`).
## Why: docs/why/OneStyle.md#map-worlds

## where each place was last shown (a world's index; a sun's -10 - its index; the single sun -9)
var _shown := {}


## Forgets every place (a new system).
func clear() -> void:
	_shown.clear()


## Where `key` goes for the true place `p`: a game pixel. A pixel moves once it is 0.6 off, and the other
## way moves with it from 0.4, so a slant is one diagonal step, not x then y a frame or two apart.
func at(p: Vector2, key: int) -> Vector2:
	var s: Vector2 = _shown.get(key, Vector2.INF)
	var e := p - s
	if s == Vector2.INF or absf(e.x) > 1.5 or absf(e.y) > 1.5:
		s = p.round()
	elif absf(e.x) >= 0.6 or absf(e.y) >= 0.6:
		s += Vector2(signf(e.x) if absf(e.x) >= 0.4 else 0.0, signf(e.y) if absf(e.y) >= 0.4 else 0.0)
	_shown[key] = s
	return s
