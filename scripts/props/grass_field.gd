class_name GrassField
extends Node3D
## A carpet of meadow grass around the camera that sways in the wind
## (assets/shaders/grass.gdshader). The ground is cut into square chunks; the
## chunks within `radius` of the camera are planted as MultiMeshes and freed
## again as you move away, a few per frame, so the field follows you without
## costing much. Every chunk is planted from its own seed, so walking back
## brings the same grass back.
## Grass doesn't grow on the painted mud (trenches, village, road, churned
## field) or inside houses, turns straw-coloured on the dry patches, and is
## blown away where a blast digs a crater (see Effects.crater).

const CHUNK := 10.0
const MUD_TEXTURE := 1   # see tools/build_terrain.gd
const DRY_TEXTURE := 2
const ROCK_TEXTURE := 3   # mountain maps: bare rock and snow grow nothing
const SNOW_TEXTURE := 4
const BLADES := 10
const SHADER := preload("res://assets/shaders/grass.gdshader")

@export var radius := 38.0          ## metres around the camera that get grass
@export var density := 7.0          ## grass clumps per square metre
@export var area := Rect2(-150, -260, 300, 330)   ## only grows inside this world X/Z rectangle
@export var builds_per_frame := 4

var _chunks := {}            # Vector2i -> MultiMeshInstance3D
var _positions := {}         # Vector2i -> PackedVector3Array (clump positions, for tests)
var _queue: Array[Vector2i] = []
var _center := Vector2i(1 << 20, 0)
var _craters: Array[Vector4] = []   # x, y, z, radius
var _houses: Array = []      # [Transform3D inverse, half size Vector2]
var _data: Object
var _material: ShaderMaterial
static var _mesh: ArrayMesh


func _ready() -> void:
	add_to_group("grass")
	var q := GameSettings.grass_settings()
	radius = q.x
	density = q.y
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("fade_end", radius)
	_material.set_shader_parameter("fade_start", radius * 0.68)
	if _mesh == null:
		_mesh = _clump_mesh()


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _data == null:
		var terrain := get_tree().current_scene.find_child("Terrain3D", true, false) if get_tree().current_scene else null
		if terrain == null:
			return
		_data = terrain.get("data")
		_find_houses()
	var c := Vector2i(floori(cam.global_position.x / CHUNK), floori(cam.global_position.z / CHUNK))
	var first := _chunks.is_empty() and _queue.is_empty()
	if c != _center:
		_center = c
		_retarget(cam.global_position)
	# Plant everything at once the first time so the field doesn't pop in.
	var n := _queue.size() if first else builds_per_frame
	for i in mini(n, _queue.size()):
		_build(_queue.pop_front())


## Stronger gusts (rain and storms). 0.22 is a breezy summer day.
func set_wind(strength: float) -> void:
	if _material:
		_material.set_shader_parameter("wind_strength", strength)


## Settings changed: replant with a new reach and thickness.
func set_quality(new_radius: float, new_density: float) -> void:
	if is_equal_approx(new_radius, radius) and is_equal_approx(new_density, density):
		return
	radius = new_radius
	density = new_density
	if _material:
		_material.set_shader_parameter("fade_end", radius)
		_material.set_shader_parameter("fade_start", radius * 0.68)
	for key: Vector2i in _chunks:
		_chunks[key].queue_free()
	_chunks.clear()
	_positions.clear()
	_queue.clear()
	_center = Vector2i(1 << 20, 0)


## Chunks planted right now.
func chunk_count() -> int:
	return _chunks.size()


## Grass clumps within `r` metres (on the ground plane) of `pos`.
func clumps_near(pos: Vector3, r: float) -> int:
	var n := 0
	for key: Vector2i in _positions:
		for p in _positions[key]:
			if Vector2(p.x - pos.x, p.z - pos.z).length() < r:
				n += 1
	return n


## A blast dug a crater: clear the grass inside it and replant the chunks
## round it.
func dig(pos: Vector3, r: float) -> void:
	_craters.append(Vector4(pos.x, pos.y, pos.z, r))
	var reach := int(ceil(r / CHUNK)) + 1
	var c := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
	for x in range(c.x - reach, c.x + reach + 1):
		for z in range(c.y - reach, c.y + reach + 1):
			var key := Vector2i(x, z)
			if _chunks.has(key):
				_build(key)


func _retarget(cam_pos: Vector3) -> void:
	var reach := int(ceil(radius / CHUNK)) + 1
	var wanted := {}
	for x in range(_center.x - reach, _center.x + reach + 1):
		for z in range(_center.y - reach, _center.y + reach + 1):
			var mid := Vector2((x + 0.5) * CHUNK, (z + 0.5) * CHUNK)
			if mid.distance_to(Vector2(cam_pos.x, cam_pos.z)) <= radius + CHUNK * 0.71:
				wanted[Vector2i(x, z)] = true
	for key: Vector2i in _chunks.keys():
		if not wanted.has(key):
			_chunks[key].queue_free()
			_chunks.erase(key)
			_positions.erase(key)
	_queue.clear()
	for key: Vector2i in wanted:
		if not _chunks.has(key):
			_queue.append(key)
	var here := Vector2(cam_pos.x, cam_pos.z)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (Vector2(a) + Vector2(0.5, 0.5)).distance_squared_to(here / CHUNK) < (Vector2(b) + Vector2(0.5, 0.5)).distance_squared_to(here / CHUNK))


func _build(key: Vector2i) -> void:
	if _chunks.has(key):
		_chunks[key].queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ 0x5eed
	var xforms: Array[Transform3D] = []
	var custom := PackedColorArray()
	var spots := PackedVector3Array()
	var count := int(density * CHUNK * CHUNK)
	for i in count:
		var x := (key.x + rng.randf()) * CHUNK
		var z := (key.y + rng.randf()) * CHUNK
		var s := rng.randf_range(0.8, 1.5)
		var yaw := rng.randf() * TAU
		var r := rng.randf()
		if not area.has_point(Vector2(x, z)):
			continue
		var pos := Vector3(x, 0, z)
		var tex := Vector3.ZERO
		if _data:
			pos.y = _data.call("get_height", pos)
			if is_nan(pos.y):
				continue
			tex = _data.call("get_texture_id", pos)
			if _is_mud(tex):
				continue
		if _in_house(pos) or _in_crater(pos):
			continue
		var dry := 0.0
		if tex.y == DRY_TEXTURE:
			dry = tex.z
		elif tex.x == DRY_TEXTURE:
			dry = 1.0 - tex.z
		xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), to_local(pos - Vector3(0, 0.03, 0))))
		custom.append(Color(clampf(dry * 1.1, 0.0, 1.0), r, 0, 0))
		spots.append(pos)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, custom[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass_%d_%d" % [key.x, key.y]
	mmi.multimesh = mm
	mmi.material_override = _material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_chunks[key] = mmi
	_positions[key] = spots


func _is_mud(tex: Vector3) -> bool:
	for bare: int in [MUD_TEXTURE, ROCK_TEXTURE, SNOW_TEXTURE]:
		if (tex.y == bare and tex.z >= 0.3) or (tex.x == bare and tex.z < 0.7):
			return true
	return false


func _in_crater(pos: Vector3) -> bool:
	for c in _craters:
		if Vector2(pos.x - c.x, pos.z - c.z).length() < c.w * 1.05:
			return true
	return false


func _in_house(pos: Vector3) -> bool:
	for h in _houses:
		var local: Vector3 = h[0] * pos
		if absf(local.x) < h[1].x and absf(local.z) < h[1].y:
			return true
	return false


func _find_houses() -> void:
	_houses.clear()
	for n in get_tree().current_scene.find_children("*", "House", true, false):
		var house := n as House
		_houses.append([house.global_transform.affine_inverse(), Vector2(house.width / 2.0 + 0.3, house.depth / 2.0 + 0.3)])


## One clump: BLADES thin curved blades leaning out from the middle.
## UV.y runs 0 at the root to 1 at the tip (the shader bends and shades by it).
static func _clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	const SEGMENTS := 3
	for b in BLADES:
		var yaw := TAU * b / BLADES + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var root := out * rng.randf_range(0.0, 0.22)
		var side := Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var height := rng.randf_range(0.3, 0.62)
		var lean := rng.randf_range(0.08, 0.28)
		var width := rng.randf_range(0.018, 0.03)
		var normal := out.cross(side).normalized()
		if normal.y < 0.0:
			normal = -normal
		var rows: Array = []
		for s in SEGMENTS + 1:
			var t := float(s) / SEGMENTS
			var centre := root + Vector3(0, height * t, 0) + out * lean * t * t
			var w := width * (1.0 - t) if s < SEGMENTS else 0.0
			rows.append([centre - side * w, centre + side * w, t])
		for s in SEGMENTS:
			var a: Array = rows[s]
			var c: Array = rows[s + 1]
			_tri(st, normal, a[0], a[2], a[1], a[2], c[1], c[2])
			if s < SEGMENTS - 1:
				_tri(st, normal, a[0], a[2], c[1], c[2], c[0], c[2])
	st.generate_tangents()
	return st.commit()


static func _tri(st: SurfaceTool, n: Vector3, p0: Vector3, t0: float, p1: Vector3, t1: float, p2: Vector3, t2: float) -> void:
	for v in [[p0, t0], [p1, t1], [p2, t2]]:
		st.set_normal(n)
		st.set_uv(Vector2(0.5, v[1]))
		st.add_vertex(v[0])
