extends SceneTree
## Headless test for enemy grenades, the grenade warning, difficulty and leaning.
## Run: godot --headless --path . -s tests/tactics_test.gd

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
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	var player: Player = main.player
	for e in get_nodes_in_group("enemy"):
		(e as Node).set_physics_process(false)

	# Difficulty.
	GameSettings.difficulty = 0
	var easy := [GameSettings.enemy_damage_scale(), GameSettings.enemy_accuracy_scale(), GameSettings.enemy_grenade_interval()]
	GameSettings.difficulty = 2
	var hard := [GameSettings.enemy_damage_scale(), GameSettings.enemy_accuracy_scale(), GameSettings.enemy_grenade_interval()]
	_check(easy[0] < 1.0 and hard[0] > 1.0 and easy[1] < hard[1], "Easy enemies hit softer and miss more than Hard ones")
	_check(easy[2] == 0.0 and hard[2] > 0.0, "and only Normal / Hard enemies throw grenades")
	GameSettings.difficulty = 1

	# An enemy grenade when you duck out of sight.
	var enemy: Enemy = get_nodes_in_group("enemy")[0]
	var spot := player.global_position
	enemy.global_position = spot + Vector3(0, 0.5, -18)
	await _frames(3)
	enemy._target = player
	enemy._last_seen = spot
	enemy._grenade_timer = 0.0
	Enemy._squad_grenade_wait = 0.0
	var g := enemy._try_grenade()
	_check(g != null and g.thrower == enemy, "a rifleman 18 m away throws a grenade where he last saw you")
	_check(enemy._try_grenade() == null, "and doesn't throw another straight away")
	var hp := player.health
	player.global_position = spot + Vector3(30, 0, 30)   # run!
	await _frames(70)
	var landed := Vector2(g.global_position.x - spot.x, g.global_position.z - spot.z).length() if is_instance_valid(g) else -1.0
	_check(landed >= 0.0 and landed < 7.0, "it lands near that spot (%.1f m off)" % landed)
	_check(not main.hud.combat.grenade_warning_visible(), "no warning while you're well away")
	player.global_position = g.global_position + Vector3(4, 0.5, 0)
	await process_frame
	await process_frame
	_check(main.hud.combat.grenade_warning_visible(), "a grenade icon warns you when it's close")
	player.global_position = spot + Vector3(30, 0, 30)
	await _frames(int(60 * 2.5))
	_check(not is_instance_valid(g) and player.health == hp, "it goes off; you got clear, so no damage")
	enemy._grenade_timer = 0.0
	Enemy._squad_grenade_wait = 0.0
	GameSettings.difficulty = 0
	_check(enemy._try_grenade() == null, "on Easy they don't throw at all")
	GameSettings.difficulty = 1
	enemy._last_seen = enemy.global_position + Vector3(0, 0, 3)
	_check(enemy._try_grenade() == null, "nor when you're too close to them")

	# Lean.
	player.global_position = spot + Vector3(0, 0.1, -20)
	await _frames(5)
	Input.action_press("lean_right")
	await _frames(30)
	_check(player.head.position.x > 0.3 and player.head.rotation.z < -0.1, "E leans you right (%.2f m)" % player.head.position.x)
	Input.action_release("lean_right")
	Input.action_press("lean_left")
	await _frames(40)
	_check(player.head.position.x < -0.3, "Q leans you left")
	Input.action_release("lean_left")
	await _frames(30)
	_check(absf(player.head.position.x) < 0.01 and absf(player.head.rotation.z) < 0.01, "let go and you're upright again")
	# A wall right beside you stops the lean.
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 4, 4)
	col.shape = box
	wall.add_child(col)
	main.add_child(wall)
	wall.global_position = player.global_position + player.global_basis.x * 0.45 + Vector3.UP * 1.5
	await _frames(3)
	Input.action_press("lean_right")
	await _frames(30)
	_check(player.head.position.x < 0.15, "a wall beside you stops the lean (%.2f m)" % player.head.position.x)
	Input.action_release("lean_right")

	# Craters.
	var terrain: Node = main.find_child("Terrain3D", true, false)
	_check(terrain != null, "the map has terrain to dig into")
	if terrain:
		var data: Object = terrain.get("data")
		var at := Vector3(40, 0, -40)
		at.y = data.call("get_height", at)
		var before_h: float = at.y
		var before_c: Color = data.call("get_pixel", 2, at)
		var dug := Effects.craters_dug
		Effects.explode(main, at + Vector3.UP * 0.1, 6.0, 120.0, null, 40.0)   # a grenade on the ground
		var after_h: float = data.call("get_height", at)
		var after_c: Color = data.call("get_pixel", 2, at)
		_check(Effects.craters_dug == dug + 1 and after_h < before_h - 0.25, "a grenade on open ground leaves a crater (%.2f m deep)" % (before_h - after_h))
		_check(after_c.v < before_c.v, "with darkened, scorched soil")
		var rim: float = data.call("get_height", at + Vector3(2.0, 0, 0))
		_check(rim > after_h, "the bowl is deepest in the middle")
		var air := at + Vector3(10, 0, 0)
		air.y = data.call("get_height", air) + 8.0
		Effects.explode(main, air, 6.0, 120.0, null, 40.0)
		_check(Effects.craters_dug == dug + 1, "a blast in mid-air digs nothing")
		Effects.explode(main, at + Vector3(0, 0.1, 15), 2.0, 20.0, null)
		_check(Effects.craters_dug == dug + 1, "nor does a small pop")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
