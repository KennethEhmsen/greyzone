class_name ConfirmBox
extends Control
## "Are you sure?" over whatever is on screen. Focus starts on the safe
## answer, Esc / B means no.
##   ConfirmBox.ask(self, "Quit to desktop?", "Quit", func() -> void: get_tree().quit())

signal answered(yes: bool)

var _yes: Button
var _no: Button
var _on_yes: Callable


static func ask(parent: Node, question: String, yes_text: String, on_yes: Callable, no_text := "Cancel") -> ConfirmBox:
	var box := ConfirmBox.new()
	box._on_yes = on_yes
	parent.add_child(box)
	box._build(question, yes_text, no_text)
	return box


func _build(question: String, yes_text: String, no_text: String) -> void:
	name = "ConfirmBox"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	panel.add_child(col)
	var q := Label.new()
	q.name = "Question"
	q.text = question
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 24)
	col.add_child(q)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	_no = _button(row, no_text, false)
	_yes = _button(row, yes_text, true)
	_no.grab_focus.call_deferred()


func _button(row: Container, text: String, yes: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 48)
	b.pressed.connect(answer.bind(yes))
	row.add_child(b)
	Sounds.hook_button(b)
	return b


func answer(yes: bool) -> void:
	if is_queued_for_deletion():
		return
	answered.emit(yes)
	queue_free()
	if yes and _on_yes.is_valid():
		_on_yes.call()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		answer(false)
