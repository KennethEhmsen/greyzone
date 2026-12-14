extends SceneTree
## Generates the Terrain3D ground for the rail junction map
## (scenes/maps/rail_junction.tscn) from scripts/maps/rail_layout.gd and saves
## it to res://terrain/rail_data. Uses the same textures and material as
## the farmland map (res://terrain/terrain_assets.tres / terrain_material.tres).
##
## Run: godot --headless --path . -s tools/build_rail_terrain.gd
## Warning: this overwrites res://terrain/rail_data, including anything you
## sculpted or painted there in the editor.

const DATA_DIR := "res://terrain/rail_data"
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
	print("rail terrain: %d regions, height range %s" % [terrain.data.get_region_count(), terrain.data.get_height_range()])
	print("start %.2f, yard %.2f, elevator %.2f" % [
		terrain.data.get_height(RailLayout.START),
		terrain.data.get_height(Vector3(0, 0, -110)),
		terrain.data.get_height(Vector3(-84, 0, -178))])
	quit()


func _maps() -> Array:
	var hills := RailLayout.noise()
	var patches := FastNoiseLite.new()
	patches.seed = 717
	patches.frequency = 0.03
	patches.fractal_octaves = 3
	var tint := FastNoiseLite.new()
	tint.seed = 9090
	tint.frequency = 0.01
	tint.fractal_octaves = 3
	var height := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var control := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var color := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for py in SIZE:
		for px in SIZE:
			var x := float(ORIGIN.x + px)
			var z := float(ORIGIN.y + py)
			var h := RailLayout.height(x, z, hills)
			height.set_pixel(px, py, Color(h, 0, 0))
			# The yard is trodden earth and ballast, darkest along the tracks
			# and the road; the fields around it are grass with dry patches.
			var yard := 1.0 - smoothstep(0.0, 6.0, RailLayout.outside_yard(x, z))
			var mud := yard * lerpf(0.55, 0.8, patches.get_noise_2d(x, z) * 0.5 + 0.5)
			if RailLayout.on_track(x, z, 2.6):
				mud = 1.0
			mud = maxf(mud, 1.0 - smoothstep(RailLayout.ROAD_HALF_WIDTH - 0.5, RailLayout.ROAD_HALF_WIDTH + 1.5, RailLayout.road_distance(x, z)))
			var overlay := Tex.MUD
			var blend := mud
			if mud < 0.05:
				overlay = Tex.EARTH
				blend = smoothstep(-0.1, 0.5, patches.get_noise_2d(x, z)) * 0.9
			var steep := h > 5.0 and RailLayout._distance_outside(Vector2(x, z)) > 20.0
			var bits: int = Terrain3DUtil.enc_base(Tex.GRASS) | Terrain3DUtil.enc_overlay(overlay) \
					| Terrain3DUtil.enc_blend(int(blend * 255.0)) | Terrain3DUtil.enc_auto(steep)
			control.set_pixel(px, py, Color(Terrain3DUtil.as_float(bits), 0, 0))
			var t := tint.get_noise_2d(x, z) * 0.5 + 0.5
			# Drier and paler than the river woods: an autumn junction.
			color.set_pixel(px, py, Color(0.82, 0.8, 0.68).lerp(Color(1.0, 0.95, 0.8), t))
	return [height, control, color]
