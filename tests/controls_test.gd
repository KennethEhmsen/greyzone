extends SceneTree
## Headless test for key rebinding (Settings > Controls).
## Run: godot --headless --path . -s tests/controls_test.gd
## Uses its own user://controls_test.cfg, so your real bindings are untouched.

const TEST_PATH := "user://controls_test.cfg"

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


func _key(code: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	return ev


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


func _bound(action: String, ev: InputEvent) -> bool:
	for e in InputMap.action_get_events(action):
		if KeyBindings.same_input(e, ev):
			return true
	return false


func _run() -> void:
	KeyBindings.path = TEST_PATH
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	KeyBindings.load_bindings()
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	KeyBindings.reset_all()

	_check(KeyBindings.slot_text("grenade", KeyBindings.KBM) == "G" and KeyBindings.slot_text("grenade", KeyBindings.PAD) == "RB [R1]",
			"defaults: grenade is G and RB")
	var missing: Array[String] = []
	for a in KeyBindings.ACTIONS:
		var is_look := (a[0] as String).begins_with("look_")
		if (is_look and KeyBindings.slot_text(a[0], KeyBindings.PAD) == "-") or (not is_look and KeyBindings.slot_text(a[0], KeyBindings.KBM) == "-"):
			missing.append(a[0])
	_check(missing.is_empty(), "every listed action has a default binding %s" % [missing])

	var panel := ControlsPanel.new()
	root.add_child(panel)
	await _frames(2)

	# Lean has no controller button by default; the player can give it one.
	panel.start_listening("lean_left", KeyBindings.PAD)
	panel.handle_listen_event(_joy(JOY_BUTTON_PADDLE1))
	_check(_bound("lean_left", _joy(JOY_BUTTON_PADDLE1)), "an action with no controller default can get one")

	# Keyboard rebind through the Controls page.
	panel.start_listening("grenade", KeyBindings.KBM)
	panel.handle_listen_event(_key(KEY_K))
	_check(not panel.is_listening() and _bound("grenade", _key(KEY_K)) and not _bound("grenade", _key(KEY_G)),
			"grenade rebound from G to K")
	_check(KeyBindings.hint("grenade") == "K", "HUD hint follows the new key")

	# Taking a key another action shares: crouch keeps Ctrl, loses C.
	panel.start_listening("jump", KeyBindings.KBM)
	panel.handle_listen_event(_key(KEY_C))
	_check(_bound("jump", _key(KEY_C)) and not _bound("crouch", _key(KEY_C)) and _bound("crouch", _key(KEY_CTRL)) and not _bound("jump", _key(KEY_SPACE)),
			"jump takes C from crouch, crouch keeps Ctrl")

	# Taking another action's only key swaps them.
	panel.start_listening("melee", KeyBindings.KBM)
	panel.handle_listen_event(_key(KEY_Q))
	_check(_bound("melee", _key(KEY_Q)) and _bound("lean_left", _key(KEY_T)) and not _bound("lean_left", _key(KEY_Q)),
			"melee to Q swaps: lean left gets T")

	# Mouse button.
	panel.start_listening("binoculars", KeyBindings.KBM)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_XBUTTON1
	mb.pressed = true
	panel.handle_listen_event(mb)
	_check(KeyBindings.slot_text("binoculars", KeyBindings.KBM) == "Mouse 4", "binoculars on mouse button 4")

	# Esc cancels, controller input is ignored while waiting for a key.
	panel.start_listening("reload", KeyBindings.KBM)
	panel.handle_listen_event(_joy(JOY_BUTTON_A))
	var still := panel.is_listening()
	panel.handle_listen_event(_key(KEY_ESCAPE))
	_check(still and not panel.is_listening() and _bound("reload", _key(KEY_R)), "controller input ignored for a key slot, Esc cancels")

	# Controller button, with swap.
	panel.start_listening("grenade", KeyBindings.PAD)
	panel.handle_listen_event(_joy(JOY_BUTTON_Y))
	_check(_bound("grenade", _joy(JOY_BUTTON_Y)) and _bound("toggle_drone", _joy(JOY_BUTTON_RIGHT_SHOULDER)) and not _bound("toggle_drone", _joy(JOY_BUTTON_Y)),
			"grenade on Y swaps FPV drone to RB")

	# Triggers: small pull ignored, full pull binds.
	panel.start_listening("fire", KeyBindings.PAD)
	panel.handle_listen_event(_axis(JOY_AXIS_TRIGGER_LEFT, 0.3))
	var waiting := panel.is_listening()
	panel.handle_listen_event(_axis(JOY_AXIS_TRIGGER_LEFT, 0.95))
	_check(waiting and _bound("fire", _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)) and _bound("aim", _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)),
			"fire on LT swaps aim to RT; a light pull doesn't count")

	# Start stays pause.
	panel.start_listening("map", KeyBindings.PAD)
	panel.handle_listen_event(_joy(JOY_BUTTON_START))
	_check(not panel.is_listening() and _bound("map", _joy(JOY_BUTTON_BACK)) and _bound("pause", _joy(JOY_BUTTON_START)), "Start can't be taken from pause")

	# The live Input sees the new key.
	Input.parse_input_event(_key(KEY_K))
	await _frames(1)
	var pressed_k := Input.is_action_pressed("grenade")
	Input.parse_input_event(_key(KEY_K, false))
	await _frames(1)
	_check(pressed_k, "pressing K triggers the grenade action")

	# Saved between runs: wipe the InputMap and set it up again as on start.
	_check(FileAccess.file_exists(TEST_PATH), "bindings saved to disk")
	for a in KeyBindings.ACTIONS:
		InputMap.action_erase_events(a[0])
	KeyBindings.load_bindings()
	var setup: Node = load("res://scripts/input_setup.gd").new()
	root.add_child(setup)
	await _frames(1)
	_check(_bound("grenade", _key(KEY_K)) and not _bound("grenade", _key(KEY_G)) and _bound("grenade", _joy(JOY_BUTTON_Y))
			and _bound("lean_left", _key(KEY_T)) and KeyBindings.is_rebound("grenade", KeyBindings.KBM),
			"bindings come back after a restart")
	_check(_bound("reload", _key(KEY_R)) and _bound("reload", _joy(JOY_BUTTON_X)), "untouched actions keep their defaults")

	# Reset one, then all.
	KeyBindings.reset_action("melee")
	_check(_bound("melee", _key(KEY_T)) and _bound("melee", _joy(JOY_BUTTON_RIGHT_STICK)), "reset one action")
	KeyBindings.reset_all()
	KeyBindings.save_bindings()
	_check(_bound("grenade", _key(KEY_G)) and _bound("jump", _key(KEY_SPACE)) and _bound("crouch", _key(KEY_C)) and _bound("fire", _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
			and not _bound("grenade", _key(KEY_K)) and not FileAccess.file_exists(TEST_PATH),
			"reset all restores defaults and removes the saved file")
	panel.queue_free()

	# Settings panel opens the Controls page and Back returns.
	var settings := SettingsPanel.new()
	root.add_child(settings)
	await _frames(2)
	var labels := settings.find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
	_check(labels.any(func(t: String) -> bool: return t.begins_with("Controls")), "Settings has a Controls button")
	settings.show_controls()
	var open := settings.is_controls_open()
	settings.focus_first()
	_check(open and not settings.is_controls_open(), "Controls page opens and returns to the main settings")
	settings.queue_free()

	KeyBindings.path = KeyBindings.DEFAULT_PATH
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await _frames(3)
	quit(1 if _failures > 0 else 0)
