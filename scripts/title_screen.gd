class_name TitleScreen
extends Control
## What you see after the boot splash:
##  1. Warnings: photosensitivity and what kind of game this is. The first
##     time you must press Continue; after that it skips itself after a few
##     seconds or on any key.
##  2. First launch only: brightness check and a graphics preset picked for
##     your graphics card (FirstRunSetup).
##  3. The title: logo over the backdrop, "Press any key", then the menu.

const SCENE := "res://scenes/title.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
## Seconds before Continue works the first time (so it is read, not skipped).
const FIRST_READ_SECONDS := 3.0
## Later launches: the warning stays this long unless a key is pressed.
const AUTO_SKIP_SECONDS := 4.0

const PHOTOSENSITIVITY := "A small number of people may have seizures when exposed to flashing lights or patterns. This game has explosions, muzzle flashes and flickering fire. If you or anyone in your family has epilepsy, talk to a doctor before playing. Stop playing at once if you feel dizzy, have altered vision, twitching or any loss of awareness."
const CONTENT_NOTE := "Grey Zone is a work of fiction about soldiers in a modern war. It contains combat, injury and death. All places, units, factions and people in it are made up; any likeness to real ones is unintended. You never harm civilians on purpose: hurting one ends the mission."

enum Step { WARNINGS, SETUP, TITLE }

var step := Step.WARNINGS
var _layer: Control
var _timer := 0.0
var _continue: Button
var _press: Label


func _ready() -> void:
	GameSettings.ensure_loaded()
	CrashGuard.start(get_tree())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play(get_tree(), Music.THEME)
	add_child(MenuBackdrop.new())
	_show_warnings()


func _process(delta: float) -> void:
	_timer += delta
	match step:
		Step.WARNINGS:
			if _continue:
				_continue.disabled = not GameSettings.warnings_seen and _timer < FIRST_READ_SECONDS
			if GameSettings.warnings_seen and _timer >= AUTO_SKIP_SECONDS:
				advance()
		Step.TITLE:
			if _press:
				_press.modulate.a = 0.55 + 0.45 * sin(_timer * 3.0)


func _unhandled_input(event: InputEvent) -> void:
	var pressed := (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	if step == Step.TITLE or (step == Step.WARNINGS and GameSettings.warnings_seen):
		get_viewport().set_input_as_handled()
		advance()


## Moves to the next step (also used by tests).
func advance() -> void:
	match step:
		Step.WARNINGS:
			if not GameSettings.warnings_seen:
				GameSettings.warnings_seen = true
				GameSettings.save_settings()
			if GameSettings.first_run_done:
				_show_title()
			else:
				_show_setup()
		Step.SETUP:
			_show_title()
		Step.TITLE:
			get_tree().change_scene_to_file(MENU_SCENE)


func _clear() -> void:
	if _layer:
		_layer.queue_free()
	_layer = Control.new()
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layer)
	_timer = 0.0
	_continue = null
	_press = null


func _show_warnings() -> void:
	step = Step.WARNINGS
	_clear()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var col := VBoxContainer.new()
	col.name = "Warnings"
	col.custom_minimum_size = Vector2(900, 0)
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	_section(col, "PHOTOSENSITIVITY WARNING", PHOTOSENSITIVITY)
	col.add_child(Control.new())
	_section(col, "ABOUT THIS GAME", CONTENT_NOTE)
	col.add_child(Control.new())
	if GameSettings.warnings_seen:
		var hint := Label.new()
		hint.text = "Press any key"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_color_override("font_color", UiTheme.DIM)
		col.add_child(hint)
	else:
		_continue = Button.new()
		_continue.text = "I understand, continue"
		_continue.custom_minimum_size = Vector2(340, 52)
		_continue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_continue.disabled = true
		_continue.pressed.connect(advance)
		col.add_child(_continue)
		Sounds.hook_button(_continue)
		_continue.grab_focus.call_deferred()


func _section(col: Container, heading: String, body: String) -> void:
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", UiTheme.GOLD)
	col.add_child(h)
	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 19)
	col.add_child(b)


func _show_setup() -> void:
	step = Step.SETUP
	_clear()
	var setup := FirstRunSetup.new()
	setup.done.connect(advance)
	_layer.add_child(setup)


func _show_title() -> void:
	step = Step.TITLE
	_clear()
	var col := VBoxContainer.new()
	col.name = "Title"
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 30)
	_layer.add_child(col)
	var logo := UiTheme.logo(760.0)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	_press = Label.new()
	_press.text = "Press any key"
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.add_theme_font_size_override("font_size", 24)
	col.add_child(_press)
	var version := Label.new()
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0")
	version.add_theme_color_override("font_color", UiTheme.DIM)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 32)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layer.add_child(version)
