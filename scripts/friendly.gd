class_name Friendly
extends CharacterBody3D
## A squad mate who moves and fights like a soldier.
##   FOLLOW : keeps his place in a loose wedge behind the way you're *moving*
##            (not the way you look, so turning on the spot doesn't send him
##            running round you). He only moves when he's more than a few
##            metres off his place, walks unless he's far behind, gets low
##            when you do, watches his own sector when you stop, and steps
##            out of your line of fire.
##   COMBAT : on contact he calls it out, finds cover near his place (a spot
##            the enemy can't see when he's crouched), and fights from it:
##            short bursts, then down again; reloads every 30 rounds.
##   DOWN   : badly hit; lies there until the medic or you (H, one bandage)
##            gets him up, or he bleeds out after 90 s.
## Orders (SquadOrders, Tab): follow, hold, move to a point, flank left or
## right of a target, suppress a point, regroup.
## A MEDIC goes to squad mates who are down (and to you when you're hurt and
## near), kneels and treats them for a few seconds, then gets them up.
## Enemies see and shoot at squad mates like they do at you. Blue chevrons and
## names over their heads (CombatHud) and armbands tell them apart.
## Scene: scenes/friendly.tscn.

signal went_down
signal revived
signal killed
signal order_done(order: Order)

enum State { FOLLOW, COMBAT, DOWN, DEAD }
enum Order { FOLLOW, HOLD, MOVE, FLANK, SUPPRESS }
enum Role { RIFLEMAN, MEDIC }

const EYE := 1.6
const CROUCH_EYE := 1.0
const GRAVITY := 9.8
const BLEED_OUT := 90.0
const ARMBAND := Color(0.2, 0.45, 1.0)
const MEDIC_ARMBAND := Color(0.95, 0.95, 0.95)
const MAG := 30
const RELOAD_TIME := 2.6
const TREAT_TIME := 5.0
const TURN_SPEED := 7.0          ## radians a second
const SLOT_SLACK := 3.0          ## metres off his place before he moves
const SLOT_ARRIVE := 1.2
const RUN_DISTANCE := 9.0        ## further behind than this, he runs
const ANCHOR_STEP := 2.5         ## the formation moves when you've moved this far
const FLANK_SIDE := 28.0         ## metres to the side of the target a flank goes
const FLANK_BACK := 10.0         ## ... and this far short of it
const SUPPRESS_TIME := 8.0

@export var callsign := "Wolf Three"
@export var slot_offset := Vector3(-3, 0, 3)   ## his place in the wedge, in the formation's space (+Z behind)
@export var health := 100.0
@export var sight_range := 70.0
@export var shot_damage := 26.0
@export var walk_speed := 3.0
@export var run_speed := 6.2
@export var role := Role.RIFLEMAN

var state := State.FOLLOW
var order := Order.FOLLOW
## Badly wounded: only a medic can get him up (your bandage won't do).
var needs_medic := false
var leader: Node3D
var crouching := false
var down_time := 0.0
var shots_fired := 0
var ammo := MAG
## Where an order sends him (MOVE, FLANK, HOLD) or what he shoots at (SUPPRESS).
var order_point := Vector3.ZERO
var order_target := Vector3.ZERO
## The squad mate or player the medic is working on.
var patient: Node3D
var treating := 0.0
var _target: Node3D
var _scan := 0.0
var _shot_timer := 1.0
var _burst_left := 0
var _reload_left := 0.0
var _callout_wait := 0.0
var _model: SoldierModel
var _vault_left := 0.0
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO
var _anchor := Vector3.ZERO
var _anchor_dir := Vector3.FORWARD
var _anchor_set := false
var _moving_to_slot := false
var _cover_spot := Vector3.ZERO
var _has_cover := false
var _cover_check := 0.0
var _peek := 0.0                 ## > 0: up and shooting from cover; < 0: down
var _suppress_left := 0.0
var _arrived := false
var _want_yaw := 0.0
var _treat_cooldown := 0.0
var _last_combat := -100.0
var _stuck := 0.0                ## seconds he's wanted to move but hasn't
const VAULT_TIME := 0.7

@onready var _visual: Node3D = $Visual
@onready var _muzzle: OmniLight3D = $MuzzleFlash
@onready var _agent: NavigationAgent3D = $NavAgent
@onready var _collider: CollisionShape3D = $Collision


func _ready() -> void:
	add_to_group("friendly")
	add_to_group("damageable")
	if role == Role.MEDIC:
		add_to_group("medic")
	_agent.navigation_layers = 1 | 2   # layer 2: the climb-out links over trench walls
	_agent.link_reached.connect(_on_link_reached)
	for child in _visual.get_children():
		(child as Node3D).visible = false
	_new_model()
	_want_yaw = rotation.y


func _new_model() -> void:
	_model = SoldierModel.new()
	_model.armband = MEDIC_ARMBAND if role == Role.MEDIC else ARMBAND
	_visual.add_child(_model)


func is_medic() -> bool:
	return role == Role.MEDIC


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
	_treat_cooldown -= delta
	_cover_check -= delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_look_for_targets()
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			ammo = MAG
	_update_anchor()

	var move := Vector3.ZERO
	var low := false
	var face_to := Vector3.INF

	if role == Role.MEDIC and _medic_duty(delta):
		move = _medic_move()
		low = true
		if patient and treating > 0.0:
			face_to = patient.global_position
	else:
		var goal := _goal()
		move = _move_to(goal)
		low = _wants_low()
		if state == State.COMBAT and _target_ok():
			_last_combat = _now()
			face_to = _target.global_position
			_fight(delta, move.length() > 0.1)
		elif order == Order.SUPPRESS:
			face_to = order_target
			_suppress(delta)
		elif move.length() > 0.1:
			face_to = global_position + move
		else:
			face_to = global_position + _watch_dir() * 10.0
		if state == State.COMBAT and not _target_ok():
			state = State.FOLLOW
			_target = null
			_has_cover = false

	crouching = low
	if face_to != Vector3.INF:
		_face(face_to)
	rotation.y = lerp_angle(rotation.y, _want_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	velocity.x = move.x
	velocity.z = move.z
	_unstick(move, delta)
	move_and_slide()
	_animate()


## Walking into something low (a crater rim, a kerb, a sandbag) and not
## getting anywhere: hop over it; still stuck, step aside.
func _unstick(move: Vector3, delta: float) -> void:
	if move.length() < 0.5 or _flat(get_real_velocity()).length() > 0.3:
		_stuck = maxf(_stuck - delta * 2.0, 0.0)
		return
	_stuck += delta
	if _stuck > 0.4 and is_on_floor():
		velocity.y = 3.6
	if _stuck > 1.5:
		var side := move.cross(Vector3.UP).normalized() * (1.0 if int(_stuck * 2.0) % 2 == 0 else -1.0)
		velocity.x = side.x * walk_speed
		velocity.z = side.z * walk_speed
	if _stuck > 3.0:
		_stuck = 0.0


# --- where he wants to be --------------------------------------------------------

## The formation follows where you go, not where you look: its anchor jumps
## to you once you've moved a few metres, facing the way you went.
func _update_anchor() -> void:
	if leader == null or not is_instance_valid(leader):
		return
	var at := leader.global_position
	if not _anchor_set:
		_anchor = at
		_anchor_dir = _flat(-leader.global_basis.z).normalized()
		if _anchor_dir.length() < 0.1:
			_anchor_dir = Vector3.FORWARD
		_anchor_set = true
		return
	var moved := _flat(at - _anchor)
	if moved.length() > ANCHOR_STEP:
		_anchor_dir = _anchor_dir.slerp(moved.normalized(), 0.7).normalized()
		_anchor = at


## Where he wants to stand: his place in the wedge, on the navmesh.
func slot_position() -> Vector3:
	if leader == null or not is_instance_valid(leader):
		return global_position
	if not _anchor_set:
		_update_anchor()
	var basis := Basis.looking_at(_anchor_dir, Vector3.UP)
	return _on_nav(leader.global_position + basis * slot_offset)


func _goal() -> Vector3:
	match order:
		Order.HOLD, Order.SUPPRESS:
			return _cover_spot if _has_cover else order_point
		Order.MOVE, Order.FLANK:
			if not _arrived:
				return order_point
			return _cover_spot if _has_cover else order_point
	if state == State.COMBAT and _has_cover:
		return _cover_spot
	return slot_position()


func _move_to(goal: Vector3) -> Vector3:
	var off := _flat(goal - global_position).length()
	var climb := absf(goal.y - global_position.y)
	if climb > 1.5:
		off += climb * 2.0   # you went up or down a floor: follow up the stairs
	var slack := SLOT_SLACK if order == Order.FOLLOW and state == State.FOLLOW else 0.8
	if (order == Order.MOVE or order == Order.FLANK) and not _arrived:
		slack = 1.5
		if off < slack:
			_arrive()
	if _moving_to_slot:
		if off < (SLOT_ARRIVE if slack >= SLOT_SLACK else 0.6):
			_moving_to_slot = false
	elif off > slack:
		_moving_to_slot = true
	if not _moving_to_slot:
		return _out_of_line_of_fire()
	var speed := walk_speed
	if off > RUN_DISTANCE or order == Order.FLANK and not _arrived or state == State.COMBAT:
		speed = run_speed
	if _wants_low() and speed == walk_speed:
		speed *= 0.6
	return _steer_to(goal, speed)


func _arrive() -> void:
	_arrived = true
	_moving_to_slot = false
	_has_cover = false
	_cover_check = 0.0
	if order == Order.FLANK:
		_say("In position!")
	elif order == Order.MOVE:
		_say("In position.")
	order_done.emit(order)


## Standing in front of you while you aim: side-step out of the way.
func _out_of_line_of_fire() -> Vector3:
	if leader == null or not is_instance_valid(leader) or not leader.has_method("aim_direction"):
		return Vector3.ZERO
	var dir: Vector3 = leader.call("aim_direction")
	var to := _flat(global_position - leader.global_position)
	var ahead := to.dot(_flat(dir).normalized())
	if ahead < 0.5 or ahead > 40.0:
		return Vector3.ZERO
	var side := to - _flat(dir).normalized() * ahead
	if side.length() > 1.5 + ahead * 0.08:
		return Vector3.ZERO
	var away := side.normalized() if side.length() > 0.05 else _flat(dir).cross(Vector3.UP).normalized()
	return away * walk_speed


## Which way he watches when there's nothing going on: his own side of the wedge.
func _watch_dir() -> Vector3:
	if order != Order.FOLLOW and order_target != Vector3.ZERO:
		return _flat(order_target - global_position).normalized()
	var angle := clampf(slot_offset.x * 0.25, -0.9, 0.9)
	return _anchor_dir.rotated(Vector3.UP, -angle)


func _wants_low() -> bool:
	if state == State.COMBAT:
		return _peek <= 0.0 or _has_cover and _arrived_at_cover() and _peek <= 0.0
	if order == Order.FLANK and not _arrived:
		return true
	if order != Order.FOLLOW and _arrived_or_holding():
		return true
	if leader and is_instance_valid(leader):
		return leader.get("crouching") == true
	return false


func _arrived_or_holding() -> bool:
	return order == Order.HOLD or order == Order.SUPPRESS or _arrived


func _arrived_at_cover() -> bool:
	return _has_cover and _flat(_cover_spot - global_position).length() < 1.0


# --- fighting ----------------------------------------------------------------------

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
			_peek = 0.0
			if _callout_wait <= 0.0:
				_say("Contact, %s, %d metres!" % [_clock(best.global_position), roundi(best_dist)])
		_target = best
		state = State.COMBAT
		if not _has_cover and _cover_check <= 0.0:
			_find_cover_near(_goal_without_cover(), best.global_position)


func _goal_without_cover() -> Vector3:
	if order == Order.FOLLOW:
		return slot_position()
	return order_point if order_point != Vector3.ZERO else global_position


## "12 o'clock" style direction from the way the squad is facing.
func _clock(at: Vector3) -> String:
	var to := _flat(at - global_position).normalized()
	var ang := atan2(_anchor_dir.cross(to).y, _anchor_dir.dot(to))
	var hour := posmod(roundi(-ang / TAU * 12.0), 12)
	return "%d o'clock" % (12 if hour == 0 else hour)


## Looks for a spot within 8 m of `near` that hides him from `threat` when
## crouched but lets him see it when he stands: cover to fight from.
func _find_cover_near(near: Vector3, threat: Vector3) -> void:
	_cover_check = 3.0
	var space := get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var best_score := -INF
	for i in 14:
		var ang := TAU * i / 14.0
		var r := 2.0 + float(i % 3) * 3.0
		var p := _on_nav(near + Vector3(cos(ang), 0, sin(ang)) * r)
		if _flat(p - near).length() > 9.0:
			continue
		var low := p + Vector3.UP * 0.8
		var high := p + Vector3.UP * EYE
		var aim := threat + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(low, aim)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		var hidden := not hit.is_empty() and hit["collider"] is StaticBody3D and (hit["position"] as Vector3).distance_to(low) < 3.0
		if not hidden:
			continue
		q = PhysicsRayQueryParameters3D.create(high, aim)
		q.exclude = [get_rid()]
		hit = space.intersect_ray(q)
		var sees := hit.is_empty() or not hit["collider"] is StaticBody3D
		var score := (3.0 if sees else 0.5) - _flat(p - near).length() * 0.25 - _flat(p - global_position).length() * 0.1
		if score > best_score:
			best_score = score
			best = p
	if best_score > -INF:
		_cover_spot = best
		_has_cover = true
		_moving_to_slot = true


func _target_ok() -> bool:
	return _target != null and is_instance_valid(_target) and _target.is_in_group("enemy") and _can_see(_target, true)


func _can_see(t: Node3D, standing := false) -> bool:
	var eye := global_position + Vector3.UP * (EYE if standing or not crouching else CROUCH_EYE)
	var aim: Vector3 = t.call("aim_point") if t.has_method("aim_point") else t.global_position + Vector3.UP * 1.3
	var query := PhysicsRayQueryParameters3D.create(eye, aim)
	query.exclude = [get_rid()]
	if leader is CollisionObject3D:
		query.exclude.append((leader as CollisionObject3D).get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == t


## Bursts from cover: up for a burst, down for a breath, up again.
func _fight(delta: float, moving: bool) -> void:
	if _reload_left > 0.0:
		_peek = -1.0
		return
	_shot_timer -= delta
	var in_cover := _arrived_at_cover()
	if in_cover:
		_peek -= delta
		if _peek < -randf_range(1.2, 2.5):
			_peek = 1.4   # up
			_burst_left = randi_range(3, 5)
			_shot_timer = 0.25
	else:
		_peek = 1.0   # no cover: stays up (crouched if you are)
	if _peek > 0.0 and _shot_timer <= 0.0 and (not moving or not in_cover):
		if _burst_left <= 0:
			_burst_left = randi_range(3, 5)
		_shoot()
		_burst_left -= 1
		_shot_timer = 0.12 if _burst_left > 0 else randf_range(0.8, 1.6)
		if _burst_left <= 0 and in_cover:
			_peek = 0.0


func _shoot() -> void:
	if ammo <= 0:
		_reload_left = RELOAD_TIME
		_say("Reloading!")
		return
	ammo -= 1
	shots_fired += 1
	_muzzle.light_energy = 3.0
	_model.play_shot()
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), _muzzle.global_position, -2.0, 0.08)
	var dist := global_position.distance_to(_target.global_position)
	var chance := clampf(0.55 - dist / 150.0, 0.08, 0.55) * 0.7   # bursts: more rounds, each less likely
	if _target.get("crouching") == true:
		chance *= 0.6
	if randf() < chance:
		_target.call("damage", shot_damage, self)
	elif _target.has_method("suppress"):
		_target.call("suppress", global_position)


## SUPPRESS order: rounds into the area round the point, which pins anyone near it.
func _suppress(delta: float) -> void:
	_suppress_left -= delta
	if _suppress_left <= 0.0:
		set_order(Order.HOLD, global_position)
		return
	if _reload_left > 0.0:
		return
	_shot_timer -= delta
	if _shot_timer > 0.0:
		return
	_shot_timer = randf_range(0.15, 0.4)
	if ammo <= 0:
		_reload_left = RELOAD_TIME
		return
	ammo -= 1
	shots_fired += 1
	_muzzle.light_energy = 3.0
	_model.play_shot()
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), _muzzle.global_position, -2.0, 0.08)
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as Node3D
		if en.global_position.distance_to(order_target) < 8.0 and en.has_method("suppress"):
			en.call("suppress", global_position)


# --- orders ------------------------------------------------------------------------

## FOLLOW: back into the wedge. HOLD: stay at `point`. MOVE: go to `point` and
## hold there. FLANK: go round to `point` (see flank_point) and fight from
## there. SUPPRESS: fire at `target` for a few seconds from where he is.
func set_order(o: Order, point := Vector3.ZERO, target := Vector3.ZERO) -> void:
	if state == State.DOWN or state == State.DEAD:
		return
	order = o
	order_point = _on_nav(point) if point != Vector3.ZERO else global_position
	order_target = target
	_arrived = o == Order.HOLD or o == Order.SUPPRESS or o == Order.FOLLOW
	_has_cover = false
	_cover_check = 0.0
	_moving_to_slot = o != Order.FOLLOW and o != Order.SUPPRESS
	if o == Order.SUPPRESS:
		_suppress_left = SUPPRESS_TIME
		_shot_timer = randf_range(0.2, 0.6)
	if o == Order.FOLLOW:
		_anchor_set = false


## Where a flank on `target` goes, seen from `from`: well out to the `side`
## (-1 left, +1 right) and a little short of it, on the navmesh.
static func flank_point(from: Vector3, target: Vector3, side: int, nav: RID) -> Vector3:
	var dir := Vector3(target.x - from.x, 0, target.z - from.z)
	if dir.length() < 0.1:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var p := target - dir * FLANK_BACK + right * FLANK_SIDE * side
	if nav.is_valid() and NavigationServer3D.map_get_iteration_id(nav) > 0:
		p = NavigationServer3D.map_get_closest_point(nav, p)
	return p


# --- medic --------------------------------------------------------------------------

## The medic's job: picks a patient (a squad mate who's down, or you when
## you're hurt and within 25 m) and works on him. True while busy with one.
func _medic_duty(delta: float) -> bool:
	if patient != null and (not is_instance_valid(patient) or not _needs_treatment(patient)):
		patient = null
		treating = 0.0
	if patient == null and _treat_cooldown <= 0.0:
		patient = _pick_patient()
		if patient:
			_say("Medic coming!" if patient is Friendly else "Hold still, I've got you.")
	if patient == null:
		return false
	var near := _flat(patient.global_position - global_position).length() < 1.4
	if near:
		treating += delta
		if treating >= TREAT_TIME:
			_finish_treatment()
	else:
		treating = 0.0
	return true


func _medic_move() -> Vector3:
	if patient == null:
		return Vector3.ZERO
	if _flat(patient.global_position - global_position).length() < 1.4:
		return Vector3.ZERO
	return _steer_to(patient.global_position, run_speed)


func _needs_treatment(who: Node3D) -> bool:
	if who is Friendly:
		var f := who as Friendly
		return f != self and f.state == State.DOWN
	if who.is_in_group("player") and who.get("is_dead") != true:
		return float(who.get("health")) < float(who.get("max_health")) * 0.6
	return false


func _pick_patient() -> Node3D:
	var best: Node3D = null
	var best_d := 60.0
	for n in get_tree().get_nodes_in_group("friendly"):
		var f := n as Friendly
		if f == self or f.state != State.DOWN or f.get_meta("no_medic", false):
			continue
		var d := global_position.distance_to(f.global_position)
		if d < best_d:
			best = f
			best_d = d
	if best == null and leader and is_instance_valid(leader) and _needs_treatment(leader) \
			and global_position.distance_to(leader.global_position) < 25.0:
		best = leader
	return best


func _finish_treatment() -> void:
	var p := patient
	patient = null
	treating = 0.0
	_treat_cooldown = 3.0
	if p is Friendly:
		(p as Friendly).revive()
	elif p and p.get("health") != null:
		p.set("health", minf(float(p.get("health")) + 60.0, float(p.get("max_health"))))
		_say("You're patched up. Keep moving.")


# --- health ------------------------------------------------------------------------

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
		patient = null
		treating = 0.0
		remove_from_group("damageable")
		_model.play_death()
		Sounds.play_3d(get_parent() as Node3D, Sounds.BODY_FALL, global_position, 0.0, 0.1, 60.0)
		_say("I'm hit! I'm down! Medic!")
		went_down.emit()


## Starts the mission already down and waiting for a medic (Casevac).
func start_wounded() -> void:
	state = State.DOWN
	health = 0.0
	needs_medic = true
	remove_from_group("damageable")
	if _model:
		_model.play_death()


## Patched up (by a medic or by you): back on his feet with half his health.
func revive() -> void:
	if state != State.DOWN:
		return
	needs_medic = false
	state = State.FOLLOW
	health = 50.0
	add_to_group("damageable")
	_model.queue_free()
	_new_model()
	_say("Thanks. Good to go.")
	revived.emit()


func _die() -> void:
	state = State.DEAD
	remove_from_group("friendly")
	remove_from_group("medic")
	_collider.set_deferred("disabled", true)
	_say("")
	get_tree().call_group("hud", "show_message", "%s is KIA" % callsign, 3.0)
	killed.emit()


# --- helpers ------------------------------------------------------------------------

func _animate() -> void:
	_model.crouched = crouching or treating > 0.0
	_model.combat_ready = (state == State.COMBAT or order == Order.SUPPRESS or _now() - _last_combat < 10.0) and treating <= 0.0
	var speed_now := _flat(get_real_velocity()).length()
	if speed_now > 0.4:
		_model.play_move(speed_now)
	else:
		_model.play_idle()


func _say(text: String) -> void:
	if text == "":
		_callout_wait = 8.0
		return
	if _callout_wait > 0.0 and not text.begins_with("I'm hit"):
		return
	_callout_wait = 4.0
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
	rotation.y = _want_yaw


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


func _on_nav(p: Vector3) -> Vector3:
	var nav := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) > 0:
		return NavigationServer3D.map_get_closest_point(nav, p)
	return p


## Turns towards `point` (smoothly, in _physics_process).
func _face(point: Vector3) -> void:
	var to := _flat(point - global_position)
	if to.length() > 0.01:
		_want_yaw = atan2(-to.x, -to.z)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
