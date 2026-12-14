extends SceneTree
## Headless test for grenades, the launcher and destructible scenery.
## Run: godot --headless --path . -s tests/weapons_test.gd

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


func _aim(player: Player, target: Vector3) -> void:
	var eye := player.camera.global_position
	var flat := Vector3(target.x - eye.x, 0, target.z - eye.z)
	player.rotation.y = atan2(-flat.x, -flat.z)
	player.head.rotation.x = atan2(target.y - eye.y, flat.length())


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	main.set_process(false)   # no enemy drones or radio timing during the test
	var player: Player = main.player
	var level: Level = get_first_node_in_group("level")

	# Grenade: thrown at an enemy, it bounces, lands and goes off.
	var enemy: Enemy = get_nodes_in_group("enemy")[0]
	player.global_position = enemy.global_position + Vector3(0, 0, 12)
	await _frames(5)
	_aim(player, enemy.global_position + Vector3(0, 4, 0))
	var health_before := enemy.health
	player.health = 1000.0
	var g := player.throw_grenade()
	_check(g != null and player.grenades == 3, "G throws a grenade (3 left)")
	_check(player.throw_grenade() == null, "a second throw waits for the cooldown")
	await _frames(240)
	_check(not is_instance_valid(g), "the grenade goes off after its fuse")
	_check(enemy.health < health_before, "the blast hurts the rifleman it landed near (%d -> %d)" % [health_before, enemy.health])

	# From here on, keep the riflemen out of it so they can't end the round.
	for e in get_nodes_in_group("enemy"):
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED

	# A grenade next to a hay bale breaks it.
	var bale: Node3D = null
	for n in main.find_children("*", "Node3D", true, false):
		if n.scene_file_path.ends_with("hay_bale.tscn"):
			bale = n
			break
	var bale_body := bale.find_children("*", "StaticBody3D", true, false)[0]
	var gb := Grenade.throw(main, bale.global_position + Vector3(1.0, 0.3, 0), Vector3.ZERO, player)
	gb.explode()
	await _frames(2)
	_check(not is_instance_valid(bale_body) and get_nodes_in_group(Destruction.DEBRIS_GROUP).size() > 0, "a grenade blows a hay bale apart into debris")

	# Launcher: select, fire at a house wall, wall breaks, roof follows.
	player.select(Player.Slot.LAUNCHER)
	_check(player.slot == Player.Slot.LAUNCHER and player.launcher.visible and not player.weapon.visible, "2 switches to the launcher")
	var house: House = main.find_children("*", "House", true, false)[0]
	var walls_before := _breakables(house)
	player.global_position = house.global_position + house.global_basis.z * 25.0
	await _frames(3)
	_aim(player, house.global_position + Vector3(-2.0, 1.4, 0) * house.global_basis.inverse() + house.global_basis.z * house.depth / 2.0)
	var polys_before := _nav_polys(level)
	var rockets_before := player.launcher.total()
	_check(player.launcher.try_fire(), "the launcher fires a rocket")
	_check(not player.launcher.try_fire(), "it can't fire again until reloaded")
	await _frames(40)
	var walls_after := _breakables(house)
	_check(walls_after < walls_before, "a rocket blows a hole in a house wall (%d -> %d solid pieces)" % [walls_before, walls_after])
	_check(player.launcher.total() == rockets_before - 1, "one rocket used")

	await create_timer(player.launcher.reload_time + 0.2).timeout
	_check(player.launcher.loaded, "the launcher reloads by itself")
	_aim(player, house.global_position + Vector3(0, 1.4, 0))
	player.launcher.try_fire()
	await _frames(40)
	var roof_gone := true
	for b in house.find_children("*", "StaticBody3D", true, false):
		if b.global_position.y > House.HEIGHT + 0.5 and not b.is_queued_for_deletion():
			roof_gone = false
	_check(roof_gone, "with two walls gone the roof comes down")

	await create_timer(3.0).timeout
	_check(not level.is_baking() and _nav_polys(level) != polys_before, "navigation mesh is rebaked after the damage")

	# Rocket on the truck.
	var truck: SupplyTruck = main.truck
	await create_timer(player.launcher.reload_time + 0.2).timeout
	var aim_at := truck.global_position + Vector3(0, 1.2, 0)
	for dir: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized()]:
		player.global_position = truck.global_position + dir * 14.0 + Vector3(0, 0.1, 0)
		await _frames(2)
		var los := player.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(player.camera.global_position, aim_at, 0xFFFFFFFF, [player.get_rid()]))
		if not los.is_empty() and los["collider"] == truck:
			break
	_aim(player, aim_at)
	player.launcher.try_fire()
	await _frames(40)
	_check(truck.is_destroyed, "a launcher rocket destroys the supply truck")

	# Backblast with a wall right behind you.
	player.global_position = Vector3(60, 0.1, -20)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 3, 0.3)
	col.shape = box
	wall.add_child(col)
	main.add_child(wall)
	wall.global_position = Vector3(60, 1.5, -18.8)
	player.launcher.rockets = 2
	player.launcher.loaded = true
	player.launcher.reloading = false
	player.health = 100.0
	await _frames(3)
	player.launcher.try_fire()
	await _frames(2)
	_check(player.health < 100.0, "backblast against a wall hurts you")

	player.launcher.rockets = 0
	player.select(Player.Slot.RIFLE)
	player.select(Player.Slot.LAUNCHER)
	_check(player.slot == Player.Slot.RIFLE, "no switching to an empty launcher")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	main.queue_free()
	await _frames(5)
	quit(1 if _failures > 0 else 0)


func _breakables(house: House) -> int:
	var n := 0
	for b in house.find_children("*", "StaticBody3D", true, false):
		if b.is_in_group(Destruction.GROUP) and not b.is_queued_for_deletion():
			n += 1
	return n


func _nav_polys(level: Level) -> int:
	var region: NavigationRegion3D = level.find_children("*", "NavigationRegion3D", true, false)[0]
	return region.navigation_mesh.get_polygon_count()
