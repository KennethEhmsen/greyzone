extends SceneTree
## The joining side of tests/coop_test.gd (started by it; not run on its own).
## Writes its results to user://coop_client_result.txt for the host test.

const PORT := 24599
const RESULT := "user://coop_client_result.txt"

var _lines := PackedStringArray()
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_lines.append(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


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
	ScoreBoard.path = "user://test_scores_coop_client.cfg"
	ScoreBoard.clear()
	Loadout.path = "user://test_loadout_coop_client.cfg"
	Loadout.reset()

	var lobby: CoopLobby = load(CoopLobby.SCENE).instantiate()
	root.add_child(lobby)
	current_scene = lobby
	await _frames(2)
	lobby._name_edit.text = "Rook"
	lobby._address_edit.text = "127.0.0.1"
	lobby._port_edit.text = str(PORT)
	var joined := lobby.join_game() == OK and await _until(func() -> bool: return Coop.active, 20.0)
	_check(joined and Coop.player_name(1) == "Anvil", "join the host's game and see their name")
	# Give the host a moment to check it can't start before we're ready
	# (pressing Ready straight away raced that check on slow CI runners).
	await _frames(120)
	lobby.toggle_ready()

	var in_game := await _until(func() -> bool: return current_scene is Main and (current_scene as Main).coop != null and (current_scene as Main).coop.remotes.has(1), 40.0)
	_check(in_game, "the host starts the mission and Rook sees the host's soldier")
	if not in_game:
		_write()
		return
	var main := current_scene as Main
	var coop := main.coop
	_check(Coop.is_client() and main.squad.is_empty(), "joined player, no AI squad")
	var enemies: Array = coop.net_nodes.filter(func(n: Node) -> bool: return n is Enemy)
	_check(enemies.size() == 7 and enemies.all(func(e: Enemy) -> bool: return e.puppet), "the same 7 enemies, run by the host")
	_check(main.player.global_position.distance_to(Main.PLAYER_SPAWN + Coop.SPAWN_OFFSETS[1]) < 1.0, "Rook spawns beside the host")
	await _frames(30)

	var target: Enemy = enemies[0]
	target.last_hit_head = true
	target.damage(1000.0, main.player)
	_check(target.state != Enemy.State.DEAD, "a hit isn't applied here first: it goes to the host")
	var died := await _until(func() -> bool: return target.state == Enemy.State.DEAD, 20.0)
	_check(died, "the host says the enemy is dead")
	var credited := await _until(func() -> bool: return main.score.kills == 1, 10.0)
	_check(credited and main.score.headshots == 1, "and Rook gets the headshot kill")

	var hurt := await _until(func() -> bool: return main.player.health < main.player.max_health, 20.0)
	_check(hurt, "an enemy in the host's game hits Rook here (%.0f health)" % main.player.health)
	var host_kill := await _until(func() -> bool: return main.kills >= 2, 20.0)
	_check(host_kill and main.score.kills == 1, "the host's kill shows here but scores for the host")

	var drone_seen := await _until(func() -> bool:
		return coop.net_nodes.any(func(n: Variant) -> bool: return is_instance_valid(n) and n is EnemyDrone and (n as EnemyDrone).puppet), 25.0)
	_check(drone_seen, "the host's enemy drone shows up here")
	var drone_gone := await _until(func() -> bool:
		return not coop.net_nodes.any(func(n: Variant) -> bool: return is_instance_valid(n) and n is EnemyDrone), 25.0)
	_check(drone_gone, "and is gone when the host shoots it down")
	var civs := get_nodes_in_group("civilian")
	_check(not civs.is_empty() and civs.all(func(c: Node) -> bool: return (c as Civilian).puppet), "the villagers here follow the host's (%d)" % civs.size())

	var over := await _until(func() -> bool: return main.mission.done and main.hud.is_end_screen_open(), 30.0)
	_check(over and main.score.objectives == 4, "the host finishes the objectives and the mission ends here too")
	var team := await _until(func() -> bool: return coop.team_scores.size() == 2, 20.0)
	_check(team and "Anvil" in coop.team_text(), "Rook's results show the team: " + coop.team_text())
	_check(ScoreBoard.best_score(MissionCatalog.id_of(0)) == main.score.total(), "Rook's own best score is saved")
	await _frames(20)
	_write()


func _write() -> void:
	_lines.append("CLIENT OK" if _failures == 0 else "CLIENT FAILED %d" % _failures)
	var f := FileAccess.open(RESULT, FileAccess.WRITE)
	f.store_string("\n".join(_lines))
	f.close()
	paused = false
	Coop.leave(self)
	await _frames(3)
	quit(0)
