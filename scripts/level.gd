class_name Level
extends Node3D
## Root script of a map scene (scenes/maps/). The map itself is hand-built in
## the editor from the prop scenes in scenes/props/; this script bakes the
## navigation mesh once every prop has built itself, so enemies can path
## around whatever you place, and rebakes it after walls are blown apart.

## Area the navigation mesh covers. Grow it if you extend the map.
@export var nav_bounds := AABB(Vector3(-80, -2, -150), Vector3(160, 14, 170))
## Shortest time between two rebakes after destruction.
@export var rebake_interval := 2.0

var _region: NavigationRegion3D
var _rebake_pending := false
var _baking := false
var _cooldown := 0.0


func _ready() -> void:
	add_to_group("level")
	_region = NavigationRegion3D.new()
	add_child(_region)
	var nav_mesh := _new_nav_mesh()
	var source := _parse(nav_mesh)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	_region.navigation_mesh = nav_mesh


## Asks for a fresh navigation mesh, e.g. after a wall was destroyed. Calls
## are batched, and the bake runs on a background thread. `_at` is where the
## damage was (the city map only rebakes the tile around it).
func request_rebake(_at: Variant = null) -> void:
	_rebake_pending = true


func _process(delta: float) -> void:
	_cooldown -= delta
	if _rebake_pending and not _baking and _cooldown <= 0.0:
		_rebake_pending = false
		_baking = true
		_cooldown = rebake_interval
		var nav_mesh := _new_nav_mesh()
		var source := _parse(nav_mesh)
		NavigationServer3D.bake_from_source_geometry_data_async(nav_mesh, source, _on_baked.bind(nav_mesh))


func is_baking() -> bool:
	return _baking or _rebake_pending


func _on_baked(nav_mesh: NavigationMesh) -> void:
	_baking = false
	if is_instance_valid(_region):
		_region.navigation_mesh = nav_mesh


func _new_nav_mesh() -> NavigationMesh:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.filter_baking_aabb = nav_bounds
	return nav_mesh


## Collects the static colliders. Debris chunks are rigid bodies, so they
## don't block the mesh.
func _parse(nav_mesh: NavigationMesh) -> NavigationMeshSourceGeometryData3D:
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, self)
	return source
