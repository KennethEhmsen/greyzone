extends SceneTree
## Generates the Terrain3D ground for the forest and river map
## (scenes/maps/forest_river.tscn) from scripts/maps/river_layout.gd and saves
## it to res://terrain/river_data. Uses the same textures and material as
## the farmland map (res://terrain/terrain_assets.tres / terrain_material.tres).
##
## Run: godot --headless --path . -s tools/build_river_terrain.gd
## Warning: this overwrites res://terrain/river_data, including anything you
## sculpted or painted there in the editor.

const DATA_DIR := "res://terrain/river_data"
const ORIGIN := Vector2i(-384, -512)   ## world x/z of the images' top-left pixel
const SIZE := 768                      ## metres (1 pixel = 1 m), 3 x 3 regions of 256 m

enum Tex { GRASS, MUD, EARTH }


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA_DIR))
	for f in DirAccess.get_files_at(DATA_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DATA_DIR + "/" + f))
	var terrain: Terrain3D = ClassDB.instantiate("Terrain3D")
	terrain.region_size = 256
	terrain.assets = load("res://terrain/terrain_assets.tres")
	terrain.material = load("res://terrain/terrain_material.tres")
	root.add_child(terrain)
	await process_frame
	terrain.data.import_images(_maps(), Vector3(ORIGIN.x, 0, ORIGIN.y), 0.0, 1.0)
	terrain.data.save_directory(DATA_DIR)
	print("river terrain: %d regions, height range %s" % [terrain.data.get_region_count(), terrain.data.get_height_range()])
	print("start %.2f, river at bridge %.2f, ford %.2f, sawmill %.2f" % [
		terrain.data.get_height(RiverLayout.START),
		terrain.data.get_height(Vector3(RiverLayout.BRIDGE_X, 0, RiverLayout.river_z(RiverLayout.BRIDGE_X))),
		terrain.data.get_height(Vector3(RiverLayout.FORD_X, 0, RiverLayout.river_z(RiverLayout.FORD_X))),
		terrain.data.get_height(Vector3(60, 0, -170))])
	quit()


func _maps() -> Array:
	var hills := RiverLayout.noise()
	var patches := FastNoiseLite.new()
	patches.seed = 515
	patches.frequency = 0.03
	patches.fractal_octaves = 3
	var tint := FastNoiseLite.new()
	tint.seed = 8080
	tint.frequency = 0.01
	tint.fractal_octaves = 3
	var height := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var control := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var color := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for py in SIZE:
		for px in SIZE:
			var x := float(ORIGIN.x + px)
			var z := float(ORIGIN.y + py)
			var h := RiverLayout.height(x, z, hills)
			height.set_pixel(px, py, Color(h, 0, 0))
			# Mud on the road, the river bed and banks and in the clearings;
			# forest floor elsewhere is grass with dry, leafy patches.
			var mud := 0.0
			mud = maxf(mud, 1.0 - smoothstep(RiverLayout.ROAD_HALF_WIDTH - 0.5, RiverLayout.ROAD_HALF_WIDTH + 1.5, RiverLayout.road_distance(x, z)))
			mud = maxf(mud, 1.0 - smoothstep(RiverLayout.RIVER_HALF_WIDTH + 1.0, RiverLayout.RIVER_HALF_WIDTH + 4.0, RiverLayout.river_offset(x, z)))
			var c := RiverLayout.clearing_at(x, z)
			if not c.is_empty():
				mud = maxf(mud, 0.45 * (1.0 - smoothstep(c[2] * 0.4, float(c[2]), Vector2(x, z).distance_to(Vector2(c[0], c[1])))))
			var overlay := Tex.MUD
			var blend := mud
			if mud < 0.05:
				overlay = Tex.EARTH
				blend = smoothstep(-0.1, 0.5, patches.get_noise_2d(x, z)) * 0.9
			var steep := h > 4.0 and RiverLayout._distance_outside(Vector2(x, z)) > 20.0
			var bits: int = Terrain3DUtil.enc_base(Tex.GRASS) | Terrain3DUtil.enc_overlay(overlay) \
					| Terrain3DUtil.enc_blend(int(blend * 255.0)) | Terrain3DUtil.enc_auto(steep)
			control.set_pixel(px, py, Color(Terrain3DUtil.as_float(bits), 0, 0))
			var t := tint.get_noise_2d(x, z) * 0.5 + 0.5
			# Darker, greener under the trees than out in the farmland.
			color.set_pixel(px, py, Color(0.72, 0.8, 0.66).lerp(Color(0.95, 0.95, 0.82), t))
	return [height, control, color]
