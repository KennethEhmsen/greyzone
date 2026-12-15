class_name AccessibilityPanel
extends VBoxContainer
## Settings > Accessibility: the colour-blind filter and its strength, radio
## subtitle size, menu and HUD size, toggle (instead of hold) for aim, sprint
## and crouch, and controller aim assist. Every change applies at once; Settings saves them on close.

var color_filter: OptionButton
var strength: HSlider
var subtitle_size: OptionButton
var toggle_aim: CheckButton
var toggle_sprint: CheckButton
var toggle_crouch: CheckButton
var ui_scale: HSlider
var _ui_dragging := false
var aim_assist: CheckButton
var _sample: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(760, 0)
	color_filter = _options("Colour-blind filter", GameSettings.COLOR_FILTER_NAMES, GameSettings.color_filter)
	color_filter.name = "ColorFilter"
	color_filter.item_selected.connect(func(i: int) -> void:
		GameSettings.color_filter = i
		ColorFilter.apply(get_tree()))
	strength = _slider("Filter strength", 0.25, 1.0, 0.05, GameSettings.color_filter_strength)
	strength.value_changed.connect(func(v: float) -> void:
		GameSettings.color_filter_strength = v
		ColorFilter.apply(get_tree()))
	add_child(_swatches())

	subtitle_size = _options("Subtitle size", GameSettings.SUBTITLE_SIZE_NAMES, GameSettings.subtitle_size)
	subtitle_size.name = "SubtitleSize"
	subtitle_size.item_selected.connect(func(i: int) -> void:
		GameSettings.subtitle_size = i
		_update_sample())
	_sample = Label.new()
	_sample.name = "SubtitleSample"
	_sample.text = "RADIO  Wolf Two, Anvil. Contact east, two hundred metres."
	_sample.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7))
	_sample.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_sample)
	_update_sample()

	# Resizing the page under the mouse while dragging is jumpy: apply on release.
	ui_scale = _slider("Menu and HUD size", 0.8, 1.5, 0.05, GameSettings.ui_scale)
	ui_scale.name = "UiScale"
	ui_scale.drag_started.connect(func() -> void: _ui_dragging = true)
	ui_scale.drag_ended.connect(func(_changed: bool) -> void:
		_ui_dragging = false
		set_ui_scale(ui_scale.value))
	ui_scale.value_changed.connect(func(v: float) -> void:
		if not _ui_dragging:
			set_ui_scale(v))

	toggle_aim = _check("Toggle aim (press to aim, press again to stop)", GameSettings.toggle_aim)
	toggle_aim.toggled.connect(func(on: bool) -> void: GameSettings.toggle_aim = on)
	toggle_sprint = _check("Toggle sprint (press to run, stops when you stop)", GameSettings.toggle_sprint)
	toggle_sprint.toggled.connect(func(on: bool) -> void: GameSettings.toggle_sprint = on)
	toggle_crouch = _check("Toggle crouch (press to crouch, again to stand)", GameSettings.toggle_crouch)
	toggle_crouch.toggled.connect(func(on: bool) -> void: GameSettings.toggle_crouch = on)
	aim_assist = _check("Controller aim assist (slows over an enemy, eases onto him while aiming)", GameSettings.aim_assist)
	aim_assist.toggled.connect(func(on: bool) -> void: GameSettings.aim_assist = on)


func set_ui_scale(v: float) -> void:
	GameSettings.ui_scale = v
	get_tree().root.content_scale_factor = v


func focus_first() -> void:
	color_filter.grab_focus()


func _update_sample() -> void:
	_sample.add_theme_font_size_override("font_size", GameSettings.subtitle_px())


## Red, green, blue, yellow, orange and purple chips, to see the filter work.
func _swatches() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Swatches"
	row.add_theme_constant_override("separation", 6)
	for c: Color in [Color(0.85, 0.15, 0.12), Color(0.2, 0.7, 0.2), Color(0.2, 0.35, 0.9), Color(0.95, 0.85, 0.2), Color(0.95, 0.5, 0.1), Color(0.6, 0.25, 0.75)]:
		var r := ColorRect.new()
		r.color = c
		r.custom_minimum_size = Vector2(60, 26)
		row.add_child(r)
	return row


func _options(label: String, names: Array[String], selected: int) -> OptionButton:
	var row := HBoxContainer.new()
	add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(300, 0)
	row.add_child(l)
	var o := OptionButton.new()
	for n in names:
		o.add_item(n)
	o.selected = selected
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(o)
	Sounds.hook_button(o)
	return o


func _check(label: String, on: bool) -> CheckButton:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = on
	add_child(c)
	Sounds.hook_button(c)
	return c


func _slider(label: String, lo: float, hi: float, step: float, value: float) -> HSlider:
	var row := HBoxContainer.new()
	add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(300, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	return s
