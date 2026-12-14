extends SceneTree
## Headless test for Mission 2 ("Hold the Line"), the mission select and
## checkpoints.
## Run: godot --headless --path . -s tests/campaign_test.gd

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


func _kill_all() -> void:
	for e in get_nodes_in_group("enemy"):
		(e as Enemy).damage(1000.0)


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())

	# Mission select (in the lobby).
	ScoreBoard.path = "user://test_scores_campaign.cfg"
	ScoreBoard.clear()
	ScoreBoard.set_unlock_all(true)
	var menu: Control = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var buttons := menu.find_children("*", "Button", true, false)
	var m2: Array = buttons.filter(func(b: Button) -> bool: return MissionCatalog.mission(1)["name"] in b.text)
	_check(not m2.is_empty(), "the lobby lists Mission 2")
	menu.queue_free()
	await _frames(2)

	Mission.selected = 1
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	var player: Player = main.player
	player.controls_enabled = false
	var mission: Mission = main.mission
	_check(mission.id == 1 and mission.current() == Mission.Goal.HOLD_1, "Mission 2 starts with 'hold the trench, wave 1'")
	_check(get_nodes_in_group("enemy").is_empty() and get_nodes_in_group("enemy_vehicle").is_empty(), "no enemies until the first wave")

	# Dusk.
	var sun: DirectionalLight3D = main.find_child("Sun", true, false)
	var env: Environment = (main.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	var sky_mat := env.sky.sky_material as ShaderMaterial
	var horizon: Color = sky_mat.get_shader_parameter("horizon_color")
	_check(sun.light_color.r > sun.light_color.b * 2.0 and -sun.global_basis.z.y > -0.2 and -sun.global_basis.z.y < 0.0, "it's dusk: a low orange sun")
	_check(horizon.r > horizon.b * 1.5, "and an orange sky at the horizon")
	var day_sky := load("res://scenes/maps/farmland_village.tscn").instantiate() as Node3D
	var day_env: Environment = (day_sky.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	var day_h: Variant = (day_env.sky.sky_material as ShaderMaterial).get_shader_parameter("horizon_color")
	_check(day_h == null or day_h.b > day_h.r * 0.9, "without changing Mission 1's daylight")
	day_sky.free()

	# Waves.
	main._wave_timer = 0.05
	await _frames(5)
	var first := get_nodes_in_group("enemy").size()
	_check(main.wave == 1 and first == Main.WAVE_SIZES[0], "wave 1: %d riflemen come out of the village" % first)
	var e: Enemy = get_nodes_in_group("enemy")[0]
	_check(e.assault_point is Vector3 and e.global_position.z < -95.0, "and push for the trench")
	var start_z := e.global_position.z
	await _frames(60 * 4)
	_check(not is_instance_valid(e) or e.global_position.z > start_z + 3.0 or e.state != Enemy.State.PATROL, "they advance (%.1f m)" % (e.global_position.z - start_z if is_instance_valid(e) else 0.0))
	main._save_checkpoint()
	_kill_all()
	await _frames(5)
	_check(mission.current() == Mission.Goal.HOLD_2, "beat the wave and the objective moves to wave 2")
	_check(main.wave == 1 and main._wave_timer > 10.0, "with a break before the next one")
	main._wave_timer = 0.05
	await _frames(5)
	_check(main.wave == 2 and get_nodes_in_group("enemy").size() == Main.WAVE_SIZES[1], "wave 2: %d riflemen" % Main.WAVE_SIZES[1])
	_kill_all()
	await _frames(5)
	main._wave_timer = 0.05
	await _frames(5)
	var ifv: ArmouredVehicle = main.ifv
	_check(main.wave == 3 and ifv != null and ifv.advance_to is Vector3, "wave 3 brings an IFV down the track")
	var ifv_z := ifv.global_position.z
	await _frames(60 * 3)
	_check(ifv.global_position.z > ifv_z + 4.0, "it drives towards the trench (%.1f m)" % (ifv.global_position.z - ifv_z))
	_kill_all()
	await _frames(5)
	_check(not mission.done, "the riflemen alone don't win it while the IFV rolls")

	# Checkpoints: killed, you come back with the kit you had.
	var kit_before: Dictionary = main._checkpoint_kit
	player.grenades = 0
	player.damage(1000.0)
	await _frames(3)
	_check(main.hud.is_end_screen_open() and main.continues_left == Main.CONTINUES, "killed: the results screen offers to continue")
	main.continue_from_checkpoint()
	await _frames(3)
	_check(not player.is_dead and player.health == player.max_health and not paused, "continue: you're back on your feet")
	_check(player.grenades == kit_before["grenades"] and main.continues_left == Main.CONTINUES - 1, "at the checkpoint, with the grenades you had then")
	_check(main.wave == 3 and is_instance_valid(ifv), "and the battle carries on where it was")

	ifv.damage(5000.0, player)
	await _frames(5)
	_check(mission.done and main.hud.is_end_screen_open(), "knock out the IFV and the line holds: mission complete")
	var stats: String = main.stats_text()
	_check(Mission.NAMES[1] in stats and "Checkpoints used 1" in stats and ("Kills %d/" % main.kills) in stats, "results name the mission, kills and checkpoints used")
	print("      results: " + stats.replace("\n", " | "))

	# The IFV reaching the trench fails it.
	paused = false
	main.free()
	await _frames(2)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	main.wave = 2
	main.mission.index = 2
	main._wave_timer = 0.05
	await _frames(5)
	main.ifv.global_position.z = -8.0
	await _frames(3)
	_check(main._round_over and not main.mission.done, "if the IFV reaches the trench, the line is broken: mission failed")
	paused = false
	Mission.selected = 0

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
