class_name StoryCards
extends Control
## Plays story cards full screen: the prologue, act intros and the ending
## (scripts/story.gd). Each card is a darkened in-game picture (or the front
## map) with a line of text, voiced when a voice file exists. Space, Enter,
## a click or A goes to the next card; Esc or Start skips them all.
## After the ending come the rolling credits and the "Campaign complete"
## screen with your campaign totals.

const SCENE := "res://scenes/story.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const FADE := 0.6
const CREDITS_SPEED := 70.0   ## pixels a second

enum After { MENU, MISSION, COMPLETE }

static var pending: Array[Dictionary] = []
static var after := After.MENU
static var mission := -1

var index := -1
var _time_left := 0.0
var _content: Control
var _image: TextureRect
var _map: FrontMap
var _title: Label
var _text: Label
var _hint: Label
var _voice: AudioStreamPlayer
var _roll: VBoxContainer
var _complete: Control
var _done := false


## Shows `cards`, marks `seen_keys` as seen, then carries on: into campaign
## mission `mission_index` (via the loading screen), back to the menu, or on
## to the credits and the campaign-complete screen.
static func play(tree: SceneTree, cards: Array[Dictionary], then: After, mission_index := -1, seen_keys := PackedStringArray()) -> void:
	for k in seen_keys:
		Story.mark_seen(k)
	pending = cards
	after = then
	mission = mission_index
	if cards.is_empty() and then != After.COMPLETE:
		_continue(tree, then, mission_index)
		return
	tree.change_scene_to_file(SCENE)


static func _continue(tree: SceneTree, then: After, mission_index: int) -> void:
	if then == After.MISSION and mission_index >= 0:
		LoadingScreen.go(tree, mission_index)
	else:
		tree.change_scene_to_file(MENU_SCENE)


## How long a card stays up without input.
static func card_seconds(card: Dictionary, voice_length := 0.0) -> float:
	if voice_length > 0.0:
		return voice_length + 1.2
	var words := String(card.get("text", "")).split(" ", false).size()
	if words == 0:
		return 4.0
	return clampf(2.5 + words * 0.33, 5.0, 12.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play(get_tree(), Music.THEME)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)

	_content = Control.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image.modulate = Color(0.5, 0.5, 0.5)
	_content.add_child(_image)
	_map = FrontMap.new()
	_map.anchor_left = 0.12
	_map.anchor_right = 0.88
	_map.anchor_top = 0.08
	_map.anchor_bottom = 0.66
	_content.add_child(_map)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.92), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 1)
	gt.fill_to = Vector2(0.5, 0.35)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(shade)

	var col := VBoxContainer.new()
	col.anchor_left = 0.12
	col.anchor_right = 0.88
	col.anchor_top = 0.70
	col.anchor_bottom = 0.95
	col.add_theme_constant_override("separation", 12)
	_content.add_child(col)
	_title = Label.new()
	_title.add_theme_color_override("font_color", UiTheme.GOLD)
	_title.add_theme_font_size_override("font_size", 26)
	col.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 34)
	_text.add_theme_color_override("font_color", UiTheme.TEXT)
	col.add_child(_text)

	_hint = Label.new()
	_hint.text = "Space: next     Esc: skip"
	_hint.add_theme_color_override("font_color", UiTheme.DIM)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_hint)

	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Radio" if AudioServer.get_bus_index(&"Radio") >= 0 else &"Master"
	add_child(_voice)

	if pending.is_empty():
		_finish_cards()
	else:
		show_card(0)


func show_card(i: int) -> void:
	index = i
	var card: Dictionary = pending[i]
	var image: String = card.get("image", "")
	_image.texture = load(image) if image != "" else null
	_image.visible = _image.texture != null
	var act := int(card.get("act", 0))
	_map.visible = act > 0
	if act > 0:
		_map.act = act
	_title.text = card.get("title", "")
	_title.visible = _title.text != ""
	_text.text = card.get("text", "")
	var length := 0.0
	_voice.stop()
	var voice: String = card.get("voice", "")
	if voice != "":
		var stream: AudioStream = load(voice)
		if stream:
			_voice.stream = stream
			_voice.play()
			length = stream.get_length()
	Music.duck(get_tree(), length > 0.0)
	_time_left = card_seconds(card, length)
	_content.modulate.a = 0.0
	create_tween().tween_property(_content, "modulate:a", 1.0, FADE)


func next() -> void:
	if _complete or _done:
		return
	if _roll:
		_show_complete()
	elif index + 1 < pending.size():
		show_card(index + 1)
	else:
		_finish_cards()


## Esc: skip the remaining cards (and the credits roll).
func skip() -> void:
	if _complete or _done:
		return
	if _roll:
		_show_complete()
	else:
		_finish_cards()


func _finish_cards() -> void:
	_voice.stop()
	Music.duck(get_tree(), false)
	if after == After.COMPLETE:
		_roll_credits()
		return
	_done = true
	_continue(get_tree(), after, mission)


func _process(delta: float) -> void:
	if _complete or _done:
		return
	if _roll:
		_roll.position.y -= CREDITS_SPEED * delta
		if _roll.position.y + _roll.size.y < 0.0:
			_show_complete()
		return
	_time_left -= delta
	if _time_left <= 0.0 and index >= 0:
		next()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		skip()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("fire") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		next()
		get_viewport().set_input_as_handled()


# --- after the ending -------------------------------------------------------------

func _roll_credits() -> void:
	Story.mark_seen("ending")
	_content.visible = false
	_hint.text = "Esc: skip"
	_roll = VBoxContainer.new()
	_roll.name = "CreditsRoll"
	_roll.add_theme_constant_override("separation", 10)
	_roll.custom_minimum_size = Vector2(size.x, 0)
	_roll.position = Vector2(0, size.y)
	add_child(_roll)
	_roll.add_child(_centred(UiTheme.logo(640.0)))
	for line: Array in Credits.lines():
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if line[1] == "" and line[0] != "":
			l.text = "\n" + String(line[0])
			l.add_theme_color_override("font_color", UiTheme.GOLD)
			l.add_theme_font_size_override("font_size", 24)
		elif line[0] == "":
			l.text = line[1]
			l.add_theme_color_override("font_color", UiTheme.DIM)
		else:
			l.text = "%s\n%s" % [line[0], line[1]]
		_roll.add_child(l)


func _centred(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


func _show_complete() -> void:
	if _complete:
		return
	if _roll:
		_roll.queue_free()
		_roll = null
	_hint.visible = false
	_content.visible = false
	_complete = CenterContainer.new()
	_complete.name = "CampaignComplete"
	_complete.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_complete)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_complete.add_child(col)
	var title := Label.new()
	title.text = "CAMPAIGN COMPLETE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	col.add_child(title)
	var stats := Label.new()
	stats.name = "Totals"
	stats.text = totals_text()
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 24)
	col.add_child(stats)
	var b := Button.new()
	b.name = "MainMenu"
	b.text = "Main menu"
	b.custom_minimum_size = Vector2(320, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: get_tree().change_scene_to_file(MENU_SCENE))
	col.add_child(b)
	b.grab_focus.call_deferred()


static func totals_text() -> String:
	var t := Story.totals()
	var secs := int(t["time"])
	return "Missions completed: %d of %d\nTotal score (best runs): %d\nTime in the field (best runs): %d:%02d:%02d\nKills: %d\nS ranks: %d" % [
		t["completed"], t["missions"], t["score"], secs / 3600, (secs / 60) % 60, secs % 60, t["kills"], t["s_ranks"]]
