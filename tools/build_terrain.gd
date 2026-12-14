extends SceneTree
## Generates the Terrain3D landscape around the Mission 1 map and saves it
## to res://terrain/. The battlefield itself stays perfectly flat (height 0)
## so the props sit on it; hills and ridges rise beyond it.
##
## Run: godot --headless --path . -s tools/build_terrain.gd
## Warning: this overwrites res://terrain/data, including any sculpting or
## painting you did in the editor. After the first run, edit the terrain in
## the editor with the Terrain3D tools instead.

const DATA_DIR := "res://terrain/data"
const ORIGIN := Vector2i(-384, -444)    ## world x/z of the images' top-left pixel
const SIZE := 768                       ## metres (1 pixel = 1 m), 3 x 3 regions of 256 m
const PLAY := Rect2(-90, -165, 180, 195) ## flat battlefield: x -90..90, z -165..30
const BLEND := 60.0                     ## metres over which the hills rise from the flat
const ROADS := [Vector2(0, 10), Vector2(-3, -20), Vector2(2, -45), Vector2(-2, -72)]

enum Tex { GRASS, MUD, EARTH }


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA_DIR))
	for f in DirAccess.get_files_at(DATA_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DATA_DIR + "/" + f))

	var terrain: Terrain3D = ClassDB.instantiate("Terrain3D")
	terrain.region_size = 256
	terrain.assets = _assets()
	terrain.material = _material()
	root.add_child(terrain)
	await process_frame
	# Shader parameters only stick once the material has compiled its shader inside a Terrain3D.
	# The auto shader puts the base texture on slopes and the overlay on flat ground.
	terrain.material.set_shader_param("auto_base_texture", Tex.EARTH)
	terrain.material.set_shader_param("auto_overlay_texture", Tex.GRASS)
	terrain.material.set_shader_param("auto_slope", 1.0)

	var images := _maps()
	terrain.data.import_images(images, Vector3(ORIGIN.x, 0, ORIGIN.y), 0.0, 1.0)
	terrain.data.save_directory(DATA_DIR)
	ResourceSaver.save(terrain.assets, "res://terrain/terrain_assets.tres")
	ResourceSaver.save(terrain.material, "res://terrain/terrain_material.tres")
	print("terrain: %d regions, height range %s" % [terrain.data.get_region_count(), terrain.data.get_height_range()])
	print("height at trench %.3f, village %.3f, far north %.1f" % [
		terrain.data.get_height(Vector3(0, 0, 0)), terrain.data.get_height(Vector3(0, 0, -95)), terrain.data.get_height(Vector3(0, 0, -300))])
	quit()


func _assets() -> Terrain3DAssets:
	var assets: Terrain3DAssets = ClassDB.instantiate("Terrain3DAssets")
	# ambientCG Ground037 (CC0) and two gradings of it, see tools/make_terrain_textures.py.
	var defs := [["Grass", "grass", 0.3], ["Mud", "mud", 0.35], ["Dry grass", "earth", 0.25]]
	for i in defs.size():
		var t: Terrain3DTextureAsset = ClassDB.instantiate("Terrain3DTextureAsset")
		t.name = defs[i][0]
		t.albedo_texture = load("res://assets/terrain/%s_albedo_height.png" % defs[i][1])
		t.normal_texture = load("res://assets/terrain/%s_normal_rough.png" % defs[i][1])
		t.uv_scale = defs[i][2]
		t.detiling_rotation = 0.3
		assets.set_texture_asset(i, t)
	return assets


func _material() -> Terrain3DMaterial:
	var mat: Terrain3DMaterial = ClassDB.instantiate("Terrain3DMaterial")
	mat.auto_shader_enabled = true
	mat.macro_variation_enabled = true
	mat.world_background = 1   # flat beyond the generated regions; the fog hides the edge
	return mat


## Height, control and colour maps for the whole area.
func _maps() -> Array:
	var hills := FastNoiseLite.new()
	hills.seed = 2026
	hills.frequency = 0.006
	hills.fractal_octaves = 4
	var churn := FastNoiseLite.new()
	churn.seed = 77
	churn.frequency = 0.08
	var patches := FastNoiseLite.new()   # dry, sun-bleached patches in the grass
	patches.seed = 913
	patches.frequency = 0.025
	patches.fractal_octaves = 3
	var tint := FastNoiseLite.new()      # broad shifts in the grass colour
	tint.seed = 4242
	tint.frequency = 0.012
	tint.fractal_octaves = 3

	var height := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var control := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	var color := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	color.fill(Color.WHITE)
	for py in SIZE:
		for px in SIZE:
			var p := Vector2(ORIGIN.x + px, ORIGIN.y + py)
			var outside := _distance_outside(p)
			var rise := smoothstep(0.0, BLEND, outside)
			var h := 0.0
			if rise > 0.0:
				var n := hills.get_noise_2d(p.x, p.y) * 0.5 + 0.5
				var ridge := smoothstep(-200.0, -320.0, p.y) * 14.0   # a ridge line to the north
				h = rise * (2.0 + n * 16.0 + ridge)
			height.set_pixel(px, py, Color(h, 0, 0))

			var mud := _mud_amount(p, churn)
			var overlay := Tex.MUD
			var blend := mud
			if mud < 0.05:
				# Away from the mud, blend in dry grass where the patch noise is high.
				overlay = Tex.EARTH
				blend = smoothstep(0.05, 0.45, patches.get_noise_2d(p.x, p.y)) * 0.85
			var bits: int = Terrain3DUtil.enc_base(Tex.GRASS) | Terrain3DUtil.enc_overlay(overlay) \
					| Terrain3DUtil.enc_blend(int(blend * 255.0)) | Terrain3DUtil.enc_auto(rise > 0.2)
			control.set_pixel(px, py, Color(Terrain3DUtil.as_float(bits), 0, 0))
			var t := tint.get_noise_2d(p.x, p.y) * 0.5 + 0.5
			color.set_pixel(px, py, Color(0.86, 0.9, 0.8).lerp(Color(1.08, 1.04, 0.92), t).clamp(Color(0, 0, 0, 0), Color(1, 1, 1, 1)))
	return [height, control, color]


func _distance_outside(p: Vector2) -> float:
	var dx := maxf(maxf(PLAY.position.x - p.x, p.x - PLAY.end.x), 0.0)
	var dz := maxf(maxf(PLAY.position.y - p.y, p.y - PLAY.end.y), 0.0)
	return Vector2(dx, dz).length()


## 0 = grass, 1 = mud. Mud along the trench line, the track and the village,
## plus churned patches in no man's land.
func _mud_amount(p: Vector2, churn: FastNoiseLite) -> float:
	var m := 0.0
	m = maxf(m, _box_mask(p, Rect2(-52, -5, 104, 16), 3.0))        # trench line
	m = maxf(m, _box_mask(p, Rect2(-32, -112, 64, 40), 5.0))       # village
	for i in ROADS.size() - 1:
		var d := Geometry2D.get_closest_point_to_segment(p, ROADS[i], ROADS[i + 1]).distance_to(p)
		m = maxf(m, 1.0 - smoothstep(1.5, 3.0, d))
	if p.y < -5.0 and p.y > -75.0 and absf(p.x) < 60.0:
		m = maxf(m, smoothstep(0.35, 0.7, churn.get_noise_2d(p.x, p.y)) * 0.8)
	return clampf(m, 0.0, 1.0)


func _box_mask(p: Vector2, r: Rect2, soft: float) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return 1.0 - smoothstep(0.0, soft, Vector2(dx, dz).length())
