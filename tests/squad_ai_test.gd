extends SceneTree
## Headless test for the squad AI: a squad of 8 with two medics, the wedge,
## the medic's rounds and the orders menu (Tab).
## Run: godot --headless --path . -s tests/squad_ai_test.gd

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


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	_check(Lobby.squad_size_for(0) == 0 and Lobby.squad_size_for(1) == 2 and Lobby.squad_size_for(7) == 8 \
			and Lobby.squad_choice_for(1) == 1 and Lobby.squad_choice_for(8) == 7 and Lobby.squad_choice_for(20) == 7,
			"the lobby offers solo or a squad of 2 to 8")
	Main.squad_size = 8
	Main.squad_enabled = true
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	var player: Player = main.player
	for e in get_nodes_in_group("enemy"):
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for e in get_nodes_in_group("enemy_drone"):
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED

	var squad: Array = main.squad
	var medics := squad.filter(func(f: Friendly) -> bool: return f.is_medic())
	var riflemen := squad.filter(func(f: Friendly) -> bool: return not f.is_medic())
	var names := {}
	for f: Friendly in squad:
		names[f.callsign] = true
	_check(squad.size() == 8 and medics.size() == 2 and names.size() == 8, "a squad of 8 deploys, two of them medics, every call sign different")
	var orders: SquadOrders = main.squad_orders
	_check(orders != null and orders.squad.size() == 8, "the orders menu knows all 8")

	# Follow across the field, then turn on the spot: nobody runs round you.
	player.global_position = Vector3(20, 0.5, -12)
	await _frames(60 * 9)
	var worst := 0.0
	for f: Friendly in squad:
		worst = maxf(worst, _flat(f.global_position - f.slot_position()))
	_check(worst < 4.0, "all 8 keep their places in the wedge (worst %.1f m off)" % worst)
	var before := {}
	for f: Friendly in squad:
		before[f] = f.global_position
	player.rotation.y += PI * 0.75
	await _frames(60 * 3)
	var moved := 0.0
	for f: Friendly in squad:
		moved = maxf(moved, _flat(f.global_position - before[f]))
	_check(moved < 3.5, "turning round on the spot doesn't send them running round you (max %.1f m)" % moved)

	# The medic.
	var hurt: Friendly = riflemen[0]
	hurt.damage(500.0)
	_check(hurt.is_down(), "a rifleman goes down")
	var t := 0
	while hurt.is_down() and t < 60 * 20:
		await physics_frame
		t += 1
	_check(not hurt.is_down(), "a medic runs over and gets him up (%.1f s)" % (t / 60.0))
	await _frames(60 * 4)
	player.health = 30.0
	t = 0
	while player.health < 60.0 and t < 60 * 20:
		await physics_frame
		t += 1
	_check(player.health >= 60.0, "and patches you up when you're hurt (%.1f s)" % (t / 60.0))

	# Orders.
	orders.set_open(true)
	_check(orders.open and player.orders_open, "Tab opens the orders menu")
	orders.give(SquadOrders.Pick.HOLD)
	_check(not orders.open and riflemen.all(func(f: Friendly) -> bool: return f.order == Friendly.Order.HOLD), "Hold: everyone stays put")
	var held := (riflemen[1] as Friendly).global_position
	player.global_position += Vector3(25, 0, 0)
	await _frames(60 * 5)
	_check(_flat((riflemen[1] as Friendly).global_position - held) < 2.5, "and they stay when you walk off")

	orders.give(SquadOrders.Pick.FOLLOW)
	await _frames(60 * 8)
	_check(_flat((riflemen[1] as Friendly).global_position - player.global_position) < 16.0, "Follow: they come back to you")

	var spot := player.global_position + Vector3(0, 0, -18)
	for f: Friendly in squad:
		f.set_order(Friendly.Order.MOVE, spot + Vector3(squad.find(f) * 1.5 - 5.0, 0, 0), spot + Vector3(0, 0, -20))
	await _frames(60 * 10)
	var far := 0.0
	for f: Friendly in squad:
		far = maxf(far, _flat(f.global_position - spot))
	_check(far < 9.0, "Move there: the squad goes where you point (furthest %.1f m off)" % far)

	var nav := player.get_world_3d().navigation_map
	var target := player.global_position + Vector3(0, 0, -40)
	var left := Friendly.flank_point(player.global_position, target, -1, nav)
	var right := Friendly.flank_point(player.global_position, target, 1, nav)
	_check(left.x < target.x - 10.0 and right.x > target.x + 10.0, "flank left and right go out to each side of the target")
	orders.give(SquadOrders.Pick.FLANK_LEFT)
	_check(riflemen.all(func(f: Friendly) -> bool: return f.order == Friendly.Order.FLANK) and medics.all(func(f: Friendly) -> bool: return f.order != Friendly.Order.FLANK),
			"Flank: the riflemen go, the medics stay with you")
	orders.give(SquadOrders.Pick.REGROUP)
	_check(squad.all(func(f: Friendly) -> bool: return f.order == Friendly.Order.FOLLOW), "Regroup: everyone back on you")

	main.queue_free()
	Main.squad_size = 3
	await _frames(5)
	print("OK: 0 failure(s)" if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
