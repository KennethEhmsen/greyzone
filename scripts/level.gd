class_name Level
extends Node3D
## Grey-box test map, built in code so it is easy to tweak:
##   south (z = 0)    : your trench line, where you spawn
##   middle            : open farmland with craters, hay bales and a burned-out wreck
##   z = -40           : a tree line
##   north (z = -90)   : a small fictional village held by the enemy
## Replace these boxes with real models in the vertical slice.

const MUD := Color(0.34, 0.31, 0.24)
const FIELD := Color(0.42, 0.4, 0.28)
const EARTH := Color(0.3, 0.26, 0.2)
const WALL := Color(0.62, 0.6, 0.55)
const ROOF := Color(0.35, 0.22, 0.18)
const WOOD := Color(0.3, 0.22, 0.15)
const LEAVES := Color(0.4, 0.36, 0.2)
const METAL := Color(0.18, 0.17, 0.16)
const HAY := Color(0.6, 0.52, 0.3)

var _materials := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2026
	_environment()
	_box(Vector3(0, -0.5, -60), Vector3(400, 1, 400), FIELD)
	_trenches()
	_field_cover()
	_tree_line(-40.0)
	_tree_line(-125.0)
	_village()
	_bake_navigation()


func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.47, 0.53)
	sky_mat.sky_horizon_color = Color(0.7, 0.7, 0.68)
	sky_mat.ground_horizon_color = Color(0.55, 0.53, 0.48)
	sky_mat.ground_bottom_color = Color(0.25, 0.23, 0.2)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.ambient_light_energy = 0.6
	env.fog_density = 0.0035
	env.fog_light_color = Color(0.55, 0.56, 0.56)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -40, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	add_child(sun)


## Two berms make a 2 m wide trench you can stand in; crouch to drop below the parapet.
func _trenches() -> void:
	for segment: Array in [[-45.0, -12.0], [-9.0, 9.0], [12.0, 45.0]]:
		var x0: float = segment[0]
		var x1: float = segment[1]
		var cx := (x0 + x1) / 2.0
		var length := x1 - x0
		_box(Vector3(cx, 0.65, -1.6), Vector3(length, 1.3, 1.2), MUD)   # front parapet
		_box(Vector3(cx, 0.5, 1.6), Vector3(length, 1.0, 1.2), MUD)     # rear parados
	# Traverses between segments break up blast and fire along the trench.
	for x in [-10.5, 10.5]:
		_box(Vector3(x, 0.65, -0.2), Vector3(1.4, 1.3, 1.6), MUD)
	# Communication trench running back.
	_box(Vector3(-1.6, 0.5, 8.0), Vector3(1.2, 1.0, 12.0), MUD)
	_box(Vector3(1.6, 0.5, 8.0), Vector3(1.2, 1.0, 12.0), MUD)


func _field_cover() -> void:
	for i in 18:
		var p := Vector3(_rng.randf_range(-50, 50), 0, _rng.randf_range(-70, -8))
		match i % 3:
			0:  # crater rim
				_box(p + Vector3(0, 0.25, 0), Vector3(3.0, 0.5, 0.8), EARTH, _rng.randf() * TAU)
			1:  # hay bale
				_box(p + Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.2), HAY, _rng.randf() * TAU)
			2:  # low earth mound
				_box(p + Vector3(0, 0.4, 0), Vector3(2.5, 0.8, 1.5), EARTH, _rng.randf() * TAU)
	# Burned-out vehicle wreck.
	_box(Vector3(14, 1.0, -28), Vector3(2.6, 2.0, 5.5), METAL, 0.4)
	_box(Vector3(14.3, 2.3, -28.6), Vector3(1.6, 0.6, 2.0), METAL, 0.4)


func _tree_line(z: float) -> void:
	var x := -70.0
	while x < 70.0:
		var p := Vector3(x + _rng.randf_range(-1.0, 1.0), 0, z + _rng.randf_range(-3.0, 3.0))
		var h := _rng.randf_range(5.0, 8.0)
		_cylinder(p + Vector3(0, h / 2.0, 0), 0.2, h, WOOD, true)
		_sphere(p + Vector3(0, h, 0), _rng.randf_range(1.4, 2.2), LEAVES)
		x += _rng.randf_range(2.5, 4.5)


func _village() -> void:
	_house(Vector3(-14, 0, -82), 8.0, 6.0, false, 0.0)
	_house(Vector3(4, 0, -86), 7.0, 6.0, true, 0.1)
	_house(Vector3(20, 0, -80), 9.0, 7.0, false, -0.15)
	_house(Vector3(-26, 0, -98), 7.0, 6.0, true, 0.2)
	_house(Vector3(2, 0, -104), 10.0, 7.0, false, 0.0)
	_house(Vector3(24, 0, -100), 6.0, 6.0, true, 0.0)
	# Mission target, parked between the houses.
	var truck := SupplyTruck.new()
	truck.position = Vector3(-6, 0, -93)
	truck.rotation.y = 0.3
	add_child(truck)
	# Garden fences.
	_box(Vector3(-4, 0.6, -76), Vector3(10, 1.2, 0.1), WOOD)
	_box(Vector3(12, 0.6, -92), Vector3(0.1, 1.2, 10), WOOD)


## A hollow house with a door gap facing south. Damaged houses have no roof and a broken wall.
func _house(pos: Vector3, w: float, d: float, damaged: bool, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var h := 3.0
	var t := 0.3
	var door := 1.8
	var side_w := (w - door) / 2.0
	# Front wall with a door gap.
	_box(Vector3(-(door / 2.0 + side_w / 2.0), h / 2.0, d / 2.0), Vector3(side_w, h, t), WALL, 0.0, root)
	_box(Vector3(door / 2.0 + side_w / 2.0, h / 2.0, d / 2.0), Vector3(side_w, h, t), WALL, 0.0, root)
	_box(Vector3(0, h - 0.2, d / 2.0), Vector3(door, 0.4, t), WALL, 0.0, root)
	# Back wall: shot through on damaged houses.
	if damaged:
		_box(Vector3(-w / 4.0, h / 2.0, -d / 2.0), Vector3(w / 2.0, h, t), WALL, 0.0, root)
		_box(Vector3(w / 4.0, 0.6, -d / 2.0), Vector3(w / 2.0, 1.2, t), WALL, 0.0, root)
	else:
		_box(Vector3(0, h / 2.0, -d / 2.0), Vector3(w, h, t), WALL, 0.0, root)
	# Side walls with a window.
	for sx in [-w / 2.0, w / 2.0]:
		_box(Vector3(sx, h / 2.0, -d / 4.0 - 0.4), Vector3(t, h, d / 2.0 - 0.8), WALL, 0.0, root)
		_box(Vector3(sx, h / 2.0, d / 4.0 + 0.4), Vector3(t, h, d / 2.0 - 0.8), WALL, 0.0, root)
		_box(Vector3(sx, 0.5, 0), Vector3(t, 1.0, 1.6), WALL, 0.0, root)
		_box(Vector3(sx, h - 0.4, 0), Vector3(t, 0.8, 1.6), WALL, 0.0, root)
	if not damaged:
		_box(Vector3(0, h + 0.15, 0), Vector3(w + 0.6, 0.3, d + 0.6), ROOF, 0.0, root)


## Bakes a navigation mesh from every static collider in the level, so enemies
## can path around houses, trenches and trees. Done at load time because the
## map is generated in code; once the map is a hand-built scene, bake it in the editor.
func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.filter_baking_aabb = AABB(Vector3(-80, -2, -150), Vector3(160, 14, 170))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, self)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav_mesh
	add_child(region)


# --- primitive helpers -------------------------------------------------------

func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.95
		_materials[color] = m
	return _materials[color]


func _box(pos: Vector3, size: Vector3, color: Color, yaw := 0.0, parent: Node3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _material(color)
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	(parent if parent else self).add_child(body)
	return body


func _cylinder(pos: Vector3, radius: float, height: float, color: Color, solid: bool) -> void:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mesh.mesh = cyl
	mesh.material_override = _material(color)
	if solid:
		var body := StaticBody3D.new()
		body.position = pos
		body.add_child(mesh)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		add_child(body)
	else:
		mesh.position = pos
		add_child(mesh)


func _sphere(pos: Vector3, radius: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 1.6
	mesh.mesh = s
	mesh.material_override = _material(color)
	mesh.position = pos
	add_child(mesh)
