class_name KneelModifier
extends SkeletonModifier3D
## Bends a humanoid skeleton into a crouch on top of whatever animation is
## playing: thighs forward, knees bent, hips down, a slight lean. `target`
## (0 standing, 1 crouched) is eased in over about a quarter of a second.
## Bone names are Godot's humanoid profile (SoldierModel bodies use it).

const SPEED := 4.0
## Tuned by eye with tools/pose_shots.gd.
const THIGH := 75.0     ## degrees forward
const SHIN := 115.0     ## degrees the knee bends
const HIP_DROP := 0.42  ## metres, in skeleton space
const LEAN := 18.0      ## degrees forward at the spine

var target := 0.0
var amount := 0.0


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	amount = move_toward(amount, target, SPEED * get_process_delta_time())
	if amount <= 0.001:
		return
	_bend(sk, "LeftUpperLeg", Vector3.RIGHT, -THIGH)
	_bend(sk, "RightUpperLeg", Vector3.RIGHT, -THIGH)
	_bend(sk, "LeftLowerLeg", Vector3.RIGHT, SHIN)
	_bend(sk, "RightLowerLeg", Vector3.RIGHT, SHIN)
	_bend(sk, "Spine", Vector3.RIGHT, LEAN)
	var hips := sk.find_bone("Hips")
	if hips >= 0:
		var p := sk.get_bone_pose_position(hips)
		sk.set_bone_pose_position(hips, p + Vector3(0, -HIP_DROP * amount, 0) / sk.motion_scale)


func _bend(sk: Skeleton3D, bone: String, axis: Vector3, degrees: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0:
		return
	var q := sk.get_bone_pose_rotation(i)
	sk.set_bone_pose_rotation(i, q * Quaternion(axis, deg_to_rad(degrees * amount)))
