class_name Weapon
extends Node3D
## Rifle: magazine, reload, fire rate, spread and recoil. Each bullet follows a
## ballistic path with drop and drag (Rust when built, see scripts/ballistics.gd)
## and travels along it in real time: the path is precomputed, then raycast
## piece by piece as the bullet flies, so distant targets get hit a moment later.
## Every few rounds is a visible tracer. Bullets passing close to an enemy
## suppress it. Attach this node under a Camera3D.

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
@export var tracer_every := 4       ## every Nth round is a tracer, 0 = none
@export var suppression_radius := 1.5  ## metres; near misses inside this suppress enemies
@export var automatic := true          ## false: one shot per trigger pull
@export var recoil := 1.0              ## recoil multiplier
@export var shot_volume_db := -4.0
@export var shot_pitch := 1.0

const STEP := 1.0 / 240.0   ## seconds between trajectory points

## A bullet in flight.
class Bullet:
	var path: PackedVector3Array
	var index := 0
	var age := 0.0
	var tracer: MeshInstance3D
	var suppressed := {}   ## instance ids of enemies already suppressed by this bullet

var ammo := 0
var start_reserve := 150   ## what an ammo crate tops you up to
var shots_fired := 0
const HEADSHOT_MULTIPLIER := 2.0   ## bullets to the head do double damage
var hits := 0   ## rounds that hit an enemy
var reloading := false
var aiming := false
var steady := 1.0   ## spread and recoil multiplier: lower crouched or prone (set by Player)
var owner_body: CollisionObject3D

var _cooldown := 0.0
var _reload_left := 0.0
var _kick := 0.0
@onready var _mesh: MeshInstance3D = $Model
@onready var _flash: OmniLight3D = $MuzzleFlash
var _bullets: Array[Bullet] = []
var _rounds_fired := 0
var _tracer_mat: StandardMaterial3D

const HIP_POS := Vector3(0.2, -0.2, -0.5)
const AIM_POS := Vector3(0.0, -0.12, -0.38)


## A bolt-action sniper rifle: 5 rounds, one-shot kills, flat and fast,
## zeroed at about 300 m, no tracers, wild from the hip. Scoped at 8x by Player.
static func make_sniper() -> Weapon:
	var w := Weapon.new()
	w.name = "Sniper"
	w.damage = 150.0
	w.rpm = 45.0
	w.automatic = false
	w.mag_size = 5
	w.reserve_ammo = 25
	w.reload_time = 3.2
	w.max_distance = 900.0
	w.muzzle_velocity = 900.0
	w.drag = 0.0005
	w.zero_angle = 0.0021
	w.hip_spread = 0.05
	w.aim_spread = 0.0002
	w.tracer_every = 0
	w.suppression_radius = 3.0
	w.recoil = 2.5
	w.shot_volume_db = 0.0
	w.shot_pitch = 0.8
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = load("res://assets/quaternius/meshes/sniper_rifle.res")
	model.scale = Vector3.ONE * 0.8
	w.add_child(model)
	var flash := OmniLight3D.new()
	flash.name = "MuzzleFlash"
	flash.light_color = Color(1, 0.8, 0.5)
	flash.light_energy = 0.0
	flash.omni_range = 5.0
	flash.position = Vector3(0.18, -0.12, -1.0)
	w.add_child(flash)
	return w


func _ready() -> void:
	ammo = mag_size
	start_reserve = reserve_ammo
	_mesh.position = HIP_POS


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
	shots_fired += 1
	Civilian.alarm_near(get_tree(), cam.global_position, 70.0)
	_cooldown = 60.0 / rpm
	_flash.light_energy = 3.0
	_kick = 0.05 * recoil

	var spread := (aim_spread if aiming else hip_spread) * steady
	var basis := cam.global_basis
	var dir := (-basis.z + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
	dir = dir.rotated(basis.x, zero_angle)
	_spawn_bullet(cam.global_position, dir * muzzle_velocity)

	if owner_body and owner_body.has_method("add_recoil"):
		var scale := (0.5 if aiming else 1.0) * recoil * steady
		owner_body.call("add_recoil", randf_range(0.012, 0.02) * scale, randf_range(-0.006, 0.006) * scale)
	Sounds.play_2d(self, Sounds.RIFLE_SHOTS.pick_random(), shot_volume_db, 0.03, shot_pitch)
	fired.emit()
	return true


func _spawn_bullet(from: Vector3, velocity: Vector3) -> void:
	var b := Bullet.new()
	b.path = BallisticsHelper.trajectory(from, velocity, drag, 9.8, STEP, max_distance)
	_rounds_fired += 1
	if tracer_every > 0 and _rounds_fired % tracer_every == 0:
		b.tracer = _make_tracer()
	_bullets.append(b)
	# Advance by a frame right away so point-blank shots land this frame.
	if _advance(b, get_physics_process_delta_time()):
		_finish(b)


func _physics_process(delta: float) -> void:
	for b in _bullets.duplicate():
		if _advance(b, delta):
			_finish(b)


## Moves a bullet along its path. Returns true when it hit something or ran out of range.
func _advance(b: Bullet, delta: float) -> bool:
	b.age += delta
	var target := mini(int(b.age / STEP), b.path.size() - 1)
	var space := get_world_3d().direct_space_state
	for i in range(b.index + 1, target + 1):
		var a := b.path[i - 1]
		var c := b.path[i]
		_suppress_near(b, a, c)
		var query := PhysicsRayQueryParameters3D.create(a, c)
		if owner_body:
			query.exclude = [owner_body.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			_on_hit(hit)
			return true
	b.index = target
	if b.tracer and b.index > 0:
		var pos := b.path[b.index]
		var dir := (pos - b.path[b.index - 1]).normalized()
		b.tracer.global_position = pos
		if absf(dir.dot(Vector3.UP)) < 0.99:
			b.tracer.look_at(pos + dir, Vector3.UP)
	return b.index >= b.path.size() - 1


func _on_hit(hit: Dictionary) -> void:
	var collider: Object = hit["collider"]
	if collider.has_method("damage"):
		var enemy := (collider as Node).is_in_group("enemy")
		var dealt := damage
		if enemy:
			hits += 1
			if collider is Enemy:
				var head := (collider as Enemy).is_head_hit(hit["position"])
				(collider as Enemy).last_hit_head = head
				if head:
					dealt *= HEADSHOT_MULTIPLIER
		collider.call("damage", dealt, owner_body)
		if enemy and owner_body is Player:
			get_tree().call_group("hud", "hit_marker", float(collider.get("health")) <= 0.0)
	else:
		Effects.impact_mark(_world_root(), hit["position"])
		Sounds.play_3d(_world_root(), Sounds.impact_for(collider), hit["position"], -6.0, 0.15, 60.0)


func _finish(b: Bullet) -> void:
	_bullets.erase(b)
	if b.tracer:
		b.tracer.queue_free()


## Tells enemies the bullet passed close by (once per enemy per bullet).
func _suppress_near(b: Bullet, a: Vector3, c: Vector3) -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or b.suppressed.has(enemy.get_instance_id()):
			continue
		var chest := enemy.global_position + Vector3.UP * 1.3
		var closest := Geometry3D.get_closest_point_to_segment(chest, a, c)
		if closest.distance_to(chest) < suppression_radius and enemy.has_method("suppress"):
			b.suppressed[enemy.get_instance_id()] = true
			enemy.call("suppress", owner_body.global_position if owner_body else a)


func _make_tracer() -> MeshInstance3D:
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.55, 0.2)
	var tracer := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.025, 1.6)
	tracer.mesh = box
	tracer.material_override = _tracer_mat
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root().add_child(tracer)
	tracer.global_position = Vector3(0, -1000, 0)   # hidden until its first step
	return tracer


## Number of bullets still in flight (used by tests).
func bullets_in_flight() -> int:
	return _bullets.size()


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
