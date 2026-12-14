class_name ScoreHud
extends CanvasLayer
## The running score in the top-right corner, with a short "+150 Headshot"
## line under it each time you score.

var _total: Label
var _popup: Label
var _popup_time := 0.0


func _ready() -> void:
	layer = 5
	_total = _label(24, Vector2(-320, 70))
	_popup = _label(18, Vector2(-320, 102))
	_popup.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_total.text = "SCORE 0"


func _label(size: int, offset: Vector2) -> Label:
	var l := Label.new()
	l.anchor_left = 1.0
	l.anchor_right = 1.0
	l.offset_left = offset.x
	l.offset_right = -24.0
	l.offset_top = offset.y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func show_score(total: int, popup := "") -> void:
	_total.text = "SCORE %d" % total
	if popup != "":
		_popup.text = popup
		_popup.modulate.a = 1.0
		_popup_time = 2.0


func total_text() -> String:
	return _total.text


func _process(delta: float) -> void:
	if _popup_time > 0.0:
		_popup_time -= delta
		_popup.modulate.a = clampf(_popup_time / 0.5, 0.0, 1.0)
