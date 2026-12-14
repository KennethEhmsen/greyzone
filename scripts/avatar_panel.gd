class_name AvatarPanel
extends HBoxContainer
## The Soldier page: pick your body, uniform, armband and call sign, with a
## turning preview of how team mates (and you, in third person) see you.
## Every change is saved at once (Avatar.save()).

signal changed

var _viewport: SubViewport
var _stage: Node3D
var _model: SoldierModel
var _body: OptionButton
var _uniform: OptionButton
var _armband: OptionButton
var _callsign: LineEdit


func _ready() -> void:
	Avatar.ensure_loaded()
	add_theme_constant_override("separation", 24)
	var holder := SubViewportContainer.new()
	holder.name = "Preview"
	holder.stretch = true
	holder.custom_minimum_size = Vector2(300, 420)
	add_child(holder)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	# On the camera, not a WorldEnvironment node: the pause menu's copy of
	# this page sits inside the mission, where Weather restyles those.
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.62, 0.6)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	_viewport.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.05, 3.3)
	cam.fov = 40
	cam.environment = env
	_viewport.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(col)
	var title := Label.new()
	title.text = "YOUR SOLDIER"
	title.add_theme_font_size_override("font_size", 22)
	col.add_child(title)
	_callsign = LineEdit.new()
	_callsign.name = "Callsign"
	_callsign.max_length = 16
	_callsign.text = Avatar.callsign
	_callsign.custom_minimum_size = Vector2(0, 36)
	_callsign.text_changed.connect(func(_t: String) -> void: _apply())
	_label(col, "Call sign (shown to team mates)")
	col.add_child(_callsign)
	_body = _options(col, "Body", Avatar.names(Avatar.BODIES), Avatar.index_of(Avatar.BODIES, Avatar.body))
	_uniform = _options(col, "Uniform", Avatar.names(Avatar.UNIFORMS), Avatar.index_of(Avatar.UNIFORMS, Avatar.uniform))
	_armband = _options(col, "Armband", Avatar.names(Avatar.ARMBANDS), Avatar.index_of(Avatar.ARMBANDS, Avatar.armband))
	var note := Label.new()
	note.text = "Each player picks their own. In co-op your team mates see you like this.\nF5 in a mission: third-person view."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color(0.7, 0.72, 0.65))
	col.add_child(note)
	_rebuild()


func _process(delta: float) -> void:
	if _model and is_visible_in_tree():
		_model.rotation.y += delta * 0.5


func focus_first() -> void:
	_callsign.grab_focus()


## Picks by index (tests and the D-pad use these too).
func pick(body: int, uniform: int, armband: int) -> void:
	_body.select(body)
	_uniform.select(uniform)
	_armband.select(armband)
	_apply()


func set_callsign(text: String) -> void:
	_callsign.text = text
	_apply()


func preview_model() -> SoldierModel:
	return _model


func _apply() -> void:
	Avatar.body = Avatar.BODIES[clampi(_body.selected, 0, Avatar.BODIES.size() - 1)]["id"]
	Avatar.uniform = Avatar.UNIFORMS[clampi(_uniform.selected, 0, Avatar.UNIFORMS.size() - 1)]["id"]
	Avatar.armband = Avatar.ARMBANDS[clampi(_armband.selected, 0, Avatar.ARMBANDS.size() - 1)]["id"]
	Avatar.callsign = Avatar.clean_callsign(_callsign.text)
	Coop.my_name = Avatar.callsign
	Avatar.save()
	_rebuild()
	changed.emit()


func _rebuild() -> void:
	var yaw := 0.4
	if _model:
		yaw = _model.rotation.y
		_model.queue_free()
	_model = Avatar.make_model()
	_model.combat_ready = true
	_model.rotation.y = yaw
	_stage.add_child(_model)
	_model.play_idle()


func _label(parent: Container, text: String) -> void:
	var l := Label.new()
	l.text = text
	parent.add_child(l)


func _options(parent: Container, label: String, items: Array[String], selected: int) -> OptionButton:
	_label(parent, label)
	var o := OptionButton.new()
	o.name = label
	for n in items:
		o.add_item(n)
	o.select(selected)
	o.custom_minimum_size = Vector2(0, 36)
	o.item_selected.connect(func(_i: int) -> void: _apply())
	parent.add_child(o)
	Sounds.hook_button(o)
	return o
