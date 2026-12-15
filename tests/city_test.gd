extends SceneTree
## Headless test for Mission 3 and the city map: the buildings, their stairs,
## the navigation mesh across floors, the spawns, enemies and squad mates
## climbing stairs, blasting through a wall and the objectives in order.
## Run: godot --headless --path . -s tests/city_test.gd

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


func _path(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = from
	q.target_position = to
	q.path_search_max_polygons = 0   # the whole city
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path


func _reaches(map: RID, from: Vector3, to: Vector3) -> bool:
	var path := _path(map, from, to)
	return path.size() > 1 and path[path.size() - 1].distance_to(to) < 1.0


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())

	# Mission select.
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var names := menu.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	var listed := names.any(func(n: String) -> bool: return "Tower Block" in n)
	if not listed and ResourceLoader.exists("res://scripts/mission_catalog.gd"):
		# The main menu opens the mission lobby instead: look in its list.
		var catalog: Script = load("res://scripts/mission_catalog.gd")
		for i: int in catalog.call("count"):
			listed = listed or (catalog.call("mission", i) as Dictionary).get("name", "") == "Tower Block"
	_check(listed, "Tower Block can be picked from the menu")
	menu.queue_free()
	await _frames(2)

	Mission.selected = Campaign.index_of("m09_tower_block")
	Main.squad_enabled = true
	var t := Time.get_ticks_msec()
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var load_ms := Time.get_ticks_msec() - t
	var city := main.city
	_check(city != null, "Mission 3 is played on the city map")
	print("      city loaded in %d ms (navigation %d ms)" % [load_ms, city.bake_ms])
	var player: Player = main.player
	player.controls_enabled = false
	player.health = 1.0e9   # nobody gets to end the test early
	main._enemy_drone_timer = 1.0e9

	# Buildings.
	var blocks := city.find_children("*", "CityBuilding", true, false)
	var tallest := 0
	var stairs_ok := true
	for b: CityBuilding in blocks:
		tallest = maxi(tallest, b.floors)
		stairs_ok = stairs_ok and not b.stair_xs().is_empty()
	_check(blocks.size() >= 60, "a big city: %d enterable buildings" % blocks.size())
	_check(tallest >= 10 and city.building("Tower").floors >= 10, "the tallest are %d storeys, the tower among them" % tallest)
	_check(stairs_ok, "every building has a stairwell")
	var b14 := city.building("Block14")
	var partitions := b14.get_children().filter(func(n: Node) -> bool: return n.is_in_group(Destruction.GROUP))
	_check(partitions.size() >= 10, "Block 14 has %d breakable inside walls" % partitions.size())
	_check(TacticalMap.area == city.map_area, "the map covers the whole city")

	# Navigation: every floor and roof is reachable from the start.
	var map := main.get_world_3d().navigation_map
	var waited := 0
	while NavigationServer3D.map_get_iteration_id(map) < 2 and waited < 600:
		await physics_frame
		waited += 1
	var start := city.player_spawn().origin
	_check(_reaches(map, start, b14.room_points(4)[3]), "the navigation mesh climbs the stairs of Block 14 to the top floor")
	_check(_reaches(map, start, b14.roof_points()[0]), "and up onto its roof")
	var tower := city.building("Tower")
	_check(_reaches(map, start, tower.roof_points()[0]), "and to the roof of the ten-storey tower")
	_check(_reaches(map, start, city.building("TownHall").window_points(2)[2]), "and to the town hall's second floor")
	var rooms := 0
	var reached := 0
	for b: CityBuilding in [b14, tower, city.building("TownHall")]:
		for k in b.floors:
			for p in b.room_points(k):
				rooms += 1
				if _reaches(map, start, p):
					reached += 1
				else:
					print("      unreachable: %s floor %d at %s (local %s)" % [b.name, k, p, b.to_local(p)])
	_check(reached == rooms, "every room on every floor of the mission buildings can be reached (%d/%d)" % [reached, rooms])

	# Spawns.
	var enemies := get_nodes_in_group("enemy")
	var roles := {}
	var upstairs := 0
	var on_mesh := 0
	for e: Enemy in enemies:
		roles[e.role] = true
		if e.global_position.y > 5.0:
			upstairs += 1
		if NavigationServer3D.map_get_closest_point(map, e.global_position).distance_to(e.global_position) < 1.0:
			on_mesh += 1
		else:
			print("      off the mesh: %s %s at %s" % [e.get_meta("tag", ""), Enemy.Role.keys()[e.role], e.global_position])
	_check(enemies.size() >= 25, "%d enemies hold the city" % enemies.size())
	_check(roles.has(Enemy.Role.MACHINE_GUNNER) and roles.has(Enemy.Role.SNIPER), "machine gunners and snipers among them")
	_check(upstairs >= 8, "%d of them upstairs or on roofs" % upstairs)
	_check(on_mesh == enemies.size(), "every enemy stands on the navigation mesh (%d/%d)" % [on_mesh, enemies.size()])
	_check(main.tagged_alive("block14") >= 5 and main.tagged_alive("tower") >= 4 and main.tagged_alive("square") >= 6, "Block 14, the tower and the square are garrisoned")
	_check(main.ifv != null and not main.ifv.dead, "an IFV stands on the square")
	_check(get_nodes_in_group("civilian").size() >= 8 or main.find_children("*", "Civilian", true, false).size() >= 8, "civilians in the yards and at the aid post")
	_check(main.find_children("*", "AmmoCrate", true, false).size() >= 4, "ammo crates along the way")
	_check(main.squad.size() == 3, "your squad comes with you")

	# An enemy runs up the stairs.
	var climber := main.spawn_enemy(b14.entrance_points()[0], Enemy.Role.RIFLEMAN)
	await _frames(2)
	var goal := b14.room_points(2)[2]
	climber.state = Enemy.State.COVER
	climber._cover_point = goal
	climber._cover_wait = 100.0
	climber._cover_cooldown = 100.0
	climber._scan_timer = 100.0   # eyes on the stairs, not on you
	var top_y := climber.global_position.y
	for i in 60 * 20:
		await physics_frame
		climber._scan_timer = 100.0
		top_y = maxf(top_y, climber.global_position.y)
		if climber.global_position.distance_to(goal) < 1.5:
			break
	_check(top_y > 5.5, "an enemy runs up two flights of stairs to the second floor (%.1f m up)" % top_y)
	climber.damage(1000.0)

	# A squad mate follows you upstairs.
	var mate: Friendly = main.squad[0]
	mate.global_position = b14.entrance_points()[0] + Vector3(1, 0, 0)
	player.global_position = b14.room_points(2)[0]
	var mate_y := mate.global_position.y
	for i in 60 * 20:
		await physics_frame
		mate_y = maxf(mate_y, mate.global_position.y)
		if mate_y > 5.5:
			break
	_check(mate_y > 5.5, "a squad mate follows you up the stairs (%.1f m up)" % mate_y)

	# Blow a hole through an inside wall: only the tile round it is rebaked.
	var wall := partitions[0] as StaticBody3D
	Destruction.shatter(wall, wall.global_position + Vector3(0.5, 1, 0))
	waited = 0
	while city.is_baking() and waited < 60 * 30:
		await physics_frame
		waited += 1
	_check(not city.is_baking() and not is_instance_valid(wall), "the wall is gone and the navigation is back")
	_check(city.last_rebake_tiles >= 1 and city.last_rebake_tiles <= 4, "only the navigation round the breach was rebaked (%d of %d tiles)" % [city.last_rebake_tiles, city._tiles.size()])

	# Objectives, in order.
	var mission := main.mission
	_check(mission.id == 2 and mission.current() == Mission.Goal.CITY_REACH, "Mission 3 starts with 'push to the crossroads'")
	player.global_position = Main.CITY_CROSSROADS + Vector3(0, 0.5, 0)
	await _frames(12)
	_check(mission.current() == Mission.Goal.CITY_CLEAR_BLOCK, "reach the crossroads: now clear Block 14")
	for e in get_nodes_in_group("tag_block14"):
		(e as Enemy).damage(1000.0)
	await _frames(12)
	_check(mission.current() == Mission.Goal.CITY_TAKE_TOWER, "Block 14 cleared: now take the tower")
	player.global_position = tower.roof_points()[1] + Vector3.UP * 0.5
	await _frames(10)
	_check(mission.current() == Mission.Goal.CITY_DESTROY_IFV, "on the tower roof: now the IFV")
	main.ifv.damage(5000.0, player)
	await _frames(12)
	_check(mission.current() == Mission.Goal.CITY_CLEAR_SQUARE, "IFV knocked out: now the square")
	for e in get_nodes_in_group("tag_square"):
		(e as Enemy).damage(1000.0)
	await _frames(12)
	_check(mission.done and main.hud.is_end_screen_open(), "square cleared: mission complete")
	if not mission.done:
		print("      round over: %s, civilians harmed %d, square left %d" % [main._round_over, main.civilians_harmed, main.tagged_alive("square")])
	var stats: String = main.stats_text()
	_check("Tower Block" in stats and "Armour 1/1" in stats, "the results name Tower Block")
	print("      results: " + stats.replace("\n", " | "))

	paused = false
	Mission.selected = 0
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
