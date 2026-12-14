class_name TacticalMap
extends Control
## The map: an aerial photo of the battlefield, taken once at the start of the
## round with an orthographic camera looking straight down, with markers on
## top (you, the objective, ammo crates, the aid post). Two of these live in
## the HUD: a minimap in the bottom-right corner that turns with you, and the
## full map (M / Back on a controller) with north up.
## North is -Z, so the photo's top edge is the village side.

enum Mode { MINI, FULL }

## Area of the photo, in world X / Z metres (Mission 1 and 2's map; main.gd
## sets `area` and `aid_post` from the map, so the city gets its own).
const AREA := Rect2(-130, -190, 260, 260)
static var area := AREA
const PHOTO_SIZE := 1024
const MINI_SIZE := 210.0
const MINI_RANGE := 90.0   ## metres from you to the minimap's edge
const AID_POST := Vector3(0, 0, 14)
static var aid_post := AID_POST

static var photo: Texture2D

var mode := Mode.MINI
var player_pos := Vector3.ZERO
var heading := 0.0
var objective_pos: Variant = null
var crates: PackedVector3Array = []


## Takes the aerial photo of `world` (a node in the 3D scene). Waits two
## frames for the render. Leaves `photo` null where nothing can render
## (headless tests).
static func capture(world: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(PHOTO_SIZE, PHOTO_SIZE)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.msaa_3d = Viewport.MSAA_2X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = area.size.y
	cam.near = 1.0
	cam.far = 600.0
	cam.cull_mask = 1   # world only: no player body, no first-person hands' extra layers
	cam.position = Vector3(area.get_center().x, 300.0, area.get_center().y)
	cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.24, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	vp.add_child(cam)
	world.add_child(vp)
	cam.current = true
	await world.get_tree().process_frame
	await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img and not img.is_empty():
		photo = ImageTexture.create_from_image(img)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if mode == Mode.MINI:
		set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		offset_left = -MINI_SIZE - 24.0
		offset_right = -24.0
		offset_top = -MINI_SIZE - 24.0
		offset_bottom = -24.0
	else:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false


func set_view(pos: Vector3, yaw: float, objective: Variant, crate_positions: PackedVector3Array) -> void:
	player_pos = pos
	heading = CombatHud.heading_from_yaw(yaw)
	objective_pos = objective
	crates = crate_positions
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if mode == Mode.MINI:
		_draw_mini()
	else:
		_draw_full()


# --- Minimap: centred on you, turned so straight ahead is up. -------------

func _draw_mini() -> void:
	var c := size / 2.0
	var scale_px := (size.x / 2.0) / MINI_RANGE
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.14, 0.1, 0.85))
	draw_set_transform(c, -heading, Vector2(scale_px, scale_px))
	if photo:
		draw_texture_rect(photo, Rect2(area.position - Vector2(player_pos.x, player_pos.z), area.size), false, Color(1, 1, 1, 0.9))
	draw_set_transform(Vector2.ZERO)
	for p in crates:
		_crate_icon(_mini_point(p, c, scale_px), 5.0)
	_cross_icon(_mini_point(aid_post, c, scale_px), 6.0)
	if objective_pos is Vector3:
		var o := _mini_point(objective_pos, c, scale_px)
		var r := size.x / 2.0 - 8.0
		if o.distance_to(c) > r:
			o = c + (o - c).normalized() * r   # off the map: pin it to the edge
		_objective_icon(o, 7.0)
	_player_icon(c, 0.0, 9.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.9), false, 2.0)
	var font := get_theme_default_font()
	var north := c + Vector2(0, -(size.y / 2.0 - 12.0)).rotated(-heading)
	draw_string(font, north - Vector2(5, -6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.86, 0.45))


func _mini_point(p: Vector3, c: Vector2, scale_px: float) -> Vector2:
	return c + (Vector2(p.x - player_pos.x, p.z - player_pos.z) * scale_px).rotated(-heading)


# --- Full map: the whole area, north up. -----------------------------------

func _draw_full() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var side := minf(size.x, size.y) * 0.86
	var rect := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
	draw_rect(rect, Color(0.2, 0.24, 0.16))
	if photo:
		draw_texture_rect(photo, rect, false)
	var font := get_theme_default_font()
	# 50 m grid.
	var x := ceilf(area.position.x / 50.0) * 50.0
	while x < area.end.x:
		var sx := _full_point(Vector3(x, 0, 0), rect).x
		draw_line(Vector2(sx, rect.position.y), Vector2(sx, rect.end.y), Color(1, 1, 1, 0.12), 1.0)
		x += 50.0
	var z := ceilf(area.position.y / 50.0) * 50.0
	while z < area.end.y:
		var sy := _full_point(Vector3(0, 0, z), rect).y
		draw_line(Vector2(rect.position.x, sy), Vector2(rect.end.x, sy), Color(1, 1, 1, 0.12), 1.0)
		z += 50.0
	for p in crates:
		_crate_icon(_full_point(p, rect), 7.0)
	_cross_icon(_full_point(aid_post, rect), 8.0)
	if objective_pos is Vector3:
		_objective_icon(_full_point(objective_pos, rect), 10.0)
	_player_icon(_full_point(player_pos, rect), heading, 12.0)
	draw_rect(rect, Color(0, 0, 0, 0.9), false, 3.0)
	draw_string(font, rect.position + Vector2(10, 28), "N  ^", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.86, 0.45))
	draw_string(font, Vector2(rect.position.x, rect.end.y + 26), "Gold: objective    Yellow: ammo crate    Red cross: aid post    Grid: 50 m    [M] close",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.9))


func _full_point(p: Vector3, rect: Rect2) -> Vector2:
	var u := (p.x - area.position.x) / area.size.x
	var v := (p.z - area.position.y) / area.size.y
	return rect.position + Vector2(u, v) * rect.size


# --- Icons. ----------------------------------------------------------------

func _player_icon(at: Vector2, rot: float, s: float) -> void:
	var pts := PackedVector2Array([Vector2(0, -s), Vector2(s * 0.65, s * 0.7), Vector2(0, s * 0.35), Vector2(-s * 0.65, s * 0.7)])
	for i in pts.size():
		pts[i] = at + pts[i].rotated(rot)
	draw_colored_polygon(pts, Color(0.35, 0.85, 1.0))
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0), 1.5)


func _objective_icon(at: Vector2, s: float) -> void:
	var pts := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)])
	draw_colored_polygon(pts, Color(1.0, 0.8, 0.25))
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0), 1.5)


func _crate_icon(at: Vector2, s: float) -> void:
	draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), Color(0.95, 0.85, 0.2))
	draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), Color(0, 0, 0), false, 1.5)


func _cross_icon(at: Vector2, s: float) -> void:
	draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), Color(1, 1, 1))
	draw_rect(Rect2(at - Vector2(s * 0.3, s * 0.8), Vector2(s * 0.6, s * 1.6)), Color(0.85, 0.1, 0.1))
	draw_rect(Rect2(at - Vector2(s * 0.8, s * 0.3), Vector2(s * 1.6, s * 0.6)), Color(0.85, 0.1, 0.1))
