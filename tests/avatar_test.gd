extends SceneTree
## Headless test for your own soldier (avatar): the saved look, the Soldier
## page in Settings and the lobby, your body and third-person view, and how
## co-op team mates see you.
## Run: godot --headless --path . -s tests/avatar_test.gd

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


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	ScoreBoard.path = "user://test_avatar_scores.cfg"
	Avatar.path = "user://test_avatar.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Avatar.path))
	Avatar.load_saved()
	_check(Avatar.body == "cole" and Avatar.armband == "green", "a new player starts as the standard soldier")

	# The look, saved and checked.
	Avatar.apply_dict({"body": "blake", "uniform": "desert", "armband": "yellow", "callsign": "  Viking  "})
	Avatar.save()
	Avatar.apply_dict({"body": "cole", "uniform": "standard", "armband": "green", "callsign": "x"})
	Avatar.load_saved()
	_check(Avatar.body == "blake" and Avatar.uniform == "desert" and Avatar.armband == "yellow" and Avatar.callsign == "Viking",
			"your soldier is saved and comes back next time")
	Avatar.apply_dict({"body": "tank", "uniform": 5, "armband": "white"})
	_check(Avatar.body == "cole" and Avatar.uniform == "standard" and Avatar.armband == "green", "unknown bodies and colours fall back to the standard ones (white stays the medics')")
	var look := Coop.clean_look({"body": "blake", "uniform": "winter", "armband": "red", "callsign": "A very long call sign indeed"})
	_check(look["body"] == "blake" and look["uniform"] == "winter" and look["callsign"].length() <= 16 and Avatar.body == "cole",
			"a team mate's look is cleaned up without touching yours")

	# Bodies.
	var stage := Node3D.new()
	root.add_child(stage)
	var blake := Avatar.make_model({"body": "blake", "uniform": "night", "armband": "orange"})
	stage.add_child(blake)
	await _frames(3)
	blake.play_aim()
	await _frames(2)
	var shirt := blake.find_child("Blake_visual", true, false) as MeshInstance3D
	_check(shirt != null and shirt.material_override is ShaderMaterial and blake.is_armed(), "the field-shirt body dresses in your colour and holds the rifle")
	var cole := Avatar.make_model({"body": "cole", "uniform": "desert"})
	stage.add_child(cole)
	await _frames(2)
	var tinted := false
	for mi: MeshInstance3D in cole.find_children("*", "MeshInstance3D", true, false):
		var m: Material = mi.material_override
		if m == null and mi.mesh and mi.mesh.get_surface_count() > 0:
			m = mi.get_surface_override_material(0)
		if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_color.r > 1.0:
			tinted = true
	_check(tinted, "the assault body takes the uniform colour too")
	stage.queue_free()

	# The Soldier page in Settings.
	var settings: SettingsPanel = load("res://scripts/settings_panel.gd").new()
	root.add_child(settings)
	await _frames(2)
	settings.show_avatar()
	await _frames(2)
	var panel := settings.find_child("SoldierPage", true, false) as AvatarPanel
	_check(panel != null and settings.is_avatar_open(), "Settings has a Your soldier page")
	panel.pick(1, 3, 1)
	panel.set_callsign("Hawk")
	await _frames(2)
	_check(Avatar.body == "blake" and Avatar.uniform == "urban" and Avatar.armband == "blue" and Avatar.callsign == "Hawk" and Coop.my_name == "Hawk",
			"picking on the page changes your soldier and your co-op name")
	_check(panel.preview_model() != null and panel.preview_model().body == "blake", "the preview shows the body you picked")
	var cfg := ConfigFile.new()
	cfg.load(Avatar.path)
	_check(cfg.get_value("avatar", "look", {}).get("callsign", "") == "Hawk", "and it's saved straight away")
	settings._on_back()
	_check(not settings.is_avatar_open(), "Back returns to the settings")
	settings.queue_free()

	# The lobby.
	var lobby: Lobby = load(Lobby.SCENE).instantiate()
	root.add_child(lobby)
	current_scene = lobby
	await _frames(3)
	lobby.open_soldier()
	await _frames(2)
	_check(lobby.is_soldier_open() and lobby.find_child("SoldierPage", true, false) != null, "the lobby opens the Soldier page too")
	lobby.close_soldier()
	_check(not lobby.is_soldier_open(), "and closes it")
	lobby.queue_free()
	await _frames(2)

	# In a mission: your body and third person.
	Main.squad_enabled = false
	Mission.selected = 0
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	var player := main.player
	var body := player.body_model
	_check(body != null and body.body == "blake", "you have a body in the mission, dressed as you picked")
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	_check(not meshes.is_empty() and meshes.all(func(m: MeshInstance3D) -> bool: return m.layers == Player.BODY_LAYER) \
			and player.camera.cull_mask & Player.BODY_LAYER == 0, "your own eyes don't see it in first person")
	player.set_third_person(true)
	await _frames(3)
	var tp := player.get_node("ThirdPersonCamera") as Camera3D
	var behind := (tp.global_position - player.head.global_position).dot(-player.head.global_basis.z)
	_check(tp.current and behind < -1.0, "F5: the camera moves behind you (%.1f m)" % -behind)
	_check(tp.cull_mask & Player.VIEW_LAYER == 0 and tp.cull_mask & Player.BODY_LAYER != 0, "third person shows your body, not the first-person gun")
	player.set_third_person(false)
	await _frames(2)
	_check(player.camera.current, "F5 again: back in your own eyes")
	player.damage(1000.0)
	await _frames(1)
	_check(player._body_dead, "your body falls when you die")
	player.respawn(player.global_transform, {})
	await _frames(2)
	_check(not player._body_dead and player.body_model != null and is_instance_valid(player.body_model), "and is back on its feet at a checkpoint")

	# Co-op: a team mate as they dressed.
	var r := RemoteSoldier.new()
	r.callsign = "Viking"
	r.look = {"body": "blake", "uniform": "winter", "armband": "red"}
	main.add_child(r)
	await _frames(2)
	var rm := r.find_children("*", "SoldierModel", true, false)
	_check(not rm.is_empty() and (rm[0] as SoldierModel).body == "blake", "co-op team mates see you as you dressed")

	main.queue_free()
	Main.squad_enabled = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Avatar.path))
	await _frames(3)
	print("OK: 0 failure(s)" if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
