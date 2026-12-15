extends SceneTree
## Headless test for Training (main menu > Training): every step, in order,
## then the results screen, which saves nothing to the scoreboard.
## Run: godot --headless --path . -s tests/training_test.gd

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


## Waits up to `n` frames for the mission to move past `step`.
func _past(main: Main, step: int, n := 120) -> bool:
	for i in n:
		if main.mission.index > step or main.mission.done:
			return true
		await physics_frame
	return false


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	ScoreBoard.path = "user://test_training_scores.cfg"
	ScoreBoard.clear()
	Loadout.path = "user://test_training_loadout.cfg"
	Loadout.reset()
	Loadout.set_count("grenades", 0)   # training tops the kit up itself
	Loadout.save()

	# The menu has a Training button that opens the loading screen for it.
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var train := menu.find_child("Training", true, false) as Button
	_check(train != null and "Training" in train.text, "the main menu has a Training button (%s)" % (train.text if train else "none"))
	menu.queue_free()
	await _frames(2)
	Main.training = true
	_check(LoadingScreen.paths_for(0).has(Main.TRAINING_SCRIPT), "the loading screen preloads the training script")
	Main.training = false
	_check(not LoadingScreen.paths_for(0).has(Main.TRAINING_SCRIPT), "and the campaign's loading doesn't")

	Main.training = true
	Mission.selected = 0
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(60)
	var player := main.player
	var director := main.director as TrainingScript
	_check(director != null and main.mission.order().size() == TrainingScript.STEPS.size(), "training runs its own script with %d steps" % TrainingScript.STEPS.size())
	_check(main.squad.is_empty() and get_nodes_in_group("enemy").is_empty() and get_nodes_in_group("civilian").is_empty(), "solo, with no enemies and no civilians")
	_check(director.targets.size() == 3 and player.grenades >= 2 and main.drones_left >= 1, "three practice targets, and grenades and a drone even with an empty kit")
	_check(not "{" in main.mission.current_text() and KeyBindings.hint("move_forward") in main.mission.current_text(), "prompts show your own keys: %s" % main.mission.current_text())

	# 0: walk 8 m.
	player.global_position += Vector3(0, 0, -9)
	_check(await _past(main, 0), "walking 8 m passes step 1")
	# 1: sprint (uses stamina).
	player.stamina = Player.STAMINA_MAX - 2.0
	_check(await _past(main, 1), "sprinting passes step 2")
	# 2: crouch, then prone.
	Input.action_press("crouch")
	await _frames(5)
	Input.action_release("crouch")
	await _frames(2)
	player.set_prone(true)
	_check(await _past(main, 2), "crouching then going prone passes step 3")
	player.set_prone(false)
	# 3: knock down the three targets.
	for t in director.targets:
		t.damage(50.0, player)
	await _frames(2)
	_check(director.targets_down() == 3, "a hit knocks a target down")
	_check(await _past(main, 3), "three targets down passes step 4")
	# 4: reload.
	player.rifle.ammo = 1
	player.rifle.reload()
	_check(await _past(main, 4, 400), "reloading passes step 5")
	# 5: throw a grenade.
	player.throw_grenade()
	_check(await _past(main, 5), "throwing a grenade passes step 6")
	await _frames(200)   # let it go off
	# 6: fire the launcher.
	player.select(Player.Slot.LAUNCHER)
	await _frames(2)
	player.launcher.try_fire()
	_check(await _past(main, 6), "firing a rocket passes step 7")
	player.select(Player.Slot.RIFLE)
	# 7: binoculars on the truck.
	var truck := main.truck
	_check(truck != null and not truck.is_destroyed, "the supply truck is in the village")
	player.global_position = truck.global_position + Vector3(0, 0, 40)
	await _frames(5)
	player.look_at(Vector3(truck.global_position.x, player.global_position.y, truck.global_position.z))
	player.head.rotation.x = atan2(truck.global_position.y + 1.0 - player.camera.global_position.y, 40.0)
	Input.action_press("binoculars")
	var spotted := await _past(main, 7, 120)
	Input.action_release("binoculars")
	_check(spotted, "spotting the truck through binoculars passes step 8")
	await _frames(3)
	# 8: the FPV drone into the truck.
	main.launch_drone()
	await _frames(2)
	_check(main.drone != null, "the drone launches")
	if main.drone:
		main.drone.global_position = truck.global_position + Vector3(0, 3.5, 0)
		await _frames(2)
		main.drone.detonate()
	_check(await _past(main, 8), "destroying the truck with the drone passes step 9")
	await _frames(30)
	# 9: grazed, then bandage.
	_check(player.health < player.max_health and player.bandages >= 1, "step 10 grazes you (%d health) and you have a bandage" % player.health)
	_check(player.start_bandage(), "you can start a bandage")
	_check(await _past(main, 9, 400), "finishing the bandage passes step 10")
	# 10: back to the trench.
	player.global_position = main.PLAYER_SPAWN
	await _frames(5)
	_check(await _past(main, 10), "back in the trench, training is complete")
	await _frames(3)
	_check(main.hud.is_end_screen_open() and main.hud._end_title.text == "TRAINING COMPLETE", "the results say TRAINING COMPLETE")
	_check("Training" in main.hud._end_stats.text and not "SCORE" in main.hud._end_stats.text, "with the training stats and no score: %s" % main.hud._end_stats.text.replace("\n", " | "))
	_check(main.hud.next_mission_text() == "" and ScoreBoard.top_runs(MissionCatalog.id_of(0)).is_empty() and not ScoreBoard.is_completed(MissionCatalog.id_of(0)), "no Next button, and nothing saved to the scoreboard or unlocks")

	paused = false
	Main.training = false
	main.queue_free()
	ScoreBoard.clear()
	Loadout.reset()
	Loadout.save()
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await _frames(5)
	quit(1 if _failures > 0 else 0)
