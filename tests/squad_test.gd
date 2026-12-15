extends SceneTree
## Headless test for squad mates, stamina, vaulting and melee.
## Run: godot --headless --path . -s tests/squad_test.gd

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


func _box(main: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	main.add_child(body)
	body.global_position = at + Vector3.UP * size.y / 2.0
	return body


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	var player: Player = main.player
	var enemies := get_nodes_in_group("enemy")
	for e in enemies:
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED

	# The squad.
	var squad: Array = main.squad
	_check(squad.size() == 3 and get_nodes_in_group("friendly").size() == 3 and squad.filter(func(f: Friendly) -> bool: return f.is_medic()).size() == 1, "two squad mates and a medic go in with you")
	var riflemen := squad.filter(func(f: Friendly) -> bool: return not f.is_medic())
	var a: Friendly = riflemen[0]
	var b: Friendly = riflemen[1]
	_check(a.callsign != b.callsign and main.hud.combat.friendlies.size() == 3, "each tagged with a call sign over his head")
	player.global_position = Vector3(25, 0.5, -15)
	await _frames(60 * 9)
	var gap_a := Vector2(a.global_position.x - a.slot_position().x, a.global_position.z - a.slot_position().z).length()
	var gap_b := Vector2(b.global_position.x - b.slot_position().x, b.global_position.z - b.slot_position().z).length()
	_check(gap_a < 3.0 and gap_b < 3.0, "they follow you 30 m across the field (%.1f / %.1f m off their spots)" % [gap_a, gap_b])
	player.set_prone(true)
	await _frames(20)
	_check(a.crouching and b.crouching, "and get low when you do")
	player.set_prone(false)

	# Fighting.
	var foe: Enemy = enemies[0]
	foe.process_mode = Node.PROCESS_MODE_INHERIT
	foe.set_physics_process(false)
	# Somewhere 28 m out that the squad can see (wrecks and trees block some directions).
	for ang in range(0, 360, 30):
		var spot := player.global_position + Vector3(sin(deg_to_rad(ang)), 0, -cos(deg_to_rad(ang))) * 28.0 + Vector3(0, 0.5, 0)
		var clear := true
		for f: Friendly in [a, b]:
			var q := PhysicsRayQueryParameters3D.create(f.global_position + Vector3.UP * 1.0, spot + Vector3.UP * 0.8)
			q.exclude = [f.get_rid(), player.get_rid()]
			if not f.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				clear = false
		if clear:
			foe.global_position = spot
			break
	await _frames(60 * 12)
	_check(a.shots_fired + b.shots_fired > 0, "they open fire on a rifleman 28 m out (%d shots)" % (a.shots_fired + b.shots_fired))
	_check(foe.health < 100.0, "and hit him (%.0f health left)" % maxf(foe.health, 0.0))
	if foe.state != Enemy.State.DEAD:
		foe.damage(500.0)
	await _frames(10)

	# Down and revived.
	a.damage(150.0, foe)
	await _frames(3)
	_check(a.is_down() and not a.is_in_group("damageable"), "badly hit, %s goes down" % a.callsign)
	_check(main.hud.combat.friendlies[0]["down"], "and his tag turns into a red cross")
	var e2: Enemy = enemies[1]
	e2._target = a
	_check(not e2._target_valid(), "enemies stop shooting at him")
	player.global_position = a.global_position + Vector3(1.0, 0.3, 0)
	await _frames(5)
	var bandages := player.bandages
	player.health = player.max_health
	_check(player.start_bandage(), "H next to him starts patching him up, even at full health")
	await _frames(int(60 * (Player.BANDAGE_TIME + 0.3)))
	_check(not a.is_down() and a.health == 50.0 and player.bandages == bandages - 1, "4 s later he's back up with half his health, for one bandage")
	b.damage(150.0)
	b.down_time = Friendly.BLEED_OUT - 0.05
	await _frames(10)
	_check(b.state == Friendly.State.DEAD and not b.is_in_group("friendly"), "left alone for 90 s, a downed mate dies")

	# Stamina.
	player.global_position = Vector3(30, 0.5, -30)
	player.rotation.y = 0.0
	await _frames(5)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(60 * 9)
	_check(player.exhausted and player.stamina <= 0.0, "8 s of sprinting wears you out")
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	_check(v < player.sprint_speed - 1.0, "and then you can't sprint (%.1f m/s)" % v)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _frames(60 * 4)
	_check(not player.exhausted and player.stamina > Player.STAMINA_MAX * 0.35, "a few seconds' rest and you can run again")

	# Vaulting.
	player.global_position = Vector3(40, 0.3, -40)
	player.rotation.y = 0.0
	await _frames(10)
	var start := player.global_position
	_box(main, start + Vector3(0, 0, -1.0), Vector3(3, 0.9, 0.4))
	await _frames(3)
	_check(player.try_vault(), "jump at a waist-high wall and you vault it")
	await _frames(45)
	_check(player.global_position.z < start.z - 1.6 and player.vaulting == 0.0, "landing on the far side (%.1f m on)" % (start.z - player.global_position.z))
	var here := player.global_position
	_box(main, here + Vector3(0, 0, -1.0), Vector3(3, 2.4, 0.4))
	await _frames(3)
	_check(not player.try_vault(), "but not over a wall taller than you")

	# Melee.
	var e3: Enemy = enemies[2]
	e3.process_mode = Node.PROCESS_MODE_INHERIT
	e3.set_physics_process(false)
	player.global_position = Vector3(50, 0.3, -50)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	e3.global_position = player.global_position + Vector3(0, 0.2, -1.3)
	await _frames(5)
	var hit := player.melee()
	_check(hit == e3 and e3.state == Enemy.State.DEAD, "T: a rifle-butt strike drops a rifleman in front of you")
	_check(player.melee() == null, "and you can't spam it")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
