class_name ShipGun
extends RefCounted

## A weapon's picture as it stands on the ship, not its hold icon: drawn at full size with
## `anchor` on the hull's mount point. `art/tools/ship_guns.py` writes the table.
## Why: docs/why/Database.md#on-ship-guns

const TABLE := "res://art/sprites/guns/guns.json"
## Each table's folder holds its sharp pictures here (`art/tools/ship_guns_hi.py`).
const HI := "hi"

var tex: Texture2D
## The gun's contact point in its own pixels: under a top gun's foot, or a belly gun's top row.
var anchor := Vector2.ZERO
## The sharp picture, about twice `tex`, drawn where the ship is at an even scale of 2 or more; or null.
## Why: docs/why/ShipGun.md#sharp-guns
var hi: Texture2D
## `anchor` in the sharp picture's own pixels.
var hi_anchor := Vector2.ZERO

static var _tables: Dictionary[String, Dictionary] = {}
static var _cache: Dictionary = {}


## The picture of module `id` for a `side` (`&"top"` or `&"belly"`) mount, or null when
## there is none and the hold icon stands in. With a `manufacturer`, that manufacturer's drawing of the
## gun when it has one. Why: docs/why/ShipGun.md#manufacturer-drawn-yard-guns
static func of(id: StringName, side: StringName, manufacturer: StringName = &"") -> ShipGun:
	var ck := "%s|%s|%s" % [id, side, manufacturer]
	if _cache.has(ck):
		return _cache[ck]
	var g: ShipGun = null
	if manufacturer != &"":
		g = _entry(manufacturer_dir(manufacturer), id, side)
	if g == null:
		g = _entry(TABLE.get_base_dir(), id, side)
	_cache[ck] = g
	return g


## The folder of `manufacturer`'s drawings of the unbranded guns (`art/tools/manufacturer_guns.py`).
static func manufacturer_dir(manufacturer: StringName) -> String:
	return TABLE.get_base_dir().path_join(String(manufacturer))


## The picture of `id` on `side` in the table in `dir`, with its sharp picture from `dir`/hi when
## there is one; or null.
static func _entry(dir: String, id: StringName, side: StringName) -> ShipGun:
	var d := _side_of(_table_in(dir), id, side)
	var path := dir.path_join(String(d.get("file", "")))
	var a: Variant = d.get("anchor", [])
	if d.is_empty() or not ResourceLoader.exists(path) or not a is Array or (a as Array).size() != 2:
		return null
	var g := ShipGun.new()
	g.tex = load(path) as Texture2D
	g.anchor = Vector2(float(a[0]), float(a[1]))
	var hd := dir.path_join(HI)
	var h := _side_of(_table_in(hd), id, side)
	var hp := hd.path_join(String(h.get("file", "")))
	var ha: Variant = h.get("anchor", [])
	if not h.is_empty() and ResourceLoader.exists(hp) and ha is Array and (ha as Array).size() == 2:
		g.hi = load(hp) as Texture2D
		g.hi_anchor = Vector2(float(ha[0]), float(ha[1]))
	return g


## A table's entry for `id` on `side`: {file, anchor}, or empty.
static func _side_of(table: Dictionary, id: StringName, side: StringName) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	var e: Variant = table.get(String(id), {})
	var d: Variant = (e as Dictionary).get(String(side)) if e is Dictionary else null
	if d is Dictionary:
		out.assign(d)
	return out


## Every module id with an on-ship picture.
static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in _table_in(TABLE.get_base_dir()):
		out.append(StringName(k))
	return out


## The size of the picture in its own pixels.
func size() -> Vector2:
	return Vector2(tex.get_size()) if tex != null else Vector2.ZERO


## The table in folder `dir` as the tools wrote it, read once: {id: {side: {file, anchor}}}; the
## plain guns' (`ship_guns.py`), a manufacturer's folder (`manufacturer_guns.py`), or either's hi/.
static func _table_in(dir: String) -> Dictionary[String, Variant]:
	if not _tables.has(dir):
		var path := dir.path_join(TABLE.get_file())
		var t: Dictionary[String, Variant] = {}
		if FileAccess.file_exists(path):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				t.assign(d)
		_tables[dir] = t
	return _tables[dir]
