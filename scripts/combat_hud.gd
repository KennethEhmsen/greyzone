class_name CombatHud
extends Control
## Combat read-outs drawn over the view: a compass strip with the objective
## marker and its distance, hit markers at the crosshair, and red arcs that
## point to whoever is shooting you. Fed every frame by main.gd via set_view().
## North is -Z on the map (toward the village); bearings are in radians,
## clockwise from north.

const STRIP_WIDTH := 560.0
const STRIP_FOV := deg_to_rad(110.0)   ## how much of the horizon the strip shows
const HIT_TIME := 0.25
const DAMAGE_TIME := 1.6
const LETTERS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}

var heading := 0.0
var player_pos := Vector3.ZERO
var objective_pos: Variant = null   ## Vector3, or null for none
var _hit_left := 0.0
var _hit_kill := false
var _damage: Array = []   ## [{"from": Vector3, "left": float}]
## A live enemy grenade near you (world position), or null.
var grenade_pos: Variant = null
var _pulse := 0.0
## Stamina left, 0..1, and whether you're winded (can't sprint). Set by main.gd.
var stamina := 1.0
var exhausted := false
## Friendly soldiers to tag: [{"pos": Vector3 (head), "name": String, "down": bool}]. Set by main.gd.
var friendlies: Array = []
## How suppressed you are, 0..1 (dark, shaky screen edges). Set by main.gd.
var suppression := 0.0


## Bearing of a world direction, clockwise from north (-Z).
static func bearing(dir: Vector3) -> float:
	return atan2(dir.x, -dir.z)


## The player's heading from its yaw (rotation.y).
static func heading_from_yaw(yaw: float) -> float:
	return -yaw


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_view(pos: Vector3, yaw: float, objective: Variant, grenade: Variant = null) -> void:
	grenade_pos = grenade
	player_pos = pos
	heading = heading_from_yaw(yaw)
	objective_pos = objective
	queue_redraw()


## Blue chevrons and names over your squad mates, so you don't shoot them.
## A downed one shows a red cross: go to him to patch him up.
func _draw_friendlies(font: Font) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for f: Dictionary in friendlies:
		var p: Vector3 = f["pos"]
		if cam.is_position_behind(p):
			continue
		var dist := cam.global_position.distance_to(p)
		if dist > 150.0:
			continue
		var at := cam.unproject_position(p + Vector3.UP * 0.45)
		var down: bool = f["down"]
		var col := Color(1.0, 0.3, 0.25, 0.95) if down else Color(0.45, 0.75, 1.0, 0.9)
		if down:
			draw_rect(Rect2(at + Vector2(-3, -9), Vector2(6, 18)), col)
			draw_rect(Rect2(at + Vector2(-9, -3), Vector2(18, 6)), col)
		else:
			draw_polyline(PackedVector2Array([at + Vector2(-8, -6), at, at + Vector2(8, -6)]), col, 3.0)
		if dist < 40.0:
			var label: String = f["name"] + ("  (H to help)" if down and dist < 3.0 else "")
			draw_string(font, at + Vector2(-60, -14), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, col)


## Dark bands closing in from the screen edges while you're under fire.
func _draw_suppression() -> void:
	var a := clampf(suppression, 0.0, 1.0)
	var steps := 8
	for i in steps:
		var t := float(i) / steps
		var w := size.x * 0.16 * a * (1.0 - t)
		var h := size.y * 0.16 * a * (1.0 - t)
		var col := Color(0, 0, 0, 0.11 * a)
		draw_rect(Rect2(0, 0, w, size.y), col)
		draw_rect(Rect2(size.x - w, 0, w, size.y), col)
		draw_rect(Rect2(0, 0, size.x, h), col)
		draw_rect(Rect2(0, size.y - h, size.x, h), col)


## Your shot hit an enemy; `kill` makes the marker red.
func hit_marker(kill := false) -> void:
	_hit_left = HIT_TIME
	_hit_kill = kill or _hit_kill and _hit_left > 0.0
	queue_redraw()


## You were hurt by something at world position `from`.
func damage_from(from: Vector3) -> void:
	_damage.append({"from": from, "left": DAMAGE_TIME})
	if _damage.size() > 6:
		_damage.pop_front()
	queue_redraw()


func hit_marker_visible() -> bool:
	return _hit_left > 0.0


func damage_arcs() -> int:
	return _damage.size()


func _process(delta: float) -> void:
	var dirty := false
	_pulse += delta
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0:
			_hit_kill = false
		dirty = true
	for d in _damage:
		d["left"] -= delta
	if not _damage.is_empty():
		_damage = _damage.filter(func(d: Dictionary) -> bool: return d["left"] > 0.0)
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var font := get_theme_default_font()
	if suppression > 0.02:
		_draw_suppression()
	_draw_compass(font)
	_draw_friendlies(font)
	if stamina < 0.999:
		var bar := Rect2(c.x - 80.0, size.y - 118.0, 160.0, 5.0)
		draw_rect(bar, Color(0, 0, 0, 0.35))
		var col := Color(1.0, 0.55, 0.2, 0.9) if exhausted else Color(0.9, 0.9, 0.8, 0.75)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * stamina, bar.size.y)), col)
	if grenade_pos is Vector3:
		_draw_grenade_warning(font, c)
	# Hit marker: four short diagonal strokes around the crosshair.
	if _hit_left > 0.0:
		var a := clampf(_hit_left / HIT_TIME, 0.0, 1.0)
		var col := Color(1.0, 0.2, 0.15, a) if _hit_kill else Color(1, 1, 1, a)
		for dir: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			draw_line(c + dir * 7.0, c + dir * 16.0, col, 2.5)
	# Damage arcs around the centre, pointing at the shooter.
	for d in _damage:
		var rel := wrapf(bearing((d["from"] as Vector3) - player_pos) - heading, -PI, PI)
		var a := clampf(d["left"] / DAMAGE_TIME, 0.0, 1.0)
		var ang := rel - PI / 2.0   # screen angle: up is straight ahead
		draw_arc(c, 150.0, ang - 0.32, ang + 0.32, 16, Color(0.9, 0.05, 0.0, 0.75 * a), 9.0)


func grenade_warning_visible() -> bool:
	return grenade_pos is Vector3


func _draw_grenade_warning(font: Font, c: Vector2) -> void:
	var to: Vector3 = (grenade_pos as Vector3) - player_pos
	var rel := wrapf(bearing(to) - heading, -PI, PI)
	var at := c + Vector2(0, -110.0).rotated(rel)
	var a := 0.6 + 0.4 * sin(_pulse * 14.0)
	draw_circle(at, 17.0, Color(0, 0, 0, 0.45 * a))
	draw_arc(at, 17.0, 0.0, TAU, 24, Color(1.0, 0.25, 0.1, a), 2.5)
	# A little grenade: body, lever and pin ring.
	draw_circle(at + Vector2(0, 3), 7.0, Color(1, 1, 1, a))
	draw_rect(Rect2(at + Vector2(-2, -8), Vector2(4, 5)), Color(1, 1, 1, a))
	draw_arc(at + Vector2(5, -7), 3.0, 0.0, TAU, 10, Color(1, 1, 1, a), 1.5)
	var d := "%d m" % roundi(Vector2(to.x, to.z).length())
	draw_string(font, at + Vector2(-14, 34), d, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.35, 0.2, a))


func _draw_compass(font: Font) -> void:
	var top := 18.0
	var mid := size.x / 2.0
	var half := STRIP_WIDTH / 2.0
	var px_per_rad := STRIP_WIDTH / STRIP_FOV
	draw_rect(Rect2(mid - half, top, STRIP_WIDTH, 30.0), Color(0, 0, 0, 0.28))
	for deg in range(0, 360, 15):
		var rel := wrapf(deg_to_rad(deg) - heading, -PI, PI)
		if absf(rel) > STRIP_FOV / 2.0:
			continue
		var x := mid + rel * px_per_rad
		if LETTERS.has(deg):
			var t: String = LETTERS[deg]
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(font, Vector2(x - w / 2.0, top + 22.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
					Color(1, 0.86, 0.45) if deg == 0 else Color(1, 1, 1, 0.9))
		else:
			draw_line(Vector2(x, top + 8.0), Vector2(x, top + 18.0), Color(1, 1, 1, 0.6), 1.5)
	draw_line(Vector2(mid, top - 4.0), Vector2(mid, top + 4.0), Color(1, 1, 1), 2.0)
	# Objective marker: on the strip, or pinned to its edge when behind you.
	if objective_pos is Vector3:
		var to: Vector3 = (objective_pos as Vector3) - player_pos
		var rel := wrapf(bearing(to) - heading, -PI, PI)
		var x := mid + clampf(rel, -STRIP_FOV / 2.0, STRIP_FOV / 2.0) * px_per_rad
		var y := top + 34.0
		var gold := Color(1.0, 0.8, 0.25)
		draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x - 7, y + 10), Vector2(x + 7, y + 10)]), gold)
		var dist := "%d m" % roundi(Vector2(to.x, to.z).length())
		var w := font.get_string_size(dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, Vector2(x - w / 2.0, y + 27.0), dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, gold)
