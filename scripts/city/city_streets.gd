@tool
class_name CityStreets
extends Node3D
## The ground of the city and everything in the streets: asphalt, pavements,
## courtyard and park ground, road markings, lamp posts, burned-out cars,
## concrete blocks and anti-tank "hedgehogs", the monument on the square, a
## skyline of far-off blocks beyond the edge and invisible walls at the edge
## of the playable area. All merged into a few meshes on one StaticBody3D.
## Block kinds come from CityLevel's grid (see `kinds`); the seed varies the
## clutter.

@export var clutter_seed := 5:
	set(v):
		clutter_seed = v
		_queue_rebuild()
## Kind of each block, row by row from the south: "private", "yard", "square",
## "hall", "park", "ruin". Written by tools/build_city.gd.
@export var kinds: PackedStringArray = []:
	set(v):
		kinds = v
		_queue_rebuild()
## Playable area; walls stop you walking off the map.
@export var bounds := Rect2(-180, -345, 360, 395)

var body: StaticBody3D
var _batch: BoxBatch
var _rng := RandomNumberGenerator.new()
var _pending := false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	(func() -> void:
		_pending = false
		_rebuild()).call_deferred()


func kind_of(c: int, r: int) -> String:
	var i := r * CityLevel.COLS + c
	return kinds[i] if i < kinds.size() else "yard"


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.owner == null:
			remove_child(child)
			child.queue_free()
	_rng.seed = clutter_seed
	_batch = BoxBatch.new()
	body = StaticBody3D.new()
	body.name = "Body"
	add_child(body)

	# Ground: one big slab, asphalt on top.
	_shape(Vector3(0, -0.5, -150), Vector3(1400, 1.0, 1400))
	_batch.box(Vector3(0, -0.05, -150), Vector3(1400, 0.1, 1400), "asphalt", Basis.IDENTITY, true)

	for r in CityLevel.ROWS:
		for c in CityLevel.COLS:
			_block(c, r)
	_markings()
	_lamps()
	_street_clutter()
	_skyline()
	_walls()

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _batch.commit()
	body.add_child(mi)
	_batch = null


func _shape(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var id := body.create_shape_owner(body)
	body.shape_owner_add_shape(id, shape)
	body.shape_owner_set_transform(id, Transform3D(basis, center))


func _solid(center: Vector3, size: Vector3, mat: String, basis := Basis.IDENTITY) -> void:
	_batch.box(center, size, mat, basis)
	_shape(center, size, basis)


## Ground cover of one block. Flush with the street (no kerbs to trip over).
func _block(c: int, r: int) -> void:
	var at := CityLevel.block_center(c, r)
	var b := CityLevel.BLOCK
	var kind := kind_of(c, r)
	match kind:
		"private":
			_batch.box(at + Vector3(0, 0.005, 0), Vector3(b, 0.01, b), "mud", Basis.IDENTITY, true)
			_batch.box(at + Vector3(0, 0.012, 0), Vector3(b - 4.0, 0.01, b - 4.0), "grass", Basis.IDENTITY, true)
		"park":
			_batch.box(at + Vector3(0, 0.008, 0), Vector3(b, 0.01, b), "grass", Basis.IDENTITY, true)
			_batch.box(at + Vector3(0, 0.015, 0), Vector3(3.0, 0.01, b), "paving", Basis.IDENTITY, true)
			_batch.box(at + Vector3(0, 0.016, 0), Vector3(b, 0.01, 3.0), "paving", Basis.IDENTITY, true)
		"square":
			if kind_of(c + 1, r) == "square" and c + 1 < CityLevel.COLS:
				# One open square across both blocks and the street between.
				_batch.box(at + Vector3(CityLevel.PITCH / 2.0, 0.008, 0), Vector3(b + CityLevel.PITCH, 0.01, b), "paving", Basis.IDENTITY, true)
			elif not (c > 0 and kind_of(c - 1, r) == "square"):
				_batch.box(at + Vector3(0, 0.008, 0), Vector3(b, 0.01, b), "paving", Basis.IDENTITY, true)
		_:
			# Pavement round the edge, worn courtyard in the middle.
			_batch.box(at + Vector3(0, 0.008, 0), Vector3(b, 0.01, b), "paving", Basis.IDENTITY, true)
			_batch.box(at + Vector3(0, 0.014, 0), Vector3(b - 16.0, 0.01, b - 16.0), "mud" if kind == "ruin" else "grass", Basis.IDENTITY, true)
	if kind == "square" and c == 2:
		_monument(at + Vector3(CityLevel.PITCH / 2.0, 0, 0))


## The square's monument: a stepped plinth and a tall stone column, a solid
## piece of cover in the middle of open ground.
func _monument(at: Vector3) -> void:
	_solid(at + Vector3(0, 0.3, 0), Vector3(8, 0.6, 8), "concrete")
	_solid(at + Vector3(0, 0.9, 0), Vector3(6, 0.6, 6), "concrete")
	_solid(at + Vector3(0, 2.7, 0), Vector3(3, 3.0, 3), "brick")
	_solid(at + Vector3(0, 7.2, 0), Vector3(1.4, 6.0, 1.4), "concrete")
	_batch.box(at + Vector3(0, 10.6, 0), Vector3(2.2, 0.8, 2.2), "rust")


func _street_lines() -> Array:
	## [is_x_street, coordinate, from, to]: centre lines of every street.
	var out := []
	var half_x := CityLevel.COLS * CityLevel.PITCH / 2.0
	for i in CityLevel.COLS + 1:
		var x := (i - CityLevel.COLS / 2.0) * CityLevel.PITCH
		out.append([false, x, CityLevel.FIRST_ROW_Z + CityLevel.PITCH / 2.0, CityLevel.FIRST_ROW_Z - (CityLevel.ROWS - 0.5) * CityLevel.PITCH])
	for j in CityLevel.ROWS + 1:
		var z := CityLevel.FIRST_ROW_Z + CityLevel.PITCH / 2.0 - j * CityLevel.PITCH
		out.append([true, z, -half_x, half_x])
	return out


## Dashed centre lines.
func _markings() -> void:
	for line: Array in _street_lines():
		var a: float = minf(line[2], line[3])
		var b: float = maxf(line[2], line[3])
		var s := a + 2.0
		while s < b - 2.0:
			var p := Vector3(s + 1.5, 0.004, line[1]) if line[0] else Vector3(line[1], 0.004, s + 1.5)
			if _rng.randf() > 0.15 and not _reserved(p):   # worn away here and there
				var size := Vector3(3.0, 0.01, 0.15) if line[0] else Vector3(0.15, 0.01, 3.0)
				_batch.box(p, size, "plaster", Basis.IDENTITY, true)
			s += 6.0


## Lamp posts along the pavements, some knocked over.
func _lamps() -> void:
	var edge := CityLevel.STREET / 2.0 + 0.6
	for line: Array in _street_lines():
		var a: float = minf(line[2], line[3])
		var b: float = maxf(line[2], line[3])
		var s := a + 10.0
		while s < b - 6.0:
			var side := -1.0 if int(s) % 2 == 0 else 1.0
			var base := Vector3(s, 0, line[1] + side * edge) if line[0] else Vector3(line[1] + side * edge, 0, s)
			if not _near_crossing(base) and not _reserved(base):
				if _rng.randf() < 0.2:
					var lay := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.FORWARD, PI / 2.0 - 0.05)
					_solid(base + Vector3(0, 0.15, 0), Vector3(0.18, 6.0, 0.18), "rust", lay)
				else:
					_solid(base + Vector3(0, 3.0, 0), Vector3(0.18, 6.0, 0.18), "rust")
					var arm := Vector3(0, 0, -side * 0.8) if line[0] else Vector3(-side * 0.8, 0, 0)
					_batch.box(base + Vector3(0, 6.0, 0) + arm, Vector3(0.12, 0.12, 1.6) if line[0] else Vector3(1.6, 0.12, 0.12), "rust")
			s += 24.0


## Streets built over (the town hall) or turned into the square: no lamps,
## markings or clutter there.
func _reserved(p: Vector3) -> bool:
	for r in CityLevel.ROWS:
		for c in CityLevel.COLS - 1:
			var k := kind_of(c, r)
			if (k == "hall" or k == "square") and kind_of(c + 1, r) == k:
				var mid := (CityLevel.block_center(c, r) + CityLevel.block_center(c + 1, r)) / 2.0
				if absf(p.x - mid.x) < CityLevel.STREET / 2.0 + 1.5 and absf(p.z - mid.z) < CityLevel.BLOCK / 2.0 + 1.0:
					return true
	return false


func _near_crossing(p: Vector3) -> bool:
	var fx := fposmod(p.x - CityLevel.PITCH / 2.0, CityLevel.PITCH)
	var fz := fposmod(p.z - (CityLevel.FIRST_ROW_Z + CityLevel.PITCH / 2.0), CityLevel.PITCH)
	var near_x := fx < CityLevel.STREET or fx > CityLevel.PITCH - CityLevel.STREET
	var near_z := fz < CityLevel.STREET or fz > CityLevel.PITCH - CityLevel.STREET
	return near_x and near_z


## Burned-out cars, concrete blocks and hedgehogs: cover in the open streets.
func _street_clutter() -> void:
	for line: Array in _street_lines():
		var a: float = minf(line[2], line[3])
		var b: float = maxf(line[2], line[3])
		var s := a + 8.0 + _rng.randf() * 10.0
		while s < b - 8.0:
			var lane := _rng.randf_range(-3.5, 3.5)
			var p := Vector3(s, 0, line[1] + lane) if line[0] else Vector3(line[1] + lane, 0, s)
			var yaw := (0.0 if line[0] else PI / 2.0) + _rng.randf_range(-0.4, 0.4)
			var roll := _rng.randf()
			if _reserved(p) or _near_crossing(p):
				pass
			elif roll < 0.45:
				_car(p, yaw)
			elif roll < 0.75:
				_concrete_blocks(p, yaw)
			else:
				_hedgehog(p, yaw)
			s += _rng.randf_range(14.0, 26.0)


## A burned-out car: body, cabin, wheels gone.
func _car(p: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	_solid(p + Vector3(0, 0.55, 0), Vector3(4.2, 0.8, 1.8), "rust", basis)
	_solid(p + basis * Vector3(-0.3, 1.25, 0), Vector3(2.2, 0.6, 1.6), "rust", basis)
	for wx: float in [-1.4, 1.4]:
		for wz: float in [-0.8, 0.8]:
			_batch.box(p + basis * Vector3(wx, 0.15, wz), Vector3(0.6, 0.3, 0.25), "rubber", basis)


func _concrete_blocks(p: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw + PI / 2.0)
	for i in 3:
		_solid(p + basis * Vector3((i - 1) * 1.4, 0.45, 0), Vector3(1.2, 0.9, 0.6), "concrete", basis * Basis(Vector3.UP, _rng.randf_range(-0.15, 0.15)))


## A Czech hedgehog: three crossed steel beams.
func _hedgehog(p: Vector3, yaw: float) -> void:
	for i in 3:
		var basis := Basis(Vector3.UP, yaw + i * TAU / 3.0) * Basis(Vector3.RIGHT, 0.95)
		_solid(p + Vector3(0, 0.75, 0), Vector3(0.2, 2.2, 0.2), "rust", basis)


## Rows of distant blocks beyond the edge: just shells, no way in.
func _skyline() -> void:
	var x0 := bounds.position.x - 25.0
	var x1 := bounds.end.x + 25.0
	var z0 := bounds.position.y - 25.0
	var z1 := bounds.end.y + 5.0
	var x := x0
	while x < x1:
		_tower(Vector3(x, 0, z0 - _rng.randf_range(0, 40)))
		x += _rng.randf_range(24.0, 40.0)
	var z := z0
	while z < z1 - 40.0:
		_tower(Vector3(x0 - _rng.randf_range(0, 40), 0, z))
		_tower(Vector3(x1 + _rng.randf_range(0, 40), 0, z))
		z += _rng.randf_range(24.0, 40.0)


func _tower(p: Vector3) -> void:
	var size := Vector3(_rng.randf_range(14, 36), _rng.randf_range(12, 36), _rng.randf_range(12, 18))
	var basis := Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3))
	_batch.box(p + Vector3(0, size.y / 2.0, 0), size, "panel" if _rng.randf() < 0.7 else "brick", basis, true)
	_batch.box(p + Vector3(0, size.y + 0.15, 0), size + Vector3(0.2, 0.3 - size.y, 0.2), "roof_tar", basis, true)


## Invisible walls round the playable area.
func _walls() -> void:
	var r := bounds
	var h := 60.0
	_shape(Vector3(r.get_center().x, h / 2.0, r.position.y), Vector3(r.size.x, h, 1.0))
	_shape(Vector3(r.get_center().x, h / 2.0, r.end.y), Vector3(r.size.x, h, 1.0))
	_shape(Vector3(r.position.x, h / 2.0, r.get_center().y), Vector3(1.0, h, r.size.y))
	_shape(Vector3(r.end.x, h / 2.0, r.get_center().y), Vector3(1.0, h, r.size.y))
