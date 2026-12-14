extends SceneTree
## Headless test for gamepad controls: simulated stick and button events.
## Run: godot --headless --path . -s tests/controller_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _button(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap(button: JoyButton) -> void:
	_button(button, true)
	await _frames(2)
	_button(button, false)
	await _frames(2)


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	var unbound: Array[String] = []
	for action in ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right", "look_up", "look_down",
			"fire", "aim", "jump", "crouch", "reload", "toggle_drone", "grenade", "switch_weapon", "sprint", "pause"]:
		var has_joy := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_joy = true
		if not has_joy:
			unbound.append(action)
	_check(unbound.is_empty(), "every gameplay action has a gamepad binding %s" % [unbound])

	# A fresh profile, so the menu shows "Play" whatever this machine has saved.
	ScoreBoard.path = "user://test_scores_controller.cfg"
	ScoreBoard.clear()
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(3)
	var focused := root.gui_get_focus_owner()
	_check(focused is Button and (focused as Button).text == "Play", "main menu focuses Play, so A opens the lobby")
	menu.queue_free()
	await _frames(2)

	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	main.set_process(false)
	for e in get_nodes_in_group("enemy"):
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var player: Player = main.player

	var yaw := player.rotation.y
	var pitch := player.head.rotation.x
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(10)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_check(player.rotation.y < yaw - 0.05 and player.head.rotation.x > pitch + 0.05, "right stick turns right and looks up")

	_axis(JOY_AXIS_RIGHT_X, 0.1)
	await _frames(10)
	var y2 := player.rotation.y
	await _frames(10)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(is_equal_approx(player.rotation.y, y2), "small stick drift inside the dead zone is ignored")

	player.rotation.y = PI   # face the communication trench behind the firing line
	var start := player.global_position
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	for i in 30:
		await physics_frame
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_check(player.global_position.distance_to(start) > 1.0, "left stick walks")

	var shots := player.weapon.shots_fired
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(20)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(2)
	_check(player.weapon.shots_fired > shots, "right trigger fires the rifle")

	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(player.slot == Player.Slot.SNIPER, "LB switches to the sniper rifle")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(player.slot == Player.Slot.LAUNCHER, "LB switches to the launcher")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(player.slot == Player.Slot.RIFLE, "LB switches back to the rifle")

	var grenades := player.grenades
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(player.grenades == grenades - 1, "RB throws a grenade")

	await _tap(JOY_BUTTON_START)
	var resume := root.gui_get_focus_owner()
	_check(paused and resume is Button and (resume as Button).text == "Resume", "Start pauses with Resume focused")
	main.set_paused(false)

	await _tap(JOY_BUTTON_Y)
	_check(main.drone != null, "Y launches the FPV drone")
	var drone: FpvDrone = main.drone
	var drone_yaw := drone.rotation.y
	_axis(JOY_AXIS_RIGHT_X, -1.0)
	for i in 10:
		await physics_frame
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(angle_difference(drone_yaw, drone.rotation.y) > 0.05, "right stick yaws the drone")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	main.queue_free()
	await _frames(5)
	quit(1 if _failures > 0 else 0)
