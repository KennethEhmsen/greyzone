extends SceneTree
## Headless test for the legal and release basics (plan phase 2): the
## third-party notices cover every addon and asset folder, Credits shows the
## full licences (ours and the Godot Engine's), the export presets ship the
## notices and leave dev-only addons out, Settings > About has the terms and
## privacy note, and a crashed run is reported on the next start.
## Run: godot --headless --path . -s tests/legal_test.gd

var _failures := 0

## Asset folders made for this game (no third-party licence needed).
const OWN_ASSETS := ["materials", "shaders", "story", "textures"]
## Addons that are for the editor only and must never ship.
const DEV_ONLY := ["godot_ai"]


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _dirs(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d := DirAccess.open(path)
	if d:
		for name in d.get_directories():
			out.append(name)
	return out


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())

	# L2: notices cover every addon and asset folder.
	var notices := FileAccess.get_file_as_string("res://THIRD_PARTY_NOTICES.txt")
	_check(notices.length() > 2000, "THIRD_PARTY_NOTICES.txt is there")
	var missing: Array = []
	for a in _dirs("res://addons"):
		if a in DEV_ONLY:
			continue
		if not ("addons/" + a) in notices:
			missing.append("addons/" + a)
	for a in _dirs("res://assets"):
		if a in OWN_ASSETS:
			continue
		if not ("assets/" + a) in notices:
			missing.append("assets/" + a)
	_check(missing.is_empty(), "every addon and asset folder is in the notices %s" % [missing])
	_check("Permission is hereby granted" in notices and "Cory Petkovsek" in notices and "Renard Noir" in notices,
		"MIT licences that require their text are copied in full")
	_check("github.com/godot-rust/gdext" in notices and "MPL" in notices, "godot-rust (MPL 2.0) points to its source")
	_check(FileAccess.file_exists("res://assets/ui/fonts/OFL.txt") and "Open Font License" in notices, "the font licence ships")

	# Credits names every pack too.
	var credits := ""
	for line: Array in Credits.lines():
		credits += " ".join(line) + "\n"
	var unnamed: Array = []
	for who in ["Grigory Petrov", "Manneko", "Bluefrost", "Quaternius", "Renard Noir", "ambientCG", "Elbolilloduro",
			"gennai", "Rasmus Andersson", "Soundza", "Suno", "Terrain3D", "godot-rust", "Godot Engine"]:
		if not who in credits:
			unnamed.append(who)
	_check(unnamed.is_empty(), "the Credits page names every pack %s" % [unnamed])

	# L1: Licences page.
	var text := Credits.licence_text()
	_check("THIRD-PARTY NOTICES" in text, "Licences starts with our notices")
	_check(Engine.get_license_text().substr(0, 60) in text, "then the Godot Engine licence")
	_check("FreeType" in text and "LICENCE TEXTS" in text, "and the libraries built into Godot, with their licence texts")
	var c := Credits.new()
	root.add_child(c)
	await _frames(2)
	c.open()
	c.toggle_licences()
	var page := c.find_child("Licences", true, false) as TextEdit
	_check(page != null and page.visible and page.text.length() > 10000, "Credits > Licences shows them (%d characters)" % (page.text.length() if page else 0))
	c.close()
	_check(not page.visible, "and closing Credits goes back to the names")
	c.queue_free()

	# L4: export presets.
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "export presets load")
	var bad: Array = []
	for s in presets.get_sections():
		if s.ends_with(".options") or not presets.has_section_key(s, "exclude_filter"):
			continue
		var name: String = presets.get_value(s, "name")
		var ex: String = presets.get_value(s, "exclude_filter")
		var inc: String = presets.get_value(s, "include_filter")
		for dev in DEV_ONLY:
			if not ("addons/%s/*" % dev) in ex:
				bad.append(name + " ships addons/" + dev)
		if not "THIRD_PARTY_NOTICES.txt" in inc or not "OFL.txt" in inc:
			bad.append(name + " leaves out the licences")
		if not "tests/*" in ex or not "tools/*" in ex:
			bad.append(name + " ships tests or tools")
	_check(bad.is_empty(), "every preset ships the licences and no dev-only files %s" % [bad])
	var workflow := FileAccess.get_file_as_string("res://.github/workflows/build-windows.yml")
	_check("Copy-Item THIRD_PARTY_NOTICES.txt" in workflow, "the Windows build puts the notices beside the .exe")

	# L3: Settings > About.
	var sp := SettingsPanel.new()
	root.add_child(sp)
	await _frames(2)
	sp.show_about()
	await _frames(1)
	var terms := sp.find_child("Terms", true, false) as TextEdit
	_check(sp.is_about_open() and terms != null and terms.is_visible_in_tree(), "Settings > About opens")
	_check(terms != null and "END-USER LICENCE" in terms.text and "does not collect" in terms.text,
		"with the licence terms and the privacy note")
	_check(terms != null and ProjectSettings.globalize_path("user://") in terms.text, "which says where your saves are")
	_check(terms != null and "governed by Danish law" in terms.text and "mandatory laws of the country where you live" in terms.text,
		"under Danish law, keeping consumers' own rights")
	sp._on_back()
	_check(not sp.is_about_open() and sp.visible, "Back returns to the settings")
	sp.queue_free()

	# L5: crash log.
	_check(ProjectSettings.get_setting("debug/file_logging/enable_file_logging", false), "the game writes log files")
	CrashGuard.force = 0
	_check(not CrashGuard.start(self) and not FileAccess.file_exists(CrashGuard.LOCK), "no crash check when run from the editor")
	CrashGuard.force = 1
	CrashGuard.clear()
	_check(not CrashGuard.start(self), "a clean start is not a crash")
	await _frames(1)
	_check(FileAccess.file_exists(CrashGuard.LOCK) and root.has_node("CrashGuard"), "the game marks itself as running")
	root.get_node("CrashGuard").free()
	_check(not FileAccess.file_exists(CrashGuard.LOCK), "closing normally clears the mark")
	# A crash: the mark is left behind.
	var f := FileAccess.open(CrashGuard.LOCK, FileAccess.WRITE)
	f.store_string("crashed")
	f.close()
	_check(CrashGuard.start(self), "the next start notices the crash")
	await _frames(1)
	ScoreBoard.path = "user://test_scores_legal.cfg"
	ScoreBoard.clear()
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(3)
	var notice := menu.find_child("CrashNotice", true, false)
	_check(notice != null, "the menu says the game closed unexpectedly")
	var shown := ""
	if notice:
		for l in notice.find_children("*", "Label", true, false):
			shown += (l as Label).text
	_check(CrashGuard.log_folder() in shown, "and where the log is")
	_check(notice != null and notice.find_children("*", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text == "Open log folder"),
		"with a button that opens the folder")
	if notice:
		(notice as ConfirmBox).answer(false)
	menu.queue_free()
	await _frames(2)
	var menu2: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu2)
	await _frames(3)
	_check(menu2.find_child("CrashNotice", true, false) == null, "it says so only once")
	menu2.queue_free()
	root.get_node("CrashGuard").free()
	CrashGuard.force = -1
	ScoreBoard.clear()

	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
