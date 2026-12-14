class_name Level
extends Node3D
## Root script of a map scene (scenes/maps/). The map itself is hand-built in
## the editor from the prop scenes in scenes/props/; this script only bakes
## the navigation mesh once every prop has built itself, so enemies can path
## around whatever you place. Move, add or delete props freely.

## Area the navigation mesh covers. Grow it if you extend the map.
@export var nav_bounds := AABB(Vector3(-80, -2, -150), Vector3(160, 14, 170))


func _ready() -> void:
	_bake_navigation()


## Bakes from every static collider in the map. Done at load time so the mesh
## always matches the props; for a big map, bake once in the editor instead.
func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.filter_baking_aabb = nav_bounds
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, self)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav_mesh
	add_child(region)
