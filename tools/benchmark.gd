extends SceneTree
## Benchmark: plays the first seconds of one mission per map and reports
## frame times, draw calls and what's in the scene, so you can see which map
## is heavy and what Graphics quality does to it.
##
## Run on your PC (with the window, so the GPU counts):
##   godot --path . -s tools/benchmark.gd
##   godot --path . -s tools/benchmark.gd -- --quality 0 --seconds 20
## Results print and go to user://benchmark.txt (Project > Open User Data Folder).
## Headless runs (--headless) measure the CPU side only: scripts and physics.

## Campaign index per map: Tree Line (farmland), Tower Block (city),
## Silent Crossing (forest and river), Lost Patrol (rail junction).
const RUNS := [[0, "Farmland"], [8, "City"], [12, "Forest and river"], [16, "Rail junction"]]

var _seconds := 12.0
var _lines := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var args := OS.get_cmdline_user_args()
	var only := -1
	for i in args.size():
		match args[i]:
			"--quality":
				GameSettings.quality = clampi(int(args[i + 1]), 0, 3)
			"--seconds":
				_seconds = maxf(2.0, float(args[i + 1]))
			"--map":
				only = int(args[i + 1])
	GameSettings.apply()
	var headless := DisplayServer.get_name() == "headless"
	_out("Grey Zone benchmark  v%s  quality %s  %s  %.0f s per map" % [
		ProjectSettings.get_setting("application/config/version", "?"),
		GameSettings.QUALITY_NAMES[GameSettings.quality],
		"CPU only (headless)" if headless else RenderingServer.get_video_adapter_name(), _seconds])
	_out("%-18s %8s %8s %8s %8s %8s %8s %8s" % ["map", "avg ms", "1% ms", "script", "physics", "draws", "nodes", "meshes"])
	_out("(avg and 1% are whole frames; script and physics are ms per frame at the end of the run)")
	for k in RUNS.size():
		if only >= 0 and k != only:
			continue
		await _bench(RUNS[k][0], RUNS[k][1])
	var f := FileAccess.open("user://benchmark.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lines) + "\n")
	quit(0)


func _bench(index: int, label: String) -> void:
	Mission.selected = index
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30:   # let it settle: navmesh bakes, first shaders
		await process_frame
	main.player.controls_enabled = false
	main.player.is_dead = false
	var frames: Array[float] = []
	var script_ms := 0.0
	var physics_ms := 0.0
	var draws := 0
	var start := Time.get_ticks_usec()
	var last := start
	var yaw := main.player.rotation.y
	while Time.get_ticks_usec() - start < int(_seconds * 1.0e6):
		# Turn slowly on the spot so every direction gets drawn.
		main.player.rotation.y = yaw + (Time.get_ticks_usec() - start) / 1.0e6 * 0.6
		main.player.health = main.player.max_health
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	# The engine refreshes these once a second, so read them at the end:
	# the steady state, not the load.
	script_ms = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	physics_ms = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var n := maxi(frames.size(), 1)
	var total := 0.0
	for t in frames:
		total += t
	frames.sort()
	var worst := frames[clampi(int(n * 0.99), 0, n - 1)] if not frames.is_empty() else 0.0
	var meshes := main.find_children("*", "MeshInstance3D", true, false).size() + main.find_children("*", "MultiMeshInstance3D", true, false).size()
	_out("%-18s %8.1f %8.1f %8.1f %8.1f %8d %8d %8d" % [label, total / n, worst, script_ms, physics_ms, draws,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), meshes])
	main.queue_free()
	current_scene = null
	paused = false
	for i in 5:
		await process_frame


func _out(line: String) -> void:
	print(line)
	_lines.append(line)
