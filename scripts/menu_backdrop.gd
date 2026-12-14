class_name MenuBackdrop
extends Control
## The picture behind the title screen and the menus: an in-game shot that
## drifts slowly (pan and zoom), darkened towards the left where the menu
## sits, with ash floating up through it.

const IMAGE := "res://assets/ui/backdrop.jpg"
const DRIFT_SECONDS := 40.0

var _pic: TextureRect
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var base := ColorRect.new()
	base.color = Color(0.04, 0.045, 0.04)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)

	_pic = TextureRect.new()
	if ResourceLoader.exists(IMAGE):
		_pic.texture = load(IMAGE)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)

	# Dark on the left (menu side) and along the bottom.
	add_child(_shade(Vector2(0, 0.5), Vector2(1, 0.5), [Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.15)]))
	add_child(_shade(Vector2(0.5, 1), Vector2(0.5, 0), [Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))

	var ash := CPUParticles2D.new()
	ash.amount = 70
	ash.lifetime = 14.0
	ash.preprocess = 14.0
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.direction = Vector2(0.3, -1)
	ash.spread = 25.0
	ash.gravity = Vector2.ZERO
	ash.initial_velocity_min = 8.0
	ash.initial_velocity_max = 26.0
	ash.scale_amount_min = 1.0
	ash.scale_amount_max = 2.6
	ash.color = Color(1.0, 0.78, 0.5, 0.45)
	ash.name = "Ash"
	add_child(ash)
	resized.connect(func() -> void:
		ash.position = Vector2(size.x * 0.5, size.y + 10)
		ash.emission_rect_extents = Vector2(size.x * 0.6, 10))
	ash.position = Vector2(size.x * 0.5, size.y + 10)
	ash.emission_rect_extents = Vector2(maxf(size.x, 1600.0) * 0.6, 10)


func _process(delta: float) -> void:
	# Slow pan and zoom, back and forth.
	_t += delta
	var k := 0.5 - 0.5 * cos(TAU * _t / (DRIFT_SECONDS * 2.0))
	var zoom := lerpf(1.06, 1.14, k)
	_pic.pivot_offset = size * Vector2(lerpf(0.35, 0.65, k), 0.5)
	_pic.scale = Vector2(zoom, zoom)


func _shade(from: Vector2, to: Vector2, colors: Array) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray(colors)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = from
	tex.fill_to = to
	tex.width = 64
	tex.height = 64
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
