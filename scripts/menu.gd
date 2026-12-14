extends Control
## Main menu: start the mission, change settings, or quit.

const GAME_SCENE := "res://scenes/main.tscn"

var _buttons: VBoxContainer
var _settings: SettingsPanel


func _ready() -> void:
	GameSettings.ensure_loaded()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.12, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)

	var title := Label.new()
	title.text = "GREY ZONE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	column.add_child(title)
	var sub := Label.new()
	sub.text = "Prototype"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	column.add_child(sub)

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	column.add_child(_buttons)
	var start := _button(Mission.NAMES[0], start_game.bind(0))
	for i in range(1, Mission.NAMES.size()):
		_button(Mission.NAMES[i], start_game.bind(i))
	_button("Settings", _open_settings)
	_button("Quit", func() -> void: get_tree().quit())

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_on_settings_closed)
	column.add_child(_settings)
	start.grab_focus.call_deferred()   # so a controller can start right away


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	_buttons.add_child(b)
	Sounds.hook_button(b)
	return b


func _open_settings() -> void:
	_buttons.visible = false
	_settings.visible = true
	_settings.focus_first()


func _on_settings_closed() -> void:
	_buttons.visible = true
	(_buttons.get_child(Mission.NAMES.size()) as Button).grab_focus()


func start_game(mission_id := 0) -> void:
	Mission.selected = mission_id
	get_tree().change_scene_to_file(GAME_SCENE)
