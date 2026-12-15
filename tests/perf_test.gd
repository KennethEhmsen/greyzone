extends SceneTree
## Headless test for the performance pass: draw distances by quality, and no
## long stalls on the city map (the civilians' hiding-place search used to
## freeze it for up to 280 ms whenever an enemy fired).
## Run: godot --headless --path . -s tests/perf_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _run() -> void:
	if not InputMap.has_action("fire"):
		root.add_child(load("res://scripts/input_setup.gd").new())
	GameSettings.ensure_loaded()
	var saved_quality := GameSettings.quality
	Mission.selected = Campaign.index_of("m09_tower_block")
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 40:
		await process_frame
	main.player.controls_enabled = false

	# --- Draw distances ---------------------------------------------------
	var n_low := DrawDistance.apply(self, 0)
	_check(n_low > 100, "small city props get a draw distance (%d meshes)" % n_low)
	var small: MeshInstance3D = null
	for level in get_nodes_in_group("level"):
		for mi in (level as Node).find_children("*", "MeshInstance3D", true, false):
			if mi.get_meta(DrawDistance.META, -1) == 0:
				small = mi
				break
		if small:
			break
	_check(small != null and is_equal_approx(small.visibility_range_end, 50.0), "Low: the smallest props stop at 50 m")
	_check(small != null and small.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Low: and cast no shadow")
	DrawDistance.apply(self, 3)
	_check(small != null and is_equal_approx(small.visibility_range_end, 180.0) and small.cast_shadow == small.get_meta(DrawDistance.SHADOW_META), "Ultra: 180 m, shadow back on")
	var soldier_ranged := false
	for e in get_nodes_in_group("enemy"):
		for mi in (e as Node).find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).visibility_range_end > 0.0 and (mi as Node).has_meta(DrawDistance.META):
				soldier_ranged = true
	_check(not soldier_ranged, "soldiers are never cut off by distance")
	var interiors_kept := true
	for b in main.find_children("*", "CityBuilding", true, false):
		for mi in (b as Node).find_children("*", "MeshInstance3D", true, false):
			if mi.get_meta(DrawDistance.META, -2) >= 0 and is_equal_approx((mi as MeshInstance3D).visibility_range_end, CityBuilding.INTERIOR_RANGE):
				interiors_kept = false
	_check(interiors_kept, "building interiors keep their own range")

	# --- Stalls -----------------------------------------------------------
	var t0 := Time.get_ticks_usec()
	for e in get_nodes_in_group("enemy").slice(0, 5):
		Civilian.alarm_near(self, (e as Node3D).global_position, 70.0)
	var alarm_ms := (Time.get_ticks_usec() - t0) / 1000.0
	_check(alarm_ms < 60.0, "five gunshots alarm the civilians in %.1f ms (was up to 280 ms each)" % alarm_ms)
	var worst := 0.0
	for i in 300:
		var a := Time.get_ticks_usec()
		await physics_frame
		worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
	# Shared CI runners and parallel runs are noisy: allow more there.
	var limit := 250.0 if OS.has_environment("CI") or OS.has_environment("GZ_PARALLEL") else 120.0
	_check(worst < limit, "no long stall in 5 s of the city fight (worst frame %.0f ms)" % worst)

	GameSettings.quality = saved_quality
	print("OK: %d failure(s)" % _failures if _failures == 0 else "FAILED: %d failure(s)" % _failures)
	quit(1 if _failures else 0)
