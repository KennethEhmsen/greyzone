extends SceneTree
## Headless test for sounds and radio chatter.
## Run: godot --headless --path . -s tests/audio_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _run() -> void:
	var voiced := 0
	for id: String in Radio.LINES:
		var v := Radio.voice_for(id)
		if v and v.get_length() > 1.0 and v.get_length() < 10.0:
			voiced += 1
	_check(voiced == Radio.LINES.size(), "every radio line has a voice clip (%d/%d)" % [voiced, Radio.LINES.size()])

	var radio := Radio.new()
	root.add_child(radio)
	var started: Array[String] = []
	radio.message_started.connect(func(id: String, _text: String) -> void: started.append(id))
	radio.say("start")
	radio.say("start")
	radio.say("contact")
	radio.say("no_such_line")
	_check(started == ["start"] and radio.is_busy(), "radio plays the first message and queues the rest")
	_check(AudioServer.get_bus_index(Radio.BUS) != -1 and AudioServer.get_bus_effect_count(AudioServer.get_bus_index(Radio.BUS)) == 3, "radio voice bus has its filters")
	await create_timer(Radio.voice_for("start").get_length() + 1.2).timeout
	_check(started == ["start", "contact"], "the queued message follows; duplicates and unknown ids are dropped")

	var wind := Sounds.looped(Sounds.AMBIENCE_WIND)
	_check(wind.loop_mode == AudioStreamWAV.LOOP_FORWARD and Sounds.AMBIENCE_WIND.loop_mode != AudioStreamWAV.LOOP_FORWARD, "ambience loops without changing the shared sound")

	var truck: SupplyTruck = load("res://scenes/props/supply_truck.tscn").instantiate()
	root.add_child(truck)
	var house: Node3D = load("res://scenes/props/house.tscn").instantiate()
	root.add_child(house)
	var wall: Node = house.find_children("*", "StaticBody3D", true, false)[1]
	var mound := StaticBody3D.new()
	root.add_child(mound)
	_check(Sounds.impact_for(truck) == Sounds.IMPACT_METAL and Sounds.impact_for(wall) == Sounds.IMPACT_HARD and Sounds.impact_for(mound) == Sounds.IMPACT_DIRT,
			"bullet impacts sound like metal, wall or dirt")

	# Sound pack: everything loads, and footsteps and breaking match the material.
	var pack: Array = Sounds.EXPLOSIONS_SMALL + Sounds.EXPLOSIONS_BIG + Sounds.STEPS_DIRT + Sounds.STEPS_GRASS + Sounds.STEPS_WOOD \
			+ [Sounds.LAND, Sounds.BODY_FALL, Sounds.THROW, Sounds.BREAK_WOOD, Sounds.BREAK_HARD, Sounds.BREAK_METAL, Sounds.BREAK_SOFT, Sounds.UI_CLICK, Sounds.UI_FOCUS]
	for shell: Array in Sounds.ARTILLERY:
		pack.append(shell[0])
	_check(pack.all(func(st: AudioStream) -> bool: return st != null and st.get_length() > 0.04 and st.get_length() < 8.0),
			"all %d sound pack effects load" % pack.size())
	var trench: Node = load("res://scenes/props/trench_segment.tscn").instantiate()
	root.add_child(trench)
	var map: Node3D = load("res://scenes/maps/farmland_village.tscn").instantiate()
	root.add_child(map)
	await process_frame
	var terrain := map.find_child("Terrain3D", true, false)
	var floor_body: Node = house.find_children("*", "StaticBody3D", true, false)[0]
	_check(Sounds.ground_at(floor_body, Vector3.ZERO, terrain) == Sounds.Ground.WOOD
			and Sounds.ground_at(trench.find_children("*", "StaticBody3D", true, false)[0], Vector3.ZERO, terrain) == Sounds.Ground.DIRT,
			"footsteps: wooden floors in houses, dirt in trenches")
	_check(Sounds.ground_at(null, Vector3(0, 0, -95), terrain) == Sounds.Ground.DIRT
			and Sounds.ground_at(null, Vector3(-60, 0, -130), terrain) == Sounds.Ground.GRASS,
			"footsteps: mud in the village, grass in the open field")
	var fence: Node = load("res://scenes/props/fence.tscn").instantiate()
	root.add_child(fence)
	var bale: Node = load("res://scenes/props/hay_bale.tscn").instantiate()
	root.add_child(bale)
	_check(Sounds.break_for(fence) == Sounds.BREAK_WOOD and Sounds.break_for(wall) == Sounds.BREAK_HARD
			and Sounds.break_for(truck) == Sounds.BREAK_METAL and Sounds.break_for(bale) == Sounds.BREAK_SOFT,
			"breaking sounds: wood cracks, walls thump, metal clatters, hay thuds")
	var button := Button.new()
	root.add_child(button)
	Sounds.hook_button(button)
	var players_before := root.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer).size()
	paused = true
	button.pressed.emit()
	var ui_players := root.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer)
	_check(ui_players.size() == players_before + 1 and (ui_players[-1] as AudioStreamPlayer).playing, "menu buttons click, even while paused")
	paused = false

	for n: Node in [trench, map, fence, bale, button]:
		n.queue_free()
	radio.queue_free()
	truck.queue_free()
	house.queue_free()
	mound.queue_free()
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await process_frame
	quit(1 if _failures > 0 else 0)
