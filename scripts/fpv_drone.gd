class_name FpvDrone
extends CharacterBody3D
## Player-controlled strike FPV drone, flown in a simplified angle mode.
## Scene: scenes/fpv_drone.tscn (the camera there has a 20 degree uptilt).
##   Mouse X / Y : yaw / pitch (nose down to fly forward)
##   A / D       : roll
##   W / S       : throttle up / down (about 0.41 hovers)
##   Fire        : detonate
##   F           : abandon and return to the soldier
##   Aim (RMB)   : thermal camera on / off
## The video feed degrades with distance and when terrain blocks the link.
##
## With `bomber` set it's the heavier bomb-drop drone instead: the camera
## looks down, Fire drops one of BOMBS small bombs, a crash just wrecks it,
## and flying it back within RECOVER_RANGE of where you launched it and
## pressing F (or J) lands it to use again.

signal ended(reason: String)
signal thermal_changed(on: bool)

const BOMBS := 3
const RECOVER_RANGE := 15.0
const BOMB_COOLDOWN := 0.6

@export var max_thrust := 24.0        ## m/s² at full throttle
@export var battery_seconds := 120.0
@export var max_range := 300.0        ## metres from the launch point
@export var blast_radius := 6.0
@export var blast_damage := 150.0
@export var mouse_sensitivity := 0.003
@export var bomber := false

var bombs := 0
var thermal := false
var _bomb_cooldown := 0.0

var throttle := 0.42
var battery := 120.0
var signal_quality := 1.0
var home := Vector3.ZERO
@onready var camera: Camera3D = $Camera

var _pitch := 0.0
var _yaw := 0.0
var _roll := 0.0
var _age := 0.0
var _link_check := 0.0
var _link_blocked := false
var _done := false


func _ready() -> void:
	add_to_group("player_drone")
	add_to_group("damageable")
	battery = battery_seconds
	home = global_position
	_yaw = rotation.y
	camera.current = true
	if bomber:
		max_thrust = 20.0          # heavier: hovers at about half throttle
		throttle = 0.5
		bombs = BOMBS
		battery_seconds *= 1.5
		battery = battery_seconds
		camera.rotation.x = deg_to_rad(-60.0)   # look down at what's below
		var frame := get_node_or_null("Frame") as Node3D
		if frame:
			frame.scale = Vector3(1.8, 1.4, 1.8)


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, deg_to_rad(-75.0), deg_to_rad(60.0))


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta

	var look := GameSettings.stick_look(delta)
	_yaw -= look.x
	_pitch = clampf(_pitch - look.y, deg_to_rad(-75.0), deg_to_rad(60.0))
	var roll_input := Input.get_axis("move_right", "move_left")
	_roll = lerpf(_roll, roll_input * deg_to_rad(35.0), clampf(4.0 * delta, 0.0, 1.0))
	throttle = clampf(throttle + Input.get_axis("move_back", "move_forward") * 0.7 * delta, 0.0, 1.0)
	rotation = Vector3(_pitch, _yaw, _roll)

	var accel := global_basis.y * max_thrust * throttle + Vector3.DOWN * 9.8 - velocity * 0.35
	velocity += accel * delta
	var collision := move_and_collide(velocity * delta)
	if collision:
		if velocity.length() > 3.0 or collision.get_collider().has_method("damage"):
			if bomber:
				abandon("crashed")
			else:
				detonate()
			return
		velocity = velocity.slide(collision.get_normal()) * 0.5

	battery -= delta * (0.5 + throttle)
	_update_link(delta)

	_bomb_cooldown -= delta
	if _age > 0.3:
		if Input.is_action_just_pressed("aim"):
			set_thermal(not thermal)
		if Input.is_action_just_pressed("fire"):
			if bomber:
				drop_bomb()
			else:
				detonate()
				return
		if Input.is_action_just_pressed("toggle_drone") or (bomber and Input.is_action_just_pressed("toggle_bomber")):
			if bomber and can_recover():
				abandon("recovered")
			else:
				abandon("abandoned")
			return
	if battery <= 0.0:
		abandon("battery empty")
	elif signal_quality <= 0.0:
		abandon("signal lost")


func _update_link(delta: float) -> void:
	_link_check -= delta
	if _link_check <= 0.0:
		_link_check = 0.2
		var query := PhysicsRayQueryParameters3D.create(global_position, home + Vector3.UP * 2.0)
		query.exclude = [get_rid()]
		_link_blocked = not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	var dist := global_position.distance_to(home)
	var q := 1.0 - pow(dist / max_range, 2.0)
	if _link_blocked:
		q -= 0.35
	signal_quality = clampf(q, 0.0, 1.0)


func speed() -> float:
	return velocity.length()


func altitude() -> float:
	return global_position.y


func set_thermal(enable: bool) -> void:
	thermal = enable
	thermal_changed.emit(enable)


## Bomber: lets one bomb go, straight down with the drone's own drift.
func drop_bomb() -> DroneBomb:
	if not bomber or bombs <= 0 or _bomb_cooldown > 0.0 or _done:
		return null
	bombs -= 1
	_bomb_cooldown = BOMB_COOLDOWN
	var bomb := DroneBomb.new()
	bomb.dropped_by = self
	get_parent().add_child(bomb)
	bomb.global_position = global_position + Vector3.DOWN * 0.3
	bomb.linear_velocity = velocity
	bomb.add_collision_exception_with(self)
	return bomb


## Close enough to home to land it and use it again.
func can_recover() -> bool:
	return global_position.distance_to(home) < RECOVER_RANGE


func detonate() -> void:
	if _done:
		return
	_done = true
	Effects.explode(get_parent() as Node3D, global_position, blast_radius, blast_damage, self, 260.0)
	ended.emit("detonated")
	queue_free()


## Ends the flight without a strike: battery, signal loss, operator choice.
func abandon(reason: String) -> void:
	if _done:
		return
	_done = true
	ended.emit(reason)
	queue_free()


func damage(_amount: float, _source: Node = null) -> void:
	abandon("shot down")
