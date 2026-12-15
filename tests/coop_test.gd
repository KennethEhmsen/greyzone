extends SceneTree
## Headless test for online co-op. This process hosts; it starts a second
## Godot process (tests/coop_client.gd) that joins over ENet on localhost.
## Checks the lobby, the mission start, team mates' soldiers, hits and kills
## passed between the two games, objectives, and the shared team score.
## Run: godot --headless --path . -s tests/coop_test.gd

const PORT := 24599
const RESULT := "user://coop_client_result.txt"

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


## Waits up to `seconds` for `cond` to hold.
func _until(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	ScoreBoard.path = "user://test_scores_coop_host.cfg"
	ScoreBoard.clear()
	ScoreBoard.set_unlock_all(true)
	Loadout.path = "user://test_loadout_coop_host.cfg"
	Loadout.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))

	var lobby: CoopLobby = load(CoopLobby.SCENE).instantiate()
	root.add_child(lobby)
	current_scene = lobby
	await _frames(2)
	lobby._name_edit.text = "Anvil"
	lobby._port_edit.text = str(PORT)
	_check(lobby.host_game() == OK and Coop.hosting and Coop.active, "host a game")

	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/coop_client.gd"])
	_check(pid > 0, "start the second game")
	var joined := await _until(func() -> bool: return Coop.players.size() == 2, 40.0)
	_check(joined, "a second player joins")
	var client_id := 0
	for id: int in Coop.players:
		if id != 1:
			client_id = id
	_check(Coop.player_name(client_id) == "Rook", "with their name")
	_check(not lobby.start_mission(), "the host can't start until they're ready")
	var ready := await _until(func() -> bool: return Coop.all_ready(), 20.0)
	_check(ready and not lobby._start.disabled, "they press Ready and Start opens")
	_check(lobby.start_mission(), "start the mission")

	var in_game := await _until(func() -> bool: return current_scene is Main and (current_scene as Main).coop != null and not (current_scene as Main).coop.remotes.is_empty(), 40.0)
	_check(in_game, "both are in the mission and the host sees the team mate")
	if not in_game:
		_finish(pid)
		return
	var main := current_scene as Main
	var coop := main.coop
	var mate: RemoteSoldier = coop.remotes[client_id]
	_check(mate.callsign == "Rook" and mate.is_in_group("remote_player"), "a soldier with Rook's name tag")
	await _frames(20)
	_check(mate.global_position.distance_to(Main.PLAYER_SPAWN + Coop.SPAWN_OFFSETS[1]) < 3.0, "standing where Rook spawned, beside the host (%.1f m)" % mate.global_position.distance_to(Main.PLAYER_SPAWN + Coop.SPAWN_OFFSETS[1]))
	_check(main.squad.is_empty(), "no AI squad mates in co-op: the players are the squad")

	# Rook shoots an enemy in their game; the host applies it and credits them.
	var by_mate := await _until(func() -> bool:
		for e in coop.net_nodes:
			if e is Enemy and (e as Enemy).state == Enemy.State.DEAD and (e as Enemy).killed_by is RemoteSoldier:
				return true
		return false, 30.0)
	_check(by_mate, "Rook's hit kills the enemy in the host's game")
	_check(main.score.kills == 0, "and the kill isn't the host's")

	# An enemy hits Rook: it's passed to their game.
	var shooter: Enemy = null
	for e in coop.net_nodes:
		if e is Enemy and (e as Enemy).state != Enemy.State.DEAD:
			shooter = e
			break
	mate.damage(30.0, shooter)
	# The host kills one.
	for e in coop.net_nodes:
		if e is Enemy and (e as Enemy).state != Enemy.State.DEAD and e != shooter:
			(e as Enemy).damage(1000.0, main.player)
			break
	_check(main.score.kills == 1, "the host's own kill scores for the host")
	await _frames(30)

	# Everyone is in the fight, not just the host.
	_check(main.players().size() == 2 and mate in main.players(), "the host's game counts both soldiers")
	var away := (mate.global_position - main.player.global_position)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	var drone := main.spawn_enemy_drone(mate.global_position + away * 25.0 + Vector3.UP * 15.0)
	drone.detect_range = 200.0
	_check(drone._find_target() == mate, "an enemy drone goes for the nearest soldier, the team mate")
	drone.detect_range = 0.0   # let it hover while Rook checks it's there
	_check(drone.has_meta("net_id"), "the drone is shared with the team mate")
	var vehicle := ArmouredVehicle.new()
	vehicle.position = mate.global_position + away * 30.0
	main.add_child(vehicle)
	await _frames(2)
	_check(vehicle._pick_target(vehicle.global_position + Vector3.UP * 2.2) == mate, "enemy armour picks the nearest soldier too")
	vehicle.queue_free()
	var saved := mate.global_position
	mate.global_position = Vector3(saved.x, saved.y, -40.0)
	_check(main._objective_met(Mission.Goal.REACH_TREE_LINE), "a team mate reaching the tree line meets the objective")
	_check(not main._objective_met(Mission.Goal.RETURN_TO_TRENCH), "falling back needs everyone back in the trench")
	mate.global_position = saved
	var civs := get_nodes_in_group("civilian")
	_check(not civs.is_empty() and civs.all(func(c: Node) -> bool: return c.has_meta("net_id")), "the villagers are shared too (%d)" % civs.size())
	await create_timer(3.0).timeout
	drone.damage(10.0, main.player)
	await _frames(30)

	# Finish the mission.
	while not main.mission.done:
		main.mission.advance()
		await _frames(10)
	_check(main.hud.is_end_screen_open(), "mission complete on the host")
	var both := await _until(func() -> bool: return coop.team_scores.size() == 2, 20.0)
	_check(both and "Rook" in coop.team_text() and "Anvil" in coop.team_text(), "the results show the team's scores: " + coop.team_text())
	var team_board := main.hud.end_board()
	_check(team_board != null and "TEAM" in team_board.value("Team"), "on the results screen's scoreboard")

	_finish(pid)


func _finish(pid: int) -> void:
	var done := await _until(func() -> bool: return FileAccess.file_exists(RESULT), 40.0)
	var text := FileAccess.get_file_as_string(RESULT) if done else ""
	for line in text.split("\n"):
		if line.strip_edges() != "":
			print("  client: " + line)
	_check(done and "CLIENT OK" in text, "the joined player's checks pass")
	if OS.is_process_running(pid):
		OS.kill(pid)
	paused = false
	Coop.leave(self)
	ScoreBoard.clear()
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await _frames(5)
	quit(1 if _failures > 0 else 0)
