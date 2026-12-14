extends SceneTree
## Headless test for the sniper rifle (3), its 8x / 12x / 18x scope, lying
## prone, and the first-person hands.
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

	# Scope zoom: V switches 8x <-> 12x while holding the sniper rifle.
	player.select(Player.Slot.SNIPER)
	await _frames(2)
	Input.action_press("aim")
	await _frames(3)
	await _tap("scope_zoom")
	await _frames(2)
	_check(player.sniper_zoom == 12.0 and is_equal_approx(player.camera.fov, GameSettings.fov / 12.0), "V zooms the sniper scope to 12x (fov %.1f)" % player.camera.fov)
	_check(main.hud._optics.zoom == 12.0, "and the scope shows 12x")
	_check(is_equal_approx(player.look_scale(), 1.0 / 12.0), "look speed follows the zoom")
	await _tap("scope_zoom")
	await _frames(2)
	_check(player.sniper_zoom == 18.0 and is_equal_approx(player.camera.fov, GameSettings.fov / 18.0), "V again goes to 18x (fov %.1f)" % player.camera.fov)
	await _tap("scope_zoom")
	await _frames(2)
	_check(player.sniper_zoom == 8.0 and is_equal_approx(player.camera.fov, GameSettings.fov / 8.0), "and once more back to 8x")
	Input.action_release("aim")
	await _frames(3)

	# Prone: Z lies you down and you stay down.
	var stand_eye := player.head.position.y
	await _tap("prone")
	await _frames(40)
	_check(player.prone and player.crouching, "Z lies you down")
	_check(player.head.position.y < 0.5 and player.head.position.y < stand_eye, "your eyes are near the ground (%.2f m)" % player.head.position.y)
	_check(player.aim_point().y - player.global_position.y < 0.5, "enemies aim low at you")
	_check(player.sniper.steady < 0.5, "you shoot steadier lying down")
	var start := player.global_position
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(60)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var crawled := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check(player.prone and crawled > 0.2 and crawled < 1.5, "you crawl slowly and stay prone (%.2f m in 1 s, sprint ignored)" % crawled)
	await _tap("jump")
	await _frames(40)
	_check(not player.prone and not player.crouching and player.head.position.y > 1.4, "jump gets you back up")
	await _tap("prone")
	await _frames(5)
	_check(player.prone, "Z lies you down again")
	await _tap("prone")
	await _frames(5)
	_check(not player.prone, "Z again also gets you up")

	# Hands on the guns, and the throwing arm.
	for gun: Weapon in player.guns():
		var hands := gun.get_node("Model").get_node_or_null("Hands")
		_check(hands != null and hands.get_child_count() == 2, "two hands hold the %s" % gun.name)
	_check(player.launcher.find_child("Hands", true, false) != null, "and the launcher")
	player.select(Player.Slot.RIFLE)
	player._throw_cooldown = 0.0
	player.grenades = 4
	player.throw_grenade()
	await process_frame
	await process_frame
	_check(player.camera.find_child("ThrowArm", false, false) != null and not player.rifle.get_node("Model").visible,
			"throwing a grenade swings your arm and lowers the rifle")
	await _frames(45)
	_check(player.camera.find_child("ThrowArm", false, false) == null and player.rifle.get_node("Model").visible,
			"then the rifle comes back up")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
