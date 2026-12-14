extends SceneTree
## Headless test for the scripted city missions (Act 2): 7, 8, 10, 11, 12.
## Run: godot --headless --path . -s tests/city_missions_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


## n physics steps, each followed by an idle frame (objectives and mission
## scripts tick in _process, which can lag behind physics under load).
func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _new_main(id: String) -> Main:
	Mission.selected = Campaign.index_of(id)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	main.player.controls_enabled = false
	main.player.max_health = 1e6   # stray fire must not end a round mid-test
	main.player.health = 1e6
	return main


func _done(main: Main) -> void:
	main.free()
	paused = false
	await _frames(2)


func _kill(list: Array) -> void:
	for e: Enemy in list:
		e.damage(1000.0, null)


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var saved_weather := GameSettings.weather
	GameSettings.weather = Weather.Kind.CLEAR
	for n in [7, 8, 10, 11, 12]:
		_check(Campaign.available(n - 1), "Mission %d is playable" % n)

	# --- Mission 7: Outskirts ---
	var main := await _new_main("m07_outskirts")
	var d: MissionScript = main.director
	_check(d != null and main.city == null and d.level() != null and d.building("B10_N") != null, "Mission 7 runs on its own map, the town edge")
	_check(main.mission.title() == "Mission 7: Outskirts", "it is called Mission 7: Outskirts")
	var garrisoned := 0
	for i in 3:
		garrisoned += d.alive("bldg_%d" % i).size()
	_check(garrisoned >= 9, "three buildings are held (%d men)" % garrisoned)
	_check(get_nodes_in_group("civilian").size() > 0, "civilians are about")
	_kill(d.alive("bldg_0"))
	await _frames(3)
	_check(d.cleared() == 1 and main.mission.current_text().contains("1/3"), "clearing one building counts it")
	_kill(d.alive("bldg_1"))
	_kill(d.alive("bldg_2"))
	await _frames(3)
	_check(main.mission.index == 1 and d.alive("counter").size() == 7, "all three clear: the counter-attack comes")
	_kill(d.alive("counter"))
	await _frames(3)
	_check(main._round_over and not main.hud._end_title.text.contains("FAILED"), "beat the counter-attack: Mission 7 done")
	await _done(main)

	# --- Mission 8: Rooftops ---
	main = await _new_main("m08_rooftops")
	d = main.director
	_check(d.roof != null and d.crossers.size() == 2, "Mission 8: a roof to climb and Wolf One waiting")
	_check(not d.alive("overlook").is_empty(), "shooters in the windows over the boulevard")
	main.player.global_position = d.roof.global_position + Vector3(0, d.roof.roof_y() + 0.2, 0)
	await _frames(5)
	_check(main.mission.index == 1, "on the roof: cover Wolf One")
	d.guide.global_position = d.route[1]
	var e := main.spawn_enemy(d.route[1] + Vector3(0, 0.1, -10))
	e.add_to_group("overlook")
	var g0: Vector3 = d.guide.global_position
	await _frames(30)
	_check(d.pinned and d.guide.global_position.is_equal_approx(g0), "an enemy close by pins them down")
	_kill(d.alive())
	await _frames(30)
	_check(not d.pinned and d.guide.global_position != g0, "clear the shooters and they move again")
	for f: Friendly in d.crossers:
		f.damage(1000.0, null)
		f._die()   # bled out
	await _frames(3)
	_check(main._round_over and main.hud._end_title.text.contains("WOLF ONE"), "lose them both and Mission 8 fails")
	await _done(main)

	# --- Mission 10: Supply Run ---
	main = await _new_main("m10_supply_run")
	d = main.director
	_check(d.truck != null and main.first_enemy_drone_delay == 25.0, "Mission 10: a truck to escort (and drones early)")
	_check(d.alive("at_team").size() == 3, "three anti-tank teams")
	main.player.global_position = d.truck.global_position + Vector3(60, 0.1, 0)
	var t0: Vector3 = d.truck.global_position
	await _frames(30)
	_check(d.truck.global_position.is_equal_approx(t0), "it waits if you fall behind")
	_kill(d.alive("route"))
	_kill(d.alive("at_team"))
	main.player.global_position = d.truck.global_position + Vector3(2, 0.1, 4)
	await _frames(30)
	_check(d.truck.global_position.distance_to(t0) > 0.5, "with you beside it, it drives")
	d.hit_truck()
	_check(d.hits == 1 and not main._round_over, "one rocket hit: still going")
	d.hit_truck()
	await _frames(2)
	_check(main._round_over and main.hud._end_title.text.contains("TRUCK"), "a second hit: Mission 10 fails")
	await _done(main)

	# --- Mission 11: Hospital ---
	main = await _new_main("m11_hospital")
	d = main.director
	_check(d.patients.size() == 6 and d.patients.all(func(c: Civilian) -> bool: return c.working), "Mission 11: six patients in the clinic yard")
	_check(d.alive("raiders").size() >= 6, "raiders in the yard and the clinic (%d)" % d.alive("raiders").size())
	_kill(d.alive("raiders"))
	await _frames(3)
	if main.mission.index != 1:
		print("      index %d, raiders %d, round over %s" % [main.mission.index, d.alive("raiders").size(), main._round_over])
	_check(main.mission.index == 1, "yard clear: hold for the ambulance")
	d._wave_timer = 0.0
	await _frames(3)
	_check(d.waves == 1 and not d.alive("wave").is_empty(), "attackers come from the north")
	_kill(d.alive("wave"))
	d.hold_left = 0.01
	await _frames(5)
	_check(main.mission.index == 2 and d.ambulance != null, "the ambulance arrives")
	_check(d.patients_alive().all(func(c: Civilian) -> bool: return c.follow == d.ambulance and not c.working), "the patients get up and go to it")
	for c: Civilian in d.patients_alive():
		c.global_position = d.ambulance.global_position + Vector3(1, 0.1, 3)
	await _frames(5)
	_check(d.loaded == 6, "patients next to the ambulance get aboard (%d)" % d.loaded)
	_check(main._round_over and not main.hud._end_title.text.contains("FAILED"), "all aboard: Mission 11 done")
	await _done(main)
	main = await _new_main("m11_hospital")
	d = main.director
	for i in 3:
		d.patients[i].damage(1000.0, null)
	await _frames(3)
	_check(main._round_over and main.hud._end_title.text.contains("PATIENTS"), "lose three patients and Mission 11 fails")
	await _done(main)

	# --- Mission 12: The Square ---
	main = await _new_main("m12_the_square")
	d = main.director
	_check(d.alive("hold").size() >= 8, "Mission 12: the square is held (%d)" % d.alive("hold").size())
	_kill(d.alive("hold"))
	await _frames(3)
	_check(main.mission.index == 1 and d.wave == 0, "square taken: get ready")
	_check(get_nodes_in_group("friendly").size() >= 3 or main.find_children("*", "Friendly", true, false).size() >= 3, "Wolf Three joins you")
	d._next_wave = 0.0
	await _frames(3)
	_check(d.wave == 1 and d.alive("wave_1").size() == 7, "wave 1: infantry")
	_kill(d.alive("wave_1"))
	d._next_wave = 0.0
	await _frames(3)
	_check(d.wave == 2 and d._vehicles.size() == 1 and d._vehicles[0].kind == ArmouredVehicle.Kind.IFV, "wave 2 brings an IFV")
	_check(d._vehicles[0].advance_to is Vector3, "the IFV drives in")
	_kill(d.alive("wave_2"))
	d._vehicles[0].damage(100000.0, main.player)
	d._next_wave = 0.0
	await _frames(3)
	_check(d.wave == 3 and d._vehicles[1].kind == ArmouredVehicle.Kind.TANK_HEAVY, "wave 3 brings a tank")
	# Four of them on the square for long enough and it is lost.
	for i in 4:
		var w := main.spawn_enemy(d.SQUARE + Vector3(-3 + i * 2, 0.1, 2))
		w.add_to_group("wave_3")
	d.overrun = d.OVERRUN_TIME - 0.05
	await _frames(10)
	_check(main._round_over and main.hud._end_title.text.contains("OVERRUN"), "overrun: Mission 12 fails")
	await _done(main)

	GameSettings.weather = saved_weather
	print("OK: 0 failure(s)" if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
