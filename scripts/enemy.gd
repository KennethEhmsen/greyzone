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
## Scene: scenes/enemy.tscn. Movement follows the navigation mesh that level.gd bakes from the map, so it paths around
## houses, trench berms and trees.

signal killed
signal shot   ## fired a round (co-op shows it on team mates' screens)

enum State { PATROL, COMBAT, COVER, SEARCH, FLANK, DEAD }
## RIFLEMAN: the default. MACHINE_GUNNER: long bursts that pin you down,
## less accurate, tougher, stays put and never throws grenades. SNIPER:
## sees much further, fires slowly and rarely misses; his scope glints
## (a bright flicker at his head) while he's lining you up.
enum Role { RIFLEMAN, MACHINE_GUNNER, SNIPER }

@export var role := Role.RIFLEMAN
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
var _burst_left := 0
var _glint: MeshInstance3D
## Co-op, on a joined player: the host runs this enemy; here it only follows
## the host's updates (net_update) and hits on it are sent to the host.
var puppet := false
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_seen := false
var killed_by: Node = null      ## whatever dealt the killing blow, for the score
var killed_by_headshot := false
var last_hit_head := false      ## set by Weapon just before a bullet's damage()
var aiming_at_player := 0.0   ## seconds a sniper has been lining you up
## Attackers (Mission 2's waves) push towards this point instead of patrolling
## their post, and patrol round it once there. null = stay at the post.
var assault_point: Variant = null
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
@onready var _visual: Node3D = $Visual
var _model: SoldierModel
@onready var _collider: CollisionShape3D = $Collision
@onready var _muzzle: OmniLight3D = $MuzzleFlash
@onready var _agent: NavigationAgent3D = $NavAgent
var _flank_point := Vector3.ZERO
var _flank_time := 0.0
var _flank_timer := 0.0
var _grenade_timer := randf_range(8.0, 16.0)
## Any rifleman's next grenade waits for this, so they don't all throw at once.
static var _squad_grenade_wait := 0.0
@export var grenade_range_min := 9.0
@export var grenade_range_max := 32.0

const EYE := 1.6
const GRAVITY := 9.8


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("damageable")
	if patrol_points.is_empty():
		var origin := global_position
		for offset: Vector3 in [Vector3(6, 0, 0), Vector3(6, 0, 6), Vector3(-6, 0, 6), Vector3(-6, 0, 0)]:
			patrol_points.append(origin + offset)
	_shot_timer = randf_range(0.5, 1.5)
	_flank_timer = randf_range(5.0, 9.0)
	# The capsule and box rifle stay in the scene as a fallback; the animated
	# soldier replaces them.
	for child in _visual.get_children():
		(child as Node3D).visible = false
	_model = SoldierModel.new()
	_visual.add_child(_model)
	match role:
		Role.MACHINE_GUNNER:
			health = 140.0
			sight_range = 75.0
			shot_damage = 7.0
			walk_speed = 1.6
			run_speed = 3.5
			_grenade_timer = INF
		Role.SNIPER:
			health = 80.0
			sight_range = 150.0
			shot_damage = 55.0
			_grenade_timer = INF
			_glint = MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.35, 0.35)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(1.0, 0.97, 0.85, 0.95)
			mat.no_depth_test = false
			var tex := GradientTexture2D.new()
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 1))
			g.set_color(1, Color(1, 1, 1, 0))
			tex.gradient = g
			mat.albedo_texture = tex
			quad.material = mat
			_glint.mesh = quad
			_glint.position = Vector3(0.15, 1.55, -0.45)
			_glint.visible = false
			_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_glint)


func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_step(delta)
		return
	CraterGround.fit(self)
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 40.0)
	if _glint:
		var lining_up := state == State.COMBAT and is_instance_valid(_target) and _target is Player
		if not lining_up:
			aiming_at_player = 0.0
		_glint.visible = lining_up and sin(Time.get_ticks_msec() * 0.012) > -0.2
		var s := 0.7 + 0.5 * absf(sin(Time.get_ticks_msec() * 0.005))
		_glint.scale = Vector3.ONE * s
	if state == State.DEAD:
		if _glint:
			_glint.visible = false
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_cover_cooldown = maxf(_cover_cooldown - delta, 0.0)
	_grenade_timer -= delta

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.2
		_look_for_targets()

	var move := Vector3.ZERO
	match state:
		State.PATROL when assault_point is Vector3 and not _near(assault_point, 4.0):
			_set_crouch(false)
			move = _steer_to(assault_point, walk_speed * 1.2)
		State.PATROL:
			_set_crouch(false)
			var point := patrol_points[_patrol_index]
			if _near(point, 1.0):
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
				if role == Role.SNIPER and _target is Player:
					aiming_at_player += delta
				if _lost_time > 0.5:
					_try_grenade()
				if _lost_time > 1.5:
					_start_search()
				else:
					_flank_timer -= delta
					if _flank_timer <= 0.0 and role == Role.RIFLEMAN:
						_flank_timer = randf_range(6.0, 10.0)
						_try_flank()
		State.COVER:
			if not _near(_cover_point, 0.9):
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
			if _near(_flank_point, 1.2) or _flank_time > 12.0:
				state = State.COMBAT
				_lost_time = 0.0
			else:
				move = _steer_to(_flank_point, run_speed)
		State.SEARCH:
			_set_crouch(false)
			_search_time += delta
			if _near(_last_seen, 1.5) or _search_time > 12.0:
				state = State.PATROL
			move = _steer_to(_last_seen, walk_speed)

	if move.length() > 0.1:
		_face(global_position + move)
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	var speed := _flat(get_real_velocity()).length()
	if speed > 0.4:
		_model.play_move(speed)
	else:
		_model.play_idle()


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
	candidates.append_array(get_tree().get_nodes_in_group("friendly"))
	candidates.append_array(get_tree().get_nodes_in_group("remote_player"))
	for c in candidates:
		var t := c as Node3D
		if t == null or (t.get("is_dead") == true) or (t is Friendly and (t as Friendly).state != Friendly.State.FOLLOW and (t as Friendly).state != Friendly.State.COMBAT):
			continue
		var dist := global_position.distance_to(t.global_position)
		if dist > sight_range * Weather.sight_scale or dist >= best_dist:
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
	match role:
		Role.MACHINE_GUNNER:
			if _burst_left <= 0:
				_burst_left = randi_range(6, 10)
			_burst_left -= 1
			_shot_timer = 0.09 if _burst_left > 0 else randf_range(1.2, 2.0)
		Role.SNIPER:
			if aiming_at_player < 2.5 and _target is Player:
				_shot_timer = 0.2   # still lining up: the glint gives him away first
				return
			_shot_timer = randf_range(4.5, 6.5)
		_:
			_shot_timer = randf_range(0.45, 1.1)
	_muzzle.light_energy = 3.0
	_model.play_shot()
	Civilian.alarm_near(get_tree(), global_position, 70.0)
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), _muzzle.global_position, 0.0, 0.08)
	shot.emit()
	if not _can_see(_target):
		return
	var dist := global_position.distance_to(_target.global_position)
	var chance := clampf(0.75 - dist / 120.0, 0.08, 0.75)
	if role == Role.MACHINE_GUNNER:
		chance = clampf(0.4 - dist / 160.0, 0.05, 0.4)
	elif role == Role.SNIPER:
		chance = clampf(0.8 - dist / 500.0, 0.35, 0.8)
	chance *= GameSettings.enemy_accuracy_scale()
	if _target.get("crouching") == true:
		chance *= 0.6
	if _target.is_in_group("player_drone"):
		chance *= 0.35
	if randf() < chance:
		_target.call("damage", shot_damage * GameSettings.enemy_damage_scale(), self)
	elif _target is Player:
		# A miss still snaps past close by: the crack you hear before the shot.
		var side := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.0), randf_range(-1.0, 1.0)).normalized() * randf_range(1.0, 2.5)
		Sounds.play_3d(get_parent() as Node3D, Sounds.BULLET_CRACKS.pick_random(), _target.global_position + side, -3.0, 0.1, 40.0)
		(_target as Player).suppress([0.18, 0.12, 0.45][role])


## You've ducked out of sight: lob a grenade at where you were last seen,
## if that's in throwing range and this rifleman (and the squad) is ready.
## Returns the grenade, or null.
func _try_grenade() -> Grenade:
	var interval := GameSettings.enemy_grenade_interval()
	if interval <= 0.0 or _grenade_timer > 0.0 or _squad_grenade_wait > Time.get_ticks_msec() / 1000.0:
		return null
	if not (_target is Player):
		return null
	var dist := _flat(_last_seen - global_position).length()
	if dist < grenade_range_min or dist > grenade_range_max:
		return null
	_grenade_timer = interval * randf_range(0.8, 1.3)
	_squad_grenade_wait = Time.get_ticks_msec() / 1000.0 + 7.0
	return throw_grenade_at(_last_seen)


## Throws a grenade in an arc to land near `point` (a little scatter).
func throw_grenade_at(point: Vector3) -> Grenade:
	var from := global_position + Vector3.UP * 1.7 + _flat(point - global_position).normalized() * 0.5
	var aim := point + Vector3(randf_range(-2.0, 2.0), 0.3, randf_range(-2.0, 2.0))
	var flat := _flat(aim - from)
	var t := clampf(flat.length() / 13.0, 0.8, 2.2)   # seconds in the air
	var vel := flat / t
	vel.y = (aim.y - from.y) / t + 0.5 * GRAVITY * t
	_model.play_shot()
	return Grenade.throw(get_parent() as Node3D, from, vel, self)


## Nearest reachable point within `cover_search_radius` that the threat can't see.
## Returns false when there is nowhere to hide.
func _find_cover(threat: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var nav_map := get_world_3d().navigation_map
	var threat_eye := threat + Vector3.UP * 1.3
	# Nearest ring first; a spot is only snapped onto the navigation mesh once
	# it's hidden (snapping is slow on the big city mesh), and kept if the
	# snapped point is still hidden.
	for ring: float in [3.0, 6.0, 9.0, cover_search_radius]:
		var snaps := 0
		for i in 12:
			var angle := TAU * i / 12.0
			var raw := global_position + Vector3(cos(angle), 0.0, sin(angle)) * ring
			if not _hidden_from(space, raw, threat_eye):
				continue
			var candidate := NavigationServer3D.map_get_closest_point(nav_map, raw)
			snaps += 1
			if candidate.distance_to(global_position) <= cover_search_radius + 1.0 and candidate.distance_to(raw) < 1.5 \
					and _hidden_from(space, candidate, threat_eye):
				_cover_point = candidate
				return true
			if snaps >= 3:
				break
	return false


func _hidden_from(space: PhysicsDirectSpaceState3D, spot: Vector3, threat_eye: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.0, threat_eye)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] is StaticBody3D


func _set_crouch(value: bool) -> void:
	if value == crouching:
		return
	crouching = value
	# No crouch animation in the pack: sink and lean into cover instead.
	var tw := create_tween().set_parallel()
	tw.tween_property(_visual, "position:y", -0.45 if crouching else 0.0, 0.25)
	tw.tween_property(_visual, "rotation:x", deg_to_rad(-14.0) if crouching else 0.0, 0.25)


func _target_valid() -> bool:
	return _target != null and is_instance_valid(_target) and _target.get("is_dead") != true \
			and not (_target is Friendly and (_target as Friendly).state >= Friendly.State.DOWN)


func _face(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.05:
		look_at(flat, Vector3.UP)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Within `radius` of `point` on the same floor: in a building, standing
## right below or above a spot isn't being there.
func _near(point: Vector3, radius: float) -> bool:
	return _flat(point - global_position).length() < radius and absf(point.y - global_position.y) < 1.8


func damage(amount: float, source: Node = null) -> void:
	if state == State.DEAD or Coop.forward_damage(self, amount, source):
		return
	health -= amount
	var head := last_hit_head
	last_hit_head = false
	if health <= 0.0:
		killed_by = source
		killed_by_headshot = head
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


## Co-op: where the host says this enemy is.
func net_update(pos: Vector3, yaw: float, crouch: bool) -> void:
	_net_pos = pos
	_net_yaw = yaw
	if not _net_seen:
		_net_seen = true
		global_position = pos
		rotation.y = yaw
	if state != State.DEAD:
		_set_crouch(crouch)


## Co-op: the host's copy of this enemy fired.
func puppet_fire() -> void:
	if state == State.DEAD:
		return
	_muzzle.light_energy = 3.0
	_model.play_shot()
	Music.pulse(get_tree())
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), _muzzle.global_position, 0.0, 0.08)


func _puppet_step(delta: float) -> void:
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 40.0)
	if state == State.DEAD or not _net_seen:
		return
	var before := global_position
	global_position = global_position.lerp(_net_pos, clampf(delta * 10.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, clampf(delta * 10.0, 0.0, 1.0))
	var speed := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001)
	if speed > 0.4:
		_model.play_move(speed)
	elif _model.current() != "gun_shot":
		_model.play_idle()


## Whether a bullet hitting at `pos` hit the head (the top of the body).
func is_head_hit(pos: Vector3) -> bool:
	return pos.y - global_position.y > (1.05 if crouching else 1.5)


func _die() -> void:
	state = State.DEAD
	remove_from_group("damageable")
	remove_from_group("enemy")
	_collider.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	_visual.position.y = 0.0
	_visual.rotation.x = 0.0
	_model.play_death()
	Sounds.play_3d(get_parent() as Node3D, Sounds.BODY_FALL, global_position, 0.0, 0.1, 60.0)
	killed.emit()
