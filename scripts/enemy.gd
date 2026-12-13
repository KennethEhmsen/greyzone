class_name Enemy
extends CharacterBody3D
## Rifleman AI. Patrols, spots the soldier or their drone, and shoots with
## accuracy that drops with distance, crouching and fast-moving targets.
## Next step: replace straight-line movement with NavigationAgent3D.

signal killed

enum State { PATROL, COMBAT, SEARCH, DEAD }

@export var health := 100.0
@export var sight_range := 55.0
@export var hearing_range := 10.0
@export var drone_hearing_range := 30.0
@export var walk_speed := 2.2
@export var shot_damage := 9.0

var state := State.PATROL
var patrol_points: Array[Vector3] = []

var _patrol_index := 0
var _target: Node3D
var _last_seen := Vector3.ZERO
var _lost_time := 0.0
var _search_time := 0.0
var _shot_timer := 1.0
var _scan_timer := 0.0
var _visual: Node3D
var _collider: CollisionShape3D
var _muzzle: OmniLight3D

const EYE := 1.6
const GRAVITY := 9.8


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("damageable")

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	_collider = CollisionShape3D.new()
	_collider.shape = shape
	_collider.position.y = 0.9
	add_child(_collider)

	_visual = Node3D.new()
	add_child(_visual)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	body.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.4, 0.33)
	body.material_override = mat
	body.position.y = 0.9
	_visual.add_child(body)
	var rifle := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.08, 0.7)
	rifle.mesh = box
	rifle.position = Vector3(0.25, 1.3, -0.4)
	_visual.add_child(rifle)

	_muzzle = OmniLight3D.new()
	_muzzle.light_color = Color(1.0, 0.8, 0.5)
	_muzzle.omni_range = 4.0
	_muzzle.light_energy = 0.0
	_muzzle.position = Vector3(0.25, 1.3, -0.9)
	add_child(_muzzle)

	if patrol_points.is_empty():
		var origin := global_position
		for offset: Vector3 in [Vector3(6, 0, 0), Vector3(6, 0, 6), Vector3(-6, 0, 6), Vector3(-6, 0, 0)]:
			patrol_points.append(origin + offset)
	_shot_timer = randf_range(0.5, 1.5)


func _physics_process(delta: float) -> void:
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 40.0)
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.2
		_look_for_targets()

	var move := Vector3.ZERO
	match state:
		State.PATROL:
			var point := patrol_points[_patrol_index]
			move = _flat(point - global_position)
			if move.length() < 0.6:
				_patrol_index = (_patrol_index + 1) % patrol_points.size()
			move = move.normalized() * walk_speed * 0.6
		State.COMBAT:
			if not _target_valid():
				state = State.SEARCH
				_search_time = 0.0
			else:
				_face(_target.global_position)
				_shot_timer -= delta
				if _shot_timer <= 0.0:
					_shoot()
				_lost_time += delta
				if _lost_time > 1.5:
					state = State.SEARCH
					_search_time = 0.0
		State.SEARCH:
			_search_time += delta
			move = _flat(_last_seen - global_position)
			if move.length() < 1.0 or _search_time > 10.0:
				state = State.PATROL
			move = move.normalized() * walk_speed

	if move.length() > 0.1:
		_face(global_position + move)
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()


func _look_for_targets() -> void:
	var best: Node3D = null
	var best_dist := INF
	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("player"))
	candidates.append_array(get_tree().get_nodes_in_group("player_drone"))
	for c in candidates:
		var t := c as Node3D
		if t == null or (t.get("is_dead") == true):
			continue
		var dist := global_position.distance_to(t.global_position)
		if dist > sight_range or dist >= best_dist:
			continue
		var is_drone := t.is_in_group("player_drone")
		var heard := dist < (drone_hearing_range if is_drone else hearing_range)
		var to := (t.global_position - global_position).normalized()
		var in_view := (-global_basis.z).dot(to) > cos(deg_to_rad(60.0))
		if (in_view or heard or state == State.COMBAT) and _can_see(t):
			best = t
			best_dist = dist
	if best:
		_target = best
		_last_seen = best.global_position
		_lost_time = 0.0
		if state != State.COMBAT:
			state = State.COMBAT
			_shot_timer = randf_range(0.4, 0.9)   # reaction time


func _can_see(t: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * EYE, _aim_point(t))
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == t


func _aim_point(t: Node3D) -> Vector3:
	if t.has_method("aim_point"):
		return t.call("aim_point")
	return t.global_position


func _shoot() -> void:
	_shot_timer = randf_range(0.45, 1.1)
	_muzzle.light_energy = 3.0
	if not _can_see(_target):
		return
	var dist := global_position.distance_to(_target.global_position)
	var chance := clampf(0.75 - dist / 120.0, 0.08, 0.75)
	if _target.get("crouching") == true:
		chance *= 0.6
	if _target.is_in_group("player_drone"):
		chance *= 0.35
	if randf() < chance:
		_target.call("damage", shot_damage, self)


func _target_valid() -> bool:
	return _target != null and is_instance_valid(_target) and _target.get("is_dead") != true


func _face(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.05:
		look_at(flat, Vector3.UP)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func damage(amount: float, source: Node = null) -> void:
	if state == State.DEAD:
		return
	health -= amount
	if health <= 0.0:
		_die()
		return
	# Getting hit reveals roughly where the shooter is.
	if source is Node3D and is_instance_valid(source):
		_last_seen = (source as Node3D).global_position
		if state == State.PATROL:
			state = State.SEARCH
			_search_time = 0.0


func _die() -> void:
	state = State.DEAD
	remove_from_group("damageable")
	remove_from_group("enemy")
	_collider.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:x", deg_to_rad(-88.0), 0.5)
	tw.parallel().tween_property(_visual, "position:y", -0.6, 0.5)
	killed.emit()
