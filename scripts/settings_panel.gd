class_name SettingsPanel
extends PanelContainer
## Settings form shared by the main menu and the pause menu.
## Changes apply immediately and are saved when the panel closes.

signal closed
signal progress_reset   ## after "Reset progress" wiped scores, unlocks and story

## Show "Reset progress..." (the main menu does; the pause menu doesn't).
var allow_reset := false

var _sens: HSlider
var _stick: HSlider
var _invert: CheckButton
var _fov: HSlider
var _difficulty: OptionButton
var _volume: HSlider
var _effects: HSlider
var _music: HSlider
var _radio: HSlider
var _subtitles: CheckButton
var _display_mode: OptionButton
var _resolution: OptionButton
var _brightness: HSlider
var _res_list: Array[Vector2i] = []
var _quality: OptionButton
var _weather: OptionButton
var _scale: HSlider
var _max_fps: OptionButton
var _vsync: CheckButton
var _show_fps: CheckButton
var _columns: HBoxContainer
var _controls: ControlsPanel
var _controls_button: Button
var _about: AboutPanel
var _avatar: AvatarPanel
var _avatar_button: Button
var _about_button: Button
var _reset_button: Button
var _access: AccessibilityPanel
var _access_button: Button
var _title: Label


func _ready() -> void:
	custom_minimum_size = Vector2(1180, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	add_child(outer)

	_title = Label.new()
	_title.text = "SETTINGS"
	_title.add_theme_font_size_override("font_size", 28)
	outer.add_child(_title)

	var columns := HBoxContainer.new()
	_columns = columns
	columns.add_theme_constant_override("separation", 40)
	outer.add_child(columns)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(box)
	var video := VBoxContainer.new()
	video.add_theme_constant_override("separation", 10)
	video.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(video)
	var sound := VBoxContainer.new()
	sound.add_theme_constant_override("separation", 10)
	sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(sound)

	# Left: game, controls, sound.
	_difficulty = _options(box, "Difficulty", GameSettings.DIFFICULTY_NAMES, GameSettings.difficulty)
	_weather = _options(box, "Weather (next mission)", Weather.NAMES, GameSettings.weather)
	_sens = _slider(box, "Mouse sensitivity", 0.0005, 0.006, 0.0001, GameSettings.mouse_sensitivity)
	_stick = _slider(box, "Controller look speed", 60.0, 360.0, 5.0, GameSettings.stick_sensitivity)
	_invert = _check(box, "Invert look (up/down)", GameSettings.invert_y)
	_controls_button = Button.new()
	_controls_button.text = "Controls (rebind keys and buttons)..."
	_controls_button.custom_minimum_size = Vector2(0, 40)
	_controls_button.pressed.connect(show_controls)
	box.add_child(_controls_button)
	Sounds.hook_button(_controls_button)
	_access_button = Button.new()
	_access_button.name = "AccessibilityButton"
	_access_button.text = "Accessibility (colour filter, subtitles, toggle aim)..."
	_access_button.custom_minimum_size = Vector2(0, 40)
	_access_button.pressed.connect(show_accessibility)
	box.add_child(_access_button)
	Sounds.hook_button(_access_button)
	_avatar_button = Button.new()
	_avatar_button.name = "SoldierButton"
	_avatar_button.text = "Your soldier (look and call sign)..."
	_avatar_button.custom_minimum_size = Vector2(0, 40)
	_avatar_button.pressed.connect(show_avatar)
	box.add_child(_avatar_button)
	Sounds.hook_button(_avatar_button)
	_about_button = Button.new()
	_about_button.name = "AboutButton"
	_about_button.text = "About, terms and privacy..."
	_about_button.custom_minimum_size = Vector2(0, 40)
	_about_button.pressed.connect(show_about)
	box.add_child(_about_button)
	Sounds.hook_button(_about_button)
	_reset_button = Button.new()
	_reset_button.name = "ResetProgress"
	_reset_button.text = "Reset progress..."
	_reset_button.custom_minimum_size = Vector2(0, 40)
	_reset_button.visible = allow_reset
	_reset_button.pressed.connect(ask_reset)
	box.add_child(_reset_button)
	Sounds.hook_button(_reset_button)

	# Right: video.
	_quality = _options(video, "Graphics quality (grass, shadows, ambient occlusion)", GameSettings.QUALITY_NAMES, GameSettings.quality)
	_scale = _slider(video, "Render scale (lower is faster)", 0.5, 1.0, 0.05, GameSettings.render_scale)
	_fov = _slider(video, "Field of view", 60.0, 100.0, 1.0, GameSettings.fov)
	var fps_names: Array[String] = []
	for f in GameSettings.MAX_FPS_CHOICES:
		fps_names.append("No limit" if f == 0 else "%d" % f)
	_max_fps = _options(video, "Frame rate limit", fps_names, maxi(GameSettings.MAX_FPS_CHOICES.find(GameSettings.max_fps), 0))
	_display_mode = _options(video, "Display mode", GameSettings.DISPLAY_MODE_NAMES, GameSettings.display_mode)
	_res_list = GameSettings.resolutions_for_screen()
	var res_names: Array[String] = []
	for r in _res_list:
		res_names.append("%d x %d" % [r.x, r.y])
	_resolution = _options(video, "Window size (windowed mode)", res_names, maxi(_res_list.find(GameSettings.resolution), 0))
	_brightness = _slider(video, "Brightness", GameSettings.BRIGHTNESS_MIN, GameSettings.BRIGHTNESS_MAX, 0.05, GameSettings.brightness)
	_vsync = _check(video, "V-sync", GameSettings.vsync)
	_show_fps = _check(video, "Show FPS", GameSettings.show_fps)

	# Third column: sound.
	_volume = _slider(sound, "Master volume", 0.0, 1.0, 0.01, GameSettings.master_volume)
	_effects = _slider(sound, "Effects (guns, explosions, ambience)", 0.0, 1.0, 0.01, GameSettings.effects_volume)
	_music = _slider(sound, "Music", 0.0, 1.0, 0.01, GameSettings.music_volume)
	_radio = _slider(sound, "Radio voices", 0.0, 1.0, 0.01, GameSettings.radio_volume)
	_subtitles = _check(sound, "Radio subtitles", GameSettings.subtitles)

	_controls = ControlsPanel.new()
	_controls.visible = false
	outer.add_child(_controls)
	_about = AboutPanel.new()
	_about.visible = false
	outer.add_child(_about)
	_access = AccessibilityPanel.new()
	_access.name = "AccessibilityPage"
	_access.visible = false
	outer.add_child(_access)
	_avatar = AvatarPanel.new()
	_avatar.name = "SoldierPage"
	_avatar.visible = false
	outer.add_child(_avatar)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(_on_back)
	outer.add_child(back)
	Sounds.hook_button(back)


func _options(parent: Container, label: String, names: Array[String], selected: int) -> OptionButton:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var o := OptionButton.new()
	for n in names:
		o.add_item(n)
	o.selected = selected
	o.custom_minimum_size = Vector2(0, 36)
	o.item_selected.connect(func(_i: int) -> void: _apply())
	parent.add_child(o)
	Sounds.hook_button(o)
	return o


func _check(parent: Container, label: String, on: bool) -> CheckButton:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = on
	c.toggled.connect(func(_on: bool) -> void: _apply())
	parent.add_child(c)
	Sounds.hook_button(c)
	return c


func _slider(parent: Container, label: String, lo: float, hi: float, step: float, value: float) -> HSlider:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 28)
	s.value_changed.connect(func(_v: float) -> void: _apply())
	parent.add_child(s)
	return s


func _apply() -> void:
	GameSettings.mouse_sensitivity = _sens.value
	GameSettings.stick_sensitivity = _stick.value
	GameSettings.invert_y = _invert.button_pressed
	GameSettings.fov = _fov.value
	GameSettings.master_volume = _volume.value
	GameSettings.effects_volume = _effects.value
	GameSettings.music_volume = _music.value
	GameSettings.radio_volume = _radio.value
	GameSettings.subtitles = _subtitles.button_pressed
	GameSettings.display_mode = _display_mode.selected
	GameSettings.resolution = _res_list[clampi(_resolution.selected, 0, _res_list.size() - 1)]
	_resolution.disabled = GameSettings.display_mode != 0
	GameSettings.brightness = _brightness.value
	GameSettings.difficulty = _difficulty.selected
	GameSettings.quality = _quality.selected
	GameSettings.weather = _weather.selected
	GameSettings.render_scale = _scale.value
	GameSettings.max_fps = GameSettings.MAX_FPS_CHOICES[_max_fps.selected]
	GameSettings.vsync = _vsync.button_pressed
	GameSettings.show_fps = _show_fps.button_pressed
	GameSettings.apply()


## "Reset progress": asks first, then wipes every score, the scoreboard, the
## unlocks and the story you've seen. Settings, controls, kit and your
## soldier stay.
func ask_reset() -> ConfirmBox:
	var box := ConfirmBox.ask(self, "Reset all progress?\nScores, the scoreboard, unlocked missions and story cards are wiped.\nSettings, controls, kit and your soldier stay.", "Reset", reset_progress)
	box.answered.connect(func(_yes: bool) -> void:
		if is_instance_valid(_reset_button):
			_reset_button.grab_focus())
	return box


static func wipe_progress() -> void:
	ScoreBoard.clear()
	Story.clear()


func reset_progress() -> void:
	wipe_progress()
	progress_reset.emit()


## Puts keyboard/controller focus on the first control, so the D-pad works.
## Always opens on the main settings page.
func focus_first() -> void:
	_show_main_page()
	_difficulty.grab_focus()


## Swaps the settings columns for the Controls (rebinding) page.
func show_controls() -> void:
	_columns.visible = false
	_controls.visible = true
	_title.text = "SETTINGS  >  CONTROLS"
	_controls.focus_first()


## Swaps the settings columns for the Accessibility page.
func show_accessibility() -> void:
	_columns.visible = false
	_access.visible = true
	_title.text = "SETTINGS  >  ACCESSIBILITY"
	_access.focus_first()


func is_accessibility_open() -> bool:
	return _access.visible


## Swaps the settings columns for the About page (terms and privacy).
func show_about() -> void:
	_columns.visible = false
	_about.visible = true
	_title.text = "SETTINGS  >  ABOUT"
	_about.focus_first()


## Swaps the settings columns for the Soldier page (your avatar).
func show_avatar() -> void:
	_columns.visible = false
	_avatar.visible = true
	_title.text = "SETTINGS  >  YOUR SOLDIER"
	_avatar.focus_first()


func is_avatar_open() -> bool:
	return _avatar.visible


func is_about_open() -> bool:
	return _about.visible


func is_controls_open() -> bool:
	return _controls.visible


func _show_main_page() -> void:
	if _controls.is_listening():
		_controls.cancel_listening()
	_controls.visible = false
	_about.visible = false
	_avatar.visible = false
	_access.visible = false
	_columns.visible = true
	_title.text = "SETTINGS"


func _on_back() -> void:
	if _controls.visible:
		_show_main_page()
		_controls_button.grab_focus()
	elif _about.visible:
		_show_main_page()
		_about_button.grab_focus()
	elif _access.visible:
		_show_main_page()
		_access_button.grab_focus()
	elif _avatar.visible:
		_show_main_page()
		_avatar_button.grab_focus()
	else:
		close()


func close() -> void:
	_show_main_page()
	GameSettings.save_settings()
	KeyBindings.save_bindings()
	visible = false
	closed.emit()
