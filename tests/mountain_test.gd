extends SceneTree
## Headless test for the five mountain maps and Missions 21 to 25 (Act 5):
## every spot reachable, the mine's tunnels open and walkable on both levels,
## the high town's stairs climbable, the bridge's deck walkable, and each
## mission playable from its first objective to the end.
## Run: godot --headless --path . -s tests/mountain_test.gd

const MAPS := ["m21_valley_town", "m22_mine", "m23_mountain_base", "m24_gorge_bridge", "m25_high_town"]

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


func _new_main(id: String) -> Main:
	Mission.selected = Campaign.index_of(id)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	main.player.controls_enabled = false
	main.player.max_health = 1e6
	main.player.health = 1e6
	return main


func _done(main: Main) -> void:
	main.free()
	paused = false
	await _frames(2)


func _kill(list: Array) -> void:
	for e: Enemy in list:
		e.damage(1000.0, null)


func _kill_armour() -> void:
	for v in get_nodes_in_group("enemy_vehicle"):
		var a := v as ArmouredVehicle
		if a and not a.dead:
			a.damage(a.health + ArmouredVehicle.ARMOUR + 1.0, null)


## Path from `a` to `b` on `map`: [reached, length].
func _path(map: RID, a: Vector3, b: Vector3) -> Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = NavigationServer3D.map_get_closest_point(map, a)
	q.target_position = NavigationServer3D.map_get_closest_point(map, b)
	q.path_search_max_polygons = 200000
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	if res.path.is_empty():
		return [false, 0.0]
	var length := 0.0
	for i in res.path.size() - 1:
		length += res.path[i].distance_to(res.path[i + 1])
	return [res.path[res.path.size() - 1].distance_to(q.target_position) < 2.0, length]


func _ray(world: World3D, a: Vector3, b: Vector3) -> Dictionary:
	return world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


func _maps() -> void:
	for id: String in MAPS:
		var t0 := Time.get_ticks_msec()
		var lv: GenLevel = (load("res://scenes/maps/%s.tscn" % id) as PackedScene).instantiate()
		root.add_child(lv)
		await _frames(3)
		var ms := Time.get_ticks_msec() - t0
		var map := lv.get_world_3d().navigation_map
		_check(lv.baked_tiles == 0, "%s: navigation is pre-baked (loads in %d ms)" % [id, ms])
		var spec := lv.get_spec()
		_check(spec is MountainSpec and spec.rock_slope < 2.0 and spec.snow_line < 300.0, "%s: a mountain map with rock and snow" % id)
		var peak := -INF
		for k in 40:
			peak = maxf(peak, spec.height(spec.origin.x + spec.size * (k % 8 + 0.5) / 8.0, spec.origin.y + spec.size * (k / 8 + 0.5) / 5.0))
		_check(peak > 150.0, "%s: high mountains (%.0f m)" % [id, peak])
		var short: Array = []
		var n := 0
		for m in lv.get_node("Markers").get_children():
			var p := (m as Node3D).global_position
			if NavigationServer3D.map_get_closest_point(map, p).distance_to(p) > 3.0:
				short.append(String(m.name) + "(off)")
				continue
			n += 1
			if not _path(map, lv.player_start, p)[0]:
				short.append(String(m.name))
		_check(short.is_empty(), "%s: every one of %d spots can be walked to from the start %s" % [id, n, short])
		match id:
			"m22_mine":
				await _mine(lv, map)
			"m24_gorge_bridge":
				var deck := _path(map, Vector3(0, 84.6, -175), Vector3(0, 84.6, -345))
				_check(deck[0] and deck[1] < 185.0, "the bridge deck is walkable end to end (%.0f m)" % deck[1])
				_check(lv.get_node_or_null("River") != null, "a river runs through the gorge")
			"m25_high_town":
				var flights: Array = (spec as MountainSpec).flights
				var ok := 0
				for f: Array in flights:
					var r := _path(map, f[0] + Vector3(0, 0, 2), f[1] + Vector3(0, 0, -2))
					if r[0] and r[1] < (f[0] as Vector3).distance_to(f[1]) + 8.0:
						ok += 1
				_check(flights.size() == 8 and ok == flights.size(), "all %d stair flights between the terraces are climbable (%d ok)" % [flights.size(), ok])
				var top := _path(map, lv.player_start, Vector3(0, 42, -240))
				_check(top[0], "you can walk from the meadow to the top terrace (%.0f m)" % top[1])
		lv.free()
		await _frames(2)


func _mine(lv: GenLevel, map: RID) -> void:
	var world := lv.get_world_3d()
	var mine := lv.get_node("Mine") as SpecStructure
	_check(mine != null and mine.box_count() > 150, "the mine's tunnels are built (%d boxes)" % (mine.box_count() if mine else 0))
	_check(_ray(world, Vector3(0, 21.5, -226), Vector3(0, 21.5, -330)).is_empty(), "you can see straight down the main drift from the yard")
	var down := _ray(world, Vector3(0, 21.5, -300), Vector3(0, 10, -300))
	var up := _ray(world, Vector3(0, 21.5, -300), Vector3(0, 40, -300))
	_check(not down.is_empty() and absf((down["position"] as Vector3).y - 20.0) < 0.05 and not up.is_empty() and (up["position"] as Vector3).y < 25.0, "the drift has a floor and a roof")
	var terrain := lv.find_child("Terrain3D", true, false)
	_check(terrain.get("data").call("get_control_hole", Vector3(0, 0, -237.5)), "the ground is cut open at the tunnel mouth")
	var lower := _path(map, lv.player_start, lv.spot("Magazine"))
	_check(lower[0] and lower[1] > 300.0, "the magazine on the lower level is reached down the decline (%.0f m)" % lower[1])
	_check(lv.get_node("Lamps").get_child_count() >= 10, "work lamps light the tunnels")


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var saved_weather := GameSettings.weather
	GameSettings.weather = Weather.Kind.CLEAR
	for n in range(21, 26):
		_check(Campaign.available(n - 1) and Campaign.MISSIONS[n - 1]["act"] == 5, "Mission %d is playable, in Act 5" % n)
	_check(MissionCatalog.count() == 25 and MissionCatalog.is_available(24), "the lobby lists all 25 missions")
	await _maps()

	# --- Mission 21: Valley Town ---
	var main := await _new_main("m21_valley_town")
	var d: MissionScript = main.director
	_check(main.mission.title() == "Mission 21: Valley Town" and d.alive("opw").size() == 3 and d.alive("ope").size() == 3, "Mission 21: two observation posts are manned")
	_check(d.alive("hall").size() >= 3 and d.alive("hotel").size() >= 3, "the town hall and hotel are held")
	var on_slope := d.alive("opw")[0].global_position.y
	_check(on_slope > 10.0, "the west post is up the slope (%.0f m)" % on_slope)
	_kill(d.alive("opw"))
	_kill(d.alive("ope"))
	await _frames(5)
	_check(main.mission.index == 1, "both posts down: on to the town hall and the hotel")
	_kill(d.alive("hall"))
	_kill(d.alive("hotel"))
	await _frames(5)
	_check(main.mission.index == 2 and d.alive("counter").size() == 8, "a counter-attack comes down the valley")
	_kill(d.alive("counter"))
	_kill_armour()
	await _frames(5)
	_check(main.mission.done, "square held: Mission 21 complete")
	await _done(main)

	# --- Mission 22: The Mine ---
	main = await _new_main("m22_the_mine")
	d = main.director
	_check(not d.enemy_drones and d.alive("upper").size() == 10 and d.alive("lower").size() >= 8, "Mission 22: the tunnels are held on both levels, no drones")
	var deep := d.alive("lower").map(func(e: Enemy) -> float: return e.global_position.y)
	_check(deep.all(func(y: float) -> bool: return y < 18.0), "the lower level's men stand on the lower level")
	_kill(d.alive("yard"))
	await _frames(5)
	_kill(d.alive("upper"))
	await _frames(5)
	_kill(d.alive("lower"))
	await _frames(5)
	_check(main.mission.index == 3, "tunnels cleared: set the charges")
	main.player.global_position = d.magazine + Vector3(1, 0.1, 0)
	await _frames(300)
	_check(d.armed and main.mission.index == 4, "4 s in the magazine sets the charges")
	main.player.global_position = Vector3(0, 20.6, -215)
	await _frames(5)
	_check(main.mission.done and d.blown, "out in the yard as it blows: Mission 22 complete")
	await _done(main)

	# --- Mission 23: Eagle's Nest ---
	main = await _new_main("m23_eagles_nest")
	d = main.director
	_check(d.radar != null and d.alive("gate").size() >= 7, "Mission 23: the gate and four towers are manned, the radar stands")
	var tower_y := d.numbered("Tower", []).map(func(p: Vector3) -> float: return p.y)
	_check(tower_y.size() == 4 and tower_y.all(func(y: float) -> bool: return y > 76.0), "the towers' decks are up off the plateau")
	_kill(d.alive("gate"))
	await _frames(5)
	d.radar.damage(1000.0)
	await _frames(5)
	_check(main.mission.index == 2, "radar destroyed: clear the headquarters")
	_kill(d.alive("hq"))
	await _frames(5)
	_check(main.mission.index == 3 and d.alive("counter").size() == 7, "the counter-attack comes down the pass")
	_kill(d.alive("counter"))
	_kill_armour()
	await _frames(5)
	_check(main.mission.done, "base held: Mission 23 complete")
	await _done(main)

	# --- Mission 24: Gorge Bridge ---
	main = await _new_main("m24_gorge_bridge")
	d = main.director
	_check(d.charges.size() == 3 and d.charges.all(func(c: Vector3) -> bool: return c.y > 80.0), "Mission 24: three charges out on the deck")
	_kill(d.alive("south"))
	await _frames(5)
	_check(main.mission.index == 1, "south end taken: cut the charges")
	for i in 3:
		main.player.global_position = d.charges[i] + Vector3(0.5, 0.2, 0)
		await _frames(220)
	_check(d.cut.all(func(b: bool) -> bool: return b) and main.mission.index == 2, "3 s at each charge cuts it")
	_kill(d.alive("north"))
	await _frames(5)
	_check(main.mission.index == 3, "checkpoint taken: their tank comes")
	_kill(d.alive("counter"))
	_kill_armour()
	await _frames(5)
	_check(main.mission.done, "north end held: Mission 24 complete")
	await _done(main)
	main = await _new_main("m24_gorge_bridge")
	d = main.director
	d.time_left = 0.5
	await _frames(60)
	_check(main.hud.is_end_screen_open() and not main.mission.done, "too slow: they blow the bridge and the mission fails")
	await _done(main)

	# --- Mission 25: High Town ---
	main = await _new_main("m25_high_town")
	d = main.director
	var levels := {}
	for tag in ["lower", "middle", "citadel"]:
		levels[tag] = d.alive(tag).map(func(e: Enemy) -> float: return e.global_position.y)
	_check(levels["lower"].size() >= 8 and levels["middle"].size() >= 8 and levels["citadel"].size() >= 8, "Mission 25: every level of the town is held")
	_check((levels["citadel"] as Array).all(func(y: float) -> bool: return y > 40.0), "the monastery's men are on the top terrace")
	_kill(d.alive("lower"))
	await _frames(5)
	_kill(d.alive("middle"))
	await _frames(5)
	_kill(d.alive("citadel"))
	await _frames(5)
	_check(main.mission.index == 3, "the town is clear: climb the bell tower")
	var t: CityBuilding = d.tower
	main.player.global_position = t.global_position + Vector3(0, t.roof_y() + 0.3, 0)
	await _frames(10)
	_check(main.mission.done, "on the bell tower: Mission 25 complete")
	await _done(main)

	GameSettings.weather = saved_weather
	print("\n%s (%d failures)" % ["ALL PASSED" if _failures == 0 else "FAILURES", _failures])
	quit(1 if _failures > 0 else 0)
