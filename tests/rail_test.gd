extends SceneTree
## Headless test for the rail junction map and Missions 17 to 20 (Act 4).
## Run: godot --headless --path . -s tests/rail_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


## n physics steps, each followed by an idle frame (objectives tick in _process).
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
	for n in range(17, 21):
		_check(Campaign.available(n - 1), "Mission %d is playable" % n)
	_check(range(Campaign.count()).all(func(i: int) -> bool: return Campaign.available(i)), "all %d missions are playable" % Campaign.count())

	# --- The map ---
	var t0 := Time.get_ticks_msec()
	var main := await _new_main("m17_lost_patrol")
	print("      rail junction loaded in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var level := main.get_children().filter(func(n: Node) -> bool: return n is RailLevel)
	_check(level.size() == 1, "Mission 17 runs on the rail junction map")
	var rail: RailLevel = level[0]
	_check(rail.yard() != null and rail.yard().wagon_count == RailLayout.WAGONS.size(), "tracks and %d wagons in the yard" % RailLayout.WAGONS.size())
	for b: Array in RailLayout.BUILDINGS:
		_check(rail.building(b[0]) != null and rail.building(b[0]).floors == b[5], "%s stands (%d floors)" % [b[0], b[5]])
	var woods := rail.find_child("Woods", true, false) as RailWoods
	_check(woods != null and woods.forest_count > 1000, "woods round the junction (%d trees)" % (woods.forest_count if woods else 0))
	_check(Array(woods.sample).filter(func(p: Vector3) -> bool: return RailLayout.outside_yard(p.x, p.z) < 2.0).is_empty(), "no trees in the yard")
	var nav := main.get_world_3d().navigation_map
	var on_yard := NavigationServer3D.map_get_closest_point(nav, Vector3(0, 0, -110))
	_check(on_yard.distance_to(Vector3(0, 0, -110)) < 1.5, "the yard is walkable")
	var path := NavigationServer3D.map_get_path(nav, Vector3(0, 0.3, 36), Vector3(-80, 0, -150), true)
	_check(path.size() > 1 and path[path.size() - 1].distance_to(Vector3(-80, 0, -150)) < 4.0, "enemies can find a way from our line to the elevator")
	var elevator := rail.building("Elevator")
	var top := NavigationServer3D.map_get_closest_point(nav, elevator.room_points(9)[0])
	_check(top.y > 25.0, "the navigation mesh reaches the elevator's top floor (%.1f m)" % top.y)

	# --- Mission 17: Lost Patrol ---
	var d: MissionScript = main.director
	_check(main.weather.foggy, "Mission 17 is in fog")
	_check(d.lost.size() == 3 and d.lost.all(func(f: Friendly) -> bool: return f.is_down() and f.needs_medic), "Wolf Four: three men down in the yard")
	var f0: Friendly = d.lost[0]
	main.player.global_position = f0.global_position + Vector3(1.2, 0.2, 0)
	await _frames(30)
	_check(f0.needs_medic, "a moment beside him isn't enough")
	for i in 5:
		d.tick(1.0)
	_check(not f0.needs_medic and f0.leader == main.player and d.found == 1, "stay beside him and he gets up and follows you")
	_check(main.mission.current_text().contains("1/3"), "found 1 of 3")
	d.treat(d.lost[1])
	d.treat(d.lost[2])
	await _frames(3)
	_check(main.mission.index == 1, "all three found: bring them home")
	main.player.global_position = RailLayout.START + Vector3(0, 0.5, 0)
	for f: Friendly in d.lost:
		f.global_position = RailLayout.START + Vector3(3, 0.5, 3)
	await _frames(5)
	_check(main._round_over and not main.hud._end_title.text.contains("FAILED"), "everyone home: Mission 17 done")
	await _done(main)

	# --- Mission 18: Signal Box ---
	main = await _new_main("m18_signal_box")
	d = main.director
	_check(d.level() is GenLevel and (d.level() as Node).scene_file_path.ends_with("m18_signal_cutting.tscn"), "Mission 18 runs on its own map, the signal box cutting")
	_check(d.jammer != null and d.jammer.jammer and main.drones_jammed, "Mission 18: a jammer on the signal box grounds our drones")
	_check(d.jammer.global_position.y > 8.0, "the jammer is on the roof (%.1f m)" % d.jammer.global_position.y)
	var drones := main.drones_left
	main.launch_drone()
	_check(main.drone == null and main.drones_left == drones, "the drone key only says the link is jammed")
	d.jammer.damage(1000.0)
	await _frames(3)
	_check(not main.drones_jammed and main.mission.index == 1, "wreck it and the drones fly again")
	main.launch_drone()
	_check(main.drone != null, "a drone launches")
	main.drone.queue_free()
	main.drone = null
	main.player.controls_enabled = false
	d.ifv.damage(100000.0, main.player)
	await _frames(3)
	_check(main.mission.index == 2, "IFV burning: hold the signal box")
	d.hold_left = 60.0
	d.tick(0.1)
	_check(d.alive("counter").size() == 8, "they counter-attack")
	d.hold_left = 0.01
	await _frames(5)
	_check(main._round_over and not main.hud._end_title.text.contains("FAILED"), "held: Mission 18 done")
	await _done(main)

	# --- Mission 19: Grain Elevator ---
	main = await _new_main("m19_grain_elevator")
	d = main.director
	_check(d.level() is GenLevel and (d.level() as Node).scene_file_path.ends_with("m19_grain_elevator.tscn"), "Mission 19 runs on its own map, the elevator village")
	_check(d.alive("elevator").size() >= 12, "Mission 19: the elevator is held (%d)" % d.alive("elevator").size())
	_kill(d.alive("elevator"))
	await _frames(3)
	_check(main.mission.index == 1, "cleared: climb to the roof")
	var roof: Vector3 = d.elevator.roof_points()[0]
	main.player.global_position = roof + Vector3.UP * 0.3
	await _frames(5)
	_check(main.mission.index == 2, "on the roof: mark targets")
	_check(d.on_roof_of(d.elevator), "the roof counts as the roof")
	# Binoculars on the tank platoon.
	var cam := main.get_viewport().get_camera_3d()
	main.player.optic = Player.Optic.BINOCULARS
	var aim: Vector3 = d.targets[0][1] + Vector3.UP * 1.5
	cam.look_at(aim)
	var seen: bool = d.looking_at(aim, 320.0)
	print("      binoculars on the tanks from the roof: %s" % seen)
	d.mark(0)
	d.mark(1)
	_check(d.marked.count(true) == 2 and main.mission.current_text().contains("2/3"), "marked targets count")
	d.strike(0)
	d.strike(1)
	await _frames(3)
	_check(d._target_nodes[0].all(func(v: ArmouredVehicle) -> bool: return v.dead), "the artillery wrecks the tanks")
	_check(d._target_nodes[1].all(func(p: MortarPit) -> bool: return p.is_destroyed), "and the mortar line")
	d.mark(2)
	d.strike(2)
	await _frames(3)
	_check(main.mission.index == 3 and d.alive("counter").size() == 8, "all three hit: hold the roof as they come")
	d.hold_left = 0.01
	await _frames(5)
	_check(main._round_over and not main.hud._end_title.text.contains("FAILED"), "held: Mission 19 done")
	await _done(main)

	# --- Mission 20: Grey Zone ---
	main = await _new_main("m20_grey_zone")
	d = main.director
	_check(d.level() is GenLevel and (d.level() as Node).scene_file_path.ends_with("m20_junction_village.tscn"), "Mission 20 runs on its own map, Kettle and the junction")
	_check(d.alive("station").size() >= 8 and d._yard_armour.size() == 2, "Mission 20: station, yard armour and depot held")
	_kill(d.alive("station"))
	await _frames(3)
	_check(main.mission.index == 1, "station taken: the yard")
	for v: ArmouredVehicle in d._yard_armour:
		v.damage(100000.0, main.player)
	await _frames(3)
	_check(main.mission.index == 2, "armour out: the depot")
	_kill(d.alive("depot"))
	await _frames(3)
	_check(main.mission.index == 3 and d.wave == 0, "depot taken: hold")
	d._next_wave = 0.0
	await _frames(3)
	_check(d.wave == 1 and d.alive("wave_1").size() == 11 and d._wave_armour.size() == 1, "wave 1: infantry and an IFV")
	_kill(d.alive("wave_1"))
	d._wave_armour[0].damage(100000.0, main.player)
	d._next_wave = 0.0
	await _frames(3)
	_check(d.wave == 2 and d._wave_armour.size() == 3, "wave 2: more, with a tank")
	for i in 5:
		var w := main.spawn_enemy(d.depot + Vector3(-4 + i * 2, 0.1, 6))
		w.add_to_group("wave_2")
	d.overrun = d.OVERRUN_TIME - 0.05
	await _frames(10)
	_check(main._round_over and main.hud._end_title.text.contains("OVERRUN"), "overrun: Mission 20 fails")
	await _done(main)

	GameSettings.weather = saved_weather
	print("OK: 0 failure(s)" if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
