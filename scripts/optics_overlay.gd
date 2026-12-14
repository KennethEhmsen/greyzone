class_name OpticsOverlay
extends Control
## What you see through the rifle scope or the binoculars: black all round
## the glass, a reticle with range marks in the scope, and the twin circles
## and a ranging scale in the binoculars, and a mil-dot reticle in the
## sniper scope. Drawn, so no textures needed.

enum Mode { NONE, SCOPE, BINOCULARS, SNIPER }

var mode := Mode.NONE:
	set(v):
		if v != mode:
			mode = v
			visible = mode != Mode.NONE
			queue_redraw()


## Breath left (0..1) for the sniper's hold-breath bar.
var breath := 1.0:
	set(v):
		if not is_equal_approx(v, breath):
			breath = v
			queue_redraw()

## Magnification shown in the sniper scope (8x / 12x / 18x).
var zoom := 0.0:
	set(v):
		if v != zoom:
			zoom = v
			queue_redraw()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := size
	var c := s / 2.0
	var black := Color(0, 0, 0)
	var far := s.length()   # thick enough to black out every corner
	match mode:
		Mode.SCOPE:
			var r := s.y * 0.46
			draw_arc(c, r + far / 2.0, 0.0, TAU, 96, black, far)
			draw_arc(c, r, 0.0, TAU, 96, Color(0.05, 0.05, 0.05), 6.0)
			var ink := Color(0.02, 0.02, 0.02, 0.95)
			# Thick posts from the edge, fine crosshair in the middle.
			for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
				draw_line(c + dir * r, c + dir * r * 0.35, ink, 5.0)
				draw_line(c + dir * r * 0.35, c, ink, 1.5)
			# Holdover marks below the centre for longer shots.
			for i in range(1, 5):
				var y := c.y + r * 0.07 * i
				var w := r * (0.06 if i % 2 == 0 else 0.035)
				draw_line(Vector2(c.x - w, y), Vector2(c.x + w, y), ink, 1.5)
			draw_circle(c, 2.0, Color(0.85, 0.1, 0.05))
		Mode.SNIPER:
			var r := s.y * 0.48
			draw_arc(c, r + far / 2.0, 0.0, TAU, 128, black, far)
			draw_arc(c, r, 0.0, TAU, 128, Color(0.04, 0.04, 0.04), 8.0)
			var ink := Color(0.01, 0.01, 0.01, 0.95)
			# Thin full-width crosshair, heavier outer posts, mil dots every 10%.
			for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
				draw_line(c + dir * r, c + dir * r * 0.55, ink, 4.0)
				draw_line(c + dir * r * 0.55, c, ink, 1.0)
				for i in range(1, 5):
					draw_circle(c + dir * r * 0.1 * i, 2.5, ink)
			if zoom > 0.0:
				var font := get_theme_default_font()
				var label := "%dx   [V / wheel]" % roundi(zoom)
				draw_string(font, Vector2(c.x + r * 0.62, c.y + r * 0.62), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.85, 0.8))
			# Hold-breath bar below the glass.
			var bar := Rect2(c.x - r * 0.3, c.y + r + 14.0, r * 0.6, 8.0)
			if bar.end.y < s.y:
				draw_rect(bar, Color(1, 1, 1, 0.25))
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * breath, bar.size.y)), Color(0.75, 0.9, 1.0, 0.85))
			var font2 := get_theme_default_font()
			draw_string(font2, Vector2(c.x - r * 0.62 - 150.0, c.y + r * 0.62), "Shift: hold breath", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.85, 0.8))
		Mode.BINOCULARS:
			var r := s.y * 0.42
			var off := Vector2(r * 0.62, 0)
			# Black everywhere except the two overlapping circles.
			var img := _mask(s, c - off, c + off, r)
			if img:
				draw_texture(img, Vector2.ZERO)
			var ink := Color(0.05, 0.08, 0.05, 0.8)
			draw_line(c + Vector2(-r * 0.5, 0), c + Vector2(r * 0.5, 0), ink, 1.2)
			for i in range(-5, 6):
				var h := 10.0 if i % 5 == 0 else 5.0
				var x := c.x + i * r * 0.1
				draw_line(Vector2(x, c.y - h), Vector2(x, c.y), ink, 1.2)
			draw_line(c + Vector2(0, -r * 0.08), c + Vector2(0, r * 0.25), ink, 1.2)


var _mask_cache: ImageTexture
var _mask_size := Vector2.ZERO


## The twin-circle mask, drawn at quarter size and cached per screen size.
func _mask(s: Vector2, a: Vector2, b: Vector2, r: float) -> ImageTexture:
	if _mask_cache and _mask_size == s:
		return _mask_cache
	if s.x < 4.0 or s.y < 4.0:
		return null
	var q := 4.0
	var w := maxi(1, int(s.x / q))
	var h := maxi(1, int(s.y / q))
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var p := Vector2(x, y) * q
			var d := minf(p.distance_to(a), p.distance_to(b)) - r
			var alpha := clampf(d / 8.0 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, alpha))
	img.resize(int(s.x), int(s.y), Image.INTERPOLATE_BILINEAR)
	_mask_cache = ImageTexture.create_from_image(img)
	_mask_size = s
	return _mask_cache
