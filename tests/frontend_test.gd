extends SceneTree
## Headless test for the first-launch flow and the front end: name and boot
## splash, warnings, first-run setup, title screen, main menu (Continue,
## quit confirm), pause-menu confirms, display and brightness settings, and
## carrying saves over from the old "Grey Zone Prototype" folder.
## Run: godot --headless --path . -s tests/frontend_test.gd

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


func _find_button(node: Node, text_part: String) -> Button:
	for b in node.find_children("*", "Button", true, false):
		if text_part in (b as Button).text:
			return b
	return null


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var saved := [GameSettings.warnings_seen, GameSettings.first_run_done, GameSettings.display_mode,
			GameSettings.brightness, GameSettings.quality, GameSettings.resolution]

	# --- Name and splash ------------------------------------------------------
	_check(ProjectSettings.get_setting("application/config/name") == "Grey Zone", "the game is called Grey Zone (no 'Prototype')")
	_check(ProjectSettings.get_setting("application/run/main_scene") == TitleScreen.SCENE, "it starts on the title screen")
	var splash: String = ProjectSettings.get_setting("application/boot_splash/image", "")
	_check(splash != "" and ResourceLoader.exists(splash), "with our own boot splash")
	_check(int(ProjectSettings.get_setting("application/boot_splash/minimum_display_time", 0)) == 5000, "the splash stays up for 5 seconds")
	_check(ResourceLoader.exists(MenuBackdrop.IMAGE) and ResourceLoader.exists("res://assets/ui/logo.png"), "the logo and backdrop picture are there")
	_check(ResourceLoader.exists(UiTheme.FONT) and FileAccess.file_exists("res://assets/ui/fonts/OFL.txt"), "the Inter font ships with its licence")

	# --- First launch ---------------------------------------------------------
	GameSettings.warnings_seen = false
	GameSettings.first_run_done = false
	var title: TitleScreen = load(TitleScreen.SCENE).instantiate()
	root.add_child(title)
	current_scene = title
	await _frames(2)
	_check(title.step == TitleScreen.Step.WARNINGS and title.find_child("Warnings", true, false) != null, "first launch opens on the warnings")
	var text := ""
	for l in title.find_children("*", "Label", true, false):
		text += (l as Label).text + " "
	_check("seizures" in text and "fiction" in text, "photosensitivity warning and the fiction note are shown")
	var cont := _find_button(title, "continue")
	_check(cont != null and cont.disabled, "Continue can't be pressed straight away")
	title._process(TitleScreen.FIRST_READ_SECONDS + 0.2)
	_check(cont != null and not cont.disabled, "after a few seconds it can")
	title._process(TitleScreen.AUTO_SKIP_SECONDS + 1.0)
	_check(title.step == TitleScreen.Step.WARNINGS, "the first time it waits for you")
	cont.pressed.emit()
	await _frames(2)
	_check(GameSettings.warnings_seen and title.step == TitleScreen.Step.SETUP, "then the first-run setup")
	var setup: FirstRunSetup = title.find_children("*", "FirstRunSetup", true, false)[0]
	_check(setup._swatches.size() == 3, "with a brightness test pattern")
	setup._brightness.value = 1.2
	setup._quality.selected = 1
	setup.finish()
	await _frames(2)
	_check(GameSettings.first_run_done and is_equal_approx(GameSettings.brightness, 1.2) and GameSettings.quality == 1, "setup saves brightness and graphics")
	_check(title.step == TitleScreen.Step.TITLE and title.find_child("Title", true, false) != null, "then the title screen")
	_check(Music.get_node_in(self).current == Music.THEME, "with the theme playing")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	title._unhandled_input(key)
	await _frames(3)
	_check(current_scene != null and current_scene.get_script() == load("res://scripts/menu.gd"), "any key opens the main menu")
	if current_scene:
		current_scene.queue_free()
	await _frames(2)

	# --- Later launches ---------------------------------------------------------
	var title2: TitleScreen = load(TitleScreen.SCENE).instantiate()
	root.add_child(title2)
	current_scene = title2
	await _frames(2)
	_check(title2.step == TitleScreen.Step.WARNINGS and _find_button(title2, "continue") == null, "later launches show the warnings without a button")
	title2._process(TitleScreen.AUTO_SKIP_SECONDS + 0.1)
	await _frames(1)
	_check(title2.step == TitleScreen.Step.TITLE, "and skip to the title by themselves (no setup again)")
	title2.queue_free()
	await _frames(2)

	# --- Graphics suggestion ----------------------------------------------------
	_check(GameSettings.suggested_quality("Intel(R) UHD Graphics 620") == 0, "integrated graphics get Low")
	_check(GameSettings.suggested_quality("NVIDIA GeForce GTX 1060 6GB") == 1, "a GTX 1060 gets Medium")
	_check(GameSettings.suggested_quality("NVIDIA GeForce RTX 3070") == 2, "an RTX 3070 gets High")
	_check(GameSettings.suggested_quality("NVIDIA GeForce RTX 4090") == 3, "an RTX 4090 gets Ultra")
	_check(GameSettings.suggested_quality("AMD Radeon RX 7800 XT") == 2 and GameSettings.suggested_quality("") == 1, "AMD cards and unknown names get sensible presets")

	# --- Main menu --------------------------------------------------------------
	ScoreBoard.path = "user://test_scores_frontend.cfg"
	ScoreBoard.clear()
	ScoreBoard.set_unlock_all(false)
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	_check(menu.find_child("Continue", true, false) == null and _find_button(menu, "Play") != null, "a fresh profile has Play and no Continue")
	_check(menu.find_children("*", "MenuBackdrop", true, false).size() == 1, "the menu sits over the backdrop")
	var bd := menu.find_children("*", "MenuBackdrop", true, false)[0] as MenuBackdrop
	_check(bd.effect_count("fire") >= 3 and bd.effect_count("smoke") >= 2 \
			and bd.find_children("Flames", "CPUParticles2D", true, false).all(func(p: CPUParticles2D) -> bool: return p.emitting),
			"the burning houses have moving flames and smoke")
	menu.ask_quit()
	await _frames(1)
	var box: ConfirmBox = menu.find_child("ConfirmBox", true, false)
	_check(box != null, "Quit asks first")
	box.answer(false)
	await _frames(2)
	_check(menu.find_child("ConfirmBox", true, false) == null and menu.is_inside_tree(), "and Cancel keeps the game running")
	menu.queue_free()
	await _frames(1)
	var s := Score.new()
	s.completed = true
	ScoreBoard.record(MissionCatalog.id_of(0), s)
	ScoreBoard.record(MissionCatalog.id_of(1), s)
	var menu2: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu2)
	await _frames(2)
	var cont_b: Button = menu2.find_child("Continue", true, false)
	_check(cont_b != null and Campaign.title(2) in cont_b.text, "after Missions 1 and 2, Continue offers Mission 3 (%s)" % (cont_b.text if cont_b else "none"))
	menu2.queue_free()
	await _frames(1)
	ScoreBoard.clear()

	# --- Pause menu confirms ------------------------------------------------------
	var hud := Hud.new()
	root.add_child(hud)
	await _frames(1)
	var restarted := [false]
	hud.restart_pressed.connect(func() -> void: restarted[0] = true)
	hud.show_pause(true)
	var restart := _find_button(hud._pause, "Restart mission")
	restart.pressed.emit()
	await _frames(1)
	var box2: ConfirmBox = hud._pause.find_child("ConfirmBox", true, false)
	_check(box2 != null and not restarted[0], "Restart mission asks before restarting")
	box2.answer(true)
	_check(restarted[0], "and restarts on yes")
	hud.queue_free()
	await _frames(1)

	# --- Display and brightness ------------------------------------------------
	GameSettings.display_mode = 1
	GameSettings.resolution = Vector2i(1920, 1080)
	GameSettings.brightness = 1.3
	GameSettings.save_settings()
	GameSettings.display_mode = 0
	GameSettings.brightness = 1.0
	GameSettings.load_settings()
	_check(GameSettings.display_mode == 1 and GameSettings.resolution == Vector2i(1920, 1080) and is_equal_approx(GameSettings.brightness, 1.3),
			"display mode, window size and brightness are saved")
	var env := Environment.new()
	GameSettings.apply_brightness(env)
	_check(env.adjustment_enabled and is_equal_approx(env.adjustment_brightness, 1.3), "brightness brightens the 3D view")
	GameSettings.brightness = 1.0
	GameSettings.apply_brightness(env)
	_check(is_equal_approx(env.adjustment_brightness, 1.0), "and goes back to normal")
	_check(GameSettings.resolutions_for_screen().size() >= 1, "window sizes are offered")
	var panel := SettingsPanel.new()
	root.add_child(panel)
	await _frames(1)
	var labels := ""
	for l in panel.find_children("*", "Label", true, false):
		labels += (l as Label).text + "|"
	_check("Display mode" in labels and "Window size" in labels and "Brightness" in labels, "Settings has display mode, window size and brightness")
	# Reset progress: asks first, Cancel keeps it, Reset wipes scores and story.
	var story_was := Story.path
	Story.path = "user://test_story_frontend.cfg"
	ScoreBoard.record(MissionCatalog.id_of(0), s)
	Story.mark_seen("prologue")
	panel.find_child("ResetProgressButton", true, false).pressed.emit()
	await _frames(1)
	var box3: ConfirmBox = panel.find_child("ConfirmBox", true, false)
	_check(box3 != null, "Reset campaign progress asks first")
	box3.answer(false)
	await _frames(1)
	_check(ScoreBoard.is_completed(MissionCatalog.id_of(0)) and Story.seen("prologue"), "Keep progress keeps it")
	panel.ask_reset_progress()
	await _frames(1)
	(panel.find_child("ConfirmBox", true, false) as ConfirmBox).answer(true)
	await _frames(1)
	_check(not ScoreBoard.is_completed(MissionCatalog.id_of(0)) and not Story.seen("prologue") and not ScoreBoard.is_unlocked(1),
			"Reset wipes scores, unlocks and story cards")
	Story.clear()
	Story.path = story_was
	panel.queue_free()

	# --- Saves from the old folder -------------------------------------------
	var old := OS.get_user_data_dir().get_base_dir().path_join("gz_test_old_dir")
	DirAccess.make_dir_recursive_absolute(old)
	var had := FileAccess.file_exists("user://coop.cfg")
	if not had:
		var f := FileAccess.open(old.path_join("coop.cfg"), FileAccess.WRITE)
		f.store_string("[coop]\nname=\"Tester\"\n")
		f.close()
		var n := GameSettings.migrate_old_user_dir(old)
		_check(n >= 1 and FileAccess.file_exists("user://coop.cfg"), "saves in the old folder are copied over")
		DirAccess.remove_absolute(OS.get_user_data_dir().path_join("coop.cfg"))
	else:
		_check(GameSettings.migrate_old_user_dir(old) == 0, "nothing is overwritten when saves already exist")
	DirAccess.remove_absolute(old.path_join("coop.cfg"))
	DirAccess.remove_absolute(old)

	GameSettings.warnings_seen = saved[0]
	GameSettings.first_run_done = saved[1]
	GameSettings.display_mode = saved[2]
	GameSettings.brightness = saved[3]
	GameSettings.quality = saved[4]
	GameSettings.resolution = saved[5]
	GameSettings.save_settings()
	Music.get_node_in(self).queue_free()
	await _frames(2)
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
