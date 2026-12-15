class_name FrontMap
extends Control
## A simple drawn map of the Lowmarch for the act intro cards: the river
## Vell, the four places of the campaign, and the front line where it stands
## when the act begins (act 6 = after the campaign). Our side is shaded.
## Everything on it is fictional.

## The front line's x (0..1 of the width) at the start of each act.
const FRONT := {1: 0.30, 2: 0.37, 3: 0.52, 4: 0.69, 5: 0.84, 6: 0.97}
## Where each act happens, and its label.
const PLACES := [
	{"act": 1, "name": "Hollow Farm", "at": Vector2(0.27, 0.62)},
	{"act": 2, "name": "Ironbridge", "at": Vector2(0.44, 0.40)},
	{"act": 3, "name": "The Vell crossing", "at": Vector2(0.60, 0.56)},
	{"act": 4, "name": "Kettle Junction", "at": Vector2(0.79, 0.44)},
	{"act": 5, "name": "The Greyspine", "at": Vector2(0.90, 0.20)},
]
const LAND := Color(0.20, 0.21, 0.16)
const OURS := Color(0.42, 0.46, 0.36, 0.35)
const RIVER := Color(0.30, 0.42, 0.50)
const LINE := Color(0.80, 0.22, 0.16)
const INK := Color(0.92, 0.89, 0.80)
const GOLD := Color(0.86, 0.72, 0.38)

var act := 1:
	set(v):
		act = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## The front line's x at the start of `for_act`, as a fraction of the width.
static func front_x(for_act: int) -> float:
	return FRONT.get(clampi(for_act, 1, 6), 0.3)


func _p(v: Vector2) -> Vector2:
	return v * size


func _front_points(x: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var y := float(i) / 12.0
		pts.append(_p(Vector2(x + 0.025 * sin(y * 9.0 + x * 20.0), y)))
	return pts


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), LAND)
	# Field grid, faintly.
	for i in range(1, 16):
		draw_line(_p(Vector2(i / 16.0, 0)), _p(Vector2(i / 16.0, 1)), Color(1, 1, 1, 0.03), 1.0)
		draw_line(_p(Vector2(0, i / 16.0)), _p(Vector2(1, i / 16.0)), Color(1, 1, 1, 0.03), 1.0)
	# Our side: everything west of the front.
	var x := front_x(act)
	var poly := _front_points(x)
	poly.append(_p(Vector2(0, 1)))
	poly.append(_p(Vector2(0, 0)))
	draw_colored_polygon(poly, OURS)
	# The river Vell, north to south.
	var river := PackedVector2Array()
	for i in 21:
		var y := float(i) / 20.0
		river.append(_p(Vector2(0.57 + 0.04 * sin(y * 7.0) + 0.02 * sin(y * 17.0), y)))
	draw_polyline(river, RIVER, maxf(4.0, size.x * 0.008), true)
	# Railway into Kettle Junction.
	draw_line(_p(Vector2(0.79, 0.44)), _p(Vector2(1.0, 0.30)), INK * Color(1, 1, 1, 0.5), 2.0)
	draw_line(_p(Vector2(0.79, 0.44)), _p(Vector2(1.0, 0.62)), INK * Color(1, 1, 1, 0.5), 2.0)
	# Road from the farm to the junction.
	var road := PackedVector2Array([_p(Vector2(0.05, 0.66)), _p(Vector2(0.27, 0.62)), _p(Vector2(0.44, 0.40)), _p(Vector2(0.60, 0.56)), _p(Vector2(0.79, 0.44))])
	draw_polyline(road, Color(0.55, 0.50, 0.40, 0.7), 2.0, true)
	# The Greyspine: a few peaks in the north-east.
	for peak: Vector2 in [Vector2(0.86, 0.14), Vector2(0.91, 0.10), Vector2(0.96, 0.15), Vector2(0.88, 0.27), Vector2(0.95, 0.25)]:
		var w := 0.025
		draw_colored_polygon(PackedVector2Array([_p(peak + Vector2(-w, 0.04)), _p(peak), _p(peak + Vector2(w, 0.04))]), INK * Color(1, 1, 1, 0.25))
	# The front.
	draw_polyline(_front_points(x), LINE, 4.0, true)
	var font := get_theme_default_font()
	var fs := int(maxf(14.0, size.y * 0.035))
	for place: Dictionary in PLACES:
		var at := _p(place["at"])
		var current: bool = place["act"] == act
		var taken: bool = place["act"] < act
		draw_circle(at, 9.0 if current else 6.0, GOLD if current else (OURS * Color(1, 1, 1, 3) if taken else INK))
		if current:
			draw_arc(at, 18.0, 0.0, TAU, 32, GOLD, 2.0)
		draw_string(font, at + Vector2(14, -10), place["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if current or act == 6 else INK * Color(1, 1, 1, 0.7))
	draw_string(font, _p(Vector2(0.585, 0.08)), "Vell", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, RIVER.lightened(0.3))
	draw_string(font, _p(Vector2(0.03, 0.08)), "THE LOWMARCH", HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 1.2), INK)
	draw_string(font, _p(Vector2(x + 0.02, 0.95)), "front line", HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.85), LINE.lightened(0.3))
