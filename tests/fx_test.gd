extends SceneTree
## Headless test for the PYROLUX explosion and fire effects.
## Run: godot --headless --path . -s tests/fx_test.gd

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


func _blasts(world: Node) -> Array:
	return world.get_children().filter(
			func(n: Node) -> bool: return n is PyroluxExplosion3D)


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(30)
	var player: Player = main.player
	_check(Effects.has_pyrolux(), "the PYROLUX addon is found")

	# A grenade-sized ground blast.
	var before := _blasts(main).size()
	var spot := player.global_position + Vector3(0, 0.1, -20)
	Effects.explode(main, spot, 9.0, 0.0)
	var fx: Array = _blasts(main)
	_check(fx.size() == before + 1, "an explosion spawns a PYROLUX blast")
	var blast: PyroluxExplosion3D = fx.back()
	_check(blast.style == PyroluxExplosion3D.Style.GROUND and blast.is_playing(), "on the ground it's a ground blast and it's playing")
	_check(blast.radius > 1.0 and blast.radius < 2.0, "a grenade fireball is grenade-sized (%.2f m)" % blast.radius)

	# A rocket-sized blast is bigger; a drone shot down in mid-air is an air burst.
	Effects.explode(main, spot + Vector3(10, 0, 0), 7.0, 320.0, null, 300.0)
	var rocket: PyroluxExplosion3D = _blasts(main).back()
	_check(rocket.radius > blast.radius and rocket.smoke_time > blast.smoke_time, "a rocket blast is bigger with more smoke")
	Effects.explode(main, spot + Vector3(0, 25, 0), 2.0, 0.0)
	var air: PyroluxExplosion3D = _blasts(main).back()
	_check(air.style == PyroluxExplosion3D.Style.AIR, "a blast high in the air is an air burst")

	# Blasts clean themselves up.
	blast.time_scale = 50.0
	await _frames(120)
	_check(not is_instance_valid(blast), "a finished blast frees itself")

	# A knocked-out tank burns.
	var tank: ArmouredVehicle = get_nodes_in_group("enemy_vehicle")[0]
	tank.damage(1000.0, player)
	await _frames(2)
	var fire := tank.get_node_or_null("Fire")
	_check(fire is PyroluxFire3D and (fire as PyroluxFire3D).is_burning(), "a destroyed tank is left burning")

	# Without the addon the simple effects still work.
	Effects.use_pyrolux = false
	var n := _blasts(main).size()
	Effects.explode(main, spot, 9.0, 0.0)
	_check(_blasts(main).size() == n, "with PYROLUX off, explosions fall back to the built-in flash")
	Effects.use_pyrolux = true

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures else 0)
