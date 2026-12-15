extends SceneTree
## Headless test for the forest and river map and Missions 13 to 16.
## Run: godot --headless --path . -s tests/river_test.gd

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


## Waits up to `n` physics frames for `cond` to hold. Objectives are checked
## once per process frame, and on this heavy map several physics frames can
## pass in one, so a fixed frame count is flaky.
func _until(cond: Callable, n := 120) -> void:
	for i in n:
		if cond.call():
			return
		await physics_frame


func _new_main(index: int) -> Main:
	Mission.selected = index
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(25)
	main.player.controls_enabled = false
	return main


func _done(main: Main) -> void:
	main.free()
	paused = false
	await _frames(2)


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var saved_weather := GameSettings.weather
	GameSettings.weather = Weather.Kind.CLEAR
	for i in range(12, 16):
		_check(Campaign.available(i), "Mission %d is playable" % (i + 1))

	# --- The map, through Mission 13 ---
	var t0 := Time.get_ticks_msec()
	var main := await _new_main(12)
	print("      map and mission loaded in %d ms" % (Time.get_ticks_msec() - t0))
	var d: MissionScript = main.director
	var level := main.get_tree().get_first_node_in_group("level") as RiverLevel
	_check(level != null, "Mission 13 runs on the forest and river map")
	var terrain := level.find_child("Terrain3D", true, false)
	var data: Object = terrain.get("data")
	var rz := RiverLayout.river_z(0.0)
	var bed: float = data.call("get_height", Vector3(0, 0, rz))
	var ford: float = data.call("get_height", Vector3(RiverLayout.FORD_X, 0, RiverLayout.river_z(RiverLayout.FORD_X)))
	_check(bed < RiverLayout.WATER_LEVEL - 0.8 and ford > bed and ford < RiverLayout.WATER_LEVEL, "the river is deeper in the middle than at the ford")
	_check(main.player.global_position.distance_to(RiverLayout.START) < 3.0, "you start at the dug-in line on the south bank")
	var woods := level.find_child("Woods") as RiverWoods
	_check(woods.forest_count > 4000 and woods.bush_count > 4000, "the woods are thick (%d trees, %d bushes)" % [woods.forest_count, woods.bush_count])
	var in_water := Array(woods.sample).filter(func(p: Vector3) -> bool: return RiverLayout.in_river(p.x, p.z) or RiverLayout.road_distance(p.x, p.z) < RiverLayout.ROAD_HALF_WIDTH)
	_check(in_water.is_empty(), "no trees in the river or on the road")
	var bridge := level.bridge()
	_check(bridge != null and not bridge.is_destroyed, "the road bridge stands")
	# Walk across it: a ray down onto the deck in the middle of the river.
	var q := PhysicsRayQueryParameters3D.create(bridge.span_mid + Vector3.UP * 5.0, bridge.span_mid + Vector3.DOWN * 5.0)
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	_check(not hit.is_empty() and absf((hit["position"] as Vector3).y - bridge.span_mid.y) < 0.3, "you can stand on the deck over the water")
	var nav := main.get_world_3d().navigation_map
	var north := NavigationServer3D.map_get_closest_point(nav, Vector3(-40, 3, -130))
	var south := NavigationServer3D.map_get_closest_point(nav, Vector3(0, 3, 40))
	var route := NavigationServer3D.map_get_path(nav, south, north, true)
	print("      nav: south %s north %s path %d points, ends %s, regions %d" % [south, north, route.size(), route[route.size() - 1] if route.size() > 0 else Vector3.ZERO, NavigationServer3D.map_get_regions(nav).size()])
	_check(route.size() > 2 and north.distance_to(Vector3(-40, 1.5, -130)) < 3.0, "enemies can find a way from our side to the camp")
	_check(main.weather.night and not d.enemy_drones, "Mission 13 is at night, no drones until the alarm")
	_check(d.alive("radio").size() == 1, "a radio operator in the camp")
	d.alert = 99.0
	for e in d.alive():
		e.state = Enemy.State.COMBAT
		break
	d.tick(0.2)
	_check(d.alarm and d.alive("reserve").size() == 6, "seen for too long: the alarm goes up and their reserve comes")
	main.player.global_position = Vector3(RiverLayout.FORD_X, 1.0, RiverLayout.river_z(RiverLayout.FORD_X) - 16.0)
	await _frames(3)
	_check(main.mission.index == 1, "on the north bank: go for the radio")
	for e in d.alive("radio"):
		e.damage(1000.0, main.player)
	await _until(func() -> bool: return main.mission.index >= 2)
	_check(main.mission.index == 2 and d.alive("counter").size() == 6, "radio silenced: hold the camp against a counter-attack")
	d.hold_left = 0.0
	await _until(func() -> bool: return main.mission.done)
	_check(main.mission.done, "held: Mission 13 complete")
	await _done(main)

	# --- Mission 14: The Bridge ---
	main = await _new_main(13)
	d = main.director
	_check(d.bridge != null and d.charges.size() == 2, "Mission 14: the bridge and two charge spots")
	for e in d.alive("guard"):
		e.damage(1000.0, main.player)
	await _frames(3)
	_check(main.mission.index == 1, "guard dead: plant the charges")
	main.player.global_position = d.charges[0] + Vector3.UP * 0.2
	for i in 50:
		d.tick(0.1)
	_check(d.planted[0], "standing on a spot for 4 s plants a charge")
	d.plant(1)
	await _frames(3)
	_check(main.mission.index == 2, "both set: armour is coming")
	d._armour_timer = 0.0
	d.tick(0.1)
	_check(d.tanks.size() == 2 and d.tanks[0].advance_to is Vector3, "a tank and an IFV come down the road")
	main.player.global_position = d.ground(Vector3(d._bx, 0, d._rz + 30.0)) + Vector3.UP * 0.5
	d.tick(0.1)
	_check(d.bridge.is_destroyed, "back on the south bank, the charges go off")
	await _frames(5)
	for e in d.alive("assault"):
		e.damage(1000.0, main.player)
	await _frames(3)
	_check(main.mission.done, "bridge down: Mission 14 complete")
	await _done(main)
	main = await _new_main(13)
	d = main.director
	d.send_armour()
	d.tanks[0].global_position.z = d._rz + 6.0
	d.tick(0.1)
	_check(main._round_over and main.hud._end_title.text.contains("CROSSED"), "if a tank gets across, Mission 14 fails")
	await _done(main)

	# --- Mission 15: Drone Hunters ---
	main = await _new_main(14)
	d = main.director
	_check(d.masts.size() == 3 and d.teams_left() == 3, "Mission 15: three drone teams")
	var fix: Vector3 = d.signal_fix()
	var nearest: Vector3 = d.masts[1].global_position
	_check(fix.distance_to(d.masts[0].global_position) < 80.0 or fix.distance_to(nearest) < 80.0, "the finder points roughly at the nearest team")
	main.player.global_position = d.ground(d.masts[0].global_position + Vector3(10, 0, 0)) + Vector3.UP * 0.5
	_check((d.signal_fix() as Vector3).distance_to(d.masts[0].global_position) < 1.0, "and right at it up close")
	d._drone_timer = 0.0
	var drones_before := get_nodes_in_group("enemy_drone").size()
	d.tick(0.1)
	_check(get_nodes_in_group("enemy_drone").size() == drones_before + 1, "live teams launch drones at you")
	d.masts[0].damage(200.0, main.player)
	for e in d.alive("operator_1"):
		e.damage(1000.0, main.player)
	d.masts[2].damage(200.0, main.player)
	d.tick(0.1)
	await _frames(3)
	_check(main.mission.index == 1, "mast wrecked or operator dead: all three teams out")
	await _done(main)

	# --- Mission 16: Forest Road ---
	main = await _new_main(15)
	d = main.director
	_check(d.vehicles.size() == 4 and not d._rolling, "Mission 16: a four-vehicle column waits to roll")
	main.player.global_position = d.ground(d.ambush) + Vector3.UP * 0.5
	await _frames(3)
	_check(main.mission.index == 1, "in position at the bend")
	d._start_timer = 0.0
	d.tick(0.1)
	var p0: float = d.progress[0]
	for i in 20:
		d.tick(0.1)
	_check(d._rolling and d.progress[0] > p0 + 6.0, "the column drives along the road")
	var rocket := Node.new()
	rocket.add_to_group("player_rocket")
	root.add_child(rocket)
	(d.vehicles[1] as SupplyTruck).damage(500.0, rocket)
	rocket.free()
	d.tick(0.1)
	_check(d.halted and d.alive("dismount").size() >= 3, "a hit springs the ambush: the column halts and dismounts")
	for v in d.vehicles:
		if v is ArmouredVehicle:
			(v as ArmouredVehicle).damage(5000.0, main.player)
		else:
			(v as SupplyTruck).is_destroyed = true
	d.tick(0.1)
	await _frames(3)
	_check(main.mission.index == 2, "all four destroyed: fall back across the river")
	await _done(main)
	main = await _new_main(15)
	d = main.director
	d._rolling = true
	for i in d.progress.size():
		d.progress[i] = d._length - 0.5
	d.tick(0.5)
	_check(main._round_over and main.hud._end_title.text.contains("COLUMN"), "if the column gets through, Mission 16 fails")
	await _done(main)

	Mission.selected = 0
	GameSettings.weather = saved_weather
	Weather.sight_scale = 1.0
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
