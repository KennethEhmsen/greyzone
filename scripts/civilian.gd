class_name Civilian
extends CharacterBody3D
## A villager, medic or firefighter. Never armed, never a target for the
## enemy. Wanders near home while it's quiet; gunfire or a blast nearby sends
## them running for somewhere the shooting can't see, where they crouch with
## their head down until it has been quiet for a while.
## Hurting one is reported through `harmed`; main.gd fails the mission when
## the player did it.

signal harmed(by_player: bool)

enum Role { VILLAGER, MEDIC, FIREFIGHTER }
enum State { CALM, FLEE, HIDE, DEAD }

const GRAVITY := 9.8
const WALK_SPEED := 1.3
const RUN_SPEED := 4.6
const HIDE_SEARCH := 26.0

@export var role := Role.VILLAGER
## Character model, see CivilianModel; empty picks one for the role.
@export var character := ""
## How far a villager strolls from home while it's calm (0 = stays put).
@export var wander_radius := 5.0
@export var health := 50.0

var state := State.CALM
## Escort duty (medics on a casualty run): walks after this node and keeps
## going under fire instead of hiding. Clear it to let them be.
var follow: Node3D = null
## Co-op, on a joined player: the host moves this civilian; here it only
## follows the host's position updates and animates.
var puppet := false
var _last_pos := Vector3.ZERO
var follow_distance := 3.5
## Kneeling and working (treating a casualty); stays put.
var working := false
var home := Vector3.ZERO
var _model: CivilianModel
var _agent: NavigationAgent3D
var _target := Vector3.ZERO
var _pause := 0.0
var _quiet := 0.0          # seconds since the last alarm
var _threat := Vector3.ZERO


## Gunfire or an explosion at `pos`: every civilian within `radius` reacts.
static func alarm_near(tree: SceneTree, pos: Vector3, radius: float) -> void:
	for node in tree.get_nodes_in_group("civilian"):
		var civ := node as Civilian
		if civ and civ.global_position.distance_to(pos) < radius:
			civ.alarm(pos)


## True when the player (or their drone, grenade or rocket) caused it.
static func by_player(source: Node) -> bool:
	if source == null or not is_instance_valid(source):
		return false
	if source is Player or source.is_in_group("player") or source.is_in_group("player_drone"):
		return true
	if source is DroneBomb:
		return true
	if source is Rocket:
		return (source as Rocket).shooter is Player
	return false


func _ready() -> void:
	add_to_group("civilian")
	add_to_group("damageable")
	home = global_position
	_target = home
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var col := CollisionShape3D.new()
	col.name = "Collision"
	col.shape = shape
	col.position.y = 0.85
	add_child(col)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	_agent.path_search_max_polygons = 32768   # the big forest maps have ~100k
	add_child(_agent)
	_model = CivilianModel.new()
	_model.character = character if character != "" else _pick_character()
	add_child(_model)
	_pause = randf_range(0.0, 4.0)


func _pick_character() -> String:
	match role:
		Role.MEDIC:
			return CivilianModel.MEDICS.pick_random()
		Role.FIREFIGHTER:
			return CivilianModel.FIREFIGHTERS.pick_random()
	return CivilianModel.VILLAGERS.pick_random()


func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_animate(delta)
		return
	CraterGround.fit(self)
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	_quiet += delta
	var move := Vector3.ZERO
	if working:
		state = State.CALM
	elif follow != null and is_instance_valid(follow):
		state = State.CALM
		var gap := Vector2(follow.global_position.x - global_position.x, follow.global_position.z - global_position.z).length()
		if gap > follow_distance:
			move = _toward(follow.global_position, RUN_SPEED if gap > follow_distance * 3.0 else WALK_SPEED * 1.6)
	else:
		match state:
			State.CALM:
				move = _calm(delta)
			State.FLEE:
				move = _toward(_target, RUN_SPEED)
				if _arrived(_target):
					state = State.HIDE
			State.HIDE:
				if _quiet > 25.0:
					state = State.CALM
					home = global_position
					_target = home
					_pause = randf_range(2.0, 5.0)
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	var speed := Vector2(velocity.x, velocity.z).length()
	if state == State.HIDE or working:
		_model.play_cower()
	elif speed > 0.2:
		_model.play_move(speed)
		var look := Vector3(velocity.x, 0.0, velocity.z)
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), minf(1.0, delta * 8.0))
	else:
		_model.play_idle()


func _calm(delta: float) -> Vector3:
	if wander_radius <= 0.0:
		return Vector3.ZERO
	if _pause > 0.0:
		_pause -= delta
		return Vector3.ZERO
	if _arrived(_target):
		_pause = randf_range(3.0, 8.0)
		var a := randf() * TAU
		_target = home + Vector3(cos(a), 0.0, sin(a)) * randf_range(1.0, wander_radius)
		_target = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, _target)
		return Vector3.ZERO
	return _toward(_target, WALK_SPEED)


func _toward(point: Vector3, speed: float) -> Vector3:
	if _agent.target_position.distance_to(point) > 0.5:
		_agent.target_position = point
	var next := _agent.get_next_path_position()
	if _agent.is_navigation_finished():
		next = point
	var dir := Vector3(next.x - global_position.x, 0.0, next.z - global_position.z)
	if dir.length() < 0.05:
		return Vector3.ZERO
	return dir.normalized() * speed


func _arrived(point: Vector3) -> bool:
	return Vector2(global_position.x - point.x, global_position.z - point.z).length() < 0.9


## Shooting or a blast nearby: run and hide.
func alarm(from: Vector3) -> void:
	if state == State.DEAD or follow != null or working:
		return
	_quiet = 0.0
	if state == State.FLEE or (state == State.HIDE and not _visible_from(global_position, from)):
		return
	_threat = from
	_target = _hiding_place(from)
	state = State.FLEE


## Nearest reachable spot within HIDE_SEARCH that the threat can't see,
## preferring spots further from it. Otherwise just away from it.
##
## The spots are scored first and only the best few are snapped onto the
## navigation mesh: on the big city mesh each snap is slow, and doing all 48
## for every civilian in earshot of a shot stalled the game for a quarter
## of a second.
func _hiding_place(threat: Vector3) -> Vector3:
	var nav_map := get_world_3d().navigation_map
	var spots: Array = []   # [score, point]
	for ring: float in [4.0, 8.0, 14.0, HIDE_SEARCH]:
		for i in 12:
			var angle := TAU * i / 12.0
			var p := global_position + Vector3(cos(angle), 0.0, sin(angle)) * ring
			spots.append([p.distance_to(global_position) - p.distance_to(threat) * 0.5, p])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var snaps := 0
	for s: Array in spots:
		if _visible_from(s[1], threat):
			continue
		var p := NavigationServer3D.map_get_closest_point(nav_map, s[1])
		snaps += 1
		if p.distance_to(s[1]) < 1.5 and not _visible_from(p, threat):
			return p
		if snaps >= 4:
			break
	var away := Vector3(global_position.x - threat.x, 0.0, global_position.z - threat.z).normalized()
	return NavigationServer3D.map_get_closest_point(nav_map, global_position + away * 15.0)


func _visible_from(point: Vector3, threat: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(threat + Vector3.UP * 1.4, point + Vector3.UP * 0.8)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["position"].distance_to(point + Vector3.UP * 0.8) < 0.5


func damage(amount: float, source: Node = null) -> void:
	if state == State.DEAD:
		return
	var player_did := by_player(source)
	health -= amount
	if health > 0.0:
		alarm(source.global_position if source is Node3D and is_instance_valid(source) else global_position)
		harmed.emit(player_did)
		return
	state = State.DEAD
	remove_from_group("damageable")
	remove_from_group("civilian")
	$Collision.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	_model.play_death()
	Sounds.play_3d(get_parent() as Node3D, Sounds.BODY_FALL, global_position, 0.0, 0.1, 60.0)
	harmed.emit(player_did)


func _puppet_animate(delta: float) -> void:
	if state == State.DEAD:
		return
	var speed := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length() / maxf(delta, 0.001)
	_last_pos = global_position
	if working:
		_model.play_cower()
	elif speed > 0.3:
		_model.play_move(speed)
	else:
		_model.play_idle()


## Where an enemy or bullet would aim: the chest.
func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.2
