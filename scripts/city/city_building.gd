@tool
class_name CityBuilding
extends Node3D
## A multi-storey apartment block you can fight through, floor by floor.
##
## Layout (local space, the front facade faces +Z):
##   - one or more stairwells ("sections") against the back wall, each with a
##     switchback stair (two flights per storey, a landing half way up) from the
##     ground floor to a stair hut on the roof
##   - in front of each stairwell a hall, with the street door on the ground floor
##   - the rest of each floor split into rooms with doorways between them; one
##     plain wall per room row is breakable, so a grenade or rocket opens a
##     new way through
##   - windows on every facade, sills at 0.9 m (cover when you crouch), a flat
##     roof with a parapet
##   - `damage` blows bigger holes in the facade and caves in part of the roof
##
## Everything solid is collision shapes on one StaticBody3D and everything
## visible is merged into two meshes (outside, and inside which is hidden
## beyond INTERIOR_RANGE), so a whole city of these stays cheap.
## The navigation bake sees the stair ramps, so enemies walk up and down.

enum Style { PANEL, BRICK, PLASTER }

@export_range(10.0, 60.0, 1.0) var width := 24.0:
	set(v):
		width = v
		_queue_rebuild()
@export_range(10.0, 24.0, 1.0) var depth := 12.0:
	set(v):
		depth = v
		_queue_rebuild()
@export_range(1, 16) var floors := 5:
	set(v):
		floors = v
		_queue_rebuild()
@export var style := Style.PANEL:
	set(v):
		style = v
		_queue_rebuild()
## 0 = intact. Higher values blow holes in the walls and cave in the roof.
@export_range(0.0, 1.0, 0.05) var damage := 0.0:
	set(v):
		damage = v
		_queue_rebuild()
@export var furnished := true:
	set(v):
		furnished = v
		_queue_rebuild()
@export var seed := 1:
	set(v):
		seed = v
		_queue_rebuild()

const STOREY := 3.0
const SLAB := 0.25
const WALL := 0.3
const PART := 0.15
const BAY := 3.0
const WIN_W := 1.4
const SILL := 0.9
const HEAD := 2.3
const DOOR_W := 1.6
const DOOR_H := 2.3
const SHAFT_HALF := 1.75      ## stairwell is 3.5 m wide: two flights side by side
const LANDING := 1.8
const RUN := 3.0
const PARAPET := 1.0
const HUT := 2.8
const STEPS := 10
const PARTITION_HP := 160.0
const INTERIOR_RANGE := 90.0   ## metres: inside detail is hidden beyond this

var body: StaticBody3D
var _out: BoxBatch
var _in: BoxBatch
var _rng := RandomNumberGenerator.new()
var _pending := false


func _ready() -> void:
	add_to_group("city_building")
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	(func() -> void:
		_pending = false
		_rebuild()).call_deferred()


# --- Layout -----------------------------------------------------------------

func storey_y(k: int) -> float:
	return k * STOREY


func roof_y() -> float:
	return floors * STOREY


func _hw() -> float:
	return width / 2.0


func _hd() -> float:
	return depth / 2.0


## Interior faces of the walls.
func _zb() -> float:
	return -_hd() + WALL


func _zfront() -> float:
	return _hd() - WALL


## Front edge of the stairwells (the floor landing's front).
func _zf() -> float:
	return _zb() + LANDING + RUN + LANDING


## Window bay centres along the width.
func _bays() -> Array[float]:
	var n := maxi(1, floori((width - 1.2) / BAY))
	var margin := (width - n * BAY) / 2.0
	var out: Array[float] = []
	for j in n:
		out.append(-_hw() + margin + BAY * (j + 0.5))
	return out


## X of each stairwell's centre, snapped to a window bay.
func stair_xs() -> Array[float]:
	var bays := _bays()
	var sections := maxi(1, roundi(width / 20.0))
	var out: Array[float] = []
	for i in sections:
		var want := -_hw() + width * (i + 0.5) / sections
		var best := bays[0]
		for b in bays:
			if absf(b - want) < absf(best - want):
				best = b
		if not out.has(best):
			out.append(best)
	return out


## The stretches of floor between stairwells: [x0, x1] pairs (interior).
func wings() -> Array:
	var out := []
	var x := -_hw() + WALL
	for sx in stair_xs():
		var left := sx - SHAFT_HALF - PART
		if left - x > 1.5:
			out.append([x, left])
		x = sx + SHAFT_HALF + PART
	if _hw() - WALL - x > 1.5:
		out.append([x, _hw() - WALL])
	return out


## Room partitions inside a wing: x of each wall, on bay boundaries every 2 bays.
func _room_walls(wing: Array) -> Array[float]:
	var out: Array[float] = []
	var bays := _bays()
	var last: float = wing[0]
	for j in range(1, bays.size()):
		var boundary := (bays[j - 1] + bays[j]) / 2.0
		if boundary - last >= 5.0 and wing[1] - boundary >= 3.5 and boundary > wing[0] and boundary < wing[1]:
			out.append(boundary)
			last = boundary
	return out


## Room rectangles on any floor: [x0, x1, z0, z1] in local space.
func rooms() -> Array:
	var out := []
	for wing: Array in wings():
		var xs: Array[float] = [wing[0]]
		xs.append_array(_room_walls(wing))
		xs.append(wing[1])
		for i in xs.size() - 1:
			out.append([xs[i], xs[i + 1], _zb(), _zf()])
			out.append([xs[i], xs[i + 1], _zf() + PART, _zfront()])
	return out


## Middle of every room on storey `k`, in world space (spawn and patrol points).
func room_points(k: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for r: Array in rooms():
		out.append(to_global(Vector3((r[0] + r[1]) / 2.0, storey_y(k) + 0.1, (r[2] + r[3]) / 2.0)))
	for sx in stair_xs():
		out.append(to_global(Vector3(sx, storey_y(k) + 0.1, (_zf() + _zfront()) / 2.0)))   # the hall
	return out


## Spots a couple of metres inside the windows of storey `k` on the front (+1) or back (-1)
## facade, in world space: where a machine gunner or sniper sets up.
func window_points(k: int, side := 1) -> PackedVector3Array:
	var out := PackedVector3Array()
	var z := (_zfront() - 2.2) if side > 0 else (_zb() + 2.2)   # behind the furniture under the window
	for b in _bays():
		var in_shaft := false
		for sx in stair_xs():
			if absf(b - sx) < SHAFT_HALF + 0.5:
				in_shaft = true
		if not in_shaft:
			out.append(to_global(Vector3(b, storey_y(k) + 0.1, z)))
	return out


## Walkable spots on the roof, in world space.
func roof_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for fx: float in [-0.35, 0.35]:
		for fz: float in [-0.25, 0.3]:
			var p := Vector3(_hw() * fx * 2.0, roof_y() + 0.1, _hd() * fz * 2.0)
			var clear := true
			for sx in stair_xs():
				if absf(p.x - sx) < SHAFT_HALF + 1.2 and p.z < _zf() + 1.0:
					clear = false
			if clear:
				out.append(to_global(p))
	return out


## Outside the street doors, in world space.
func entrance_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for sx in stair_xs():
		out.append(to_global(Vector3(sx, 0.1, _hd() + 2.0)))
	return out


# --- Building ---------------------------------------------------------------

func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.owner == null:
			remove_child(child)
			child.queue_free()
	_rng.seed = hash([seed, width, depth, floors])
	_out = BoxBatch.new()
	_in = BoxBatch.new()
	body = StaticBody3D.new()
	body.name = "Body"
	body.set_meta("ground", 2)   # Sounds.Ground.WOOD: hard floors underfoot
	add_child(body)

	for k in floors:
		_storey(k)
	_roof()

	var outside := MeshInstance3D.new()
	outside.name = "Outside"
	outside.mesh = _out.commit()
	body.add_child(outside)
	var inside := MeshInstance3D.new()
	inside.name = "Inside"
	inside.mesh = _in.commit()
	inside.visibility_range_end = INTERIOR_RANGE
	inside.visibility_range_end_margin = 10.0
	inside.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	body.add_child(inside)
	_out = null
	_in = null


func _outer_mat() -> String:
	match style:
		Style.BRICK:
			return "brick"
		Style.PLASTER:
			return "plaster"
	return "panel"


## A solid box: collision plus a mesh in `batch`.
func _solid(batch: BoxBatch, center: Vector3, size: Vector3, mat: String, basis := Basis.IDENTITY) -> void:
	batch.box(center, size, mat, basis)
	_shape(center, size, basis)


func _shape(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var id := body.create_shape_owner(body)
	body.shape_owner_add_shape(id, shape)
	body.shape_owner_set_transform(id, Transform3D(basis, center))


## An outside wall piece: a weathered outer skin and wallpaper inside, one collider.
## `normal` points out of the building (unit X or Z).
func _ext_wall(center: Vector3, size: Vector3, normal: Vector3) -> void:
	_shape(center, size)
	var axis_len := absf(normal.x) * size.x + absf(normal.z) * size.z   # thickness
	var outer := size
	var inner := size
	if absf(normal.x) > 0.5:
		outer.x = axis_len * 0.67
		inner.x = axis_len * 0.33
	else:
		outer.z = axis_len * 0.67
		inner.z = axis_len * 0.33
	var out_c := center + normal * axis_len * (0.5 - 0.67 / 2.0)
	var in_c := center - normal * axis_len * (0.5 - 0.33 / 2.0)
	_out.box(out_c, outer, _outer_mat())
	_in.box(in_c, inner, "wallpaper")


## One facade of storey `k`. `openings` are [centre along, width, bottom, top]
## measured along `along` from `origin`; walls fill the rest.
func _facade(k: int, origin: Vector3, along: Vector3, length: float, normal: Vector3, openings: Array) -> void:
	var y0 := storey_y(k)
	openings.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cursor := -length / 2.0
	var thick := Vector3(absf(normal.x), 0, absf(normal.z)) * WALL
	var dir := Vector3(absf(along.x), 0, absf(along.z))
	for o: Array in openings:
		var a: float = o[0] - o[1] / 2.0
		var b: float = o[0] + o[1] / 2.0
		if a > cursor + 0.01:
			var len := a - cursor
			_ext_wall(origin + along * (cursor + len / 2.0) + Vector3.UP * (y0 + STOREY / 2.0), dir * len + thick + Vector3.UP * STOREY, normal)
		if o[2] > 0.01:
			_ext_wall(origin + along * o[0] + Vector3.UP * (y0 + o[2] / 2.0), dir * o[1] + thick + Vector3.UP * o[2], normal)
		if o[3] < STOREY - 0.01:
			var h: float = STOREY - o[3]
			_ext_wall(origin + along * o[0] + Vector3.UP * (y0 + o[3] + h / 2.0), dir * o[1] + thick + Vector3.UP * h, normal)
		cursor = b
	if cursor < length / 2.0 - 0.01:
		var len := length / 2.0 - cursor
		_ext_wall(origin + along * (cursor + len / 2.0) + Vector3.UP * (y0 + STOREY / 2.0), dir * len + thick + Vector3.UP * STOREY, normal)
	# A thin sill ledge outside each window.
	for o: Array in openings:
		if o[2] > 0.5:
			_out.box(origin + along * o[0] + normal * (WALL / 2.0 + 0.06) + Vector3.UP * (y0 + o[2] - 0.03), dir * (o[1] + 0.2) + Vector3(absf(normal.x), 0, absf(normal.z)) * 0.14 + Vector3.UP * 0.06, "concrete")


func _window(at: float, k: int) -> Array:
	if damage > 0.0 and _rng.randf() < damage * 0.22:
		return [at, 2.4, 0.0 if k == 0 else 0.35, 2.75]   # blown out
	return [at, WIN_W, SILL, HEAD]


func _storey(k: int) -> void:
	var y0 := storey_y(k)
	var hw := _hw()
	var hd := _hd()
	var xs := stair_xs()

	# Facades. Front: a street door at each stairwell on the ground floor, one
	# shop or back door per wing. Back: the stairwell bays are blank.
	var front := []
	var back := []
	var wing_doors := {}
	if k == 0:
		for w: Array in wings():
			var candidates := _bays().filter(func(b: float) -> bool: return b > w[0] + 1.0 and b < w[1] - 1.0)
			if not candidates.is_empty():
				wing_doors[candidates[_rng.randi() % candidates.size()]] = true
	for b in _bays():
		var at_stair := false
		for sx in xs:
			if absf(b - sx) < 0.01:
				at_stair = true
		if at_stair:
			front.append([b, 1.9, 0.0, DOOR_H] if k == 0 else _window(b, k))
			continue
		var in_shaft := false
		for sx in xs:
			if absf(b - sx) < SHAFT_HALF + 0.75:
				in_shaft = true
		if k == 0 and wing_doors.has(b):
			front.append([b, DOOR_W + 0.2, 0.0, DOOR_H])
			back.append([b, DOOR_W, 0.0, DOOR_H])
		else:
			front.append(_window(b, k))
			if not in_shaft:
				back.append(_window(b, k))
	_facade(k, Vector3(0, 0, hd - WALL / 2.0), Vector3.RIGHT, width, Vector3.BACK, front)
	_facade(k, Vector3(0, 0, -hd + WALL / 2.0), Vector3.RIGHT, width, Vector3.FORWARD, back)
	# Sides: the walls cover the corners; windows into the end rooms.
	var side_len := depth - 2.0 * WALL
	for sxs: float in [-1.0, 1.0]:
		var openings := []
		for zc: float in [(_zb() + _zf()) / 2.0, (_zf() + _zfront()) / 2.0]:
			openings.append(_window(zc, k))
		_facade(k, Vector3(sxs * (hw - WALL / 2.0), 0, 0), Vector3.BACK, side_len, Vector3(sxs, 0, 0), openings)
	# Balconies on the front of panel and plaster blocks: vault out of the window.
	if style != Style.BRICK and k >= 1:
		for b in _bays():
			var clear := true
			for sx in xs:
				if absf(b - sx) < SHAFT_HALF + 0.75:
					clear = false
			if clear and _rng.randf() < 0.3:
				_balcony(b, y0)

	# Floor slab with holes for the stair flights.
	_floor(k)

	# Stairwells, halls and rooms.
	for sx in xs:
		_stairs(sx, k)
		_hall(sx, k)
	for w: Array in wings():
		_wing(w, k)


func _balcony(x: float, y0: float) -> void:
	var z := _hd() + 0.6
	var mat := _outer_mat()
	_solid(_out, Vector3(x, y0 - 0.1, z), Vector3(2.8, 0.2, 1.2), "concrete")
	_solid(_out, Vector3(x, y0 + 0.5, z + 0.55), Vector3(2.8, 1.0, 0.1), mat)
	for s: float in [-1.0, 1.0]:
		_solid(_out, Vector3(x + s * 1.35, y0 + 0.5, z), Vector3(0.1, 1.0, 1.1), mat)


## The floor of storey `k` (the ceiling of the one below), with the stair holes.
func _floor(k: int) -> void:
	var y0 := storey_y(k)
	var x0 := -_hw() + WALL
	var x1 := _hw() - WALL
	var z0 := _zb()
	var z1 := _zfront()
	if k == 0:
		_solid(_out, Vector3(0, y0 - 0.08, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.2, z1 - z0), "concrete")
		_floor_finish(y0)
		return
	var hole_z1 := _zf() - LANDING
	var x := x0
	for sx in stair_xs():
		var a := sx - SHAFT_HALF
		var b := sx + SHAFT_HALF
		if a > x:
			_solid(_out, Vector3((x + a) / 2.0, y0 - SLAB / 2.0, (z0 + z1) / 2.0), Vector3(a - x, SLAB, z1 - z0), "concrete")
		_solid(_out, Vector3(sx, y0 - SLAB / 2.0, (hole_z1 + z1) / 2.0), Vector3(b - a, SLAB, z1 - hole_z1), "concrete")
		x = b
	if x1 > x:
		_solid(_out, Vector3((x + x1) / 2.0, y0 - SLAB / 2.0, (z0 + z1) / 2.0), Vector3(x1 - x, SLAB, z1 - z0), "concrete")
	_floor_finish(y0)


## Linoleum in the rooms, just above the slab.
func _floor_finish(y0: float) -> void:
	for r: Array in rooms():
		_in.box(Vector3((r[0] + r[1]) / 2.0, y0 + 0.01, (r[2] + r[3]) / 2.0), Vector3(r[1] - r[0], 0.02, r[3] - r[2]), "linoleum", Basis.IDENTITY, true)


## Two flights and a half landing from storey `k` up to storey k + 1 (or the roof).
func _stairs(sx: float, k: int) -> void:
	var y0 := storey_y(k)
	var zb := _zb()
	var zf := _zf()
	var top_z := zf - LANDING       # where the flights meet the floor landing
	var mid_z := zb + LANDING       # where they meet the half landing
	var half := STOREY / 2.0
	var slope := atan2(half, RUN)
	var ramp_len := sqrt(RUN * RUN + half * half)
	var flight_w := SHAFT_HALF - PART / 2.0
	for f in 2:
		# Flight A (left) climbs towards the back, flight B (right) comes forward.
		var x := sx - SHAFT_HALF + flight_w / 2.0 if f == 0 else sx + SHAFT_HALF - flight_w / 2.0
		var base := y0 + half * f
		var basis := Basis(Vector3.RIGHT, slope if f == 0 else -slope)
		var mid := Vector3(x, base + half / 2.0, (top_z + mid_z) / 2.0)
		var normal := basis * Vector3.UP
		_shape(mid - normal * 0.1, Vector3(flight_w, 0.2, ramp_len), basis)
		var rise := half / STEPS
		var tread := RUN / STEPS
		for i in STEPS:
			var top := base + rise * (i + 1)
			var z := (top_z - tread * (i + 0.5)) if f == 0 else (mid_z + tread * (i + 0.5))
			_in.box(Vector3(x, top - 0.15, z), Vector3(flight_w, 0.3, tread), "concrete", Basis.IDENTITY, true)
		# Handrail along the open side.
		var rail_x := sx - PART / 2.0 - 0.05 if f == 0 else sx + PART / 2.0 + 0.05
		_in.box(Vector3(rail_x, base + half / 2.0 + 0.95, (top_z + mid_z) / 2.0), Vector3(0.05, 0.05, ramp_len), "rust", basis)
	# Half landing.
	_solid(_in, Vector3(sx, y0 + half - 0.1, (zb + mid_z) / 2.0), Vector3(SHAFT_HALF * 2.0, 0.2, LANDING), "concrete")
	# The wall between the flights, up through this storey.
	_solid(_in, Vector3(sx, y0 + STOREY / 2.0, (top_z + mid_z) / 2.0), Vector3(PART, STOREY, RUN), "concrete")


## Walls either side of the stairwell and its hall, with doors into the wings.
func _hall(sx: float, k: int) -> void:
	var y0 := storey_y(k)
	var zb := _zb()
	var zf := _zf()
	var z1 := _zfront()
	for side: float in [-1.0, 1.0]:
		var x := sx + side * (SHAFT_HALF + PART / 2.0)
		if x < -_hw() + WALL + 0.5 or x > _hw() - WALL - 0.5:
			continue
		# Stairwell side: solid.
		_solid(_in, Vector3(x, y0 + (STOREY - SLAB) / 2.0, (zb + zf) / 2.0), Vector3(PART, STOREY - SLAB, zf - zb), "concrete")
		# Hall side: a doorway in the middle.
		_partition(Vector3(x, y0, (zf + z1) / 2.0), z1 - zf, Vector3.BACK, true, false, "concrete")


## A wall of length `length` centred on `center` (y = floor level) running
## along `along`, optionally with a doorway in the middle; optionally breakable.
func _partition(center: Vector3, length: float, along: Vector3, door: bool, breakable: bool, mat := "wallpaper") -> void:
	var h := STOREY - SLAB
	var dir := Vector3(absf(along.x), 0, absf(along.z))
	var thick := Vector3(absf(along.z), 0, absf(along.x)) * PART
	if not door:
		var size := dir * length + thick + Vector3.UP * h
		var c := center + Vector3.UP * h / 2.0
		if breakable:
			var piece := PropBuilder.box(self, c, size, mat)
			Destruction.make_breakable(piece, PARTITION_HP)
			piece.set_meta("break_sound", Sounds.BREAK_HARD)
			for mi in piece.find_children("*", "MeshInstance3D", false, false):
				(mi as MeshInstance3D).visibility_range_end = INTERIOR_RANGE
		else:
			_solid(_in, c, size, mat)
		return
	var side_len := (length - DOOR_W) / 2.0
	for s: float in [-1.0, 1.0]:
		var c := center + along * s * (DOOR_W / 2.0 + side_len / 2.0) + Vector3.UP * h / 2.0
		_solid(_in, c, dir * side_len + thick + Vector3.UP * h, mat)
	var lintel := h - DOOR_H
	_solid(_in, center + Vector3.UP * (DOOR_H + lintel / 2.0), dir * DOOR_W + thick + Vector3.UP * lintel, mat)


## Rooms in one wing: a wall down the middle with a door into each back room,
## and walls between neighbouring rooms (doorway at the front, plain and
## breakable at the back).
func _wing(w: Array, k: int) -> void:
	var y0 := storey_y(k)
	var zb := _zb()
	var zf := _zf()
	var z1 := _zfront()
	var xs: Array[float] = [w[0]]
	xs.append_array(_room_walls(w))
	xs.append(w[1])
	for i in xs.size() - 1:
		var a: float = xs[i]
		var b: float = xs[i + 1]
		_partition(Vector3((a + b) / 2.0, y0, zf + PART / 2.0), b - a, Vector3.RIGHT, true, false)
		if furnished:
			_furnish([a, b, zb, zf], y0, false)
			_furnish([a, b, zf + PART, z1], y0, true)
	for i in range(1, xs.size() - 1):
		var x: float = xs[i]
		_partition(Vector3(x, y0, (zb + zf) / 2.0), zf - zb, Vector3.BACK, false, true)
		_partition(Vector3(x, y0, (zf + PART + z1) / 2.0), z1 - zf - PART, Vector3.BACK, true, false)


## A few pieces of furniture along the outside wall of a room: cover, and
## something to look at. Doorways are in the middle of the inside walls, so
## everything stays in the band by the windows and out of the way.
func _furnish(r: Array, y0: float, front_row: bool) -> void:
	var x0: float = r[0] + PART / 2.0
	var x1: float = r[1] - PART / 2.0
	var against_z: float = r[3] if front_row else r[2]   # the outside wall
	var dz := -1.0 if front_row else 1.0
	var cx := (x0 + x1) / 2.0
	for side: float in [-1.0, 1.0]:
		var corner_x := x0 if side < 0.0 else x1
		var dx := -side
		match _rng.randi() % 4:
			0:   # wardrobe in the corner
				var s := Vector3(0.6, 2.0, 1.1)
				_solid(_in, Vector3(corner_x + dx * s.x / 2.0, y0 + s.y / 2.0, against_z + dz * (s.z / 2.0 + 0.05)), s, "planks")
			1:   # sofa under the window
				var s := Vector3(2.0, 0.8, 0.9)
				_solid(_in, Vector3(corner_x + dx * (s.x / 2.0 + 0.7), y0 + s.y / 2.0, against_z + dz * (s.z / 2.0 + 0.05)), s, "canvas")
			2:   # cupboard knocked askew
				var s := Vector3(1.0, 0.9, 0.6)
				_solid(_in, Vector3(corner_x + dx * (s.x / 2.0 + 0.1), y0 + s.y / 2.0, against_z + dz * (s.z / 2.0 + 0.1)), s, "planks",
						Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)))
			_:
				pass   # nothing in this corner
	if _rng.randf() < 0.6 and x1 - x0 > 4.0:
		# A table by the window, in the middle of the room.
		var s := Vector3(1.4, 0.75, 0.8)
		_solid(_in, Vector3(cx, y0 + s.y / 2.0, against_z + dz * 1.4), s, "planks")


func _roof() -> void:
	var y := roof_y()
	var hw := _hw()
	var hd := _hd()
	# Roof slab with the stair holes (covered by the huts).
	var x0 := -hw + WALL
	var x1 := hw - WALL
	var z0 := _zb()
	var z1 := _zfront()
	var hole_z1 := _zf() - LANDING
	# A caved-in end on heavily damaged blocks.
	var cave: Array = []
	if damage >= 0.5 and wings().size() > 0:
		var w: Array = wings()[_rng.randi() % wings().size()]
		cave = [w[0] + 1.0, minf(w[1] - 1.0, w[0] + 7.0)]
	var cuts: Array = []
	for sx in stair_xs():
		cuts.append([sx - SHAFT_HALF, sx + SHAFT_HALF, "stair"])
	if not cave.is_empty():
		cuts.append([cave[0], cave[1], "cave"])
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var x := x0
	for c: Array in cuts:
		if c[0] > x:
			_solid(_out, Vector3((x + c[0]) / 2.0, y - SLAB / 2.0, (z0 + z1) / 2.0), Vector3(c[0] - x, SLAB, z1 - z0), "roof_tar")
		if c[2] == "stair":
			_solid(_out, Vector3((c[0] + c[1]) / 2.0, y - SLAB / 2.0, (hole_z1 + z1) / 2.0), Vector3(c[1] - c[0], SLAB, z1 - hole_z1), "roof_tar")
		else:
			# Rubble on the top floor below the hole, charred beams across it.
			for i in 6:
				var p := Vector3(_rng.randf_range(c[0], c[1]), y - STOREY + 0.2, _rng.randf_range(z0 + 1.0, z1 - 1.0))
				var s := Vector3(_rng.randf_range(0.6, 1.4), _rng.randf_range(0.2, 0.5), _rng.randf_range(0.5, 1.2))
				_solid(_in, p, s, "concrete", Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, 0)))
			for i in 2:
				_out.box(Vector3((c[0] + c[1]) / 2.0, y - 0.3 - i * 0.4, _rng.randf_range(z0 + 1.0, z1 - 1.0)), Vector3(c[1] - c[0] + 0.6, 0.2, 0.2), "rust",
						Basis(Vector3.FORWARD, _rng.randf_range(-0.15, 0.15)))
		x = maxf(x, c[1])
	if x1 > x:
		_solid(_out, Vector3((x + x1) / 2.0, y - SLAB / 2.0, (z0 + z1) / 2.0), Vector3(x1 - x, SLAB, z1 - z0), "roof_tar")
	# Parapet round the edge.
	for s: float in [-1.0, 1.0]:
		_solid(_out, Vector3(0, y + PARAPET / 2.0, s * (hd - WALL / 2.0)), Vector3(width, PARAPET, WALL), _outer_mat())
		_solid(_out, Vector3(s * (hw - WALL / 2.0), y + PARAPET / 2.0, 0), Vector3(WALL, PARAPET, depth - 2.0 * WALL), _outer_mat())
		_out.box(Vector3(0, y + PARAPET + 0.04, s * (hd - WALL / 2.0)), Vector3(width + 0.1, 0.08, WALL + 0.1), "concrete")
		_out.box(Vector3(s * (hw - WALL / 2.0), y + PARAPET + 0.04, 0), Vector3(WALL + 0.1, 0.08, depth), "concrete")
	# A stair hut over each stairwell, door facing forward onto the roof.
	for sx in stair_xs():
		var a := sx - SHAFT_HALF - PART
		var b := sx + SHAFT_HALF + PART
		var zf := _zf()
		for side: float in [a + PART / 2.0, b - PART / 2.0]:
			_solid(_out, Vector3(side, y + HUT / 2.0, (z0 + zf) / 2.0), Vector3(PART, HUT, zf - z0), "concrete")
		var door_side := (b - a - DOOR_W) / 2.0
		for s: float in [-1.0, 1.0]:
			_solid(_out, Vector3(sx + s * (DOOR_W / 2.0 + door_side / 2.0), y + HUT / 2.0, zf + PART / 2.0), Vector3(door_side, HUT, PART), "concrete")
		_solid(_out, Vector3(sx, y + (DOOR_H + HUT) / 2.0, zf + PART / 2.0), Vector3(DOOR_W, HUT - DOOR_H, PART), "concrete")
		_solid(_out, Vector3(sx, y + HUT + 0.1, (z0 + zf) / 2.0), Vector3(b - a + 0.2, 0.2, zf - z0 + 0.4), "roof_tar")
		# The back wall of the hut is the building's back wall carried up.
		_solid(_out, Vector3(sx, y + HUT / 2.0, -hd + WALL / 2.0), Vector3(b - a, HUT, WALL), _outer_mat())
	# Roof clutter: vents and an aerial.
	for i in maxi(1, int(width / 12.0)):
		var p := Vector3(_rng.randf_range(-hw + 2.0, hw - 2.0), y + 0.4, _rng.randf_range(_zf() + 0.8, z1 - 1.0))
		_solid(_out, p, Vector3(0.8, 0.8, 0.8), "concrete")
