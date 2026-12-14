class_name SettingsPanel
extends PanelContainer
## Settings form shared by the main menu and the pause menu.
## Changes apply immediately and are saved when the panel closes.

signal closed

var _sens: HSlider
var _stick: HSlider
var _invert: CheckButton
var _fov: HSlider
var _difficulty: OptionButton
var _volume: HSlider
var _fullscreen: CheckButton


func _ready() -> void:
	custom_minimum_size = Vector2(520, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var dl := Label.new()
	dl.text = "Difficulty"
	box.add_child(dl)
	_difficulty = OptionButton.new()
	for n in GameSettings.DIFFICULTY_NAMES:
		_difficulty.add_item(n)
	_difficulty.selected = GameSettings.difficulty
	_difficulty.custom_minimum_size = Vector2(0, 36)
	_difficulty.item_selected.connect(func(_i: int) -> void: _apply())
	box.add_child(_difficulty)
	Sounds.hook_button(_difficulty)

	_sens = _slider(box, "Mouse sensitivity", 0.0005, 0.006, 0.0001, GameSettings.mouse_sensitivity)
	_stick = _slider(box, "Controller look speed", 60.0, 360.0, 5.0, GameSettings.stick_sensitivity)
	_invert = CheckButton.new()
	_invert.text = "Invert look (up/down)"
	_invert.button_pressed = GameSettings.invert_y
	_invert.toggled.connect(func(_on: bool) -> void: _apply())
	box.add_child(_invert)
	_fov = _slider(box, "Field of view", 60.0, 100.0, 1.0, GameSettings.fov)
	_volume = _slider(box, "Volume", 0.0, 1.0, 0.01, GameSettings.master_volume)

	_fullscreen = CheckButton.new()
	_fullscreen.text = "Fullscreen"
	_fullscreen.button_pressed = GameSettings.fullscreen
	_fullscreen.toggled.connect(func(_on: bool) -> void: _apply())
	box.add_child(_fullscreen)
	Sounds.hook_button(_invert)
	Sounds.hook_button(_fullscreen)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(close)
	box.add_child(back)
	Sounds.hook_button(back)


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
	GameSettings.fullscreen = _fullscreen.button_pressed
	GameSettings.difficulty = _difficulty.selected
	GameSettings.apply()


## Puts keyboard/controller focus on the first control, so the D-pad works.
func focus_first() -> void:
	_difficulty.grab_focus()


func close() -> void:
	GameSettings.save_settings()
	visible = false
	closed.emit()
