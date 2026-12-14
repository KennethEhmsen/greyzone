extends Control
## Main menu: Play opens the mission lobby, Co-op the online lobby; settings; quit.

const GAME_SCENE := "res://scenes/main.tscn"
const LOBBY_SCENE := "res://scenes/lobby.tscn"

var _buttons: VBoxContainer
var _settings: SettingsPanel
var _credits: Credits


func _ready() -> void:
	GameSettings.ensure_loaded()
	Music.play(get_tree(), Music.THEME)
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
	sub.text = "%s  v%s" % ["Demo" if Campaign.is_demo() else "Early build", ProjectSettings.get_setting("application/config/version", "0")]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	column.add_child(sub)

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	column.add_child(_buttons)
	var start := _button("Play", open_lobby)
	_button("Co-op", func() -> void: get_tree().change_scene_to_file(CoopLobby.SCENE))
	_button("Settings", _open_settings)
	_button("Credits", _open_credits)
	_button("Quit", func() -> void: get_tree().quit())

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_on_settings_closed)
	column.add_child(_settings)
	_credits = Credits.new()
	_credits.visible = false
	_credits.closed.connect(func() -> void:
		_buttons.visible = true
		(_buttons.get_child(3) as Button).grab_focus())
	column.add_child(_credits)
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


func _open_credits() -> void:
	_buttons.visible = false
	_credits.open()


func _on_settings_closed() -> void:
	_buttons.visible = true
	(_buttons.get_child(2) as Button).grab_focus()


func open_lobby() -> void:
	get_tree().change_scene_to_file(LOBBY_SCENE)


## Straight into a mission, skipping the lobby (tests).
func start_game(mission_id := 0) -> void:
	Mission.selected = mission_id
	get_tree().change_scene_to_file(GAME_SCENE)
