extends SceneTree
## Headless test for enemy armour, Steelfront wrecks, the rifle scope and
## binoculars.
## Run: godot --headless --path . -s tests/armour_test.gd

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
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(60)
	var player: Player = main.player

	# Wrecks.
	var wrecks := main.find_children("*", "SteelfrontWreck", true, false)
	_check(wrecks.size() == 3, "three burnt-out Steelfront vehicles on the field (%d)" % wrecks.size())
	var space := main.get_world_3d().direct_space_state
	var w: Node3D = wrecks[0]
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(w.global_position + Vector3(0, 1.2, 12), w.global_position + Vector3(0, 1.2, 0)))
	hit = hit if not hit.is_empty() else space.intersect_ray(PhysicsRayQueryParameters3D.create(w.global_position + Vector3(12, 1.2, 0), w.global_position + Vector3(0, 1.2, 0)))
	_check(not hit.is_empty() and w.is_ancestor_of(hit.collider) and Sounds.impact_for(hit.collider) == Sounds.IMPACT_METAL,
			"a wreck is solid cover and rings like metal")

	# Enemy armour.
	var armour: Array = get_nodes_in_group("enemy_vehicle")
	_check(armour.size() == 2, "an enemy tank and an IFV dug in at the village (%d)" % armour.size())
	var tank: ArmouredVehicle = armour.filter(func(v: ArmouredVehicle) -> bool: return v.kind == ArmouredVehicle.Kind.TANK_HEAVY)[0]
	_check(tank._turret != null, "the tank's turret is a separate part that can turn")
	var hp := tank.health
	for i in 10:
		tank.damage(30.0, player)
	Effects.explode(main, tank.global_position + Vector3(2, 0.5, 0), 4.0, 160.0, player)
	_check(tank.health == hp and not tank.dead, "rifle fire and grenades don't hurt it")

	# Put the player in the open in front of the tank: the turret swings round.
	tank.set_physics_process(false)
	player.global_position = tank.global_position + tank.global_basis.z * -30.0 + tank.global_basis.x * 20.0 + Vector3.UP * 0.2
	var start_yaw := tank._turret.rotation.y
	tank.set_physics_process(true)
	# Up to ten seconds: under a loaded machine the sighting can take longer.
	for i in 60:
		await _frames(10)
		if absf(angle_difference(tank._turret.rotation.y, start_yaw)) > 0.2:
			break
	_check(absf(angle_difference(tank._turret.rotation.y, start_yaw)) > 0.2, "its turret turns towards you when it sees you")

	var destroyed := [false]
	tank.destroyed.connect(func() -> void: destroyed[0] = true)
	tank.damage(320.0, player)
	_check(not tank.dead, "one rocket isn't enough for the heavy tank")
	tank.damage(320.0, player)
	await _frames(3)
	_check(tank.dead and destroyed[0] and main.armour_destroyed == 1, "two rockets knock it out")
	var burnt := tank.find_children("*", "Node3D", true, false).any(func(n: Node) -> bool: return String(n.name).contains("Destroyed"))
	_check(burnt, "and it turns into the burnt-out wreck")
	main.player.health = main.player.max_health
	for v in get_nodes_in_group("enemy_vehicle"):
		v.set_physics_process(false)

	# Scope and binoculars.
	player.global_position = Vector3(0, 0.2, 0)
	await _frames(5)
	var base_fov := player.camera.fov
	Input.action_press("aim")
	await process_frame
	await process_frame
	_check(player.optic == Player.Optic.SCOPE and player.camera.fov < base_fov / 3.0, "aiming the rifle looks through a 4x scope")
	await process_frame
	_check(not player.weapon.get_node("Model").visible and main.hud._optics.visible,
			"with the scope picture instead of the gun (gun %s, overlay %s)" % [player.weapon.get_node("Model").visible, main.hud._optics.visible])
	Input.action_release("aim")
	Input.action_press("binoculars")
	await process_frame
	await process_frame
	_check(player.optic == Player.Optic.BINOCULARS and player.camera.fov < base_fov / 7.0, "holding B raises 8x binoculars")
	var ammo := player.weapon.ammo
	Input.action_press("fire")
	await _frames(5)
	Input.action_release("fire")
	_check(player.weapon.ammo == ammo, "you can't fire while looking through binoculars")
	Input.action_release("binoculars")
	for i in 30:
		await process_frame
	_check(player.optic == Player.Optic.NONE and player.weapon.get_node("Model").visible and not main.hud._optics.visible, "let go and you're back to normal view")

	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
