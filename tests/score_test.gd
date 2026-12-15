extends SceneTree
## Headless test for scoring, best scores and unlocks, the kit loadout and the
## mission lobby.
## Run: godot --headless --path . -s tests/score_test.gd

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
	ScoreBoard.path = "user://test_scores.cfg"
	ScoreBoard.clear()
	Loadout.path = "user://test_loadout.cfg"
	Loadout.reset()
	Loadout.save()
	GameSettings.ensure_loaded()
	var saved_difficulty := GameSettings.difficulty

	# --- Score arithmetic ---
	var s := Score.new()
	var popups: Array[String] = []
	s.changed.connect(func(_t: int, p: String) -> void: popups.append(p))
	s.add_kill()
	s.add_kill(true)
	s.add_kill(true, true)
	_check(s.running_total() == 100 + 150 + 200, "kills: 100, headshot +50, specialist +50 (%d)" % s.running_total())
	_check(popups.size() == 3 and "Headshot" in popups[1], "every kill pops up its points")
	s.add_squad_kill()
	s.add_armour()
	s.add_objective()
	_check(s.running_total() == 450 + 25 + 500 + 250, "squad kill 25, armour 500, objective 250")
	s.completed = true
	s.shots = 20
	s.hits = 10
	s.civilians_total = 10
	s.civilians_harmed = 1
	s.squad_total = 2
	s.squad_alive = 1
	s.par_time = 600.0
	s.elapsed = 500.0
	s.checkpoints_used = 1
	var expected := 1225 + 1000 + 250 + 9 * 50 + 200 + 200 - 300
	_check(s.subtotal() == expected, "end bonuses: complete 1000, accuracy 250 at 50%%, civilians, squad, time, checkpoint (%d = %d)" % [s.subtotal(), expected])
	s.difficulty = 2
	_check(s.total() == roundi(expected * 1.5), "Veteran multiplies the total by 1.5")
	s.difficulty = 0
	_check(s.total() == roundi(expected * 0.75), "Recruit by 0.75")
	s.shots = 2
	s.hits = 2
	_check(s.accuracy_bonus() == 0, "no accuracy bonus for fewer than 5 shots")
	s.completed = false
	_check(s.time_bonus() == 0 and s.rank() == "D", "a failed mission gets no time bonus and ranks D")
	_check(not "Mission complete" in str(s.breakdown()), "and no completion bonus")

	var perfect := Score.new()
	perfect.enemies_total = 7
	perfect.armour_total = 2
	perfect.objectives_total = 4
	perfect.civilians_total = 10
	perfect.squad_total = 2
	perfect.par_time = 600.0
	perfect.completed = true
	for i in 7:
		perfect.add_kill(i % 2 == 0)
	perfect.add_armour()
	perfect.add_armour()
	for i in 4:
		perfect.add_objective()
	perfect.shots = 40
	perfect.hits = 30
	perfect.civilians_total = 10
	perfect.squad_alive = 2
	perfect.elapsed = 300.0
	_check(perfect.rank() == "S", "a clean, quick, accurate run ranks S (%d of %d)" % [perfect.subtotal(), perfect.potential()])
	var sloppy := Score.from_dict(perfect.to_dict())
	_check(sloppy.total() == perfect.total(), "a score survives to_dict / from_dict (for saves and co-op)")
	sloppy.kills = 2
	sloppy.headshots = 0
	sloppy.armour = 0
	sloppy.squad_alive = 0
	sloppy.checkpoints_used = 2
	_check(sloppy.rank() in ["C", "D"], "a scrappy run ranks lower (%s)" % sloppy.rank())
	_check("SCORE" in perfect.summary_text(true) and "NEW BEST" in perfect.summary_text(true) and "Rank S" in perfect.summary_text(), "summary text shows score, rank and new best")

	_check(Score.credit_for(null) == Score.Credit.NONE, "nobody gets points for a mortar kill")

	# --- Catalog and score board ---
	_check(MissionCatalog.count() >= 2 and MissionCatalog.id_of(0) == "m01_tree_line", "catalog lists the missions with stable ids")
	_check(MissionCatalog.index_of("m02_hold_the_line") == 1 and float(MissionCatalog.mission(1)["par_time"]) > 0.0, "and finds them by id, with a par time")
	_check(ScoreBoard.is_unlocked(0) and not ScoreBoard.is_unlocked(1), "only the first mission is open at the start")
	var failed := Score.new()
	_check(not ScoreBoard.record("m01_tree_line", failed) and ScoreBoard.best("m01_tree_line").is_empty(), "a failed run isn't recorded")
	_check(ScoreBoard.record("m01_tree_line", sloppy), "first completed run is a new best")
	_check(ScoreBoard.is_unlocked(1), "and it unlocks the next mission")
	_check(not ScoreBoard.record("m01_tree_line", sloppy), "the same score again isn't a new best")
	_check(ScoreBoard.record("m01_tree_line", perfect) and ScoreBoard.best_score("m01_tree_line") == perfect.total(), "a better one replaces it")
	_check(ScoreBoard.last_place == 0, "the new best goes to the top of the scoreboard")
	var board := ScoreBoard.top_runs("m01_tree_line")
	_check(board.size() == 3 and int(board[0]["score"]) == perfect.total() and int(board[2]["score"]) == sloppy.total(), "the scoreboard keeps every completed run, best first (%d)" % board.size())
	_check(board[0].has("kills") and board[0].has("accuracy") and board[0].has("date") and board[0].has("callsign"), "each run keeps kills, accuracy, date and soldier")
	ScoreBoard.record("m01_tree_line", failed)
	_check(ScoreBoard.last_place == -1 and ScoreBoard.top_runs("m01_tree_line").size() == 3, "a failed run stays off the board")
	_check(ScoreBoard.plays("m01_tree_line") == 3 and ScoreBoard.attempts("m01_tree_line") == 5, "but counts as an attempt (3 completed of 5)")
	ScoreBoard._cfg = null   # read it back from disk
	_check(ScoreBoard.best("m01_tree_line").get("rank", "") == "S", "best scores survive a reload")
	_check(ScoreBoard.top_runs("m01_tree_line").size() == 3, "and so does the scoreboard")
	for i in ScoreBoard.MAX_RUNS:
		ScoreBoard.record("m01_tree_line", sloppy)
	_check(ScoreBoard.top_runs("m01_tree_line").size() == ScoreBoard.MAX_RUNS and ScoreBoard.last_place == -1, "the board keeps the top %d; a tie at the bottom falls off" % ScoreBoard.MAX_RUNS)
	ScoreBoard.record("m01_tree_line", perfect)
	_check(ScoreBoard.last_place == 1 and int(ScoreBoard.top_runs("m01_tree_line")[1]["score"]) == perfect.total(), "an equal best goes below the older one")
	var panel := ScoreBoardPanel.new()
	root.add_child(panel)
	panel.open(0, 1)
	var rows := panel.board_rows(0)
	_check(panel.visible and rows.size() == ScoreBoard.MAX_RUNS and rows[0][0] == "1" and rows[0][1] == str(perfect.total()) and rows[0][2] == "S", "the scoreboard panel lists the runs with score and rank")
	var cells := panel._grid.get_children().map(func(c: Node) -> String: return (c as Label).text)
	_check("> 2" in cells and not "> 1" in cells, "and marks the run you just played")
	_check("Campaign: 1 of" in panel._totals.text, "with campaign totals on top (%s)" % panel._totals.text)
	panel.select_mission(1)
	_check(panel._empty.visible and panel._grid.get_child_count() == 0, "a mission with no runs says so")
	panel.close()
	_check(not panel.visible, "Back closes it")
	panel.free()
	var old := ConfigFile.new()
	old.set_value("m02_hold_the_line", "best", 1234)
	old.set_value("m02_hold_the_line", "rank", "B")
	old.save(ScoreBoard.path)
	ScoreBoard._cfg = null
	_check(ScoreBoard.top_runs("m02_hold_the_line").size() == 1 and int(ScoreBoard.top_runs("m02_hold_the_line")[0]["score"]) == 1234, "a save from before the scoreboard shows its best run on the board")
	ScoreBoard.clear()
	ScoreBoard.set_unlock_all(true)
	_check(ScoreBoard.is_unlocked(1), "Unlock all opens every mission")
	ScoreBoard.clear()

	# --- Loadout ---
	_check(Loadout.cost() == Loadout.budget() and Loadout.points_left() == 0, "the standard kit uses the whole budget")
	_check(not Loadout.set_count("grenades", 5), "you can't go over budget")
	_check(Loadout.set_count("fpv_drones", 1) and Loadout.points_left() == 4, "leaving two drones behind frees 4 points")
	_check(Loadout.set_count("grenades", 8), "which buys four more grenades")
	_check(not Loadout.set_count("grenades", 9), "but not past the maximum")
	_check(Loadout.set_count("sniper", 0) and Loadout.set_count("rockets", 4) and Loadout.points_left() == 1, "drop the sniper rifle for another rocket")
	Loadout.save()
	Loadout._loaded = false
	Loadout.ensure_loaded()
	_check(Loadout.get_count("grenades") == 8 and Loadout.get_count("sniper") == 0, "the kit is saved")

	# --- Lobby ---
	var lobby: Lobby = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(lobby)
	await _frames(3)
	var labels := lobby.find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
	_check(labels.filter(func(t: String) -> bool: return MissionCatalog.mission(0)["name"] in t).size() == 1, "the lobby lists Mission 1")
	_check(labels.filter(func(t: String) -> bool: return MissionCatalog.mission(1)["name"] in t and "locked" in t).size() == 1, "and Mission 2, locked")
	lobby.select_mission(1)
	_check(lobby._deploy.disabled, "you can't deploy into a locked mission")
	lobby.select_mission(0)
	_check(not lobby._deploy.disabled and "Best score: none" in lobby._best.text, "Mission 1 is open, no best score yet")
	lobby._scoreboard_button.pressed.emit()
	_check(lobby.is_scoreboard_open() and lobby._scoreboard.selected == 0, "Scoreboard in the lobby opens the board on the selected mission")
	lobby._scoreboard.close()
	_check(not lobby.is_scoreboard_open(), "and Back closes it")
	_check("Kit points left: 1" in lobby._points.text, "the kit column shows the points left")
	_check(not lobby.change_item("bomber_drones", 1), "the lobby refuses kit over budget")
	_check(lobby.change_item("grenades", -1) and Loadout.get_count("grenades") == 7, "- takes one off")
	lobby._squad.select(1)
	lobby._squad.item_selected.emit(1)
	_check(Main.squad_size == 2 and "Wolf Three" in lobby._squad_names.text and "Doc" in lobby._squad_names.text and not "Wolf Four" in lobby._squad_names.text, "pick the smallest squad: a rifleman and a medic")
	lobby._squad.select(7)
	lobby._squad.item_selected.emit(7)
	_check(Main.squad_size == 8 and "Wolf Eight" in lobby._squad_names.text and lobby._squad.item_count == 8, "pick a full squad of 8")
	lobby._squad.select(1)
	lobby._squad.item_selected.emit(1)
	lobby._difficulty.select(2)
	lobby._difficulty.item_selected.emit(2)
	_check(GameSettings.difficulty == 2, "set the difficulty")
	lobby.queue_free()
	await _frames(2)

	# Missions listed in the campaign but not built yet.
	_check(MissionCatalog.is_available(0) and not MissionCatalog.is_available(99), "built missions are available")
	var fake := GDScript.new()
	fake.source_code = "extends RefCounted\nstatic func available(i: int) -> bool:\n\treturn i == 0\n"
	fake.reload()
	MissionCatalog.missions()
	var real_campaign: Script = MissionCatalog._campaign
	MissionCatalog._campaign = fake
	ScoreBoard.set_unlock_all(true)
	var lobby3: Lobby = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(lobby3)
	await _frames(3)
	lobby3.select_mission(1)
	_check(lobby3._deploy.disabled and "Coming soon" in lobby3._briefing.text and "coming soon" in lobby3._mission_buttons[1].text, "an unbuilt mission shows as coming soon, even unlocked")
	lobby3.queue_free()
	await _frames(2)
	MissionCatalog._campaign = real_campaign
	ScoreBoard.set_unlock_all(false)

	# --- In a mission ---
	Mission.selected = 0
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(60)
	var player := main.player
	_check(player.grenades == 7 and player.launcher.rockets == 4 and main.drones_left == 1 and main.bombers_left == 1, "the mission starts with the lobby's kit")
	_check(main.squad.size() == 2, "and the squad of two picked in the lobby")
	player.select(Player.Slot.SNIPER)
	_check(player.slot == Player.Slot.RIFLE, "no sniper rifle when you left it behind")
	_check(main.score.difficulty == 2 and main.score.par_time > 0.0, "the score knows the difficulty and par time")

	var enemies := get_nodes_in_group("enemy").map(func(e: Node) -> Enemy: return e as Enemy)
	var rifleman: Enemy = enemies.filter(func(e: Enemy) -> bool: return e.role == Enemy.Role.RIFLEMAN)[0]
	_check(rifleman.is_head_hit(rifleman.global_position + Vector3.UP * 1.7) and not rifleman.is_head_hit(rifleman.global_position + Vector3.UP * 1.0), "a hit at 1.7 m is a headshot, at 1 m it isn't")
	rifleman.last_hit_head = true
	rifleman.damage(1000.0, player)
	_check(main.score.headshots == 1 and main.score.kills == 1, "your headshot kill scores")
	_check("SCORE %d" % main.score.running_total() == main.score_hud.total_text(), "the HUD shows the running score")
	var specialist: Enemy = enemies.filter(func(e: Enemy) -> bool: return e.role != Enemy.Role.RIFLEMAN)[0]
	var g := Grenade.new()
	g.thrower = player
	specialist.damage(1000.0, g)
	g.free()
	_check(main.score.kills == 2 and main.score.specialists == 1, "a grenade you threw is your kill, and specialists are worth more")
	var mate := main.squad[0]
	var third: Enemy = get_nodes_in_group("enemy")[0]
	third.damage(1000.0, mate)
	_check(main.score.squad_kills == 1 and main.score.kills == 2, "your squad mate's kill counts as a squad kill")
	for e in get_nodes_in_group("enemy"):
		(e as Enemy).damage(1000.0)
	_check(main.score.kills == 2 and main.kills == 7, "kills by nobody (mortars, etc.) score nothing")

	var truck: SupplyTruck = main.truck
	player.global_position = Vector3(0, 0.1, -42)
	await _frames(5)
	main.launch_drone()
	main.drone.global_position = truck.global_position + Vector3(0, 3.5, 0)
	await _frames(2)
	main.drone.detonate()
	await _frames(5)
	_check(main.score.objectives >= 2, "objectives score as they're reached (%d)" % main.score.objectives)
	player.global_position = Vector3(0, 0.1, 0)
	await _frames(5)
	_check(main.mission.done and main.score.objectives == 4 and main.score.completed, "completing the mission scores all four objectives")
	var end_text: String = main.hud._end_stats.text
	_check("SCORE" in end_text and "Rank" in end_text and "NEW BEST" in end_text, "the results screen shows the score, rank and a new best")
	print("      " + end_text.replace("\n", " | "))
	_check("Scoreboard: #1" in end_text and main.board_place == 0, "and where the run landed on the scoreboard")
	var board_button: Button = main.hud._end_buttons.get_child(3)
	_check(board_button.text == "Scoreboard" and board_button.visible, "the results screen has a Scoreboard button")
	board_button.pressed.emit()
	await process_frame
	_check(main.hud.is_scoreboard_open() and main.hud._scoreboard.selected == 0, "which opens the board on this mission, over the results")
	var marked := main.hud._scoreboard._grid.get_children().map(func(c: Node) -> String: return (c as Label).text)
	_check("> 1" in marked, "with the run you just played marked")
	main.hud._scoreboard.close()
	_check(ScoreBoard.best_score("m01_tree_line") == main.score.total() and ScoreBoard.is_unlocked(1), "the best score is saved and Mission 2 opens")
	var final_total := main.score.total()
	paused = false
	main.queue_free()
	await _frames(3)

	var lobby2: Lobby = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(lobby2)
	await _frames(3)
	_check(lobby2.selected == 1, "back in the lobby, the next mission is picked")
	lobby2.select_mission(0)
	_check(("Best score: %d" % final_total) in lobby2._best.text, "and Mission 1 shows its best score")
	_check(("Top runs: 1. %d" % final_total) in lobby2._best.text, "and its top runs")
	lobby2.queue_free()

	GameSettings.difficulty = saved_difficulty
	GameSettings.save_settings()
	Main.squad_size = 2
	ScoreBoard.clear()
	Loadout.reset()
	Loadout.save()
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await _frames(5)
	quit(1 if _failures > 0 else 0)
