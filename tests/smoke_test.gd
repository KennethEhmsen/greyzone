extends SceneTree
## Headless smoke test for the prototype.
## Run: godot --headless --path . -s tests/smoke_test.gd
## Exits with code 0 when every check passes.

var _failures := 0
const PLAYER_START := Vector3(0, 0.1, 0)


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
	_check(get_nodes_in_group("enemy").size() == 7, "seven enemies spawned (five riflemen, a machine gunner, a sniper)")
	# The rest of this test is about riflemen: the specialists stay out of it.
	for e in get_nodes_in_group("enemy"):
		if (e as Enemy).role != Enemy.Role.RIFLEMAN:
			e.free()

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
	await _frames(3)
	_check(enemy.health < hp, "bullet damages an enemy in the crosshair")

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

	# Navigation mesh covers the map and paths go around houses
	var nav_map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(nav_map, Vector3(0, 0, -60), Vector3(2, 0, -104), true)
	_check(path.size() >= 2 and path[-1].distance_to(Vector3(2, 0, -104)) < 1.5, "navigation finds a path into the village")

	# Enemy under fire takes cover where the shooter can't see it
	var rifleman: Enemy = get_nodes_in_group("enemy")[0]
	rifleman.global_position = Vector3(-14, 0.1, -88)   # just behind the first house
	var shooter := Vector3(-14, 0.1, -60)
	player.global_position = shooter
	await _frames(5)
	rifleman.damage(5.0, player)
	_check(rifleman.state == Enemy.State.COVER, "enemy under fire switches to cover")
	await _frames(240)
	var cover_query := PhysicsRayQueryParameters3D.create(rifleman.global_position + Vector3.UP * 1.0, shooter + Vector3.UP * 1.3)
	cover_query.exclude = [rifleman.get_rid(), player.get_rid()]
	var blocked := not player.get_world_3d().direct_space_state.intersect_ray(cover_query).is_empty()
	_check(blocked, "enemy reaches a spot hidden from the shooter")
	player.global_position = PLAYER_START
	await _frames(5)

	# Ballistics: Rust and GDScript agree, and bullets drop
	var gd_path := BallisticsHelper.trajectory_gd(Vector3.ZERO, Vector3(0, 0, -880), 0.0011, 9.8, 1.0 / 240.0, 400.0)
	_check(gd_path[-1].y < -0.5 and gd_path[-1].y > -3.0, "bullet drops a plausible amount over 400 m")
	print("      ballistics backend: %s" % ("Rust" if BallisticsHelper.using_rust() else "GDScript"))
	if BallisticsHelper.using_rust():
		var rs_path := BallisticsHelper.trajectory(Vector3.ZERO, Vector3(0, 0, -880), 0.0011, 9.8, 1.0 / 240.0, 400.0)
		_check(rs_path.size() == gd_path.size() and rs_path[-1].distance_to(gd_path[-1]) < 0.05, "Rust and GDScript ballistics match")

	# Bullets take time to reach distant targets
	var shooter_pos := Vector3(-70, 0.1, 18)  # flat ground behind the trench line
	var copses := main.find_child("Copses", true, false)
	if copses:
		copses.free()   # a clear 150 m range: no juniper in the line of fire
	player.global_position = shooter_pos
	player.rotation.y = -PI / 2.0              # face +X
	player.head.rotation.x = 0.0
	await _frames(5)
	var far_enemy: Enemy = get_nodes_in_group("enemy")[0]
	var aim_dir := -player.camera.global_basis.z
	var aim_yaw := player.rotation.y
	far_enemy.global_position = player.camera.global_position + aim_dir * 150.0 - Vector3.UP * 1.3
	far_enemy.set_physics_process(false)
	await _frames(2)
	var far_hp := far_enemy.health
	player.weapon._cooldown = 0.0
	player.weapon.reloading = false
	player.weapon.ammo = 30
	player.weapon.try_fire()
	await _frames(1)
	_check(far_enemy.health == far_hp and player.weapon.bullets_in_flight() == 1, "bullet is still in flight after one frame at 150 m")
	await _frames(20)
	_check(far_enemy.health < far_hp, "bullet reaches the target at 150 m a moment later")

	# Near misses suppress
	far_enemy._threat_pos = Vector3.ZERO
	# Undo the first shot's recoil (it kicks the aim up and sideways at random),
	# then put the enemy just to the side of the actual line of fire.
	player.rotation.y = aim_yaw
	player.head.rotation.x = 0.0
	player._recoil_to_recover = 0.0
	await _frames(1)
	aim_dir = -player.camera.global_basis.z
	far_enemy.global_position = player.camera.global_position + aim_dir * 150.0 - Vector3.UP * 1.3 + aim_dir.cross(Vector3.UP).normalized() * 1.2
	await _frames(2)
	var hp_before_miss := far_enemy.health
	player.weapon._cooldown = 0.0
	player.weapon.try_fire()
	await _frames(25)
	_check(far_enemy.health == hp_before_miss and far_enemy._threat_pos.distance_to(player.global_position) < 0.1, "a near miss suppresses the enemy without hurting it")
	far_enemy.set_physics_process(true)
	player.global_position = PLAYER_START
	player.rotation.y = 0.0
	await _frames(5)

	# Squad: call-outs and flanking
	var squad: Array[Node] = get_nodes_in_group("enemy")
	var a: Enemy = squad[0]
	var b: Enemy = squad[1]
	b.global_position = a.global_position + Vector3(10, 0, 0)
	b.state = Enemy.State.PATROL
	a._call_out(Vector3(0, 0, -20))
	_check(b.state == Enemy.State.SEARCH and b._last_seen.distance_to(Vector3(0, 0, -20)) < 0.1, "a call-out sends nearby squad mates to look")
	for e: Enemy in [a, b]:
		e.state = Enemy.State.COMBAT
		e._target = player
	a._try_flank()
	b._try_flank()
	_check(a.state == Enemy.State.FLANK and b.state == Enemy.State.COMBAT, "one enemy flanks while the other keeps fighting")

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
	main.queue_free()
	await _frames(5)
	quit(1 if _failures > 0 else 0)
