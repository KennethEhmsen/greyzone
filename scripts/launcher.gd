class_name Launcher
extends Node3D
## Shoulder-fired, single-shot, reloadable rocket launcher. Select it with 2
## (1 goes back to the rifle). It takes a while to reload, and the backblast
## hurts you if you fire with a wall right behind you.

signal fired

@export var rockets := 3              ## total, including the loaded one
@export var reload_time := 3.5
@export var backblast_range := 2.5    ## metres of clear space needed behind you
@export var backblast_damage := 35.0

const RocketScript := preload("res://scripts/rocket.gd")
const LAUNCH := preload("res://assets/audio/rocket_launch.wav")

var owner_body: Node3D = null
var loaded := true
var start_rockets := 3   ## what an ammo crate tops you up to
var reloading := false
var aiming := false
var _tube: MeshInstance3D


func _ready() -> void:
	start_rockets = rockets
	_tube = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.055
	tube.bottom_radius = 0.055
	tube.height = 1.0
	tube.radial_segments = 12
	_tube.mesh = tube
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.24, 0.28, 0.19)
	paint.roughness = 0.8
	_tube.material_override = paint
	_tube.rotation.x = PI / 2.0
	_tube.position = Vector3(0.22, -0.12, -0.25)
	add_child(_tube)
	var sight := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.08, 0.08)
	sight.mesh = box
	sight.material_override = paint
	sight.position = Vector3(0.17, -0.05, -0.45)
	add_child(sight)
	# Hands: right on the trigger grip under the tube, left steadying the
	# front (camera-space points, converted into the rotated tube's space).
	var rest := _tube.transform
	var inv := rest.affine_inverse()
	FPHands.attach(_tube, rest, inv * Vector3(0.22, -0.2, -0.12), inv * Vector3(0.2, -0.19, -0.45))


func _process(_delta: float) -> void:
	# Bring the tube to the eye when aiming.
	_tube.position = _tube.position.lerp(Vector3(0.12, -0.08, -0.25) if aiming else Vector3(0.22, -0.12, -0.25), 0.2)


## Rockets left, counting the loaded one.
func total() -> int:
	return rockets


func try_fire() -> bool:
	if not loaded or reloading or rockets <= 0:
		return false
	loaded = false
	rockets -= 1
	var cam := get_parent() as Node3D
	var forward := -cam.global_basis.z
	var world := _world_root()
	var rocket: Rocket = RocketScript.new()
	rocket.shooter = owner_body
	world.add_child(rocket)
	rocket.global_position = cam.global_position + forward * 0.9 + cam.global_basis.x * 0.1
	var spread := 0.0 if aiming else 0.02
	var dir := (forward + cam.global_basis.x * randf_range(-spread, spread) + cam.global_basis.y * randf_range(-spread, spread)).normalized()
	rocket.launch(dir)
	Sounds.play_2d(self, LAUNCH, -2.0, 0.03)
	_backblast(cam, forward, world)
	fired.emit()
	if owner_body and owner_body.has_method("add_recoil"):
		owner_body.call("add_recoil", 0.06, randf_range(-0.01, 0.01))
	if rockets > 0:
		reload()
	return true


func reload() -> void:
	if loaded or reloading or rockets <= 0:
		return
	reloading = true
	await get_tree().create_timer(reload_time, false).timeout
	reloading = false
	loaded = true


## Flash and dust behind the shooter; a wall close behind bounces it back.
func _backblast(cam: Node3D, forward: Vector3, world: Node3D) -> void:
	var behind := cam.global_position - forward * backblast_range
	var query := PhysicsRayQueryParameters3D.create(cam.global_position - forward * 0.3, behind)
	if owner_body is CollisionObject3D:
		query.exclude = [(owner_body as CollisionObject3D).get_rid()]
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and owner_body and owner_body.has_method("damage"):
		owner_body.call("damage", backblast_damage, self)
	var puff := OmniLight3D.new()
	puff.light_color = Color(1.0, 0.75, 0.45)
	puff.light_energy = 6.0
	puff.omni_range = 6.0
	world.add_child(puff)
	puff.global_position = cam.global_position - forward * 1.5
	var tw := puff.create_tween()
	tw.tween_property(puff, "light_energy", 0.0, 0.3)
	tw.tween_callback(puff.queue_free)


func _world_root() -> Node3D:
	var scene := get_tree().current_scene as Node3D
	if scene == null and owner_body:
		scene = owner_body.get_parent() as Node3D
	return scene
