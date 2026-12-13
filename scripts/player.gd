class_name Player
extends CharacterBody3D
## First-person soldier: movement, mouse look, crouch, health and the rifle.
## While the FPV drone is flown, `controls_enabled` is false and the body
## stays where it is, still exposed to enemies.

signal died
signal damaged(amount: float)

const WeaponScript := preload("res://scripts/weapon.gd")

@export var walk_speed := 4.0
@export var sprint_speed := 7.0
@export var crouch_speed := 2.0
@export var jump_velocity := 4.5
@export var mouse_sensitivity := 0.0022
@export var max_health := 100.0

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const STAND_EYE := 1.6
const CROUCH_EYE := 0.95
const GRAVITY := 9.8
const BODY_LAYER := 2   ## render layer of the body mesh, hidden from the first-person camera

var health := 100.0
var controls_enabled := true
var is_dead := false
var crouching := false

var head: Node3D
var camera: Camera3D
var weapon: Weapon

var _shape: CapsuleShape3D
var _collider: CollisionShape3D
var _recoil_to_recover := 0.0
var _stride := 0.0


func _ready() -> void:
	add_to_group("player")
	add_to_group("damageable")
	health = max_health

	_shape = CapsuleShape3D.new()
	_shape.radius = 0.35
	_shape.height = STAND_HEIGHT
	_collider = CollisionShape3D.new()
	_collider.shape = _shape
	_collider.position.y = STAND_HEIGHT / 2.0
	add_child(_collider)

	# Body mesh: visible from the drone camera, hidden from our own camera.
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = STAND_HEIGHT
	body.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.38, 0.27)
	body.material_override = mat
	body.position.y = STAND_HEIGHT / 2.0
	body.layers = 1 << (BODY_LAYER - 1)
	add_child(body)

	head = Node3D.new()
	head.position.y = STAND_EYE
	add_child(head)

	camera = Camera3D.new()
	camera.fov = 75.0
	camera.cull_mask &= ~(1 << (BODY_LAYER - 1))
	head.add_child(camera)
	camera.current = true

	weapon = WeaponScript.new()
	weapon.owner_body = self
	camera.add_child(weapon)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		head.rotate_x(-motion.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func _process(delta: float) -> void:
	var active := controls_enabled and not is_dead
	var aiming := active and Input.is_action_pressed("aim")
	weapon.aiming = aiming
	camera.fov = lerpf(camera.fov, 50.0 if aiming else 75.0, clampf(10.0 * delta, 0.0, 1.0))
	if active:
		if Input.is_action_pressed("fire"):
			weapon.try_fire()
		if Input.is_action_just_pressed("reload"):
			weapon.reload()

	# Recover part of the recoil so sustained fire climbs but single shots settle.
	if _recoil_to_recover > 0.0:
		var step := minf(_recoil_to_recover, delta * 0.25)
		head.rotation.x -= step
		_recoil_to_recover -= step


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input_dir := Vector2.ZERO
	var wants_sprint := false
	if controls_enabled and not is_dead:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		_set_crouch(Input.is_action_pressed("crouch"))
		wants_sprint = Input.is_action_pressed("sprint") and input_dir.y < 0.0
		if Input.is_action_just_pressed("jump") and is_on_floor() and not crouching:
			velocity.y = jump_velocity

	var speed := walk_speed
	if crouching:
		speed = crouch_speed
	elif wants_sprint and not weapon.aiming:
		speed = sprint_speed

	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var accel := 12.0 if is_on_floor() else 2.0
	var t := clampf(accel * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, dir.x * speed, t)
	velocity.z = lerpf(velocity.z, dir.z * speed, t)
	move_and_slide()
	_footsteps(delta)

	var eye := CROUCH_EYE if crouching else STAND_EYE
	head.position.y = lerpf(head.position.y, eye, clampf(10.0 * delta, 0.0, 1.0))


## One footstep per stride; quieter when crouching.
func _footsteps(delta: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal < 0.5:
		_stride = 0.0
		return
	_stride += horizontal * delta
	var stride_length := 1.6 if horizontal > walk_speed + 0.5 else 1.2
	if _stride >= stride_length:
		_stride = 0.0
		Sounds.play_2d(self, Sounds.FOOTSTEPS.pick_random(), -18.0 if crouching else -10.0, 0.08)


func _set_crouch(value: bool) -> void:
	if value == crouching:
		return
	crouching = value
	var h := CROUCH_HEIGHT if crouching else STAND_HEIGHT
	_shape.height = h
	_collider.position.y = h / 2.0


## Called by the weapon after each shot.
func add_recoil(pitch: float, yaw: float) -> void:
	head.rotation.x = clampf(head.rotation.x + pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
	rotate_y(yaw)
	_recoil_to_recover += pitch * 0.6


## Point enemies aim at: chest height, lower when crouching.
func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.8 if crouching else 1.3)


func damage(amount: float, _source: Node = null) -> void:
	if is_dead:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount)
	if health <= 0.0:
		is_dead = true
		controls_enabled = false
		died.emit()
