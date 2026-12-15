extends SceneTree
## Headless test for the music player (theme in menus, combat music that
## comes and goes in missions, ducking under the radio) and for the voiced
## radio lines of Missions 3-20.
## Run: godot --headless --path . -s tests/music_test.gd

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


func _player_of(m: Music, track: String) -> AudioStreamPlayer:
	for p in m._players:
		if p.playing and p.get_meta("track", "") == track:
			return p
	return null


func _run() -> void:
	GameSettings.ensure_loaded()
	GameSettings.apply()

	# --- Tracks ------------------------------------------------------------
	for track in Music.TRACKS:
		var s := load(Music.TRACKS[track]) as AudioStream
		_check(s != null and s.get_length() > 60.0, "the %s track loads and is over a minute long" % track)

	# --- Menus: the theme ----------------------------------------------------
	Music.play(self, Music.THEME)
	await _frames(3)
	var m := Music.get_node_in(self)
	_check(m.get_parent() == root, "the music node lives under the root, so it survives scene changes")
	_check(m.audible_track() == Music.THEME, "menus play the theme")
	var theme := _player_of(m, Music.THEME)
	_check(theme != null and theme.bus == AudioBuses.MUSIC, "on the Music bus")
	m._process(Music.FADE_SECONDS + 0.5)
	_check(theme != null and absf(theme.volume_db - Music.GAIN[Music.THEME]) < 0.5, "and fades up to its level")
	Music.play(self, Music.THEME)
	_check(_player_of(m, Music.THEME) == theme, "asking for the theme again doesn't restart it")

	# --- Missions: quiet until there's fighting -----------------------------
	Music.mission(self)
	m._process(Music.FADE_SECONDS + 0.5)
	_check(m.audible_track() == Music.NONE and _player_of(m, Music.THEME) == null, "a mission starts with the theme faded out")
	Music.pulse(self)
	m._process(Music.FADE_SECONDS + 0.5)
	var combat := _player_of(m, Music.COMBAT)
	_check(m.audible_track() == Music.COMBAT and combat != null, "fighting brings in the combat track")
	_check((combat.stream as AudioStreamOggVorbis).loop, "which loops")
	var full := combat.volume_db
	Music.duck(self, true)
	m._process(1.0)
	_check(combat.volume_db < full - 5.0, "it ducks under radio messages")
	Music.duck(self, false)
	m._process(1.0)
	_check(absf(combat.volume_db - full) < 0.5, "and comes back after them")
	m._process(Music.CALM_SECONDS * 0.5)
	Music.pulse(self)
	m._process(Music.CALM_SECONDS * 0.6)
	_check(m.audible_track() == Music.COMBAT, "more fighting keeps it going")
	m._process(Music.CALM_SECONDS * 0.6)
	m._process(Music.FADE_SECONDS + 0.5)
	_check(m.audible_track() == Music.NONE and _player_of(m, Music.COMBAT) == null, "and it fades out once things go quiet")
	Music.play(self, Music.THEME)
	Music.pulse(self)
	_check(m.current == Music.THEME, "the results screen and menus ignore combat pulses")

	# --- Radio voices for the campaign ------------------------------------
	var re := RegEx.create_from_string("\"(m\\d\\d_\\w+)\"\\s*:\\s*\"")
	var ids: Array[String] = []
	var dir := DirAccess.open("res://scripts/missions")
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var text := FileAccess.get_file_as_string("res://scripts/missions/" + f)
		for hit in re.search_all(text):
			if not hit.get_string(1) in ids:
				ids.append(hit.get_string(1))
	var missing: Array[String] = []
	var pending: Array[String] = []   # Act 5 (Missions 21-25): not recorded yet
	for id in ids:
		if Radio.voice_for(id) == null:
			if int(id.substr(1, 2)) >= 21:
				pending.append(id)
			else:
				missing.append(id)
	if not pending.is_empty():
		print("      not voiced yet (Act 5, plays as text): %d lines" % pending.size())
	_check(ids.size() >= 90, "found the campaign's radio lines (%d)" % ids.size())
	_check(missing.is_empty(), "every line in Missions 3 to 20 has a recorded voice" + ("" if missing.is_empty() else " (missing: %s)" % ", ".join(missing)))
	var longest := 0.0
	for id in ids:
		var v := Radio.voice_for(id)
		if v:
			longest = maxf(longest, v.get_length())
	_check(longest > 0.5 and longest < 15.0, "no voice line runs on (longest %.1f s)" % longest)

	m.queue_free()
	await _frames(2)
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
