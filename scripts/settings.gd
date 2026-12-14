class_name GameSettings
extends RefCounted
## Player settings, saved to user://settings.cfg.
## On Windows the file lives in %APPDATA%\Godot\app_userdata\Grey Zone Prototype\.
## Static, so any script can read GameSettings.fov without an autoload.

const PATH := "user://settings.cfg"

static var mouse_sensitivity := 0.0022
static var stick_sensitivity := 160.0   ## degrees per second at full right-stick tilt
static var invert_y := false
static var fov := 75.0
static var master_volume := 0.8   ## 0 to 1
static var effects_volume := 1.0  ## guns, explosions, footsteps, ambience
static var music_volume := 0.6
static var radio_volume := 1.0
## Radio lines as text at the bottom of the screen. Lines with no recorded
## voice always show, so nothing is ever lost.
static var subtitles := true
static var fullscreen := false
## 0 Easy, 1 Normal, 2 Hard: how hard enemies hit, how well they aim, and
## whether they throw grenades.
static var difficulty := 1
const DIFFICULTY_NAMES: Array[String] = ["Easy", "Normal", "Hard"]
## 0 Low, 1 Medium, 2 High, 3 Ultra: grass, shadows, ambient occlusion.
static var quality := 2
const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]
static var render_scale := 1.0   ## 0.5 to 1; below 1 the 3D view is upscaled with AMD FSR
static var vsync := true
static var max_fps := 0          ## 0 = no limit
const MAX_FPS_CHOICES: Array[int] = [0, 30, 60, 120, 144]
static var show_fps := false
## Weather.Kind: 0 random, 1 clear, 2 overcast, 3 rain.
static var weather := 0
static var _loaded := false


## Loads the saved settings once and applies them. Safe to call repeatedly.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_settings()
	apply()


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
	stick_sensitivity = cfg.get_value("controls", "stick_sensitivity", stick_sensitivity)
	invert_y = cfg.get_value("controls", "invert_y", invert_y)
	fov = cfg.get_value("video", "fov", fov)
	fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
	master_volume = cfg.get_value("audio", "master_volume", master_volume)
	effects_volume = cfg.get_value("audio", "effects_volume", effects_volume)
	music_volume = cfg.get_value("audio", "music_volume", music_volume)
	radio_volume = cfg.get_value("audio", "radio_volume", radio_volume)
	subtitles = cfg.get_value("audio", "subtitles", subtitles)
	difficulty = clampi(cfg.get_value("game", "difficulty", difficulty), 0, 2)
	quality = clampi(cfg.get_value("video", "quality", quality), 0, 3)
	render_scale = clampf(cfg.get_value("video", "render_scale", render_scale), 0.5, 1.0)
	vsync = cfg.get_value("video", "vsync", vsync)
	max_fps = cfg.get_value("video", "max_fps", max_fps)
	show_fps = cfg.get_value("video", "show_fps", show_fps)
	weather = clampi(cfg.get_value("game", "weather", weather), 0, 3)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "effects_volume", effects_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "radio_volume", radio_volume)
	cfg.set_value("audio", "subtitles", subtitles)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("game", "weather", weather)
	cfg.save(PATH)


## Enemy bullet damage multiplier for the difficulty.
static func enemy_damage_scale() -> float:
	return [0.55, 1.0, 1.5][difficulty]


## Enemy hit-chance multiplier for the difficulty.
static func enemy_accuracy_scale() -> float:
	return [0.7, 1.0, 1.25][difficulty]


## Seconds between grenades from any one rifleman (0 = they don't throw).
static func enemy_grenade_interval() -> float:
	return [0.0, 28.0, 16.0][difficulty]


## Grass round you: [radius in metres, clumps per square metre] for the quality.
static func grass_settings() -> Vector2:
	return [Vector2(18, 3), Vector2(28, 5), Vector2(38, 7), Vector2(50, 8)][quality]


## Pushes volume, window, frame rate and graphics settings to the engine and the
## running level. The player reads sensitivity and FOV every frame.
static func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	AudioBuses.ensure()
	Radio._ensure_bus()
	AudioBuses.set_volume(AudioBuses.EFFECTS, effects_volume)
	AudioBuses.set_volume(AudioBuses.MUSIC, music_volume)
	AudioBuses.set_volume(AudioBuses.RADIO, radio_volume)
	Engine.max_fps = max_fps
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		AudioBuses.hook(tree)
		apply_graphics(tree)


## Quality and render scale for whatever level is loaded.
static func apply_graphics(tree: SceneTree) -> void:
	var vp := tree.root
	vp.scaling_3d_scale = render_scale
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = Viewport.MSAA_2X if quality >= 3 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality >= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][quality], true)
	var scene := tree.current_scene
	if scene == null:
		return
	for env_node in scene.find_children("*", "WorldEnvironment", true, false):
		var env := (env_node as WorldEnvironment).environment
		if env:
			env.ssao_enabled = quality >= 2
			env.glow_enabled = quality >= 1
	for sun in scene.find_children("*", "DirectionalLight3D", true, false):
		(sun as DirectionalLight3D).directional_shadow_max_distance = [80.0, 140.0, 200.0, 300.0][quality]
	var g := grass_settings()
	tree.call_group("grass", "set_quality", g.x, g.y)
	DrawDistance.apply(tree, quality)


## Right-stick look for this frame, in radians: x is yaw, y is pitch.
## A squared response curve gives fine control near the centre.
static func stick_look(delta: float) -> Vector2:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if v == Vector2.ZERO:
		return v
	v = v.normalized() * v.length() * v.length()
	if invert_y:
		v.y = -v.y
	return v * deg_to_rad(stick_sensitivity) * delta
