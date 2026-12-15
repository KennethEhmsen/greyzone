class_name GenLevel
extends Level
## Root script of a generated map (scenes/maps/<id>.tscn, made from
## scripts/maps/specs/<id>.gd by tools/build_maps.gd; edit it in the editor
## afterwards if you like). Knows where you start, your home line and the
## named spots ("Markers") the mission uses, and bakes the navigation mesh in
## square tiles over the Terrain3D ground and the props, so a blast only
## rebakes the tile around it.

@export var spec_id := ""
## Where you start unless the mission says otherwise.
@export var player_start := Vector3.ZERO
@export var start_yaw := 0.0
## The map screen's photo (square), and the aid post's red cross.
@export var map_area := Rect2(-170, -270, 340, 340)
@export var aid_post := Vector3(0, 0, 14)
## Your home line: "back to the trench" means in here (x/z).
@export var home_rect := Rect2(-45, -3, 90, 7)
@export var tile_size := 128.0
@export var nav_cell := 0.25
## Pre-baked navigation tiles (tools/build_maps.gd saves them here as
## nav_<x>_<z>.res), so the map loads without baking. Tiles missing there
## are baked on load.
@export var nav_dir := ""

var _tiles := {}
var _dirty := {}
var _tile_baking := 0
var bake_ms := 0
## tools/build_maps.gd sets this: no navigation while generating the scene.
static var skip_nav := false
## tools/build_maps.gd sets this: bake every tile and save it to nav_dir.
static var save_nav := false
var baked_tiles := 0   ## tiles baked on load (not pre-baked)


func _ready() -> void:
	add_to_group("level")
	if skip_nav:
		return
	var start := Time.get_ticks_msec()
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nav_cell)
	# Edges are matched on a grid this fraction of a cell; finer than the
	# default so the many short edges round tree trunks don't collide.
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, 0.01)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	var source: NavigationMeshSourceGeometryData3D = null
	for tile in _all_tiles():
		var region := NavigationRegion3D.new()
		region.name = "Nav_%d_%d" % [tile.x, tile.y]
		# Tiles join where their seam edges match exactly, which needs a cell
		# size that's a power of two (0.25 or 0.5: exact in binary, and the
		# 1 m border and 128 m tile are whole cells). Edge connections would
		# join them too, but took 19 s to sync on a 90-tile forest.
		region.use_edge_connections = false
		add_child(region)
		# Ready on the next map update, not a few frames later, so people the
		# mission places in start() land on the floors they're meant for.
		NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
		_tiles[tile] = region
		var path := _tile_path(tile)
		if not save_nav and path != "" and ResourceLoader.exists(path):
			region.navigation_mesh = load(path)
			continue
		if source == null:
			source = _source(AABB())
		var nav_mesh := _tile_mesh(tile)
		NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
		region.navigation_mesh = nav_mesh
		baked_tiles += 1
		if save_nav and path != "":
			ResourceSaver.save(nav_mesh, path)
	bake_ms = Time.get_ticks_msec() - start
	# Now, so missions placing people in start() snap to this map, not to
	# the last one still in the server (Next mission).
	NavigationServer3D.map_force_update(map)


func _tile_path(tile: Vector2i) -> String:
	return "" if nav_dir == "" else nav_dir.path_join("nav_%d_%d.res" % [tile.x, tile.y])


var _spec: MapSpec


## This map's spec (its river, road and ground), loaded once.
func get_spec() -> MapSpec:
	if _spec == null and spec_id != "":
		_spec = MapSpec.load_spec(spec_id)
	return _spec


## A named spot from the map ("Markers" children), on the ground.
func spot(spot_name: String, fallback := Vector3.ZERO) -> Vector3:
	var m := get_node_or_null("Markers/" + spot_name) as Node3D
	return m.global_position if m else fallback


func has_spot(spot_name: String) -> bool:
	return get_node_or_null("Markers/" + spot_name) != null


func in_home(p: Vector3) -> bool:
	return home_rect.has_point(Vector2(p.x, p.z))


func player_spawn() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, start_yaw), player_start)


func request_rebake(at: Variant = null) -> void:
	if at is Vector3:
		var p := at as Vector3
		for dx: float in [-3.0, 3.0]:
			for dz: float in [-3.0, 3.0]:
				var t := _tile_of(p + Vector3(dx, 0, dz))
				if _tiles.has(t):
					_dirty[t] = true
	else:
		for t in _tiles:
			_dirty[t] = true


func is_baking() -> bool:
	return _tile_baking > 0 or not _dirty.is_empty()


func _process(delta: float) -> void:
	_cooldown -= delta
	if _dirty.is_empty() or _tile_baking > 0 or _cooldown > 0.0:
		return
	_cooldown = rebake_interval
	var tiles := _dirty.keys()
	_dirty.clear()
	for tile: Vector2i in tiles:
		var nav_mesh := _tile_mesh(tile)
		var source := _source(nav_mesh.filter_baking_aabb.grow(4.0))
		_tile_baking += 1
		NavigationServer3D.bake_from_source_geometry_data_async(nav_mesh, source, _on_tile_baked.bind(tile, nav_mesh))


func _on_tile_baked(tile: Vector2i, nav_mesh: NavigationMesh) -> void:
	_tile_baking -= 1
	if _tiles.has(tile) and is_instance_valid(_tiles[tile]):
		(_tiles[tile] as NavigationRegion3D).navigation_mesh = nav_mesh


func _all_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a := _tile_of(nav_bounds.position)
	var b := _tile_of(nav_bounds.end - Vector3(0.01, 0, 0.01))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			out.append(Vector2i(x, z))
	return out


func _tile_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / tile_size), floori(p.z / tile_size))


func _tile_mesh(tile: Vector2i) -> NavigationMesh:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.cell_size = nav_cell
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.agent_max_slope = 40.0
	nav_mesh.border_size = 1.0
	var pos := Vector3(tile.x * tile_size, nav_bounds.position.y, tile.y * tile_size)
	nav_mesh.filter_baking_aabb = AABB(pos, Vector3(tile_size, nav_bounds.size.y, tile_size)).grow(nav_mesh.border_size)
	return nav_mesh


## Adds `node`'s colliders to `source`. Each parse starts its own data,
## relative to the node it starts from, so it's parsed apart and moved into
## place (parsing into `source` directly would keep only the last node).
## The parsed data is appended as it is: add_faces() would turn every
## triangle over, which left the tops of boxes thicker than the climb height
## (tunnel floors, platforms) unwalkable.
func _add_parsed(probe: NavigationMesh, source: NavigationMeshSourceGeometryData3D, node: Node) -> void:
	var part := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(probe, part, node)
	if not part.has_data():
		return
	var v := part.get_vertices()
	var xf := Transform3D.IDENTITY
	if node is Node3D:
		xf = global_transform.affine_inverse() * (node as Node3D).global_transform
	if not xf.is_equal_approx(Transform3D.IDENTITY):
		for k in range(0, v.size(), 3):
			var p := xf * Vector3(v[k], v[k + 1], v[k + 2])
			v[k] = p.x
			v[k + 1] = p.y
			v[k + 2] = p.z
	source.append_arrays(v, part.get_indices())


## The props' colliders (near `area`, or all when it's empty) plus the
## Terrain3D ground, for baking.
func _source(area: AABB) -> NavigationMeshSourceGeometryData3D:
	var probe := NavigationMesh.new()
	probe.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var source := NavigationMeshSourceGeometryData3D.new()
	var flat := Rect2(area.position.x, area.position.z, area.size.x, area.size.z).grow(30.0)
	for child in get_children():
		if child is NavigationRegion3D or child.name == "Ground":
			continue
		if area.size != Vector3.ZERO and child.get_child_count() > 0 and child.has_meta("container"):
			for item in child.get_children():
				if item is Node3D and flat.has_point(Vector2((item as Node3D).global_position.x, (item as Node3D).global_position.z)):
					_add_parsed(probe, source, item)
		else:
			_add_parsed(probe, source, child)
	var terrain := find_child("Terrain3D", true, false)
	if terrain and terrain.has_method("generate_nav_mesh_source_geometry"):
		var box := nav_bounds if area.size == Vector3.ZERO else area
		var faces: PackedVector3Array = terrain.call("generate_nav_mesh_source_geometry", box, false)
		if not faces.is_empty():
			source.add_faces(faces, Transform3D.IDENTITY)
	return source
