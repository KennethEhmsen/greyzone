extends SceneTree
## Headless test for the drones-and-ground batch: craters you can take cover
## in, the bomb-drop drone and the thermal camera.
## Run: godot --headless --path . -s tests/drones_test.gd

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
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	Mission.selected = 0
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	var player: Player = main.player
	player.controls_enabled = false
	main._enemy_drone_timer = 999.0
	main._mortar_timer = -1.0
	# Keep the enemy out of it: this is about the ground and the drones.
	for e in get_nodes_in_group("enemy"):
		(e as Node3D).global_position += Vector3(0, 0, -400)
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for f in main.squad:
		f.process_mode = Node.PROCESS_MODE_DISABLED

	# Craters you can get into.
	var terrain: Node = main.find_child("Terrain3D", true, false)
	var at := Vector3(45, 0, -45)
	at.y = terrain.get("data").call("get_height", at)
	_check(Effects.crater(main, at, 2.6, 0.65) and CraterGround.craters.size() == 1, "a blast crater gets a solid floor of its own")
	player.global_position = at + Vector3.UP * 0.3
	await _frames(45)
	_check(player.global_position.y < at.y - 0.5 and player.is_on_floor(), "you can get down into it (%.2f m below the field)" % (at.y - player.global_position.y))
	player.prone = true
	player.crouching = true
	await _frames(20)
	var eye := player.camera.global_position
	var space := main.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, -40), eye)
	q.exclude = [player.get_rid()]
	_check(not space.intersect_ray(q).is_empty(), "lying in it, you're hidden from a rifleman on the field")
	# Blast cover: the same mortar round 4.5 m away, in the crater and out of it.
	player.health = 100.0
	Effects.explode(main, at + Vector3(4.5, 0.25, 0), 7.0, 90.0, null)
	var in_crater_loss := 100.0 - player.health
	var open := Vector3(70, 0, -45)
	open.y = terrain.get("data").call("get_height", open)
	player.global_position = open + Vector3.UP * 0.3
	await _frames(30)
	_check(not player.get_meta("in_crater", true), "climb out and you're back on the field")
	player.health = 100.0
	Effects.explode(main, open + Vector3(4.5, 0.25, 0), 7.0, 90.0, null)
	var open_loss := 100.0 - player.health
	_check(in_crater_loss < open_loss * 0.5, "a crater takes most of a nearby blast (%d vs %d damage in the open)" % [roundi(in_crater_loss), roundi(open_loss)])
	player.health = 100.0
	player.prone = false
	player.crouching = false

	# The bomber drone.
	player.global_position = Vector3(0, 0.3, 0)
	await _frames(10)
	_check(main.bombers_left == 1, "you have one bomber drone")
	main.launch_drone(true)
	var drone: FpvDrone = main.drone
	_check(drone != null and drone.bomber and drone.bombs == FpvDrone.BOMBS and main.bombers_left == 0, "J launches it with %d bombs" % FpvDrone.BOMBS)
	_check(-drone.camera.global_basis.z.y < -0.6, "its camera looks down at the ground")
	var target: Enemy = get_nodes_in_group("enemy")[0]
	var spot := Vector3(20, 0, -30)
	spot.y = terrain.get("data").call("get_height", spot)
	target.global_position = spot + Vector3.UP * 0.1
	drone.global_position = spot + Vector3.UP * 18.0
	drone.velocity = Vector3.ZERO
	var hp := target.health
	var bomb := drone.drop_bomb()
	_check(bomb != null and drone.bombs == FpvDrone.BOMBS - 1, "LMB drops a bomb")
	_check(drone.drop_bomb() == null, "one at a time")
	var landed := false
	for i in 150:
		await physics_frame
		drone.global_position = spot + Vector3.UP * 18.0   # hover in place
		drone.velocity = Vector3.ZERO
		if not is_instance_valid(bomb):
			landed = true
			break
	_check(landed and (not is_instance_valid(target) or target.health < hp or target.state == Enemy.State.DEAD), "it falls and blows up on the rifleman below")
	_check(Civilian.by_player(DroneBomb.new()), "its bombs count as yours (hurting civilians fails the mission)")

	# Thermal.
	var e2: Enemy = null
	for e in get_nodes_in_group("enemy"):
		if (e as Enemy).state != Enemy.State.DEAD:
			e2 = e
			break
	drone.set_thermal(true)
	await process_frame
	var meshes := e2.find_children("*", "GeometryInstance3D", true, false)
	_check(main.hud.is_thermal_on() and meshes.size() > 0 and (meshes[0] as GeometryInstance3D).material_overlay != null, "RMB turns on thermal: people glow white-hot")
	drone.set_thermal(false)
	await process_frame
	_check(not main.hud.is_thermal_on() and (meshes[0] as GeometryInstance3D).material_overlay == null, "and RMB again turns it off")

	# Bring it home.
	drone.set_thermal(true)
	drone.global_position = drone.home + Vector3(5, 2, 0)
	_check(drone.can_recover(), "back within 15 m of you, F lands it")
	drone.abandon("recovered")
	await _frames(2)
	_check(main.drone == null and main.bombers_left == 1 and player.camera.current, "and you have it back for another sortie")
	_check(not main.hud.is_thermal_on() and not ThermalView.on, "thermal goes off when the flight ends")
	main.launch_drone(true)
	drone = main.drone
	drone.global_position = drone.home + Vector3(80, 10, 0)
	drone.abandon("abandoned")
	await _frames(2)
	_check(main.bombers_left == 0, "abandon it far away and it's lost")

	# The FPV strike drone has thermal too.
	main.launch_drone()
	drone = main.drone
	_check(drone != null and not drone.bomber, "F still launches the FPV strike drone")
	drone.set_thermal(true)
	await process_frame
	_check(main.hud.is_thermal_on(), "with the same thermal camera")
	drone.abandon("abandoned")
	await _frames(2)

	main.free()
	await _frames(2)
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
