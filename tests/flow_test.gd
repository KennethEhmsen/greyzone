extends SceneTree
## Headless test for the campaign flow and sound settings: the Next mission
## button, the loading screen, credits, and the Effects/Music/Radio mixer
## with the subtitles setting.
## Run: godot --headless --path . -s tests/flow_test.gd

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
	GameSettings.ensure_loaded()
	var saved_subtitles := GameSettings.subtitles
	var saved_effects := GameSettings.effects_volume

	# --- Mixer -----------------------------------------------------------
	GameSettings.apply()
	_check(AudioServer.get_bus_index("Effects") != -1 and AudioServer.get_bus_index("Music") != -1 and AudioServer.get_bus_index("Radio") != -1,
			"the mixer has Effects, Music and Radio buses")
	var p3 := AudioStreamPlayer3D.new()
	var p2 := AudioStreamPlayer.new()
	root.add_child(p3)
	root.add_child(p2)
	_check(p3.bus == &"Effects" and p2.bus == &"Effects", "new sound players go to the Effects bus")
	var music := AudioStreamPlayer.new()
	music.bus = &"Music"
	root.add_child(music)
	_check(music.bus == &"Music", "a player already on Music stays there")
	p3.queue_free()
	p2.queue_free()
	music.queue_free()
	GameSettings.effects_volume = 0.5
	GameSettings.apply()
	_check(absf(AudioBuses.volume_db("Effects") - linear_to_db(0.5)) < 0.01, "the Effects slider sets the Effects bus volume")
	GameSettings.effects_volume = 0.0
	GameSettings.apply()
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")), "Effects at zero mutes it")

	# --- Subtitles -------------------------------------------------------
	GameSettings.subtitles = false
	_check(Radio.voice_for("start") != null and not Radio.shows_subtitle("start"), "subtitles off: voiced lines play without text")
	_check(Radio.shows_subtitle("no_such_voice_line"), "subtitles off: lines with no voice still show as text")
	GameSettings.subtitles = true
	_check(Radio.shows_subtitle("start"), "subtitles on: voiced lines show their text")

	GameSettings.subtitles = saved_subtitles
	GameSettings.effects_volume = saved_effects
	GameSettings.apply()

	# --- Settings panel --------------------------------------------------
	var panel := SettingsPanel.new()
	root.add_child(panel)
	await _frames(1)
	var texts := []
	for l in panel.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	for c in panel.find_children("*", "CheckButton", true, false):
		texts.append((c as CheckButton).text)
	_check("Music" in texts and "Radio voices" in texts and "Radio subtitles" in texts, "Settings has Music, Radio voices and subtitles")
	panel.queue_free()

	# --- Menu: version and credits ----------------------------------------
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var labels := menu.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check(labels.any(func(t: String) -> bool: return "v0." in t), "the menu shows the version number")
	var credits_button: Array = menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Credits")
	_check(credits_button.size() == 1, "the menu has a Credits button")
	(credits_button[0] as Button).pressed.emit()
	await _frames(1)
	var credits: Credits = menu._credits
	_check(credits.visible and not menu._buttons.visible, "Credits opens the credits page")
	var credit_text := credits.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check("Soldier Cole" in credit_text and "Soundza" in " ".join(credit_text), "it credits the asset packs")
	credits.close()
	_check(menu._buttons.visible, "Back returns to the menu buttons")
	menu.queue_free()
	await _frames(1)

	# --- Next mission ----------------------------------------------------
	ScoreBoard.path = "user://test_scores_flow.cfg"
	ScoreBoard.clear()
	ScoreBoard.set_unlock_all(false)
	Mission.selected = 0
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	main.player.controls_enabled = false
	main.player.is_dead = true
	main._end_round("KILLED IN ACTION")
	await _frames(1)
	_check(main.hud.next_mission_text() == "", "no Next mission button after a loss")
	main.queue_free()
	await _frames(2)
	paused = false

	Mission.selected = 0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	main.player.controls_enabled = false
	main.mission.done = true
	main._end_round("MISSION COMPLETE")
	await _frames(1)
	_check("Hold the Line" in main.hud.next_mission_text(), "win Mission 1: the results screen offers 'Next: Mission 2: Hold the Line'")
	main.next_mission()
	await _frames(4)
	var lobby := current_scene as Lobby
	_check(lobby != null and lobby.selected == 1, "Next mission opens the lobby on Mission 2")
	_check(Lobby.preselect == -1, "and only once: the next lobby picks as usual")

	# --- Loading screen --------------------------------------------------
	ScoreBoard.set_unlock_all(true)
	LoadingScreen.go(self, 2)
	await _frames(3)
	var loading := current_scene as LoadingScreen
	_check(loading != null, "Deploy goes through the loading screen")
	if loading:
		_check("Night Eyes" in (loading.find_child("Title", true, false) as Label).text, "it shows the mission's name")
		var tip_text := (loading.find_child("Tip", true, false) as Label).text
		_check(not "{" in tip_text and tip_text.begins_with("Tip: "), "and a tip with your own keys filled in")
		_check(LoadingScreen.paths_for(2).size() == 3, "it loads the game scene, the map and the mission script")
	var started := false
	for i in 600:
		await process_frame
		if current_scene is Main:
			started = true
			break
	_check(started, "then the mission starts by itself")
	if started:
		await _frames(5)
		_check((current_scene as Main).director != null and (current_scene as Main).catalog_index == 2, "with Mission 3's script running")

	# --- Demo: Act 1 only -----------------------------------------------
	Campaign.force_demo = true
	MissionCatalog.reload()
	_check(Campaign.available(5) and not Campaign.available(6), "the demo plays Missions 1 to 6 only")
	var demo_lobby: Lobby = load(Lobby.SCENE).instantiate()
	root.add_child(demo_lobby)
	await _frames(2)
	_check("[full game]" in demo_lobby._mission_buttons[6].text and not "[full game]" in demo_lobby._mission_buttons[5].text, "the lobby marks Act 2 on as 'full game'")
	demo_lobby.select_mission(8)
	_check(demo_lobby._briefing.text.begins_with("In the full game"), "and says so in the briefing")
	demo_lobby.queue_free()
	Campaign.force_demo = false
	MissionCatalog.reload()

	ScoreBoard.clear()
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
