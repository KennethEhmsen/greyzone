extends SceneTree
## Headless test for the hand-built map and its prop scenes.
## Run: godot --headless --path . -s tests/map_test.gd

const PROPS := ["house", "tree", "trench_segment", "supply_truck", "hay_bale", "sandbag_wall", "fence", "crater", "wreck"]
const ENEMY_SPAWNS := [
	Vector3(-12, 0.1, -76), Vector3(6, 0.1, -80), Vector3(20, 0.1, -74),
	Vector3(-24, 0.1, -92), Vector3(2, 0.1, -98),
	Vector3(-4, 0.1, -70), Vector3(30, 0.1, -150),   # machine gunner, sniper
]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	# Every prop scene loads and builds a model with something solid in it.
	var built := 0
	for name: String in PROPS:
		var prop: Node3D = load("res://scenes/props/%s.tscn" % name).instantiate()
		root.add_child(prop)
		var meshes := prop.find_children("*", "MeshInstance3D", true, false).size()
		var solids := prop.find_children("*", "CollisionShape3D", true, false).size()
		if meshes > 0 and solids > 0:
			built += 1
		else:
			print("      %s: %d meshes, %d colliders" % [name, meshes, solids])
		prop.free()
	_check(built == PROPS.size(), "all %d prop scenes build a model with colliders" % PROPS.size())

	# Generated pieces must never end up saved inside the scene files.
	var house: Node = load("res://scenes/props/house.tscn").instantiate()
	_check(house.get_child_count() == 0, "house scene file holds no generated pieces")
	house.free()

	var map: Level = load("res://scenes/maps/farmland_village.tscn").instantiate()
	root.add_child(map)
	await _frames(3)

	var houses := map.find_children("*", "House", true, false)
	var roofs := 0
	for h: House in houses:
		if not h.damaged:
			roofs += 1
	_check(houses.size() == 6 and roofs == 3, "village has 6 houses, 3 of them with roofs")
	_check(map.find_children("*", "TreeProp", true, false).size() >= 60, "two tree lines plus garden and field trees")
	_check(get_nodes_in_group("objective_truck").size() == 1, "exactly one objective truck")

	var region: NavigationRegion3D = map.find_children("*", "NavigationRegion3D", true, false)[0]
	_check(region.navigation_mesh.get_polygon_count() > 100, "navigation mesh baked from the props")

	var nav_map := region.get_navigation_map()
	for i in 10:   # the navigation server syncs new regions between frames
		await process_frame
		await physics_frame
	var on_mesh := 0
	for p: Vector3 in ENEMY_SPAWNS:
		if NavigationServer3D.map_get_closest_point(nav_map, p).distance_to(p) < 1.0:
			on_mesh += 1
	_check(on_mesh == ENEMY_SPAWNS.size(), "every enemy spawn point is on the navigation mesh")

	# An enemy can walk from the village into the trench, and into a house.
	var path := NavigationServer3D.map_get_path(nav_map, Vector3(2, 0.1, -98), Vector3(0, 0.1, 0), true)
	_check(path.size() > 1 and path[-1].distance_to(Vector3(0, 0.1, 0)) < 1.0, "path from the village to your trench")
	var inside: Vector3 = (houses[0] as Node3D).global_position + Vector3(0, 0.1, 0)
	path = NavigationServer3D.map_get_path(nav_map, Vector3(-12, 0.1, -76), inside, true)
	_check(path.size() > 1 and path[-1].distance_to(inside) < 1.0, "path through a door into a house")

	# Roofs and walls stop bullets.
	var space := map.get_world_3d().direct_space_state
	var roofed: House = null
	for h: House in houses:
		if not h.damaged:
			roofed = h
			break
	var top := roofed.global_position + Vector3(0, 10, 0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, roofed.global_position + Vector3(0, 1, 0)))
	_check(not hit.is_empty() and hit.position.y > House.HEIGHT, "a shot from above hits the roof")

	# Terrain3D: flat where you fight, hills around it, and you can stand on both.
	var terrain := map.find_child("Terrain3D", true, false)
	_check(terrain != null and terrain.data.get_region_count() > 0, "Terrain3D map loaded with its regions")
	if terrain:
		var flat: float = terrain.data.get_height(Vector3(0, 0, -40))
		var far: float = terrain.data.get_height(Vector3(0, 0, -300))
		_check(absf(flat) < 0.01 and far > 5.0, "battlefield is flat, hills rise beyond it")
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 100, -300), Vector3(0, -50, -300)))
		_check(not down.is_empty() and absf(down.position.y - far) < 1.0, "hills have collision")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	map.queue_free()
	await _frames(5)
	quit(1 if _failures > 0 else 0)
