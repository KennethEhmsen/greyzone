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

	radio.queue_free()
	truck.queue_free()
	house.queue_free()
	mound.queue_free()
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	await process_frame
	quit(1 if _failures > 0 else 0)
