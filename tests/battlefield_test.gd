extends SceneTree
## Headless test for the battlefield batch: weather (rain), the enemy machine
## gunner and sniper, being suppressed, and mortar barrages.
## Run: godot --headless --path . -s tests/battlefield_test.gd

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


func _new_main() -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	return main


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var saved_weather := GameSettings.weather

	# Weather.
	_check(Weather.resolve(Weather.Kind.RANDOM) == Weather.Kind.CLEAR, "random weather is clear in headless runs (repeatable tests)")
	GameSettings.weather = Weather.Kind.RAIN
	Mission.selected = 0
	var main := await _new_main()
	var player: Player = main.player
	player.controls_enabled = false
	_check(main.weather.is_raining() and Weather.sight_scale < 1.0, "rain: falling streaks, and enemies can't see as far")
	var env: Environment = (main.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	var sky := env.sky.sky_material as ShaderMaterial
	_check(float(sky.get_shader_parameter("cloud_coverage")) >= 0.8, "rain: the sky clouds over")
	var map := load("res://scenes/maps/farmland_village.tscn").instantiate() as Node3D
	var map_env: Environment = (map.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	_check(map_env != env, "the map's own sky is left as it was")
	map.free()

	# Specialists in Mission 1.
	var gunner: Enemy = null
	var sniper: Enemy = null
	for e in get_nodes_in_group("enemy"):
		var en := e as Enemy
		if en.role == Enemy.Role.MACHINE_GUNNER:
			gunner = en
		elif en.role == Enemy.Role.SNIPER:
			sniper = en
	_check(gunner != null and gunner.health == 140.0 and gunner.shot_damage < 10.0, "Mission 1 has a machine gunner: tougher, light rounds")
	_check(sniper != null and sniper.sight_range >= 150.0 and sniper.shot_damage >= 50.0, "and a sniper who sees far and hits hard")
	_check(main.enemies_total == 7, "both count toward the enemies to clear (7)")

	# Machine gun bursts.
	gunner._target = player
	gunner._burst_left = 0
	gunner._shoot()
	var burst_gap: float = gunner._shot_timer
	_check(burst_gap < 0.15 and gunner._burst_left >= 5, "the machine gunner fires in long bursts")

	# Sniper glint and line-up.
	sniper._target = player
	sniper.state = Enemy.State.COMBAT
	sniper.aiming_at_player = 0.0
	var seen_glint := false
	for i in 30:
		await physics_frame
		if sniper._glint.visible:
			seen_glint = true
	_check(seen_glint, "a sniper lining up on you shows a scope glint")
	sniper.aiming_at_player = 0.5
	var hp := player.health
	sniper._shoot()
	_check(is_equal_approx(sniper._shot_timer, 0.2) and player.health == hp, "he doesn't fire until he has lined up (2.5 s)")

	# Suppression.
	gunner.queue_free()
	sniper.queue_free()
	await _frames(2)
	var calm_steady := player.rifle.steady
	player.suppress(0.6)
	await _frames(2)
	_check(player.suppression > 0.5 and player.rifle.steady > calm_steady * 1.5, "near misses suppress you: your aim gets shaky")
	await process_frame
	_check(main.hud.combat.suppression > 0.5, "and the screen edges darken")
	await _frames(70)
	_check(player.suppression < 0.05, "it wears off a second after the shooting stops")
	player.prone = true
	player.crouching = true
	player.suppress(0.6)
	_check(player.suppression < 0.35, "lying down takes the edge off")
	player.prone = false
	player.crouching = false
	player.suppression = 0.0

	# Mortars arm after first contact.
	main._mortar_timer = -1.0
	main._contact_reported = true
	main._update_mortars(0.016)
	_check(is_equal_approx(main._mortar_timer, Main.MORTAR_DELAY), "first contact: mortars start %d s later" % roundi(Main.MORTAR_DELAY))

	# A barrage: whistle, then blast, damage and a crater.
	var target: Enemy = null
	for e in get_nodes_in_group("enemy"):
		target = e as Enemy
		break
	target.set_physics_process(false)
	target.global_position = Vector3(45, 0.5, -45)   # open field
	await _frames(2)
	var at := target.global_position
	var craters := Effects.craters_dug
	var enemy_hp := target.health
	var b := MortarBarrage.fire_on(main, at, 3, 0.5)
	b.interval = Vector2(0.05, 0.1)
	await _frames(10)
	_check(b.fired >= 1 and b.landed == 0, "rounds whistle in before they land")
	await _frames(int(60 * (MortarBarrage.WARNING + 0.6)))
	_check(not is_instance_valid(b), "every round lands")
	_check(not is_instance_valid(target) or target.health < enemy_hp, "a round hurts whoever is close")
	_check(Effects.craters_dug > craters, "and digs a crater")
	var count: int = main.barrages
	main.fire_mortars()
	await process_frame
	_check(main.barrages == count + 1 and "INCOMING" in main.hud._message.text, "you get an INCOMING warning")
	main.free()
	await _frames(2)

	# Mission 2: wave 2 brings a machine gunner and mortars, wave 3 a sniper.
	GameSettings.weather = Weather.Kind.CLEAR
	Mission.selected = 1
	main = await _new_main()
	main.player.controls_enabled = false
	_check(not main.weather.is_raining() and Weather.sight_scale == 1.0, "clear weather: no rain, full sight")
	main.wave = 1
	main.send_wave()
	var roles := get_nodes_in_group("enemy").map(func(e: Enemy) -> int: return e.role)
	_check(Enemy.Role.MACHINE_GUNNER in roles, "Mission 2, wave 2 brings a machine gunner")
	_check(main._mortar_timer > 0.0, "and mortar fire on the trench")
	main.send_wave()
	roles = get_nodes_in_group("enemy").map(func(e: Enemy) -> int: return e.role)
	_check(Enemy.Role.SNIPER in roles, "wave 3 brings a sniper")
	main.free()
	await _frames(2)

	Mission.selected = 0
	GameSettings.weather = saved_weather
	Weather.sight_scale = 1.0
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
