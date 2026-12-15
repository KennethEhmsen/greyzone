class_name MenuBackdrop
extends Control
## The picture behind the title screen and the menus: an in-game shot that
## drifts slowly (pan and zoom), darkened towards the left where the menu
## sits, with ash floating up through it. The burning houses in the picture
## get moving flames, glow and smoke columns (particles pinned to spots in
## the picture, so they pan and zoom with it).

const IMAGE := "res://assets/ui/backdrop.jpg"
const DRIFT_SECONDS := 40.0
const IMAGE_SIZE := Vector2(1920, 1080)
## Where the picture burns, in its own pixels: [x, y, size (1 = a house fire)].
const FIRES := [
	[1700.0, 725.0, 1.0],    # the block on the right, ground floor
	[1570.0, 690.0, 0.7],    # its doorway
	[1560.0, 745.0, 0.8],    # the rubble in front of it
	[1000.0, 705.0, 0.45],   # debris down the street
]
## Smoke columns: [x, y where they leave the roofs, size].
const SMOKES := [
	[1290.0, 520.0, 1.0],
	[1660.0, 470.0, 1.3],
	[1730.0, 680.0, 0.6],
]

var _pic: TextureRect
var _t := 0.0
## [node, image position, kind ("fire", "glow", "smoke"), size]
var _effects: Array = []
var _flicker := FastNoiseLite.new()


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
	_add_fires()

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
	_place_effects()


## Picture pixels -> position in _pic (the picture covers the control,
## keeping its aspect, centred).
func image_to_local(p: Vector2) -> Vector2:
	var s := maxf(size.x / IMAGE_SIZE.x, size.y / IMAGE_SIZE.y)
	return (size - IMAGE_SIZE * s) * 0.5 + p * s


func _place_effects() -> void:
	var s := maxf(size.x / IMAGE_SIZE.x, size.y / IMAGE_SIZE.y)
	for e: Array in _effects:
		var n := e[0] as Node2D
		n.position = image_to_local(e[1])
		n.scale = Vector2.ONE * s * float(e[3])
		if e[2] == "glow":
			var f := 0.75 + 0.25 * _flicker.get_noise_1d(_t * 40.0 + n.get_instance_id() % 97)
			n.modulate.a = f
			n.scale *= 0.95 + 0.1 * f


func _add_fires() -> void:
	_flicker.frequency = 0.08
	var puff := _soft_dot(Color(1, 1, 1, 1))
	for f: Array in FIRES:
		var at := Vector2(f[0], f[1])
		var glow := Sprite2D.new()
		glow.texture = _soft_dot(Color(1.0, 0.45, 0.1, 0.55))
		glow.material = _additive()
		glow.scale = Vector2.ONE * 2.0
		_pin(glow, at, "glow", float(f[2]) * 2.2)
		var fire := CPUParticles2D.new()
		fire.name = "Flames"
		fire.texture = puff
		fire.material = _additive()
		fire.amount = 70
		fire.lifetime = 0.9
		fire.preprocess = 1.0
		fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		fire.emission_rect_extents = Vector2(26, 3)
		fire.direction = Vector2(0, -1)
		fire.spread = 12.0
		fire.gravity = Vector2(0, -60)
		fire.initial_velocity_min = 20.0
		fire.initial_velocity_max = 80.0
		fire.scale_amount_min = 0.08
		fire.scale_amount_max = 0.19
		fire.scale_amount_curve = _curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 0.1)])
		fire.color_ramp = _ramp([Color(1, 0.95, 0.6, 0.0), Color(1, 0.8, 0.3, 0.9), Color(1, 0.4, 0.08, 0.7), Color(0.5, 0.1, 0.02, 0.0)], [0.0, 0.12, 0.5, 1.0])
		_pin(fire, at, "fire", float(f[2]))
	for sm: Array in SMOKES:
		var smoke := CPUParticles2D.new()
		smoke.name = "Smoke"
		smoke.texture = puff
		smoke.amount = 46
		smoke.lifetime = 11.0
		smoke.preprocess = 11.0
		smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		smoke.emission_rect_extents = Vector2(30, 6)
		smoke.direction = Vector2(0.1, -1)
		smoke.spread = 10.0
		smoke.gravity = Vector2(7, -2)
		smoke.initial_velocity_min = 26.0
		smoke.initial_velocity_max = 40.0
		smoke.angular_velocity_min = -8.0
		smoke.angular_velocity_max = 8.0
		smoke.scale_amount_min = 0.7
		smoke.scale_amount_max = 1.1
		smoke.scale_amount_curve = _curve([Vector2(0, 0.35), Vector2(1, 2.4)])
		smoke.color_ramp = _ramp([Color(0.08, 0.07, 0.07, 0.0), Color(0.09, 0.08, 0.08, 0.55), Color(0.14, 0.12, 0.12, 0.32), Color(0.2, 0.17, 0.16, 0.0)], [0.0, 0.12, 0.6, 1.0])
		_pin(smoke, Vector2(sm[0], sm[1]), "smoke", float(sm[2]))
	_place_effects()


func _pin(n: Node2D, at: Vector2, kind: String, s: float) -> void:
	_pic.add_child(n)
	_effects.append([n, at, kind, s])


func effect_count(kind: String) -> int:
	return _effects.filter(func(e: Array) -> bool: return e[2] == kind).size()


static func _soft_dot(c: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([c, Color(c.r, c.g, c.b, c.a * 0.45), Color(c.r, c.g, c.b, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


static func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 3.0
	for p: Vector2 in points:
		c.add_point(p)
	return c


static func _ramp(colors: Array, offsets: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	return g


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
