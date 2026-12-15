extends SceneTree
## Headless test for Training (Campaign.TRAINING, Main.training): the menu
## button and loading screen, the training ground, every station can be
## walked to, the wall can be vaulted, a rifle round knocks a plate down, a
## drone launches, and every step of the course completes; then the results
## say TRAINING COMPLETE and nothing is scored.
## Run: godot --headless --path . -s tests/training_test.gd

const T := preload("res://scripts/missions/m00_training.gd")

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
		await process_frame


func _path_ok(map: RID, a: Vector3, b: Vector3) -> bool:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = NavigationServer3D.map_get_closest_point(map, a)
	q.target_position = NavigationServer3D.map_get_closest_point(map, b)
	q.path_search_max_polygons = 200000
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return not res.path.is_empty() and res.path[res.path.size() - 1].distance_to(q.target_position) < 2.0


## Puts the player at `at` looking at `target`.
func _stand(p: Player, at: Vector3, target: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	var d := target - (at + Vector3.UP * Player.STAND_EYE)
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _run() -> void:
	ScoreBoard.path = "user://test_scores_training.cfg"
	ScoreBoard.clear()
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var train: Button = menu.find_child("Training", true, false)
	_check(train != null and "Training" in train.text, "the main menu has a Training button")
	menu.queue_free()
	await _frames(2)
	Main.training = true
	_check(LoadingScreen.paths_for(0).has(Main.TRAINING_SCRIPT) and LoadingScreen.paths_for(0).has(Campaign.TRAINING["map"]), "the loading screen preloads the training ground and script")
	Main.training = false
	_check(not LoadingScreen.paths_for(0).has(Main.TRAINING_SCRIPT), "and the campaign's loading doesn't")
	_check(ResourceLoader.exists(Campaign.TRAINING["map"]) and ResourceLoader.exists(Campaign.TRAINING["script"]), "training map and script exist")
	_check(Campaign.index_of(Campaign.TRAINING["id"]) < 0, "training is not one of the campaign missions")
	for s in T.Step.size():
		_check(T.text_for(s) != "" and not ("unbound" in T.text_for(s)), "step %d names its keys: %s" % [s, T.text_for(s)])

	Main.training = true
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	var d := main.director
	var p := main.player
	p.controls_enabled = false
	p.max_health = 1e6
	p.health = 1e6
	_check(Main.training and d != null and d.get_script() == load(Main.TRAINING_SCRIPT), "training runs its own course")
	_check(main.get_children().any(func(n: Node) -> bool: return n.scene_file_path == Campaign.TRAINING["map"]), "on the training ground")
	_check(main.squad.is_empty() and main.get_tree().get_nodes_in_group("enemy").is_empty(), "alone, and nobody to shoot back")
	_check(main.mission.order().size() == T.Step.size(), "%d steps (%d)" % [T.Step.size(), main.mission.order().size()])
	_check(get_nodes_in_group("practice_target").size() == 11, "eleven targets are up (%d)" % get_nodes_in_group("practice_target").size())

	var map := p.get_world_3d().navigation_map
	var start := p.global_position
	for n in ["Move", "Sprint", "FiringLine", "GrenadeBay", "HouseDoor", "House1", "House2", "House3"]:
		_check(_path_ok(map, start, d.spot(n)), "you can walk from the start to %s" % n)

	# MOVE
	p.global_position = d.spot("Move") + Vector3.UP * 0.1
	await _frames(3)
	_check(main.mission.index == T.Step.SPRINT, "walking to the marker passes step 1")
	# SPRINT
	p.stamina = 3.0
	await _frames(1)
	p.global_position = d.spot("Sprint") + Vector3.UP * 0.1
	await _frames(3)
	_check(main.mission.index == T.Step.VAULT, "sprinting down the lane passes step 2")
	# VAULT: the real wall
	_stand(p, Vector3(0, 0.05, -56.4), Vector3(0, 1.6, -70))
	p.rotation.y = 0.0
	await _frames(3)
	_check(p.try_vault(), "the low wall can be vaulted")
	await _frames(40)
	_check(p.global_position.z < -57.5, "and you land on the far side (z %.1f)" % p.global_position.z)
	p.global_position = d.spot("Vault") + Vector3.UP * 0.1
	await _frames(3)
	_check(main.mission.index == T.Step.CROUCH, "vaulting passes step 3")
	p.crouching = true
	await _frames(2)
	p.crouching = false
	p.set_prone(true)
	await _frames(3)
	p.set_prone(false)
	_check(main.mission.index == T.Step.NEAR_PLATES, "crouch and prone pass steps 4 and 5")

	# NEAR PLATES: one with a real rifle round, the rest knocked down.
	var plate: PracticeTarget = d.plates[1]
	_stand(p, d.spot("FiringLine") + Vector3(0, 0.05, 0), plate.aim_point())
	await _frames(3)
	# Hip fire has some spread: a few single shots, like a player would.
	for i in 6:
		if plate.is_down:
			break
		_stand(p, d.spot("FiringLine") + Vector3(0, 0.05, 0), plate.aim_point())
		p.weapon.try_fire()
		await _frames(30)
	_check(plate.is_down, "a rifle round from the firing line knocks a plate down")
	for t: PracticeTarget in d.plates:
		t.damage(50.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.AIMED, "three plates down passes step 6")
	p.optic = Player.Optic.NONE
	d.plate_100.damage(50.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.AIMED, "a hip shot at 100 m doesn't count")
	await _frames(int(2.6 * 60))
	_check(not d.plate_100.is_down, "the 100 m plate stands up again")
	p.optic = Player.Optic.SCOPE
	d.plate_100.damage(50.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.RELOAD, "an aimed hit passes step 7")
	p.weapon.reloading = true
	await _frames(2)
	p.weapon.reloading = false
	_check(main.mission.index == T.Step.SNIPER, "reloading passes step 8")
	p.select(Player.Slot.SNIPER)
	d.plate_250.damage(90.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.BINOCULARS, "a sniper hit at 250 m passes step 9")
	p.select(Player.Slot.RIFLE)

	# BINOCULARS: hold the real key and look at the flag.
	p.controls_enabled = true
	_stand(p, d.spot("FiringLine") + Vector3(0, 0.05, 0), d.spot("Flag") + Vector3.UP * T.FLAG_TOP)
	Input.action_press("binoculars")
	await _frames(80)
	Input.action_release("binoculars")
	p.controls_enabled = false
	_check(main.mission.index == T.Step.GRENADE, "spotting the flag through the binoculars passes step 10")

	# GRENADE: the sandbags shield the plate from the firing line.
	var gt: PracticeTarget = d.grenade_target
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			d.spot("GrenadeBay") + Vector3.UP * 1.6, gt.global_position + Vector3.UP * 0.8, 1, [p.get_rid()]))
	_check(not hit.is_empty() and hit["collider"] != gt, "the sandbags hide the grenade plate from the bay")
	p.grenades -= 1
	Effects.explode(main, gt.global_position + Vector3(0, 0.3, 1.0), 6.0, 120.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.LAUNCHER, "a grenade onto the plate passes step 11")
	Effects.explode(main, d.launcher_hulk.global_position + Vector3.UP, 4.0, 400.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.BANDAGE and d.launcher_hulk.is_down, "a rocket on the car passes step 12")
	_check(p.health < p.max_health, "then you're hurt")
	_check(p.start_bandage(), "and can bandage")
	await _frames(int((Player.BANDAGE_TIME + 0.3) * 60))
	_check(main.mission.index == T.Step.DRONE, "bandaging passes step 13")
	main.launch_drone()
	await _frames(3)
	_check(main.drone != null and main.drones_left < d._drones_at, "the drone launches")
	Effects.explode(main, d.drone_hulk.global_position + Vector3.UP, 4.0, 400.0, null)
	await _frames(3)
	_check(main.mission.index == T.Step.HOUSE, "a drone into the far car passes step 14")
	for t: PracticeTarget in d.house_plates:
		t.damage(50.0, p)
	await _frames(3)
	_check(main.mission.index == T.Step.HOME, "the shoot house passes step 15")
	p.global_position = start + Vector3.UP * 0.1
	await _frames(5)
	_check(main.mission.done and main._round_over, "back at the start: training complete")
	_check(main.hud.is_end_screen_open() and main.hud._end_title.text == "TRAINING COMPLETE", "the results say TRAINING COMPLETE")
	_check(ScoreBoard.top_runs(MissionCatalog.id_of(0)).is_empty() and not ScoreBoard.is_completed(MissionCatalog.id_of(0)), "nothing goes on the scoreboard or unlocks")
	main.free()
	paused = false
	Main.training = false
	await _frames(2)
	ScoreBoard.clear()
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
