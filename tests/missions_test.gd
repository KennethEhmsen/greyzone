extends SceneTree
## Headless test for the campaign list and the scripted missions 3 to 6.
## Run: godot --headless --path . -s tests/missions_test.gd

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


func _new_main(index: int) -> Main:
	Mission.selected = index
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	main.player.controls_enabled = false
	Main.squad_enabled = true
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

	# The campaign list.
	_check(Campaign.count() == 25, "the campaign has 25 missions")
	var ids := {}
	var numbered := true
	for i in Campaign.count():
		var m: Dictionary = Campaign.MISSIONS[i]
		ids[m["id"]] = true
		numbered = numbered and m["number"] == i + 1
		for key in ["id", "number", "name", "act", "map", "briefing", "time", "par_time", "enemies", "coop"]:
			if not m.has(key):
				_check(false, "%s has %s" % [m.get("id", i), key])
		if not (m.has("builtin") or m.has("script")):
			_check(false, "%s says what runs it" % m["id"])
	_check(ids.size() == 25 and numbered, "ids are unique and missions are numbered 1 to 25 in order")
	_check(Campaign.index_of("m01_tree_line") == 0 and Campaign.index_of("m02_hold_the_line") == 1, "missions 1 and 2 keep their ids")
	_check(Campaign.builtin(0) == 0 and Campaign.builtin(1) == 1 and Campaign.builtin(2) == -1, "missions 1 and 2 are hand-coded, 3 is scripted")
	var playable := range(Campaign.count()).filter(func(i: int) -> bool: return Campaign.available(i))
	_check(range(6).all(func(i: int) -> bool: return i in playable), "missions 1 to 6 are playable")
	print("      playable now: %s" % ", ".join(playable.map(func(i: int) -> String: return str(i + 1))))
	_check(Mission.new(1).title() == "Mission 2: Hold the Line", "Mission.new(1) is still Hold the Line")

	# --- Mission 3: Night Eyes ---
	var main := await _new_main(2)
	var d: MissionScript = main.director
	_check(d != null and main.mission.is_scripted() and main.mission.title() == "Mission 3: Night Eyes", "Mission 3 runs its own script")
	_check(main.weather.night and Weather.sight_scale <= 0.5, "it's night, and the enemy sees half as far")
	_check(main.enemies_total == 11 and not d.enemy_drones, "11 enemies, no enemy drones")
	_check(main.hud._objective.text.contains("0/4"), "objective: mark four positions")
	# Look at the nest through binoculars.
	var player := main.player
	player.global_position = d.ground(d.TARGETS[0][1] + Vector3(0, 0, 12)) + Vector3.UP * 0.1
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	player.camera.look_at(d.TARGETS[0][1])
	var cam := main.get_viewport().get_camera_3d()
	_check(d._in_view(cam, d.TARGETS[0][1]), "the MG nest is in view through the binoculars")
	for i in 25:
		player.optic = Player.Optic.BINOCULARS   # as if B were held
		d._update_marking(0.1)
	player.optic = Player.Optic.NONE
	_check(d.marked[0], "holding binoculars on the MG nest for 2 s marks it")
	for i in 4:
		d.mark(i)
	await _frames(3)
	_check(main.mission.index == 1 and d._strike_timer > 0.0, "all four marked: artillery is on its way, head home")
	d.tick(31.0)
	await _frames(5)
	_check(get_nodes_in_group("mortar_barrage").size() > 0 or d._strike_timer <= 0.0, "the fire mission lands on the marked positions")
	player.global_position = d.ground(Vector3(0, 0, 0.5)) + Vector3.UP * 0.1
	await _frames(5)
	_check(main.mission.done and main.hud.is_end_screen_open(), "back in the trench: mission complete")
	await _done(main)

	# --- Mission 4: Casevac ---
	main = await _new_main(3)
	d = main.director
	main.player.max_health = 1e6  # the garrison is close on the street map
	main.player.health = 1e6
	_check(main.weather.kind == Weather.Kind.OVERCAST, "Mission 4 is overcast")
	_check(d.medics.size() == 2 and d.medics.all(func(m: Civilian) -> bool: return m.follow == main.player), "the two aid-post medics follow you")
	_check(d.wounded.size() == 2 and d.wounded.all(func(f: Friendly) -> bool: return f.is_down() and f.needs_medic), "two wounded wait for a medic")
	main.player.bandages = 3
	main.player.global_position = d.wounded[0].global_position + Vector3(1, 0, 0)
	_check(main.player.start_bandage() == false or main.player._patient == null, "your bandage can't help them")
	main.player.bandaging = 0.0
	await _frames(400)
	_check(d.wounded.all(func(f: Friendly) -> bool: return f.state == Friendly.State.DOWN), "they don't bleed out while waiting")
	for m in d.medics:
		m.global_position = d.casualty + Vector3(1, 0.1, 0)
	main.player.global_position = d.casualty + Vector3(0, 0.1, 3)
	await _frames(5)
	_check(main.mission.index == 1 and d.medics.all(func(m: Civilian) -> bool: return m.working), "at the casualties the medics get to work")
	var before: float = d.treat_left
	await _frames(60)
	_check(d.treat_left < before, "the treatment clock runs while they work")
	d.treat_left = 50.0
	d.tick(0.1)
	_check(d._wave_sent and main.enemies_total >= 13, "a counter-attack comes for the houses")
	d.treat_left = 0.0
	await _frames(3)
	_check(main.mission.index == 2 and d.wounded.all(func(f: Friendly) -> bool: return not f.is_down() and f.leader == main.player), "treated: the wounded get up and follow you")
	for e in get_nodes_in_group("enemy"):
		(e as Enemy).damage(1000.0)
	main.player.global_position = Vector3(0, 0.1, 0.5)
	for m in d.medics:
		m.global_position = Vector3(2, 0.1, 2)
	for f in d.wounded:
		f.global_position = Vector3(-2, 0.1, 2)
	await _frames(5)
	_check(main.mission.done, "everyone back in the trench: mission complete")
	await _done(main)
	main = await _new_main(3)
	d = main.director
	for m in d.medics:
		m.damage(1000.0, null)
	await _frames(2)
	_check(main._round_over and main.hud._end_title.text.contains("MEDICS"), "losing both medics fails Mission 4")
	await _done(main)

	# --- Mission 5: Counterbattery ---
	main = await _new_main(4)
	d = main.director
	_check(d.pits.size() == 3 and d.teams_left() == 3, "Mission 5 has three mortar teams")
	_check(main.enemies_total == 12 and main.weather.dusk == false, "12 enemies, at dawn")
	d._barrage_timer = 0.0
	d.tick(0.1)
	_check(d.barrages_fired == 1 and d.line < 100.0, "each barrage wears the line down")
	Effects.explode(main, d.pits[0].global_position + Vector3.UP * 0.5, 9.0, 160.0, main.player)
	await _frames(2)
	_check(d.pits[0].is_destroyed and d.teams_left() == 2, "a grenade in the pit knocks a team out")
	for e in d.alive("crew_1"):
		e.damage(1000.0, main.player)
	await _frames(2)
	_check(d.teams_left() == 1, "so does killing its crew")
	var line_before: float = d.line
	d._barrage_timer = 0.0
	d.tick(0.1)
	_check(line_before - d.line < 6.0, "with fewer teams firing, barrages do less")
	d.pits[2].damage(500.0)
	await _frames(3)
	_check(main.mission.index >= 1, "all three out: fall back")
	await _done(main)
	main = await _new_main(4)
	d = main.director
	d.line = 1.0
	d.fire_barrage()
	await _frames(2)
	_check(main._round_over and main.hud._end_title.text.contains("SHELLED"), "if the line is shelled flat, Mission 5 fails")
	await _done(main)

	# --- Mission 6: Breakout ---
	main = await _new_main(5)
	d = main.director
	var ifv: ArmouredVehicle = d.ifv
	main.player.max_health = 1e6  # stray fire must not end the round mid-test
	main.player.health = 1e6
	_check(ifv != null and ifv.friendly and ifv.is_in_group("friendly_vehicle"), "Mission 6 has our own IFV")
	ifv.damage(400.0, main.player)
	_check(not ifv.dead and ifv.health == 10000.0, "your rockets don't hurt it")
	var z0 := ifv.global_position.z
	main.player.global_position = d.ground(Vector3(4, 0, 0)) + Vector3(0, 0.3, 0)
	await _frames(120)
	_check(ifv.global_position.z < z0 - 2.0, "it drives north")
	main.player.global_position = d.ground(Vector3(4, 0, 60)) + Vector3(0, 0.3, 0)
	await _frames(3)
	var z1 := ifv.global_position.z
	await _frames(60)
	_check(ifv.hold and is_equal_approx(ifv.global_position.z, z1), "it waits when you fall behind")
	# Its gun on an enemy right in front of it.
	var e: Enemy = main.spawn_enemy(ifv.global_position + Vector3(0, 0.1, -15))
	var hp := e.health
	for i in 600:
		await physics_frame
		if e.health < hp:
			break
	_check(e.health < hp or e.state == Enemy.State.DEAD, "its machine gun shoots enemies it can see")
	ifv.global_position = d.route[0] - Vector3(0, 0.1, 0)
	main.player.global_position = d.route[0] + Vector3(0, 0.5, 4)
	await _frames(5)
	_check(main.mission.index == 1 and d.leg >= 1, "at the tree line: push into the village")
	d.hits = 0  # ignore a real RPG that may already have landed
	d.hit_ifv()
	_check(d.hits == 1 and not main._round_over, "one rocket hit: damaged")
	d.hit_ifv()
	d.hit_ifv()
	await _frames(2)
	_check(ifv.dead and main._round_over and main.hud._end_title.text.contains("IFV"), "three hits: the IFV burns and the mission fails")
	await _done(main)

	Mission.selected = 0
	GameSettings.weather = saved_weather
	Weather.sight_scale = 1.0
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
