class_name UiTheme
extends RefCounted
## The look of the menus: dark see-through buttons with a gold edge on the
## one that has focus (mouse, keyboard or controller), in Inter.
## Applied to the title, main menu, lobby and pause menu; everything inside
## them (settings, credits, dialogs) inherits it.

const GOLD := Color(0.86, 0.72, 0.38)
const TEXT := Color(0.92, 0.91, 0.86)
const DIM := Color(0.66, 0.68, 0.62)
const FONT := "res://assets/ui/fonts/Inter-Medium.otf"
const FONT_BOLD := "res://assets/ui/fonts/Inter-SemiBold.otf"

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = load(FONT)
	t.default_font_size = 18
	var bold: Font = load(FONT_BOLD)

	t.set_stylebox("normal", "Button", _box(Color(0.06, 0.07, 0.06, 0.72), Color(0, 0, 0, 0), 0))
	t.set_stylebox("hover", "Button", _box(Color(0.14, 0.15, 0.12, 0.85), GOLD, 4))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), GOLD, 4, true))
	t.set_stylebox("pressed", "Button", _box(Color(0.22, 0.2, 0.14, 0.9), GOLD, 4))
	t.set_stylebox("disabled", "Button", _box(Color(0.06, 0.07, 0.06, 0.4), Color(0, 0, 0, 0), 0))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 0.96, 0.85))
	t.set_color("font_focus_color", "Button", Color(1, 0.96, 0.85))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.47))
	t.set_font("font", "Button", bold)

	for kind in ["OptionButton", "CheckButton"]:
		t.set_stylebox("normal", kind, _box(Color(0.06, 0.07, 0.06, 0.6), Color(0, 0, 0, 0), 0))
		t.set_stylebox("hover", kind, _box(Color(0.14, 0.15, 0.12, 0.8), GOLD, 3))
		t.set_stylebox("focus", kind, _box(Color(0, 0, 0, 0), GOLD, 3, true))
		t.set_stylebox("pressed", kind, _box(Color(0.2, 0.19, 0.14, 0.85), GOLD, 3))
	t.set_color("font_color", "Label", TEXT)
	var panel := _box(Color(0.05, 0.055, 0.05, 0.88), Color(0.3, 0.3, 0.26, 0.9), 0)
	panel.border_width_top = 1
	panel.border_width_bottom = 1
	panel.border_width_right = 1
	panel.border_width_left = 1
	panel.content_margin_left = 28
	panel.content_margin_right = 28
	panel.content_margin_top = 22
	panel.content_margin_bottom = 22
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("grabber_area", "HSlider", GOLD)
	_theme = t
	return t


## A flat box with a coloured strip on the left (the focus marker).
static func _box(bg: Color, edge: Color, edge_px: int, draw_center_off := false) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.draw_center = not draw_center_off
	b.border_color = edge
	b.border_width_left = edge_px
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b


## The Grey Zone logo (stencil word mark with the map-line emblem) as a
## centred picture, `width` pixels wide.
static func logo(width := 620.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/ui/logo.png")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var t: Texture2D = r.texture
	r.custom_minimum_size = Vector2(width, width * t.get_height() / t.get_width())
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
