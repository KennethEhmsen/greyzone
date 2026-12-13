class_name Enemy
extends CharacterBody3D
## Rifleman AI.
##   PATROL : walks a loop of points around its post
##   COMBAT : holds position and shoots at a visible soldier or drone
##   COVER  : under fire, runs to the nearest spot the shooter can't see, crouches
##   SEARCH : advances on the last known position
##   FLANK  : one squad member at a time circles round to the side while the
##            others keep shooting from the front
## When a rifleman spots you it calls out, and squad mates within
## `callout_range` come looking. Near misses (see weapon.gd) also send it to cover.
## Movement follows the navigation mesh baked in level.gd, so it paths around
## houses, trench berms and trees.

signal killed

enum State { PATROL, COMBAT, COVER, SEARCH, FLANK, DEAD }

@export var health := 100.0
@export var sight_range := 55.0
@export var hearing_range := 10.0
@export var drone_hearing_range := 30.0
@export var walk_speed := 2.2
@export var run_speed := 4.5
@export var shot_damage := 9.0
@export var cover_search_radius := 12.0
@export var callout_range := 45.0
@export var flank_distance := 14.0

var state := State.PATROL
var patrol_points: Array[Vector3] = []
var crouching := false

var _patrol_index := 0
var _target: Node3D
var _last_seen := Vector3.ZERO
var _threat_pos := Vector3.ZERO
var _lost_time := 0.0
var _search_time := 0.0
var _shot_timer := 1.0
var _scan_timer := 0.0
var _cover_point := Vector3.ZERO
var _cover_wait := 0.0
var _cover_cooldown := 0.0
var _visual: Node3D
var _collider: CollisionShape3D
var _muzzle: OmniLight3D
var _agent: NavigationAgent3D
var _flank_point := Vector3.ZERO
var _flank_time := 0.0
var _flank_timer := 0.0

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

	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	_agent.radius = 0.45
	_agent.height = 1.8
	add_child(_agent)

	if patrol_points.is_empty():
		var origin := global_position
		for offset: Vector3 in [Vector3(6, 0, 0), Vector3(6, 0, 6), Vector3(-6, 0, 6), Vector3(-6, 0, 0)]:
			patrol_points.append(origin + offset)
	_shot_timer = randf_range(0.5, 1.5)
	_flank_timer = randf_range(5.0, 9.0)


func _physics_process(delta: float) -> void:
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 40.0)
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_cover_cooldown = maxf(_cover_cooldown - delta, 0.0)

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.2
		_look_for_targets()

	var move := Vector3.ZERO
	match state:
		State.PATROL:
			_set_crouch(false)
			var point := patrol_points[_patrol_index]
			if _flat(point - global_position).length() < 1.0:
				_patrol_index = (_patrol_index + 1) % patrol_points.size()
			move = _steer_to(point, walk_speed * 0.6)
		State.COMBAT:
			if not _target_valid():
				_start_search()
			else:
				_face(_target.global_position)
				_shot_timer -= delta
				if _shot_timer <= 0.0:
					_shoot()
				_lost_time += delta
				if _lost_time > 1.5:
					_start_search()
				else:
					_flank_timer -= delta
					if _flank_timer <= 0.0:
						_flank_timer = randf_range(6.0, 10.0)
						_try_flank()
		State.COVER:
			if _flat(_cover_point - global_position).length() > 0.9:
				_set_crouch(false)
				move = _steer_to(_cover_point, run_speed)
			else:
				_set_crouch(true)
				_face(_threat_pos)
				_cover_wait -= delta
				if _cover_wait <= 0.0:
					_set_crouch(false)
					_start_search()   # pop out and push towards the threat
		State.FLANK:
			_set_crouch(false)
			_flank_time += delta
			if _flat(_flank_point - global_position).length() < 1.2 or _flank_time > 12.0:
				state = State.COMBAT
				_lost_time = 0.0
			else:
				move = _steer_to(_flank_point, run_speed)
		State.SEARCH:
			_set_crouch(false)
			_search_time += delta
			if _flat(_last_seen - global_position).length() < 1.5 or _search_time > 12.0:
				state = State.PATROL
			move = _steer_to(_last_seen, walk_speed)

	if move.length() > 0.1:
		_face(global_position + move)
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()


## Velocity that follows the navigation path towards `point`.
func _steer_to(point: Vector3, speed: float) -> Vector3:
	if _agent.target_position.distance_to(point) > 0.5:
		_agent.target_position = point
	var next := _agent.get_next_path_position()
	var dir := _flat(next - global_position)
	if dir.length() < 0.05:
		# No path yet (navigation map still syncing): head straight for the point.
		dir = _flat(point - global_position)
	return dir.normalized() * speed


func _start_search() -> void:
	state = State.SEARCH
	_search_time = 0.0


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
		var alert := state == State.COMBAT or state == State.SEARCH
		if (in_view or heard or alert) and _can_see(t):
			best = t
			best_dist = dist
	if best:
		_target = best
		_last_seen = best.global_position
		_threat_pos = best.global_position
		_lost_time = 0.0
		if state == State.PATROL or state == State.SEARCH:
			state = State.COMBAT
			_shot_timer = randf_range(0.4, 0.9)   # reaction time
			_call_out(best.global_position)


## Tells nearby squad mates where the threat is.
func _call_out(pos: Vector3) -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		if node != self and global_position.distance_to((node as Node3D).global_position) < callout_range:
			node.call("hear_callout", pos)


## A squad mate spotted something: come and look unless already busy.
func hear_callout(pos: Vector3) -> void:
	if state == State.PATROL or state == State.SEARCH:
		_last_seen = pos
		_threat_pos = pos
		_start_search()


## Goes round the side of the target, but only if another squad mate is
## already fighting from the front and nobody else is flanking.
func _try_flank() -> void:
	var others_fighting := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == self:
			continue
		var other_state: int = node.get("state")
		if other_state == State.FLANK:
			return
		if other_state == State.COMBAT or other_state == State.COVER:
			others_fighting += 1
	if others_fighting == 0 or not _target_valid():
		return
	var target_pos := _target.global_position
	var away := _flat(global_position - target_pos).normalized()
	var side := away.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var point := target_pos + away * flank_distance * 0.6 + side * flank_distance
	_flank_point = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, point)
	_flank_time = 0.0
	state = State.FLANK


## A bullet passed close by: get into cover if possible.
func suppress(from: Vector3) -> void:
	if state == State.DEAD:
		return
	_threat_pos = from
	_last_seen = from
	if state != State.COVER and state != State.FLANK and _cover_cooldown <= 0.0 and _find_cover(from):
		state = State.COVER
		_cover_wait = randf_range(1.5, 3.0)
		_cover_cooldown = 8.0
	elif state == State.PATROL:
		_start_search()


func _can_see(t: Node3D) -> bool:
	var eye := global_position + Vector3.UP * (1.0 if crouching else EYE)
	var query := PhysicsRayQueryParameters3D.create(eye, _aim_point(t))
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
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOT, _muzzle.global_position, 0.0, 0.08)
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


## Nearest reachable point within `cover_search_radius` that the threat can't see.
## Returns false when there is nowhere to hide.
func _find_cover(threat: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var nav_map := get_world_3d().navigation_map
	var threat_eye := threat + Vector3.UP * 1.3
	var best_dist := INF
	var found := false
	for ring: float in [3.0, 6.0, 9.0, cover_search_radius]:
		for i in 12:
			var angle := TAU * i / 12.0
			var candidate := global_position + Vector3(cos(angle), 0.0, sin(angle)) * ring
			candidate = NavigationServer3D.map_get_closest_point(nav_map, candidate)
			if candidate.distance_to(global_position) > cover_search_radius + 1.0:
				continue
			var query := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 1.0, threat_eye)
			query.exclude = [get_rid()]
			var hit := space.intersect_ray(query)
			if hit.is_empty() or not (hit["collider"] is StaticBody3D):
				continue   # threat can see this spot
			var d := candidate.distance_to(global_position)
			if d < best_dist:
				best_dist = d
				_cover_point = candidate
				found = true
		if found:
			return true
	return false


func _set_crouch(value: bool) -> void:
	if value == crouching:
		return
	crouching = value
	_visual.scale.y = 0.6 if crouching else 1.0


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
	if source is Node3D and is_instance_valid(source):
		_threat_pos = (source as Node3D).global_position
		_last_seen = _threat_pos
	# Under fire: break for cover if there is any, otherwise go looking for the shooter.
	if state != State.COVER and state != State.FLANK and _cover_cooldown <= 0.0 and _find_cover(_threat_pos):
		state = State.COVER
		_cover_wait = randf_range(2.0, 4.0)
		_cover_cooldown = 8.0
	elif state == State.PATROL:
		_start_search()


func _die() -> void:
	state = State.DEAD
	remove_from_group("damageable")
	remove_from_group("enemy")
	_collider.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	_visual.scale.y = 1.0
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:x", deg_to_rad(-88.0), 0.5)
	tw.parallel().tween_property(_visual, "position:y", -0.6, 0.5)
	killed.emit()
