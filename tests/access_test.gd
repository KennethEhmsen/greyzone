extends SceneTree
## Headless test for Settings > Accessibility: the options save and load,
## toggle aim / crouch / sprint, subtitle size, menu and HUD size, the
## colour-blind filter, and controller aim assist.
## Run: godot --headless --path . -s tests/access_test.gd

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


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(1)
	Input.action_release(action)
	await _frames(1)


func _run() -> void:
	GameSettings.ensure_loaded()
	# Its own settings file: other tests running alongside read the real one.
	GameSettings.path = "user://test_settings_access.cfg"
	var saved := [GameSettings.toggle_aim, GameSettings.toggle_crouch, GameSettings.toggle_sprint, GameSettings.subtitle_size,
			GameSettings.ui_scale, GameSettings.colour_filter, GameSettings.aim_assist]

	# --- Saved and loaded -------------------------------------------------------
	GameSettings.toggle_aim = true
	GameSettings.toggle_crouch = true
	GameSettings.toggle_sprint = true
	GameSettings.subtitle_size = 3
	GameSettings.ui_scale = 1.25
	GameSettings.colour_filter = 2
	GameSettings.aim_assist = false
	GameSettings.save_settings()
	GameSettings.toggle_aim = false
	GameSettings.subtitle_size = 0
	GameSettings.ui_scale = 1.0
	GameSettings.colour_filter = 0
	GameSettings.aim_assist = true
	GameSettings.load_settings()
	_check(GameSettings.toggle_aim and GameSettings.toggle_crouch and GameSettings.toggle_sprint and GameSettings.subtitle_size == 3 \
			and is_equal_approx(GameSettings.ui_scale, 1.25) and GameSettings.colour_filter == 2 and not GameSettings.aim_assist,
			"accessibility options are saved")

	# --- Whole-window options ----------------------------------------------------
	GameSettings.apply()
	await _frames(2)
	_check(is_equal_approx(root.content_scale_factor, 1.25), "menu and HUD size scales the window's UI")
	var f := ColourFilter.current()
	_check(f != null and f.is_inside_tree() and f.mode == 2 and f.layer >= 100, "the colour filter covers the screen")
	GameSettings.colour_filter = 0
	GameSettings.ui_scale = 1.0
	GameSettings.apply()
	await _frames(2)
	_check(ColourFilter.current() == null and root.get_node_or_null(ColourFilter.NODE_NAME) == null, "and goes away when off")
	_check(is_equal_approx(root.content_scale_factor, 1.0), "UI back to normal size")

	# --- Settings page -------------------------------------------------------------
	var panel := SettingsPanel.new()
	root.add_child(panel)
	await _frames(1)
	panel.show_access()
	_check(panel.is_access_open() and panel.find_child("UiScale", true, false) != null, "Settings has an Accessibility page")
	panel._colour_filter.selected = 3
	panel._apply()
	await _frames(2)
	_check(GameSettings.colour_filter == 3 and ColourFilter.current() != null and ColourFilter.current().mode == 3, "picking a filter applies it")
	panel._colour_filter.selected = 0
	panel._apply()
	panel._on_back()
	_check(not panel.is_access_open(), "Back returns to the main settings")
	panel.queue_free()
	await _frames(2)

	# --- In the game ------------------------------------------------------------------
	Main.squad_enabled = false
	Mission.selected = 0
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _frames(2)
	var p := main.player
	p.max_health = 1e6
	p.health = 1e6
	main.hud.show_radio("Anvil, Wolf Two. Testing.")
	_check((main.hud._radio as Label).get_theme_font_size("font_size") == GameSettings.SUBTITLE_SIZES[3], "subtitles use the chosen size")

	GameSettings.toggle_aim = true
	await _tap("aim")
	await _frames(3)
	_check(p.optic == Player.Optic.SCOPE, "toggle aim: one press aims and stays aimed")
	await _tap("aim")
	await _frames(2)
	_check(p.optic == Player.Optic.NONE, "a second press stops aiming")
	GameSettings.toggle_aim = false
	Input.action_press("aim")
	await _frames(3)
	var held_aims := p.optic == Player.Optic.SCOPE
	Input.action_release("aim")
	await _frames(3)
	_check(held_aims and p.optic == Player.Optic.NONE, "hold aim: aims only while held")

	await _tap("crouch")
	await _frames(3)
	_check(p.crouching, "toggle crouch: one press crouches")
	await _tap("crouch")
	await _frames(3)
	_check(not p.crouching, "and another stands up")

	Input.action_press("move_forward")
	await _tap("sprint")
	await _frames(20)
	var sprinting := p.stamina < Player.STAMINA_MAX - 0.05
	Input.action_release("move_forward")
	await _frames(5)
	_check(sprinting and not p._toggled.get("sprint", false), "toggle sprint runs without holding, and stops when you stop")
	GameSettings.toggle_crouch = false
	GameSettings.toggle_sprint = false

	# Aim assist: an enemy straight ahead, and the right stick moving.
	var eye := p.camera.global_position
	var fwd := -p.camera.global_basis.z
	fwd.y = 0.0
	var e := main.spawn_enemy(p.global_position + fwd.normalized() * 25.0, Enemy.Role.RIFLEMAN)
	e.set_physics_process(false)
	e.set_process(false)
	await _frames(2)
	var to := e.global_position + Vector3.UP * 1.2 - eye
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(1)
	_check(p.enemy_near_crosshair() == e, "the enemy under the crosshair is found")
	GameSettings.aim_assist = true
	Input.action_press("look_right", 0.4)
	await _frames(1)
	var slowed := p.aim_assist_scale()
	GameSettings.aim_assist = false
	var plain := p.aim_assist_scale()
	Input.action_release("look_right")
	await _frames(1)
	var mouse := p.aim_assist_scale()
	_check(slowed < 0.9 and is_equal_approx(plain, 1.0), "aim assist slows the stick over an enemy, off means off (%.2f / %.2f)" % [slowed, plain])
	GameSettings.aim_assist = true
	_check(is_equal_approx(p.aim_assist_scale(), 1.0) and is_equal_approx(mouse, 1.0), "never with the mouse")
	p.rotation.y += 0.02
	var before := absf(wrapf(atan2(-to.x, -to.z) - p.rotation.y, -PI, PI))
	p._assist_pull(1.0 / 60.0)
	var after := absf(wrapf(atan2(-to.x, -to.z) - p.rotation.y, -PI, PI))
	_check(after < before and after > 0.0, "while aiming it eases the view towards him, not all the way")

	main.free()
	Main.squad_enabled = true
	paused = false
	await _frames(2)
	GameSettings.toggle_aim = saved[0]
	GameSettings.toggle_crouch = saved[1]
	GameSettings.toggle_sprint = saved[2]
	GameSettings.subtitle_size = saved[3]
	GameSettings.ui_scale = saved[4]
	GameSettings.colour_filter = saved[5]
	GameSettings.aim_assist = saved[6]
	GameSettings.apply()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	GameSettings.path = GameSettings.PATH
	await _frames(2)
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
