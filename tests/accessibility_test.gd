extends SceneTree
## Headless test for Settings > Accessibility (colour-blind filter, subtitle
## size, toggle aim and sprint, controller aim assist) and Settings > Reset
## progress.
## Run: godot --headless --path . -s tests/accessibility_test.gd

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


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	# Its own settings file: other tests running alongside read the real one.
	GameSettings.path = "user://test_settings_access.cfg"
	var saved := [GameSettings.color_filter, GameSettings.color_filter_strength, GameSettings.subtitle_size,
			GameSettings.toggle_aim, GameSettings.toggle_sprint, GameSettings.aim_assist]

	# --- The Accessibility page ---
	var panel := SettingsPanel.new()
	root.add_child(panel)
	await _frames(2)
	var button := panel.find_child("AccessibilityButton", true, false) as Button
	_check(button != null, "Settings has an Accessibility button")
	panel.show_accessibility()
	_check(panel.is_accessibility_open() and not panel._columns.visible, "which opens the Accessibility page")
	var page := panel._access
	page.color_filter.select(2)
	page.color_filter.item_selected.emit(2)
	await _frames(2)
	var filter := root.get_node_or_null("ColorFilter") as ColorFilter
	_check(filter != null and filter.is_on() and filter.layer >= 100, "a colour filter puts a full-screen layer over everything")
	_check(filter != null and int((filter.rect.material as ShaderMaterial).get_shader_parameter("mode")) == 2, "set to deuteranopia")
	page.strength.value = 0.5
	_check(is_equal_approx(float((filter.rect.material as ShaderMaterial).get_shader_parameter("strength")), 0.5), "the strength slider reaches the shader")
	page.color_filter.select(0)
	page.color_filter.item_selected.emit(0)
	_check(not filter.is_on(), "Off hides it again")
	page.subtitle_size.select(3)
	page.subtitle_size.item_selected.emit(3)
	_check(page._sample.get_theme_font_size("font_size") == GameSettings.SUBTITLE_SIZES[3], "the subtitle sample grows with the size")
	page.toggle_aim.button_pressed = true
	page.toggle_sprint.button_pressed = true
	page.aim_assist.button_pressed = true
	_check(GameSettings.toggle_aim and GameSettings.toggle_sprint and GameSettings.aim_assist, "toggle aim, toggle sprint and aim assist switch on")
	panel._on_back()
	_check(not panel.is_accessibility_open() and panel._columns.visible, "Back returns to the settings")
	panel.close()
	GameSettings._loaded = false
	GameSettings.color_filter = 0
	GameSettings.subtitle_size = 0
	GameSettings.toggle_aim = false
	GameSettings.ensure_loaded()
	_check(GameSettings.subtitle_size == 3 and GameSettings.toggle_aim and GameSettings.toggle_sprint and is_equal_approx(GameSettings.color_filter_strength, 0.5), "the choices are saved")
	_check(not panel._reset_button.visible, "the pause-menu settings have no Reset progress")
	panel.free()

	# --- In a mission ---
	Main.squad_enabled = false
	Main.training = false
	Mission.selected = 0
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(60)
	var player := main.player
	main.hud.show_radio("Contact east.")
	_check(main.hud._radio.get_theme_font_size("font_size") == GameSettings.SUBTITLE_SIZES[3], "radio subtitles use the chosen size")

	await _tap("aim")
	_check(player.optic == Player.Optic.SCOPE, "toggle aim: one press and you stay in the scope")
	await _tap("aim")
	_check(player.optic == Player.Optic.NONE, "press again to leave it")
	GameSettings.toggle_aim = false
	Input.action_press("aim")
	await _frames(2)
	var held := player.optic == Player.Optic.SCOPE
	Input.action_release("aim")
	await _frames(2)
	_check(held and player.optic == Player.Optic.NONE, "hold aim: the scope closes when you let go")

	Input.action_press("move_forward")
	await _tap("sprint")
	await _frames(10)
	_check(player.sprint_latched and player.stamina < Player.STAMINA_MAX, "toggle sprint: one press and you keep running")
	Input.action_release("move_forward")
	await _frames(4)
	_check(not player.sprint_latched, "stopping ends the sprint")

	GameSettings.toggle_crouch = true
	await _tap("crouch")
	await _frames(3)
	_check(player.crouching, "toggle crouch: one press crouches")
	await _tap("crouch")
	await _frames(3)
	_check(not player.crouching, "and another stands up")
	GameSettings.toggle_crouch = false

	# Aim assist: an enemy right on the aim line counts, one off to the side doesn't.
	for other in get_nodes_in_group("enemy"):
		(other as Node).queue_free()
	await _frames(2)
	var e := main.spawn_enemy(player.camera.global_position + player.aim_direction() * 30.0 - Vector3.UP * 1.2, Enemy.Role.RIFLEMAN)
	await _frames(2)
	e.global_position = player.camera.global_position + player.aim_direction() * 30.0 - Vector3.UP * 1.2
	_check(player.aim_assist_target() == e, "aim assist finds the enemy under your sights")
	e.global_position += player.global_basis.x * 10.0
	_check(player.aim_assist_target() != e, "but not one 10 m to the side")
	e.global_position -= player.global_basis.x * 10.0
	var to := e.global_position + Vector3.UP * 1.2 - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z) + 0.02
	var before := absf(wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI))
	player._assist_pull(1.0 / 60.0)
	var after := absf(wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI))
	_check(after < before and after > 0.0, "while aiming, assist eases the view towards him, not all the way")
	paused = false
	main.queue_free()
	await _frames(3)

	# --- Reset progress (main menu settings) ---
	ScoreBoard.path = "user://test_access_scores.cfg"
	Story.path = "user://test_access_story.cfg"
	var s := Score.new()
	s.completed = true
	ScoreBoard.record(MissionCatalog.id_of(0), s)
	Story.mark_seen("prologue_1")
	var menu_panel := SettingsPanel.new()
	menu_panel.allow_reset = true
	root.add_child(menu_panel)
	await _frames(2)
	_check(menu_panel._reset_button.visible, "the main menu's settings have Reset progress")
	var reset_signal := [false]
	menu_panel.progress_reset.connect(func() -> void: reset_signal[0] = true)
	var box := menu_panel.ask_reset()
	_check(box != null and is_instance_valid(box), "it asks before wiping anything")
	box.answer(false)
	_check(ScoreBoard.is_completed(MissionCatalog.id_of(0)), "Cancel keeps your progress")
	box = menu_panel.ask_reset()
	box.answer(true)
	_check(reset_signal[0] and not ScoreBoard.is_completed(MissionCatalog.id_of(0)) and ScoreBoard.top_runs(MissionCatalog.id_of(0)).is_empty() and not Story.seen("prologue_1"), "Reset wipes scores, the scoreboard, unlocks and the story seen")
	menu_panel.free()

	GameSettings.color_filter = saved[0]
	GameSettings.color_filter_strength = saved[1]
	GameSettings.subtitle_size = saved[2]
	GameSettings.toggle_aim = saved[3]
	GameSettings.toggle_sprint = saved[4]
	GameSettings.aim_assist = saved[5]

	# Menu and HUD size: saved, and scales the window's 2D.
	var ui_page := AccessibilityPanel.new()
	root.add_child(ui_page)
	await _frames(1)
	ui_page.ui_scale.value = 1.3
	await _frames(1)
	_check(is_equal_approx(root.content_scale_factor, 1.3), "Menu and HUD size scales the menus and HUD")
	GameSettings.save_settings()
	GameSettings.ui_scale = 1.0
	GameSettings.load_settings()
	_check(is_equal_approx(GameSettings.ui_scale, 1.3), "and is saved")
	ui_page.set_ui_scale(1.0)
	ui_page.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	GameSettings.path = GameSettings.PATH
	Main.squad_enabled = true
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await _frames(5)
	quit(1 if _failures > 0 else 0)
