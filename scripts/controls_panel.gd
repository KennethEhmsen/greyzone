class_name ControlsPanel
extends VBoxContainer
## Settings > Controls: rebind every action for keyboard/mouse and controller.
## Click (or press A on) a binding, then press the new key, mouse button,
## controller button, stick or trigger. Esc cancels. Changes save at once.

signal back_requested

## Seconds a binding waits for input before giving up.
const LISTEN_TIMEOUT := 6.0
## Ignore input this soon after the click that started listening.
const LISTEN_GRACE := 0.15

var _grid: GridContainer
var _status: Label
var _buttons := {}   ## action -> {"kbm": Button, "pad": Button}
var _listen_action := ""
var _listen_slot := ""
var _listen_left := 0.0
var _first_button: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	KeyBindings.ensure_loaded()

	var help := Label.new()
	help.text = "Click a binding, then press the new key, mouse button or controller input. Esc cancels."
	help.add_theme_color_override("font_color", Color(0.75, 0.75, 0.7))
	add_child(help)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)

	for h in ["Action", "Keyboard / mouse", "Controller", ""]:
		var l := Label.new()
		l.text = h
		l.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
		_grid.add_child(l)

	for a in KeyBindings.ACTIONS:
		var action: String = a[0]
		var name_label := Label.new()
		name_label.text = a[1]
		name_label.custom_minimum_size = Vector2(240, 0)
		_grid.add_child(name_label)
		var kbm := _bind_button(action, KeyBindings.KBM)
		var pad := _bind_button(action, KeyBindings.PAD)
		_buttons[action] = {KeyBindings.KBM: kbm, KeyBindings.PAD: pad}
		if _first_button == null:
			_first_button = kbm
		var reset := Button.new()
		reset.text = "Default"
		reset.tooltip_text = "Put this action back to its default keys"
		reset.pressed.connect(func() -> void:
			KeyBindings.reset_action(action)
			KeyBindings.save_bindings()
			_status.text = "%s is back to default." % a[1]
			refresh())
		_grid.add_child(reset)
		Sounds.hook_button(reset)

	_status = Label.new()
	_status.text = " "
	add_child(_status)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var reset_all := Button.new()
	reset_all.text = "Reset all to defaults"
	reset_all.custom_minimum_size = Vector2(0, 40)
	reset_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_all.pressed.connect(func() -> void:
		KeyBindings.reset_all()
		KeyBindings.save_bindings()
		_status.text = "All controls are back to default."
		refresh())
	row.add_child(reset_all)
	Sounds.hook_button(reset_all)
	refresh()


func _bind_button(action: String, slot: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 34)
	b.clip_text = true
	b.pressed.connect(start_listening.bind(action, slot))
	_grid.add_child(b)
	Sounds.hook_button(b)
	return b


## Updates every button's text from the InputMap.
func refresh() -> void:
	for action: String in _buttons:
		for slot: String in _buttons[action]:
			var b: Button = _buttons[action][slot]
			b.text = KeyBindings.slot_text(action, slot)
			b.modulate = Color(1.0, 0.92, 0.6) if KeyBindings.is_rebound(action, slot) else Color.WHITE


func focus_first() -> void:
	if _first_button:
		_first_button.grab_focus()


func is_listening() -> bool:
	return _listen_action != ""


func start_listening(action: String, slot: String) -> void:
	_listen_action = action
	_listen_slot = slot
	_listen_left = LISTEN_TIMEOUT
	var b: Button = _buttons[action][slot]
	b.text = "Press a key or mouse button..." if slot == KeyBindings.KBM else "Press a controller input..."
	_status.text = "Binding %s. Esc cancels." % KeyBindings.label(action)


func cancel_listening(message := "Cancelled.") -> void:
	_listen_action = ""
	_listen_slot = ""
	_status.text = message
	refresh()


func _process(delta: float) -> void:
	if is_listening():
		_listen_left -= delta
		if _listen_left <= 0.0:
			cancel_listening("No input, binding unchanged.")


func _input(event: InputEvent) -> void:
	if not is_listening() or not is_visible_in_tree():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if LISTEN_TIMEOUT - _listen_left < LISTEN_GRACE:
		return
	handle_listen_event(event)


## Applies one input while listening. Split out from _input so tests can call it.
func handle_listen_event(event: InputEvent) -> void:
	if not is_listening():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and \
			((event as InputEventKey).physical_keycode == KEY_ESCAPE or (event as InputEventKey).keycode == KEY_ESCAPE):
		cancel_listening()
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and \
			(event as InputEventJoypadButton).button_index == JOY_BUTTON_START:
		cancel_listening("Start is kept for pause. Binding unchanged.")
		return
	var ev := KeyBindings.capture(event)
	if ev == null or KeyBindings.slot_of(ev) != _listen_slot:
		return
	var action := _listen_action
	var b: Button = _buttons[action][_listen_slot]
	var taken := KeyBindings.rebind(action, ev)
	KeyBindings.save_bindings()
	_listen_action = ""
	_listen_slot = ""
	if taken != "":
		_status.text = "%s set to %s (swapped with %s)." % [KeyBindings.label(action), KeyBindings.event_name(ev), KeyBindings.label(taken)]
	else:
		_status.text = "%s set to %s." % [KeyBindings.label(action), KeyBindings.event_name(ev)]
	refresh()
	b.grab_focus.call_deferred()
