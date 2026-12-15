class_name RemoteSoldier
extends AnimatableBody3D
## Another co-op player as seen on this machine: a soldier with a green
## armband and a name tag, moved by the position updates they send. On the
## host, enemies see and shoot at it like any soldier; the hits are passed
## on to that player's own game. Your own fire doesn't hurt team mates.

const ARMBAND := Color(0.2, 0.85, 0.3)

var peer_id := 0
var callsign := ""
## Their avatar (Avatar.to_dict() as they sent it); empty: the default soldier.
var look := {}
var is_dead := false
var crouching := false
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _has_state := false
var _model: SoldierModel
var _tag: Label3D
var _collider: CollisionShape3D


func _ready() -> void:
	add_to_group("remote_player")
	add_to_group("damageable")
	sync_to_physics = false
	_collider = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	_collider.shape = capsule
	_collider.position.y = 0.9
	add_child(_collider)
	_model = _new_model()
	add_child(_model)
	_tag = Label3D.new()
	_tag.text = callsign
	_tag.position.y = 2.15
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 40
	_tag.pixel_size = 0.004
	_tag.modulate = Color(0.6, 1.0, 0.6)
	_tag.outline_size = 8
	add_child(_tag)


## A position update from that player.
func apply_state(pos: Vector3, yaw: float, crouched: bool, dead: bool) -> void:
	if not _has_state:
		global_position = pos
		rotation.y = yaw
		_has_state = true
	_target_pos = pos
	_target_yaw = yaw
	if crouched != crouching:
		crouching = crouched
		_model.position.y = -0.45 if crouching else 0.0
	if dead != is_dead:
		is_dead = dead
		_collider.disabled = dead
		if dead:
			_model.play_death()
		else:
			# Back from a checkpoint: a fresh body (the death pose doesn't undo).
			_model.queue_free()
			_model = _new_model()
			add_child(_model)


func _new_model() -> SoldierModel:
	if look.is_empty():
		var m := SoldierModel.new()
		m.armband = ARMBAND
		return m
	return Avatar.make_model(look)


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (1.0 if crouching else 1.5)


func play_shot() -> void:
	if not is_dead:
		_model.play_shot()
		Sounds.play_3d(get_parent() as Node3D, Sounds.ENEMY_SHOTS.pick_random(), global_position + Vector3.UP * 1.5, -2.0, 0.08)


## Only the host's enemies hurt a team mate; it's sent on to their game.
func damage(amount: float, source: Node = null) -> void:
	if is_dead or not Coop.hosting:
		return
	if Score.credit_for(source) != Score.Credit.NONE or source is RemoteSoldier:
		return   # no friendly fire
	var sync := CoopSync.find(get_tree())
	if sync:
		sync.hurt_remote(self, amount, source)


func _physics_process(delta: float) -> void:
	if not _has_state:
		return
	var before := global_position
	global_position = global_position.lerp(_target_pos, clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _target_yaw, clampf(delta * 12.0, 0.0, 1.0))
	if is_dead:
		return
	var speed := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001)
	if speed > 0.4:
		_model.play_move(speed)
	else:
		_model.play_idle()
