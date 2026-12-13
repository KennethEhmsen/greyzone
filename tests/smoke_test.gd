extends SceneTree
## Headless smoke test for the prototype.
## Run: godot --headless --path . -s tests/smoke_test.gd
## Exits with code 0 when every check passes.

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
	await _frames(90)

	var player: Player = main.player
	_check(player != null and player.is_on_floor(), "player spawns and lands on the ground")
	_check(get_nodes_in_group("enemy").size() == 5, "five enemies spawned")

	# Rifle
	var ammo_before := player.weapon.ammo
	_check(player.weapon.try_fire(), "rifle fires")
	_check(player.weapon.ammo == ammo_before - 1, "firing uses one round")
	player.weapon.ammo = 0
	player.weapon._cooldown = 0.0
	player.weapon.try_fire()
	_check(player.weapon.reloading, "empty magazine starts a reload")
	await _frames(int(60 * 2.5))
	_check(player.weapon.ammo == player.weapon.mag_size and not player.weapon.reloading, "reload refills the magazine")

	# Hitscan actually hits an enemy placed in front of the camera
	var enemy: Enemy = get_nodes_in_group("enemy")[0]
	var forward := -player.camera.global_basis.z
	enemy.global_position = player.camera.global_position + forward * 15.0 - Vector3.UP * 1.3
	await _frames(2)
	var hp := enemy.health
	player.weapon.aim_spread = 0.0
	player.weapon.hip_spread = 0.0
	player.weapon._cooldown = 0.0
	player.weapon.try_fire()
	_check(enemy.health < hp, "hitscan bullet damages an enemy in the crosshair")

	# Killing enemies
	var alive_before: int = main.enemies_alive
	enemy.damage(500.0, player)
	_check(main.enemies_alive == alive_before - 1 and not enemy.is_in_group("damageable"), "enemy dies and is counted")

	# FPV drone
	main.launch_drone()
	_check(main.drone != null and not player.controls_enabled, "drone launches and takes control")
	var drone: FpvDrone = main.drone
	var start := drone.global_position
	drone.throttle = 0.6
	await _frames(60)
	_check(is_instance_valid(drone) and drone.global_position.y > start.y + 1.0, "drone climbs with throttle above hover")
	_check(drone.signal_quality > 0.9, "signal is strong near the launch point")
	drone.detonate()
	await _frames(2)
	_check(main.drone == null and player.controls_enabled and player.camera.current, "detonation returns control to the soldier")
	_check(main.drones_left == 2, "one drone used")

	# Enemy drone hunts the soldier
	var health_before := player.health
	main.spawn_enemy_drone(player.global_position + Vector3(0, 12, -20))
	var hit := false
	for i in 600:
		await physics_frame
		if player.health < health_before:
			hit = true
			break
	_check(hit, "enemy drone finds and damages the soldier")

	# Enemy riflemen engage a visible soldier
	for e in get_nodes_in_group("enemy"):
		var en := e as Enemy
		en.global_position = player.global_position + Vector3(0, 0, -25)
		en.look_at(player.global_position, Vector3.UP)
		break
	player.health = player.max_health
	var engaged := false
	for i in 600:
		await physics_frame
		if player.health < player.max_health or player.is_dead:
			engaged = true
			break
	_check(engaged, "enemy rifleman spots and shoots the soldier")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
