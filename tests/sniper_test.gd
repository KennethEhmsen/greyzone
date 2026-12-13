extends SceneTree
## Headless test for the sniper rifle (3) and its 8x scope.
## Run: godot --headless --path . -s tests/sniper_test.gd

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

	await _tap("weapon_sniper")
	_check(player.slot == Player.Slot.SNIPER and player.weapon == player.sniper, "3 switches to the sniper rifle")
	_check(player.sniper.visible and not player.rifle.visible and player.sniper.get_node("Model").mesh != null, "you hold the sniper rifle, not the AK")
	_check(player.sniper.mag_size == 5 and player.sniper.ammo == 5, "it has a 5-round magazine")

	Input.action_press("aim")
	await _frames(3)
	_check(is_equal_approx(player.camera.fov, GameSettings.fov / 8.0), "aiming looks through an 8x scope (fov %.1f)" % player.camera.fov)
	_check(main.hud._optics.mode == OpticsOverlay.Mode.SNIPER and main.hud._optics.visible, "with the sniper reticle")
	_check(is_equal_approx(player.look_scale(), 1.0 / 8.0), "and look speed slowed to match")

	# Bolt action: holding the trigger fires once.
	player.head.rotation.x = 0.5   # at the sky, nothing to hit
	await _frames(1)
	var shots := player.sniper.shots_fired
	Input.action_press("fire")
	await _frames(150)
	Input.action_release("fire")
	_check(player.sniper.shots_fired == shots + 1, "holding fire shoots once (bolt action)")
	Input.action_release("aim")
	await _frames(3)

	# One shot drops a rifleman.
	player.head.rotation.x = 0.0
	await _frames(2)
	var enemy: Enemy = get_nodes_in_group("enemy")[0]
	enemy.set_physics_process(false)
	enemy.global_position = player.camera.global_position - player.camera.global_basis.z * 20.0 - Vector3.UP * 1.3
	await _frames(2)
	player.sniper.hip_spread = 0.0
	player.sniper._cooldown = 0.0
	player.sniper.try_fire()
	await _frames(4)
	_check(enemy.health <= 0.0, "one hit kills a rifleman (health %.0f)" % enemy.health)

	# Crates refill it, Q cycles weapons.
	player.sniper.reserve_ammo = 0
	var crate: AmmoCrate = main.find_children("*", "AmmoCrate", true, false)[0]
	crate._wait = 0.0
	crate.restock(player)
	_check(player.sniper.reserve_ammo == player.sniper.start_reserve, "an ammo crate refills sniper rounds")
	player.select(Player.Slot.RIFLE)
	player.next_weapon()
	_check(player.slot == Player.Slot.SNIPER, "Q / LB goes rifle -> sniper")
	player.next_weapon()
	_check(player.slot == Player.Slot.LAUNCHER, "-> launcher")
	player.next_weapon()
	_check(player.slot == Player.Slot.RIFLE and player.weapon == player.rifle, "-> back to the rifle")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
