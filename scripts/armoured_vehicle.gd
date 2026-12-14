class_name ArmouredVehicle
extends Node3D
## An enemy tank or infantry fighting vehicle from the Steelfront pack
## (Bluefrost Lowpoly). Parked in a firing position: it turns its turret to
## the player when it can see them, rakes them with the machine gun and now
## and then fires the main gun near them. Rifle bullets and grenades only
## scratch the armour; rockets and the FPV drone knock it out, after which
## it is swapped for the burnt-out wreck.

signal destroyed

enum Kind { TANK_HEAVY, IFV }

const DIR := "res://assets/steelfront/source/"
const FILES := {
	Kind.TANK_HEAVY: ["SM_Veh_Tank_Heavy_02", "SM_Veh_Tank_Heavy_02_Destroyed"],
	Kind.IFV: ["SM_Veh_IFV_01", "SM_Veh_IFV_01_Destroyed"],
}
## Anything weaker than this bounces off (rifle 30ish, grenade 160 at the centre).
const ARMOUR := 140.0

@export var kind := Kind.TANK_HEAVY
@export var health := 450.0
## How far it can see and engage you (m).
@export var engage_range := 150.0
@export var mg_damage := 9.0
@export var main_gun_interval := 11.0
@export var main_gun_damage := 110.0

var dead := false
## On our side (Mission 6's IFV): it shoots the nearest enemy it can see with
## its machine gun instead of you, and your own rockets don't hurt it.
@export var friendly := false
## Stops the advance for now (waiting for the infantry to catch up).
var hold := false
## When set, the vehicle drives (nose first) towards this point at
## `advance_speed` m/s, firing as it comes, and stops there.
var advance_to: Variant = null
@export var advance_speed := 2.5
var _model: Node3D
var _turret: Node3D
var _body: StaticBody3D
var _mg_timer := 2.0
var _gun_timer := 6.0
var _burst := 0
var _look := 0.0


## Box colliders for a vehicle model that is already in the tree: one for
## the hull and one for the turret, leaving out barrels, antennas and guns
## so there's no invisible wall in front of the muzzle. Marked as metal.
static func hull_body(model: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Armour"
	body.set_meta("metal", true)
	var hull := AABB()
	var turret := AABB()
	var inv := model.get_parent_node_3d().global_transform.affine_inverse() if model.get_parent_node_3d() else Transform3D.IDENTITY
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if "Barrel" in n or "Antenna" in n or "MG_" in n or "Launcher" in n or "Whip" in n:
			continue
		var box: AABB = (inv * mi.global_transform) * mi.get_aabb()
		if n.ends_with("_Turret") or "_Turret" in n:
			turret = box if turret.size == Vector3.ZERO else turret.merge(box)
		else:
			hull = box if hull.size == Vector3.ZERO else hull.merge(box)
	for box: AABB in [hull, turret]:
		if box.size == Vector3.ZERO:
			continue
		var shape := BoxShape3D.new()
		shape.size = box.size
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = box.get_center()
		body.add_child(col)
	return body


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("friendly_vehicle" if friendly else "enemy_vehicle")
	_build(FILES[kind][0])
	_turret = _find_suffix(_model, "_Turret")
	_mg_timer = randf_range(1.5, 3.0)


func _build(file: String) -> void:
	if _model:
		_model.queue_free()
	if _body:
		_body.queue_free()
	_model = load(DIR + file + ".gltf").instantiate()
	_model.rotation.y = PI   # the pack faces +Z; our forward is -Z
	add_child(_model)
	_body = hull_body(_model)
	add_child(_body)


func _find_suffix(root: Node, suffix: String) -> Node3D:
	for n in root.find_children("*", "Node3D", true, false):
		if String(n.name).ends_with(suffix):
			return n
	return null


func _physics_process(delta: float) -> void:
	if dead:
		return
	if advance_to is Vector3 and not hold:
		var to: Vector3 = advance_to - global_position
		to.y = 0.0
		if to.length() > 0.5:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 0.6))
			global_position += -global_basis.z * minf(advance_speed * delta, to.length())
			var terrain := get_tree().current_scene.find_child("Terrain3D", true, false) if get_tree().current_scene else null
			if terrain:
				var h: float = terrain.get("data").call("get_height", global_position)
				if not is_nan(h):
					global_position.y = h
	if friendly:
		_friendly_fire_control(delta)
		return
	var muzzle := global_position + Vector3.UP * 2.2
	var player := _pick_target(muzzle)
	if player == null:
		return
	var target := player.global_position + Vector3.UP * 1.3
	var sees := muzzle.distance_to(target) < engage_range and _clear(muzzle, target, player)
	if _turret:
		# Turret yaw in the model's frame (the model faces +Z).
		var local := _model.global_transform.affine_inverse() * player.global_position
		var want := atan2(local.x, local.z) if sees else _look + sin(Time.get_ticks_msec() / 3000.0) * 0.6
		_turret.rotation.y = lerp_angle(_turret.rotation.y, want, minf(1.0, delta * 0.8))
		var aimed := absf(angle_difference(_turret.rotation.y, atan2(local.x, local.z))) < 0.12
		sees = sees and aimed
	if not sees:
		return
	_mg_timer -= delta
	_gun_timer -= delta
	if _mg_timer <= 0.0:
		_mg_shot(player, muzzle)
	if _gun_timer <= 0.0:
		_main_gun(player)


## Our IFV: turret onto the nearest enemy soldier in sight, MG bursts at him.
func _friendly_fire_control(delta: float) -> void:
	var muzzle := global_position + Vector3.UP * 2.2
	var target: Enemy = null
	var best := engage_range
	for n in get_tree().get_nodes_in_group("enemy"):
		var e := n as Enemy
		if e == null or e.state == Enemy.State.DEAD:
			continue
		var d := muzzle.distance_to(e.global_position)
		if d < best and _clear(muzzle, e.global_position + Vector3.UP * 1.2, e):
			best = d
			target = e
	if _turret:
		var want := _look + sin(Time.get_ticks_msec() / 3000.0) * 0.6
		if target:
			var local := _model.global_transform.affine_inverse() * target.global_position
			want = atan2(local.x, local.z)
		_turret.rotation.y = lerp_angle(_turret.rotation.y, want, minf(1.0, delta * 1.2))
	if target == null:
		return
	_mg_timer -= delta
	if _mg_timer > 0.0:
		return
	_burst += 1
	_mg_timer = 0.12 if _burst % 5 != 0 else randf_range(1.4, 2.4)
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), muzzle, 2.0, 0.08)
	Civilian.alarm_near(get_tree(), global_position, 90.0)
	if randf() < clampf(0.35 - best / 400.0, 0.08, 0.35) * (0.6 if target.crouching else 1.0):
		target.damage(34.0, self)
	else:
		target.suppress(muzzle)


## Who the gunner goes for: the nearest soldier he can see (you, or in co-op
## a team mate), else the nearest one at all so the turret tracks him.
func _pick_target(muzzle: Vector3) -> Node3D:
	var candidates := get_tree().get_nodes_in_group("player")
	candidates.append_array(get_tree().get_nodes_in_group("remote_player"))
	var seen: Node3D = null
	var seen_d := INF
	var any: Node3D = null
	var any_d := INF
	for c in candidates:
		var s := c as Node3D
		if s == null or s.get("is_dead") == true:
			continue
		var d := muzzle.distance_to(s.global_position)
		if d < any_d:
			any_d = d
			any = s
		if d < seen_d and d < engage_range and _clear(muzzle, s.global_position + Vector3.UP * 1.3, s):
			seen_d = d
			seen = s
	return seen if seen else any


func _clear(from: Vector3, to: Vector3, player: Node) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [_body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["collider"] == player


## Machine-gun bursts of 5, like the riflemen but more often.
func _mg_shot(player: Node3D, muzzle: Vector3) -> void:
	_burst += 1
	_mg_timer = 0.12 if _burst % 5 != 0 else randf_range(1.8, 3.2)
	Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), muzzle, 2.0, 0.08)
	Coop.sfx(get_tree(), "mg", muzzle)
	Civilian.alarm_near(get_tree(), global_position, 90.0)
	var dist := global_position.distance_to(player.global_position)
	var chance := clampf(0.4 - dist / 300.0, 0.05, 0.4) * (0.6 if player.get("crouching") == true else 1.0)
	if randf() < chance:
		player.call("damage", mg_damage, self)
	else:
		var side := Vector3(randf_range(-1, 1), randf_range(0.2, 1), randf_range(-1, 1)).normalized() * randf_range(1.0, 3.0)
		Sounds.play_3d(get_parent() as Node3D, Sounds.BULLET_CRACKS.pick_random(), player.global_position + side, -3.0, 0.1, 40.0)


## The main gun: a shell that lands near you, closer the longer you stay put.
func _main_gun(player: Node3D) -> void:
	_gun_timer = main_gun_interval * randf_range(0.8, 1.2)
	var world := get_parent() as Node3D
	Sounds.play_3d(world, Sounds.EXPLOSIONS_BIG.pick_random(), global_position + Vector3.UP * 2.0, 6.0, 0.05, 900.0)
	Coop.sfx(get_tree(), "main_gun", global_position + Vector3.UP * 2.0)
	var miss := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(3.0, 9.0)
	var at := player.global_position + miss
	get_tree().create_timer(0.25, false).timeout.connect(func() -> void:
		if is_instance_valid(world):
			Effects.explode(world, at, 6.0, main_gun_damage, self, 150.0)
			Coop.blast(world.get_tree(), at, 6.0, main_gun_damage, 150.0))


func damage(amount: float, source: Node = null) -> void:
	if dead or amount < ARMOUR or (friendly and Civilian.by_player(source)) or Coop.forward_damage(self, amount, source):
		return
	health -= amount
	if health > 0.0:
		_mg_timer = 0.0   # it knows where you are now
		return
	dead = true
	remove_from_group("damageable")
	remove_from_group("friendly_vehicle" if friendly else "enemy_vehicle")
	var world := get_parent() as Node3D
	Effects.explode(world, global_position + Vector3.UP * 1.5, 7.0, 80.0, self, 0.0)
	_build(FILES[kind][1])
	Effects.burn(self, Vector3(0, 2.0, 0), 2.2, 120.0)
	destroyed.emit()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.5
