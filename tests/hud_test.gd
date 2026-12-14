extends SceneTree
## Headless test for the compass, hit markers, damage arcs, the map,
## bandages and sniper sway / hold breath.
## Run: godot --headless --path . -s tests/hud_test.gd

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


func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	var player: Player = main.player
	var hud = main.hud
	for e in get_nodes_in_group("enemy"):
		(e as Node).set_physics_process(false)

	# Compass.
	_check(is_equal_approx(CombatHud.bearing(Vector3(0, 0, -1)), 0.0) and is_equal_approx(CombatHud.bearing(Vector3(1, 0, 0)), PI / 2.0),
			"bearings: north is -Z, east is +X")
	player.rotation.y = -PI / 2.0   # facing +X
	await process_frame
	await process_frame
	_check(is_equal_approx(hud.combat.heading, PI / 2.0), "the compass reads east when you face +X")
	_check(hud.combat.objective_pos is Vector3 and (hud.combat.objective_pos as Vector3).z < -30.0, "the first objective marker points at the tree line")

	# Hit marker and kill marker.
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(2)
	var enemy: Enemy = get_nodes_in_group("enemy")[0]
	enemy.global_position = player.camera.global_position - player.camera.global_basis.z * 12.0 - Vector3.UP * 1.3
	await _frames(2)
	player.rifle.hip_spread = 0.0
	player.rifle._cooldown = 0.0
	player.rifle.try_fire()
	await _frames(3)
	_check(hud.combat.hit_marker_visible() and not hud.combat._hit_kill, "hitting an enemy shows a white hit marker")
	enemy.health = 1.0
	await _frames(20)
	player.rifle._cooldown = 0.0
	player.rifle.try_fire()
	await _frames(3)
	_check(hud.combat.hit_marker_visible() and hud.combat._hit_kill, "a kill shows it red")

	# Damage direction.
	var other: Enemy = get_nodes_in_group("enemy")[0]
	player.damage(5.0, other)
	await process_frame
	_check(hud.combat.damage_arcs() >= 1, "getting shot shows an arc toward the shooter")

	# Map.
	_check(hud.minimap.visible, "the minimap is up in the corner")
	var ev := InputEventAction.new()
	ev.action = "map"
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	_check(hud.full_map.visible and not hud.minimap.visible, "M opens the full map")
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	_check(not hud.full_map.visible and hud.minimap.visible, "M again closes it")

	# Bandages.
	player.health = 30.0
	var left := player.bandages
	await _tap("bandage")
	_check(player.bandaging > 0.0 and player.bandages == left - 1, "H starts a bandage")
	var shots := player.rifle.shots_fired
	player.rifle._cooldown = 0.0
	Input.action_press("fire")
	await _frames(20)
	Input.action_release("fire")
	_check(player.rifle.shots_fired == shots and not player.rifle.get_node("Model").visible, "you can't shoot while bandaging")
	await _frames(int(60 * 4.2))
	_check(is_equal_approx(player.health, 70.0) and player.bandaging == 0.0, "4 s later you're 40 health better (%.0f)" % player.health)
	player.health = player.max_health
	_check(not player.start_bandage(), "no bandaging at full health")
	player.bandages = 0
	var crate: AmmoCrate = main.find_children("*", "AmmoCrate", true, false)[0]
	crate.restock(player)
	_check(player.bandages == player.start_bandages, "ammo crates hand out bandages")

	# Sniper sway and hold breath.
	player.select(Player.Slot.SNIPER)
	Input.action_press("aim")
	await _frames(40)
	var sway := 0.0
	for i in 60:
		await process_frame
		sway = maxf(sway, absf(player.camera.rotation.y))
	_check(sway > 0.001, "the sniper scope sways (%.4f rad)" % sway)
	Input.action_press("sprint")
	await _frames(5)
	var held := 0.0
	for i in 40:
		await process_frame
		held = maxf(held, absf(player.camera.rotation.y))
	_check(player.holding_breath and held < sway * 0.3, "holding breath steadies it (%.4f)" % held)
	_check(player.breath < Player.BREATH_MAX, "and uses up your breath")
	player.breath = 0.01
	await _frames(5)
	_check(not player.holding_breath and player._gasp > 0.0, "run out and you have to gasp")
	Input.action_release("sprint")
	Input.action_release("aim")
	await _frames(5)
	_check(player.camera.rotation == Vector3.ZERO, "no sway out of the scope")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
