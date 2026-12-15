class_name FirstRunSetup
extends Control
## First launch: set the brightness against a test pattern and take a
## graphics preset suggested from the graphics card. Everything here can be
## changed later in Settings.

signal done

var _brightness: HSlider
var _quality: OptionButton
var _display: OptionButton
var _swatches: Array[ColorRect] = []
var suggested := 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.name = "Setup"
	col.custom_minimum_size = Vector2(760, 0)
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var title := Label.new()
	title.text = "Before you start"
	title.add_theme_font_size_override("font_size", 30)
	col.add_child(title)

	var how := Label.new()
	how.text = "Brightness: move the slider until the left square is only just visible and the right one is clearly darker than the background around it."
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(how)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0)
	back.custom_minimum_size = Vector2(0, 150)
	col.add_child(back)
	back.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for level in [0.035, 0.08, 0.16]:
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(110, 110)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.set_meta("level", level)
		row.add_child(sw)
		_swatches.append(sw)
	_brightness = HSlider.new()
	_brightness.min_value = GameSettings.BRIGHTNESS_MIN
	_brightness.max_value = GameSettings.BRIGHTNESS_MAX
	_brightness.step = 0.05
	_brightness.value = GameSettings.brightness
	_brightness.custom_minimum_size = Vector2(0, 30)
	_brightness.value_changed.connect(func(_v: float) -> void: _update_swatches())
	col.add_child(_brightness)
	_update_swatches()

	var adapter := RenderingServer.get_video_adapter_name()
	suggested = GameSettings.suggested_quality(adapter)
	var q := Label.new()
	q.text = "Graphics: we suggest %s for your %s." % [GameSettings.QUALITY_NAMES[suggested], adapter if adapter != "" else "graphics card"]
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(q)
	_quality = OptionButton.new()
	for n in GameSettings.QUALITY_NAMES:
		_quality.add_item(n)
	_quality.selected = suggested
	col.add_child(_quality)
	var d := Label.new()
	d.text = "Display"
	col.add_child(d)
	_display = OptionButton.new()
	for n in GameSettings.DISPLAY_MODE_NAMES:
		_display.add_item(n)
	_display.selected = 1 if GameSettings.display_mode == 0 and not GameSettings.first_run_done else GameSettings.display_mode
	col.add_child(_display)

	var ok := Button.new()
	ok.name = "Done"
	ok.text = "Done"
	ok.custom_minimum_size = Vector2(240, 50)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(finish)
	col.add_child(ok)
	Sounds.hook_button(ok)
	var hint := Label.new()
	hint.text = "You can change all of this later in Settings."
	hint.add_theme_color_override("font_color", UiTheme.DIM)
	col.add_child(hint)
	_brightness.grab_focus.call_deferred()


## The squares show what the game's 3D view will look like at this setting.
func _update_swatches() -> void:
	for sw in _swatches:
		var v: float = sw.get_meta("level") * _brightness.value
		sw.color = Color(v, v, v)


## Saves the choices and moves on.
func finish() -> void:
	GameSettings.brightness = _brightness.value
	GameSettings.quality = _quality.selected
	GameSettings.display_mode = _display.selected
	GameSettings.first_run_done = true
	GameSettings.apply()
	GameSettings.save_settings()
	done.emit()
