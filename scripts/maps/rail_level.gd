class_name RailLevel
extends Level
## Root script of the rail junction map (scenes/maps/rail_junction.tscn).
## Like the river map, the navigation mesh is baked from the Terrain3D
## surface as well as the props; the climbable buildings (station, signal
## box, grain elevator...) are CityBuildings, so enemies use their stairs.
## See scripts/maps/rail_layout.gd for where everything is.

var player_start := RailLayout.START + Vector3.UP * 0.6
var map_area := Rect2(-170, -270, 340, 340)
var aid_post := RailLayout.START + Vector3(8, 0, 6)


func _init() -> void:
	nav_bounds = AABB(Vector3(-160, -4, -260), Vector3(320, 48, 330))


func _ready() -> void:
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.3)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	super._ready()
	_sync_now.call_deferred()


func _sync_now() -> void:
	NavigationServer3D.map_force_update(get_world_3d().navigation_map)


func _new_nav_mesh() -> NavigationMesh:
	var nav_mesh := super._new_nav_mesh()
	nav_mesh.cell_size = 0.3
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_max_slope = 40.0
	return nav_mesh


func _parse(nav_mesh: NavigationMesh) -> NavigationMeshSourceGeometryData3D:
	var source := super._parse(nav_mesh)
	var terrain := find_child("Terrain3D", true, false)
	if terrain and terrain.has_method("generate_nav_mesh_source_geometry"):
		var faces: PackedVector3Array = terrain.call("generate_nav_mesh_source_geometry", nav_bounds, false)
		if not faces.is_empty():
			source.add_faces(faces, Transform3D.IDENTITY)
	return source


func building(building_name: String) -> CityBuilding:
	return find_child(building_name, true, false) as CityBuilding


func yard() -> RailYard:
	return find_child("Yard", true, false) as RailYard
