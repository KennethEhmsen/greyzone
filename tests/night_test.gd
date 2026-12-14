extends SceneTree
## Headless test for nights: lighter moonlight, and the night vision
## goggles (key and pad binding, green picture, exposure up and back down,
## the hint at the start of a night mission, rebindable).
## Run: godot --headless --path . -s tests/night_test.gd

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
		await process_frame


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())

	var keys: Array = InputMap.action_get_events("night_vision").filter(func(e: InputEvent) -> bool: return e is InputEventKey)
	var pads: Array = InputMap.action_get_events("night_vision").filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton)
	_check(keys.size() == 1 and (keys[0] as InputEventKey).physical_keycode == KEY_N, "N turns night vision on and off")
	_check(pads.size() == 1, "and there's a pad button for it")
	_check(KeyBindings.ACTIONS.any(func(a: Array) -> bool: return a[0] == "night_vision"), "it can be rebound in Settings > Controls")

	# Mission 3, Night Eyes.
	Mission.selected = Campaign.index_of("m03_night_eyes")
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	main.player.controls_enabled = false
	_check(main.weather.night, "Night Eyes is a night mission")
	var env: Environment = null
	for n in main.find_children("*", "WorldEnvironment", true, false):
		env = (n as WorldEnvironment).environment
	_check(env != null and env.ambient_light_energy >= 0.4, "nights are lighter than before (ambient %.2f)" % (env.ambient_light_energy if env else 0.0))
	var moon := 0.0
	for n in main.find_children("*", "DirectionalLight3D", true, false):
		moon = maxf(moon, (n as DirectionalLight3D).light_energy)
	_check(moon >= 0.3, "and the moon is brighter (%.2f)" % moon)

	var nv := main.night_vision
	_check(nv != null and not nv.on, "the goggles start off")
	var base := env.tonemap_exposure
	var press := InputEventAction.new()
	press.action = "night_vision"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = "night_vision"
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)
	_check(nv.on, "pressing the key turns them on")
	_check((nv.find_child("Goggles", true, false) as ColorRect).visible, "the picture goes green")
	_check(is_equal_approx(env.tonemap_exposure, base * NightVision.EXPOSURE_GAIN), "and the camera sees %.1fx brighter" % NightVision.EXPOSURE_GAIN)
	_check(nv.layer < (main.hud as CanvasLayer).layer, "they sit under the HUD, so a scope becomes a night scope")
	nv.toggle()
	_check(not nv.on and is_equal_approx(env.tonemap_exposure, base), "turning them off puts the exposure back")
	nv.toggle()
	main.free()
	await _frames(2)
	_check(is_equal_approx(env.tonemap_exposure, base), "leaving the mission with them on doesn't leave the map bright")
	_check("night vision" in FileAccess.get_file_as_string("res://scripts/main.gd"), "night missions say how to use them")

	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
