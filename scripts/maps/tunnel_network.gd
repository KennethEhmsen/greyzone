class_name TunnelNetwork
extends RefCounted
## Mine tunnels for a map spec: level galleries and chambers (axis-aligned
## rectangles with a floor height) and straight declines between levels,
## turned into boxes for MapSpec.structures(): floors, rock walls only where
## an open cell meets solid rock (so junctions stay open), ceilings, and
## timber sets along the galleries. Cells are 1 m squares on whole metres.
## The spec cuts the ground open where a tunnel comes out (is_mouth()).

const HEIGHT := 3.5      ## floor to ceiling
const ROCK := 1.0        ## wall, floor and ceiling thickness

## Vector2i cell -> [floor low, floor high, ramp index or -1]
var cells := {}
## [Rect2, y at the start, y at the end, along_z]: y runs from the rect's
## south (or west) edge to its north (or east) edge.
var ramps: Array = []
var rooms: Array = []   ## [Rect2, floor]
## Cells where a tunnel comes out into the open: no wall built across them.
var openings := {}


func add_room(r: Rect2, floor_y: float) -> void:
	rooms.append([r, floor_y])
	for ix in range(int(r.position.x), int(r.end.x)):
		for iz in range(int(r.position.y), int(r.end.y)):
			cells[Vector2i(ix, iz)] = [floor_y, floor_y, -1]


## A decline: `y_from` at the south edge (along_z) or west edge, `y_to` at
## the north or east edge.
func add_ramp(r: Rect2, y_from: float, y_to: float, along_z := true) -> void:
	ramps.append([r, y_from, y_to, along_z])
	for ix in range(int(r.position.x), int(r.end.x)):
		for iz in range(int(r.position.y), int(r.end.y)):
			cells[Vector2i(ix, iz)] = [minf(y_from, y_to), maxf(y_from, y_to), ramps.size() - 1]


## Where a gallery comes out of the rock: keeps its end open.
func add_opening(r: Rect2) -> void:
	for ix in range(int(r.position.x), int(r.end.x)):
		for iz in range(int(r.position.y), int(r.end.y)):
			openings[Vector2i(ix, iz)] = true


func _clear(c: Vector2i) -> bool:
	return cells.has(c) or openings.has(c)


func is_open(x: float, z: float) -> bool:
	return cells.has(Vector2i(floori(x), floori(z)))


## The floor height at x/z (NAN in solid rock).
func floor_at(x: float, z: float) -> float:
	var c: Variant = cells.get(Vector2i(floori(x), floori(z)))
	if c == null:
		return NAN
	if c[2] < 0:
		return c[0]
	var rp: Array = ramps[c[2]]
	var r: Rect2 = rp[0]
	var t := (r.end.y - z) / r.size.y if rp[3] else (x - r.position.x) / r.size.x
	return lerpf(rp[1], rp[2], clampf(t, 0.0, 1.0))


## Whether x/z is in or right beside a tunnel whose roof is less than
## `cover` under `ground` there: where the ground must be cut open.
func is_mouth(x: float, z: float, ground: float, cover := 1.4) -> bool:
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var f := floor_at(x + dx, z + dz)
			if not is_nan(f) and ground < f + HEIGHT + ROCK + cover:
				return true
	return false


func boxes() -> Array:
	var out: Array = []
	_floors_and_ceilings(out)
	_ramp_slabs(out)
	_walls(out)
	_timbers(out)
	return out


## Lamps under the roof every `spacing` metres along each gallery.
func lamps(spacing := 12.0) -> Array:
	var out: Array = []
	for rm: Array in rooms:
		var r: Rect2 = rm[0]
		var along_z := r.size.y >= r.size.x
		var length := r.size.y if along_z else r.size.x
		var n := maxi(1, int(length / spacing))
		for i in n:
			var t := (i + 0.5) / n
			var c := r.get_center()
			var p := Vector2(c.x, lerpf(r.position.y, r.end.y, t)) if along_z else Vector2(lerpf(r.position.x, r.end.x, t), c.y)
			out.append(Vector3(p.x, rm[1] + HEIGHT - 0.45, p.y))
	return out


func _floors_and_ceilings(out: Array) -> void:
	# Flat cells, merged into rectangles per floor height.
	var by_y := {}
	for c: Vector2i in cells:
		if cells[c][2] < 0:
			if not by_y.has(cells[c][0]):
				by_y[cells[c][0]] = {}
			by_y[cells[c][0]][c] = true
	for y: float in by_y:
		for r: Rect2i in _rects(by_y[y]):
			var centre := Vector3(r.position.x + r.size.x / 2.0, 0, r.position.y + r.size.y / 2.0)
			var size := Vector3(r.size.x, ROCK, r.size.y)
			out.append(MountainSpec.bx(centre + Vector3(0, y - ROCK / 2.0, 0), size, "mud"))
			out.append(MountainSpec.bx(centre + Vector3(0, y + HEIGHT + ROCK / 2.0, 0), size + Vector3(0.02, 0, 0.02), "rock"))


## Greedy rectangles covering a set of cells.
static func _rects(set: Dictionary) -> Array[Rect2i]:
	var left := set.duplicate()
	var keys := left.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var out: Array[Rect2i] = []
	for k: Vector2i in keys:
		if not left.has(k):
			continue
		var w := 1
		while left.has(k + Vector2i(w, 0)):
			w += 1
		var h := 1
		var grow := true
		while grow:
			for i in w:
				if not left.has(k + Vector2i(i, h)):
					grow = false
					break
			if grow:
				h += 1
		for i in w:
			for j in h:
				left.erase(k + Vector2i(i, j))
		out.append(Rect2i(k, Vector2i(w, h)))
	return out


func _ramp_slabs(out: Array) -> void:
	for rp: Array in ramps:
		var r: Rect2 = rp[0]
		var c := r.get_center()
		var a: Vector3
		var b: Vector3
		var width: float
		if rp[3]:
			a = Vector3(c.x, rp[1], r.end.y)
			b = Vector3(c.x, rp[2], r.position.y)
			width = r.size.x
		else:
			a = Vector3(r.position.x, rp[1], c.y)
			b = Vector3(r.end.x, rp[2], c.y)
			width = r.size.y
		MountainSpec.slab(out, a, b, width, ROCK, "mud")
		MountainSpec.slab(out, a + Vector3.UP * (HEIGHT + ROCK), b + Vector3.UP * (HEIGHT + ROCK), width + 0.02, ROCK, "rock")


func _walls(out: Array) -> void:
	# Edges between an open cell and rock, grouped by line and height.
	var dirs := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	var groups := {}
	for c: Vector2i in cells:
		for d: Vector2i in dirs:
			if _clear(c + d):
				continue
			var along_x := d.y != 0
			var key := [d, c.y if along_x else c.x, cells[c][0], cells[c][1]]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(c.x if along_x else c.y)
	for key: Array in groups:
		var d: Vector2i = key[0]
		var line: int = key[1]
		var lo: float = key[2]
		var hi: float = key[3]
		var along_x := d.y != 0
		var idx: Array = groups[key]
		idx.sort()
		var start: int = idx[0]
		for i in idx.size():
			var last: bool = i == idx.size() - 1
			if last or idx[i + 1] != idx[i] + 1:
				_wall_run(out, d, line, start, idx[i], lo, hi, along_x)
				if not last:
					start = idx[i + 1]


func _wall_run(out: Array, d: Vector2i, line: int, a: int, b: int, lo: float, hi: float, along_x: bool) -> void:
	# Run of cells a..b on `line`, rock on side d. Reach round outer corners.
	var ext_a := 0.0
	var ext_b := 0.0
	if along_x:
		ext_a = ROCK if not _clear(Vector2i(a - 1, line)) else 0.0
		ext_b = ROCK if not _clear(Vector2i(b + 1, line)) else 0.0
	else:
		ext_a = ROCK if not _clear(Vector2i(line, a - 1)) else 0.0
		ext_b = ROCK if not _clear(Vector2i(line, b + 1)) else 0.0
	var from := a - ext_a
	var to := b + 1 + ext_b
	var bottom := lo - ROCK
	var top := hi + HEIGHT + ROCK
	var mid_y := (bottom + top) / 2.0
	var size_y := top - bottom
	if along_x:
		var z := float(line) + (0.0 if d.y < 0 else 1.0) + d.y * ROCK / 2.0
		out.append(MountainSpec.bx(Vector3((from + to) / 2.0, mid_y, z), Vector3(to - from, size_y, ROCK), "rock"))
	else:
		var x := float(line) + (0.0 if d.x < 0 else 1.0) + d.x * ROCK / 2.0
		out.append(MountainSpec.bx(Vector3(x, mid_y, (from + to) / 2.0), Vector3(ROCK, size_y, to - from), "rock"))


## Timber sets (two posts and a cap) every 6 m along the narrow galleries.
func _timbers(out: Array) -> void:
	for rm: Array in rooms:
		var r: Rect2 = rm[0]
		if minf(r.size.x, r.size.y) > 5.0:
			continue
		_sets(out, r, func(_p: Vector2) -> float: return rm[1])
	for rp: Array in ramps:
		_sets(out, rp[0], func(p: Vector2) -> float: return floor_at(p.x, p.y))


func _sets(out: Array, r: Rect2, floor_of: Callable) -> void:
	var along_z := r.size.y >= r.size.x
	var length := r.size.y if along_z else r.size.x
	var half := (r.size.x if along_z else r.size.y) / 2.0 - 0.18
	var c := r.get_center()
	var i := 3.0
	while i < length - 1.0:
		var p := Vector2(c.x, r.end.y - i) if along_z else Vector2(r.position.x + i, c.y)
		var f: float = floor_of.call(p)
		for s: float in [-1.0, 1.0]:
			var q := Vector3(p.x + (s * half if along_z else 0.0), f + HEIGHT / 2.0, p.y + (0.0 if along_z else s * half))
			out.append(MountainSpec.bx(q, Vector3(0.28, HEIGHT, 0.28), "planks"))
		var cap := Vector3(p.x, f + HEIGHT - 0.15, p.y)
		out.append(MountainSpec.bx(cap, Vector3(half * 2.0 + 0.3 if along_z else 0.3, 0.3, 0.3 if along_z else half * 2.0 + 0.3), "planks"))
		i += 6.0
