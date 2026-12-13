class_name Weapon
extends Node3D
## Rifle: magazine, reload, fire rate, spread and recoil. Bullets follow a
## ballistic path with drop and drag (Rust when built, see scripts/ballistics.gd),
## raycast segment by segment. Attach it under a Camera3D.

signal fired

@export var damage := 34.0
@export var rpm := 600.0
@export var mag_size := 30
@export var reserve_ammo := 150
@export var reload_time := 2.2
@export var max_distance := 400.0
@export var muzzle_velocity := 880.0   ## m/s
@export var drag := 0.0011             ## quadratic drag factor, 1/m
@export var zero_angle := 0.0012       ## radians of barrel lift, zeroes the rifle at about 100 m
@export var hip_spread := 0.012   ## radians
@export var aim_spread := 0.002   ## radians

var ammo := 0
var reloading := false
var aiming := false
var owner_body: CollisionObject3D

var _cooldown := 0.0
var _reload_left := 0.0
var _kick := 0.0
var _mesh: MeshInstance3D
var _flash: OmniLight3D

const HIP_POS := Vector3(0.2, -0.2, -0.5)
const AIM_POS := Vector3(0.0, -0.12, -0.38)


func _ready() -> void:
	ammo = mag_size
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.08, 0.5)
	_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.13, 0.11)
	_mesh.material_override = mat
	_mesh.position = HIP_POS
	add_child(_mesh)

	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.5)
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_flash.position = Vector3(0.18, -0.12, -0.85)
	add_child(_flash)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_finish_reload()
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 60.0)
	_kick = move_toward(_kick, 0.0, delta * 0.6)
	var target := (AIM_POS if aiming else HIP_POS) + Vector3(0, 0, _kick)
	if reloading:
		target += Vector3(0, -0.15, 0)
	_mesh.position = _mesh.position.lerp(target, clampf(15.0 * delta, 0.0, 1.0))


## Fires one round if possible. Returns true when a round was fired.
func try_fire() -> bool:
	if reloading or _cooldown > 0.0:
		return false
	if ammo <= 0:
		reload()
		return false
	var cam := get_parent() as Camera3D
	if cam == null:
		return false
	ammo -= 1
	_cooldown = 60.0 / rpm
	_flash.light_energy = 3.0
	_kick = 0.05

	var spread := aim_spread if aiming else hip_spread
	var basis := cam.global_basis
	var dir := (-basis.z + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
	dir = dir.rotated(basis.x, zero_angle)
	var hit := _trace(cam.global_position, dir * muzzle_velocity)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		if collider.has_method("damage"):
			collider.call("damage", damage, owner_body)
		else:
			Effects.impact_mark(_world_root(), hit["position"])

	if owner_body and owner_body.has_method("add_recoil"):
		var scale := 0.5 if aiming else 1.0
		owner_body.call("add_recoil", randf_range(0.012, 0.02) * scale, randf_range(-0.006, 0.006) * scale)
	Sounds.play_2d(self, Sounds.RIFLE_SHOT, -4.0)
	fired.emit()
	return true


## Raycasts along the bullet's path and returns the first hit, or {}.
func _trace(from: Vector3, velocity: Vector3) -> Dictionary:
	var path := BallisticsHelper.trajectory(from, velocity, drag, 9.8, 1.0 / 240.0, max_distance)
	var space := get_world_3d().direct_space_state
	for i in range(1, path.size()):
		var query := PhysicsRayQueryParameters3D.create(path[i - 1], path[i])
		if owner_body:
			query.exclude = [owner_body.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			return hit
	return {}


func reload() -> void:
	if reloading or ammo == mag_size or reserve_ammo <= 0:
		return
	reloading = true
	_reload_left = reload_time
	Sounds.play_2d(self, Sounds.RELOAD, -6.0, 0.0)


func _finish_reload() -> void:
	var take := mini(mag_size - ammo, reserve_ammo)
	ammo += take
	reserve_ammo -= take
	reloading = false


func _world_root() -> Node3D:
	var scene := get_tree().current_scene as Node3D
	if scene == null and owner_body:
		scene = owner_body.get_parent() as Node3D
	return scene
