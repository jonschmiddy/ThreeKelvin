extends RefCounted

## ONE's map (`SystemView.fine`): what is drawn a pixel at a time (the moons, your ship, a shattered
## world's rubble) at its true place, gliding, as the worlds' and suns' shaders are (`one_glide.gdshaderinc`):
## its pixels laid out on whole pixels as always, then each game pixel takes the share of each it covers.
## Why: docs/why/OneStyle.md#map-glide


## Puts colour `c` on pixel `p` of `art` (whole-pixel place -> colour) over what is there, as drawing it would.
static func add(art: Dictionary[Vector2i, Color], p: Vector2i, c: Color) -> void:
	if not art.has(p) or c.a >= 1.0:
		art[p] = c
		return
	art[p] = art[p].blend(c)


## `art` moved on by `f` px: each game pixel it covers and its colour, premultiplied (the shares of the
## art's pixels over it added up, so the edge of a pixel moving into the sky fades in and out).
static func blend(art: Dictionary[Vector2i, Color], f: Vector2) -> Dictionary[Vector2i, Color]:
	var whole := Vector2i(f.floor())
	var g := f - f.floor()
	var w := [(1.0 - g.x) * (1.0 - g.y), g.x * (1.0 - g.y), (1.0 - g.x) * g.y, g.x * g.y]
	var off := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var out: Dictionary[Vector2i, Color] = {}
	for p: Vector2i in art:
		var c := art[p]
		for k in 4:
			if w[k] <= 0.0:
				continue
			var q: Vector2i = p + whole + off[k]
			var s: float = w[k] * c.a
			var o: Color = out.get(q, Color(0, 0, 0, 0))
			out[q] = Color(o.r + c.r * s, o.g + c.g * s, o.b + c.b * s, o.a + s)
	return out


## Draws `blend`'s pixels on `ci`, each a game pixel at its place (`at` added), at most once.
static func draw(ci: CanvasItem, px: Dictionary[Vector2i, Color], at := Vector2.ZERO) -> void:
	for q: Vector2i in px:
		var c := px[q]
		if c.a > 0.004:
			ci.draw_rect(Rect2(Vector2(q) + at, Vector2.ONE), Color(c.r / c.a, c.g / c.a, c.b / c.a, minf(c.a, 1.0)))


## A moon at `c` on `ci` (`SystemView._Moons`): a dot of a pixel or two, or a tiny disc, its star side
## lit (`lit_dir`), dimmed by `dim`, in PAINTED's ramp `mk` if it has one. `glide`: at its true place.
static func moon(ci: CanvasItem, c: Vector2, lit_dir: Vector2, mrad: float, dim: float, mk: Array, cols: Array, glide: bool) -> void:
	var c_dot: Color = cols[0] * Color(dim, dim, dim)
	var c_lit: Color = cols[1] * Color(dim, dim, dim)
	var c_dark: Color = cols[2] * Color(dim, dim, dim)
	var art: Dictionary[Vector2i, Color] = {}
	if mrad < 1.2:
		# small: a dot of a pixel or two, its lit pixel toward the star
		var lp := Vector2i(int(signf(lit_dir.x)), 0) if absf(lit_dir.x) >= absf(lit_dir.y) else Vector2i(0, int(signf(lit_dir.y)))
		art[Vector2i.ZERO] = (mk[2] if dim > 0.9 else mk[1]) if not mk.is_empty() else c_dot
		art[lp] = (mk[6] if dim > 0.9 else mk[4]) if not mk.is_empty() else c_lit
	elif not glide:
		# larger: a tiny disc, its star side lit
		var cq := c.round() + Vector2(0.5, 0.5)
		if not mk.is_empty():
			ci.draw_circle(cq, mrad, mk[1])
			ci.draw_circle(cq + lit_dir * mrad * 0.35, mrad * 0.68, mk[5] if dim > 0.9 else mk[4])
			ci.draw_rect(Rect2((cq + lit_dir * mrad * 0.55).floor(), Vector2(1, 1)), mk[7])
			return
		ci.draw_circle(cq, mrad, c_dark)
		ci.draw_circle(cq + lit_dir * mrad * 0.35, mrad * 0.68, c_lit)
		return
	else:
		# (the same disc laid out a pixel at a time, as the circles fill the pixels whose middles they cover)
		var lc := Vector2(0.5, 0.5) + lit_dir * mrad * 0.35
		var n := ceili(mrad) + 1
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				var m := Vector2(x + 0.5, y + 0.5)
				if m.distance_to(Vector2(0.5, 0.5)) < mrad:
					art[Vector2i(x, y)] = mk[1] if not mk.is_empty() else c_dark
				if m.distance_to(lc) < mrad * 0.68:
					art[Vector2i(x, y)] = (mk[5] if dim > 0.9 else mk[4]) if not mk.is_empty() else c_lit
		if not mk.is_empty():
			art[Vector2i((Vector2(0.5, 0.5) + lit_dir * mrad * 0.55).floor())] = mk[7]
	if not glide:
		var q := c.round()
		for p: Vector2i in art:
			ci.draw_rect(Rect2(q + Vector2(p), Vector2(1, 1)), art[p])
		return
	draw(ci, blend(art, c))
