extends SceneTree
## Checks a generated map's navigation: a path from the start to every named
## spot, uncapped. Lists spots whose path stops short (a seam or a gap).
## godot --headless --path . -s tools/check_map_paths.gd -- m03_steppe ...
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	for id in OS.get_cmdline_user_args():
		var t := Time.get_ticks_msec()
		var lv: GenLevel = (load("res://scenes/maps/%s.tscn" % id) as PackedScene).instantiate()
		root.add_child(lv)
		var load_ms := Time.get_ticks_msec() - t
		var map := lv.get_world_3d().navigation_map
		var from := NavigationServer3D.map_get_closest_point(map, lv.player_start)
		var bad := []
		var n := 0
		for m in lv.get_node("Markers").get_children():
			var to := NavigationServer3D.map_get_closest_point(map, (m as Node3D).global_position)
			if to.distance_to((m as Node3D).global_position) > 3.0:
				continue   # spot not on the mesh (inside something): not a seam question
			var q := NavigationPathQueryParameters3D.new()
			q.map = map
			q.start_position = from
			q.target_position = to
			q.path_search_max_polygons = 200000
			var res := NavigationPathQueryResult3D.new()
			NavigationServer3D.query_path(q, res)
			var path := res.path
			n += 1
			if path.is_empty() or path[path.size() - 1].distance_to(to) > 2.0:
				bad.append("%s(%.0f)" % [m.name, -1.0 if path.is_empty() else path[path.size() - 1].distance_to(to)])
		print("%s: load %d ms, %d paths, short: %s" % [id, load_ms, n, bad])
		lv.free()
		await process_frame
	quit()
