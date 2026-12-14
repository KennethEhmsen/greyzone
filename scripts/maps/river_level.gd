class_name RiverLevel
extends Level
## Root script of the forest and river map (scenes/maps/forest_river.tscn).
## The ground is hilly here, so the navigation mesh is baked from the
## Terrain3D surface as well as from the props, the bridge and the trunks.
## See scripts/maps/river_layout.gd for where everything is.

## Where the player starts unless the mission says otherwise.
var player_start := RiverLayout.START + Vector3.UP * 0.6
## What the map screen's aerial photo covers (square), and the aid post marker.
var map_area := Rect2(-170, -270, 340, 340)
var aid_post := RiverLayout.START + Vector3(0, 0, 8)


func _init() -> void:
	nav_bounds = AABB(Vector3(-160, -4, -260), Vector3(320, 40, 340))


func _ready() -> void:
	# A coarser grid than the farmland's: the map is four times the size.
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.3)
	# Sync on the main thread, so the mesh is in the map before the mission
	# asks it where to put its enemies.
	NavigationServer3D.map_set_use_async_iterations(map, false)
	super._ready()
	# The map is big enough that the background sync takes a moment; the
	# mission spawns enemies straight away, so sync it now.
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


func bridge() -> RiverBridge:
	return find_child("Bridge", true, false) as RiverBridge
