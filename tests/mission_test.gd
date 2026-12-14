extends SceneTree
## Headless test for menus, settings and the mission flow.
## Run: godot --headless --path . -s tests/mission_test.gd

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

	# A fresh profile, so the menu shows "Play" whatever this machine has saved.
	ScoreBoard.path = "user://test_scores_mission.cfg"
	ScoreBoard.clear()
	# Main menu
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var labels := menu.find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
	_check("Play" in labels and "Settings" in labels and "Quit" in labels, "main menu shows Play, Settings and Quit")
	menu.queue_free()
	await _frames(2)

	# Settings save and load
	var saved_fov := GameSettings.fov
	GameSettings.fov = 91.0
	GameSettings.save_settings()
	GameSettings.fov = 70.0
	GameSettings.load_settings()
	_check(is_equal_approx(GameSettings.fov, 91.0), "settings survive a save and load")
	GameSettings.fov = saved_fov
	GameSettings.save_settings()

	# Mission
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(60)
	var mission: Mission = main.mission
	var player: Player = main.player
	_check(mission.current() == Mission.Goal.REACH_TREE_LINE, "mission starts with: reach the tree line")

	player.global_position = Vector3(0, 0.1, -42)
	await _frames(5)
	_check(mission.current() == Mission.Goal.DESTROY_TRUCK, "reaching the tree line advances to: destroy the truck")

	var truck: SupplyTruck = main.truck
	truck.damage(500.0, player)
	_check(not truck.is_destroyed, "rifle fire doesn't destroy the truck")

	main.launch_drone()
	var drone: FpvDrone = main.drone
	drone.global_position = truck.global_position + Vector3(0, 3.5, 0)
	await _frames(2)
	drone.detonate()
	await _frames(5)
	_check(truck.is_destroyed and mission.current() == Mission.Goal.CLEAR_VILLAGE, "an FPV strike destroys the truck and advances to: clear the village")

	# Pause menu
	main.set_paused(true)
	_check(paused and main.hud.is_paused_menu_open(), "Esc pauses the game and opens the pause menu")
	main.set_paused(false)
	_check(not paused and not main.hud.is_paused_menu_open(), "Resume unpauses")

	for e in get_nodes_in_group("enemy"):
		(e as Enemy).damage(500.0, player)
	await _frames(5)
	_check(mission.current() == Mission.Goal.RETURN_TO_TRENCH and main.kills == 7, "killing all seven enemies advances to: fall back to the trench")

	player.global_position = Vector3(0, 0.1, 0)
	await _frames(5)
	_check(mission.done and main.hud.is_end_screen_open() and paused, "returning to the trench completes the mission and shows results")
	print("      results: " + main.stats_text().replace("\n", " | "))

	paused = false
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	main.queue_free()
	await _frames(5)
	quit(1 if _failures > 0 else 0)
