class_name GameSettings
extends RefCounted
## Player settings, saved to user://settings.cfg.
## On Windows the file lives in %APPDATA%\Godot\app_userdata\Grey Zone Prototype\.
## Static, so any script can read GameSettings.fov without an autoload.

const PATH := "user://settings.cfg"
## Where settings are read and saved (tests point it at their own file).
static var path := PATH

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
static var fullscreen := false   ## kept for old settings files; display_mode decides
## 0 windowed, 1 borderless (fullscreen window), 2 exclusive fullscreen.
static var display_mode := 0
const DISPLAY_MODE_NAMES: Array[String] = ["Windowed", "Borderless", "Fullscreen"]
## Window size in windowed mode.
static var resolution := Vector2i(1600, 900)
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
## Picture brightness for the 3D view (the menus aren't touched).
static var brightness := 1.0
const BRIGHTNESS_MIN := 0.6
const BRIGHTNESS_MAX := 1.5
## First launch: the warnings are read once, and the setup has run.
static var warnings_seen := false
static var first_run_done := false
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

# Accessibility (Settings > Accessibility).
## Colour filter for colour-blind players: 0 off, else the kind of colour
## blindness it corrects for (ColorFilter shifts the colours you can't tell
## apart into ones you can).
static var color_filter := 0
const COLOR_FILTER_NAMES: Array[String] = ["Off", "Protanopia (red-weak)", "Deuteranopia (green-weak)", "Tritanopia (blue-weak)"]
static var color_filter_strength := 1.0   ## 0.25 to 1
## Radio subtitle text size: index into SUBTITLE_SIZES.
static var subtitle_size := 1
const SUBTITLE_SIZE_NAMES: Array[String] = ["Small", "Normal", "Large", "Extra large"]
const SUBTITLE_SIZES: Array[int] = [18, 22, 30, 38]
## Press once to aim / sprint and again to stop, instead of holding the button.
static var toggle_aim := false
static var toggle_sprint := false
static var toggle_crouch := false
## Menus and HUD (the window's 2D), 0.8 to 1.5.
static var ui_scale := 1.0
## Controller: the look slows down while the sights are over an enemy.
static var aim_assist := true
const AIM_ASSIST_SLOW := 0.45      ## look speed over a target
const AIM_ASSIST_ANGLE := 3.5      ## degrees from the aim line that count as "over"
const AIM_ASSIST_RANGE := 160.0
static var _loaded := false


## Loads the saved settings once and applies them. Safe to call repeatedly.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	migrate_old_user_dir()
	load_settings()
	apply()


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
	stick_sensitivity = cfg.get_value("controls", "stick_sensitivity", stick_sensitivity)
	invert_y = cfg.get_value("controls", "invert_y", invert_y)
	fov = cfg.get_value("video", "fov", fov)
	fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
	display_mode = clampi(cfg.get_value("video", "display_mode", 2 if fullscreen else display_mode), 0, 2)
	resolution = cfg.get_value("video", "resolution", resolution)
	brightness = clampf(cfg.get_value("video", "brightness", brightness), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	warnings_seen = cfg.get_value("first_run", "warnings_seen", warnings_seen)
	first_run_done = cfg.get_value("first_run", "done", first_run_done)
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
	color_filter = clampi(cfg.get_value("access", "color_filter", color_filter), 0, COLOR_FILTER_NAMES.size() - 1)
	color_filter_strength = clampf(cfg.get_value("access", "color_filter_strength", color_filter_strength), 0.25, 1.0)
	subtitle_size = clampi(cfg.get_value("access", "subtitle_size", subtitle_size), 0, SUBTITLE_SIZES.size() - 1)
	toggle_aim = cfg.get_value("access", "toggle_aim", toggle_aim)
	toggle_sprint = cfg.get_value("access", "toggle_sprint", toggle_sprint)
	toggle_crouch = cfg.get_value("access", "toggle_crouch", toggle_crouch)
	ui_scale = clampf(cfg.get_value("access", "ui_scale", ui_scale), 0.8, 1.5)
	aim_assist = cfg.get_value("access", "aim_assist", aim_assist)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "fullscreen", display_mode != 0)
	cfg.set_value("video", "display_mode", display_mode)
	cfg.set_value("video", "resolution", resolution)
	cfg.set_value("video", "brightness", brightness)
	cfg.set_value("first_run", "warnings_seen", warnings_seen)
	cfg.set_value("first_run", "done", first_run_done)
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
	cfg.set_value("access", "color_filter", color_filter)
	cfg.set_value("access", "color_filter_strength", color_filter_strength)
	cfg.set_value("access", "subtitle_size", subtitle_size)
	cfg.set_value("access", "toggle_aim", toggle_aim)
	cfg.set_value("access", "toggle_sprint", toggle_sprint)
	cfg.set_value("access", "toggle_crouch", toggle_crouch)
	cfg.set_value("access", "ui_scale", ui_scale)
	cfg.set_value("access", "aim_assist", aim_assist)
	cfg.save(path)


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
		apply_display()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		AudioBuses.hook(tree)
		apply_graphics(tree)
		ColorFilter.apply(tree)
		tree.root.content_scale_factor = ui_scale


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
			apply_brightness(env)
	for sun in scene.find_children("*", "DirectionalLight3D", true, false):
		(sun as DirectionalLight3D).directional_shadow_max_distance = [80.0, 140.0, 200.0, 300.0][quality]
	var g := grass_settings()
	tree.call_group("grass", "set_quality", g.x, g.y)
	DrawDistance.apply(tree, quality)


## The radio subtitle font size in pixels.
static func subtitle_px() -> int:
	return SUBTITLE_SIZES[clampi(subtitle_size, 0, SUBTITLE_SIZES.size() - 1)]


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


## Window mode and size. Windowed sizes bigger than the screen are skipped.
static func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	fullscreen = display_mode != 0
	var mode: DisplayServer.WindowMode = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][display_mode]
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	if display_mode == 0:
		var screen := DisplayServer.screen_get_usable_rect().size
		var want := Vector2i(mini(resolution.x, screen.x), mini(resolution.y, screen.y))
		if DisplayServer.window_get_size() != want:
			DisplayServer.window_set_size(want)
			DisplayServer.window_set_position(DisplayServer.screen_get_usable_rect().position + (screen - want) / 2)


## The windowed sizes that fit on this screen (always at least the smallest).
static func resolutions_for_screen() -> Array[Vector2i]:
	var screen := Vector2i(100000, 100000) if DisplayServer.get_name() == "headless" else DisplayServer.screen_get_size()
	var out: Array[Vector2i] = []
	for r in RESOLUTIONS:
		if r.x <= screen.x and r.y <= screen.y:
			out.append(r)
	if out.is_empty():
		out.append(RESOLUTIONS[0])
	return out


## Brightness through the level's colour adjustment. A level that already
## uses adjustments keeps its own contrast and saturation.
static func apply_brightness(env: Environment) -> void:
	if not env.has_meta("gz_base_brightness"):
		env.set_meta("gz_base_brightness", env.adjustment_brightness if env.adjustment_enabled else 1.0)
	var base: float = env.get_meta("gz_base_brightness")
	env.adjustment_enabled = env.adjustment_enabled or not is_equal_approx(brightness, 1.0)
	env.adjustment_brightness = base * brightness


## A graphics preset to suggest from the graphics card's name: 0 Low,
## 1 Medium, 2 High, 3 Ultra. Integrated graphics get Low.
static func suggested_quality(adapter: String) -> int:
	var a := adapter.to_lower()
	for k in ["4090", "4080", "5090", "5080", "7900", "9070"]:
		if k in a:
			return 3
	for k in ["rtx", "rx 6", "rx 7", "rx 9", "arc a7", "arc b"]:
		if k in a:
			return 2
	for k in ["gtx", "rx 5", "rx 4", "arc a"]:
		if k in a:
			return 1
	for k in ["intel", "uhd", "iris", "vega", "radeon(tm) graphics", "radeon graphics", "llvmpipe", "apple"]:
		if k in a:
			return 0
	return 1


## The game was called "Grey Zone Prototype" before v0.5, and Godot keeps
## saves in a folder named after the game. On the first launch after the
## rename, copy the old settings, scores, bindings and loadout across.
const OLD_NAME := "Grey Zone Prototype"
const SAVE_FILES: Array[String] = ["settings.cfg", "scores.cfg", "controls.cfg", "loadout.cfg", "coop.cfg"]


static func migrate_old_user_dir(old_dir := "") -> int:
	var new_dir := OS.get_user_data_dir()
	if old_dir == "":
		old_dir = new_dir.get_base_dir().path_join(OLD_NAME)
	if old_dir == new_dir or not DirAccess.dir_exists_absolute(old_dir):
		return 0
	var copied := 0
	for f in SAVE_FILES:
		var src := old_dir.path_join(f)
		var dst := new_dir.path_join(f)
		if FileAccess.file_exists(src) and not FileAccess.file_exists(dst):
			DirAccess.make_dir_recursive_absolute(new_dir)
			if DirAccess.copy_absolute(src, dst) == OK:
				copied += 1
	return copied
