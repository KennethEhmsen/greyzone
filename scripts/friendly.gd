class_name Friendly
extends CharacterBody3D
## A squad mate who sticks with you and fights.
##   FOLLOW : keeps a spot a few metres behind and to one side of you, crouches
##            or lies down when you do, runs to catch up when you get away
##   COMBAT : shoots the nearest rifleman he can see (still keeping up with you)
##   DOWN   : badly hit; lies there until you patch him up (stand next to him
##            and press H, which uses one of your bandages) or 90 s pass
## Enemies see and shoot at squad mates like they do at you. Blue chevrons and
## names over their heads (CombatHud) and blue armbands tell them apart.
## Scene: scenes/friendly.tscn.

signal went_down
signal revived
signal killed

enum State { FOLLOW, COMBAT, DOWN, DEAD }

const EYE := 1.6
const GRAVITY := 9.8
const BLEED_OUT := 90.0
const ARMBAND := Color(0.2, 0.45, 1.0)

@export var callsign := "Wolf Three"
@export var slot_offset := Vector3(-3, 0, 3)   ## where he keeps, in your local space (+Z is behind you)
@export var health := 100.0
@export var sight_range := 70.0
@export var shot_damage := 26.0
@export var walk_speed := 3.0
@export var run_speed := 6.2

var state := State.FOLLOW
## Badly wounded: only a medic can get him up (your bandage won't do).
var needs_medic := false
var leader: Node3D
var crouching := false
var down_time := 0.0
var shots_fired := 0
var _target: Node3D
var _scan := 0.0
var _shot_timer := 1.0
var _callout_wait := 0.0
var _model: SoldierModel
var _vault_left := 0.0
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO
const VAULT_TIME := 0.7

@onready var _visual: Node3D = $Visual
@onready var _muzzle: OmniLight3D = $MuzzleFlash
@onready var _agent: NavigationAgent3D = $NavAgent
@onready var _collider: CollisionShape3D = $Collision


func _ready() -> void:
	add_to_group("friendly")
	add_to_group("damageable")
	_agent.navigation_layers = 1 | 2   # layer 2: the climb-out links over trench walls
	_agent.link_reached.connect(_on_link_reached)
	for child in _visual.get_children():
		(child as Node3D).visible = false
	_model = SoldierModel.new()
	_model.armband = ARMBAND
	_visual.add_child(_model)


func _physics_process(delta: float) -> void:
	CraterGround.fit(self)
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 40.0)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if state == State.DEAD:
		return
	if _vault_left > 0.0:
		_update_vault(delta)
		return
	if state == State.DOWN:
		down_time += delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if down_time > BLEED_OUT and not needs_medic:
			_die()
		return
	_callout_wait -= delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_look_for_targets()

	var move := Vector3.ZERO
	var spot := slot_position()
	var far := _flat(spot - global_position).length()
	var climb := absf(spot.y - global_position.y)
	if climb > 1.5:
		far += climb * 2.0   # you went up or down a floor: follow you up the stairs
	if leader and is_instance_valid(leader):
		var leader_low: bool = leader.get("crouching") == true
		crouching = leader_low or state == State.COMBAT and far < 6.0
		if far > 2.0:
			var speed := run_speed if far > 7.0 else walk_speed
			if crouching and far < 7.0:
				speed *= 0.6
			move = _steer_to(spot, speed)
	if state == State.COMBAT:
		if not _target_ok():
			state = State.FOLLOW
			_target = null
		else:
			_face(_target.global_position)
			_shot_timer -= delta
			if _shot_timer <= 0.0:
				_shoot()
	elif move.length() > 0.1:
		_face(global_position + move)
	elif leader:
		_face(global_position - leader.global_basis.z * 10.0)   # look where you look
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	_visual.position.y = -0.45 if crouching and move.length() < 0.1 else 0.0
	var speed_now := _flat(get_real_velocity()).length()
	if speed_now > 0.4:
		_model.play_move(speed_now)
	else:
		_model.play_idle()


## Where he wants to stand: his spot next to the leader, on the navmesh.
func slot_position() -> Vector3:
	if leader == null or not is_instance_valid(leader):
		return global_position
	var p := leader.global_position + leader.global_basis * slot_offset
	var nav := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) > 0:
		p = NavigationServer3D.map_get_closest_point(nav, p)
	return p


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.3 if state == State.DOWN else (0.8 if crouching else 1.3))


func is_down() -> bool:
	return state == State.DOWN


func damage(amount: float, _source: Node = null) -> void:
	if state == State.DOWN or state == State.DEAD:
		return
	health -= amount
	if health <= 0.0:
		health = 0.0
		state = State.DOWN
		down_time = 0.0
		_target = null
		remove_from_group("damageable")
		_model.play_death()
		Sounds.play_3d(get_parent() as Node3D, Sounds.BODY_FALL, global_position, 0.0, 0.1, 60.0)
		_say("I'm hit! I'm down!")
		went_down.emit()


## Starts the mission already down and waiting for a medic (Casevac).
func start_wounded() -> void:
	state = State.DOWN
	health = 0.0
	needs_medic = true
	remove_from_group("damageable")
	if _model:
		_model.play_death()


## Patched up by the player: back on his feet with half his health.
func revive() -> void:
	if state != State.DOWN:
		return
	needs_medic = false
	state = State.FOLLOW
	health = 50.0
	add_to_group("damageable")
	_model.queue_free()
	_model = SoldierModel.new()
	_model.armband = ARMBAND
	_visual.add_child(_model)
	_say("Thanks. Good to go.")
	revived.emit()


func _die() -> void:
	state = State.DEAD
	remove_from_group("friendly")
	_collider.set_deferred("disabled", true)
	_say("")
	get_tree().call_group("hud", "show_message", "%s is KIA" % callsign, 3.0)
	killed.emit()


func _look_for_targets() -> void:
	var best: Node3D = null
	var best_dist := INF
	for e in get_tree().get_nodes_in_group("enemy"):
		var t := e as Node3D
		var d := global_position.distance_to(t.global_position)
		if d < sight_range and d < best_dist and _can_see(t):
			best = t
			best_dist = d
	if best:
		if state != State.COMBAT:
			_shot_timer = randf_range(0.5, 1.0)   # reaction time
			if _callout_wait <= 0.0:
				_say("Contact, %d metres!" % roundi(best_dist))
		_target = best
		state = State.COMBAT


func _target_ok() -> bool:
	return _target != null and is_instance_valid(_target) and _target.is_in_group("enemy") and _can_see(_target)


func _can_see(t: Node3D) -> bool:
	var eye := global_position + Vector3.UP * (1.0 if crouching else EYE)
	var aim: Vector3 = t.call("aim_point") if t.has_method("aim_point") else t.global_position + Vector3.UP * 1.3
	var query := PhysicsRayQueryParameters3D.create(eye, aim)
	query.exclude = [get_rid()]
	if leader is CollisionObject3D:
		query.exclude.append((leader as CollisionObject3D).get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == t


func _shoot() -> void:
	_shot_timer = randf_range(0.5, 1.2)
	shots_fired += 1
	_muzzle.light_energy = 3.0
	_model.play_shot()
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), _muzzle.global_position, -2.0, 0.08)
	var dist := global_position.distance_to(_target.global_position)
	var chance := clampf(0.6 - dist / 150.0, 0.1, 0.6)
	if _target.get("crouching") == true:
		chance *= 0.6
	if randf() < chance:
		_target.call("damage", shot_damage, self)
	elif _target.has_method("suppress"):
		_target.call("suppress", global_position)


func _say(text: String) -> void:
	_callout_wait = 8.0
	if text != "":
		get_tree().call_group("hud", "show_message", "%s: %s" % [callsign.to_upper(), text], 2.5)


## The path goes over a trench wall: climb over it.
func _on_link_reached(details: Dictionary) -> void:
	if state == State.DOWN or state == State.DEAD:
		return
	_vault_from = global_position
	_vault_to = details.get("link_exit_position", global_position)
	_vault_to.y = maxf(_vault_to.y, global_position.y)
	_vault_left = VAULT_TIME
	velocity = Vector3.ZERO
	_face(_vault_to)


func _update_vault(delta: float) -> void:
	_vault_left = maxf(_vault_left - delta, 0.0)
	var t := 1.0 - _vault_left / VAULT_TIME
	var p := _vault_from.lerp(_vault_to, t)
	p.y += sin(t * PI) * 1.4
	global_position = p
	if _vault_left <= 0.0:
		global_position = _vault_to + Vector3.UP * 0.1


func _steer_to(point: Vector3, speed: float) -> Vector3:
	if _agent.target_position.distance_to(point) > 0.5:
		_agent.target_position = point
	var next := _agent.get_next_path_position()
	var dir := _flat(next - global_position)
	if dir.length() < 0.05:
		dir = _flat(point - global_position)
	return dir.normalized() * speed


func _face(point: Vector3) -> void:
	var to := _flat(point - global_position)
	if to.length() > 0.01:
		rotation.y = atan2(-to.x, -to.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
