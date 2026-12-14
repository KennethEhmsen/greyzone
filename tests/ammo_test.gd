extends SceneTree
## Headless test for ammo crates: walking up to one restocks rifle ammo,
## grenades and rockets; it has a cooldown; it's solid.
## Run: godot --headless --path . -s tests/ammo_test.gd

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
	await _frames(60)

	var crates := main.find_children("*", "AmmoCrate", true, false)
	_check(crates.size() == 3, "three ammo crates: trench, tree line and village (%d)" % crates.size())
	var player: Player = main.player
	var crate: AmmoCrate = main.find_child("TrenchCrate", true, false)
	_check(crate.global_position.distance_to(player.global_position) < 10.0, "one is in the trench by the start")

	player.weapon.reserve_ammo = 0
	player.grenades = 0
	player.launcher.rockets = 0
	player.launcher.loaded = false
	player.global_position = crate.global_position + Vector3(1.2, 0.1, 0)
	await _frames(5)
	_check(player.weapon.reserve_ammo == player.weapon.start_reserve and player.grenades == player.start_grenades,
			"walking up to it refills rifle ammo and grenades (%d, %d)" % [player.weapon.reserve_ammo, player.grenades])
	_check(player.launcher.rockets == player.launcher.start_rockets and (player.launcher.loaded or player.launcher.reloading),
			"and the launcher, which reloads by itself")
	_check(crate.restocks == 1, "counted as one restock")

	player.grenades = 1
	await _frames(30)
	_check(player.grenades == 1, "you have to wait before taking from the same crate again")
	crate._wait = 0.0
	await _frames(3)
	_check(player.grenades == player.start_grenades and crate.restocks == 2, "after the wait it restocks you again")

	var space := main.get_world_3d().direct_space_state
	var at := crate.global_position + Vector3(0, 0.3, 0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0, 4), at))
	_check(not hit.is_empty() and crate.is_ancestor_of(hit.collider), "the crate is solid and stops bullets")

	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
