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
static var fullscreen := false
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


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.save(PATH)


## Pushes volume and window mode to the engine. The player reads sensitivity and FOV every frame.
static func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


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
