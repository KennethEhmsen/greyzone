extends SceneTree
## Bakes every navigation tile of a generated map (scenes/maps/<id>.tscn)
## and saves them in res://terrain/maps/<id>/nav_<x>_<z>.res, so the map
## loads without baking. Run after tools/build_maps.gd, in its own process
## (one map per run):
##   godot --headless --path . -s tools/bake_map_nav.gd -- <id>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var spec_id: String = OS.get_cmdline_user_args()[0]
	GenLevel.save_nav = true
	var level: Node3D = (load("res://scenes/maps/%s.tscn" % spec_id) as PackedScene).instantiate()
	root.add_child(level)
	print("%s: %d navigation tiles baked and saved in %d ms" % [spec_id, level.get("baked_tiles"), level.get("bake_ms")])
	quit()
