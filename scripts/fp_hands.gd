class_name FPHands
extends RefCounted
## First-person hands and forearms: gloved hands gripping the guns and the
## launcher, and the throwing arm for grenades. Built from simple shapes so
## they need no rig; tweak the colours or sizes here.

const SLEEVE := Color(0.17, 0.19, 0.13)   # olive uniform
const GLOVE := Color(0.08, 0.075, 0.07)    # dark tactical gloves
## Where the shoulders sit, in camera space (off screen, below and behind).
const RIGHT_SHOULDER := Vector3(0.32, -0.5, 0.25)
const LEFT_SHOULDER := Vector3(-0.22, -0.5, 0.1)

static var _sleeve_mat: StandardMaterial3D
static var _glove_mat: StandardMaterial3D


static func _mats() -> void:
	if _sleeve_mat:
		return
	_sleeve_mat = StandardMaterial3D.new()
	_sleeve_mat.albedo_color = SLEEVE
	_sleeve_mat.roughness = 0.95
	_glove_mat = StandardMaterial3D.new()
	_glove_mat.albedo_color = GLOVE
	_glove_mat.roughness = 0.85


## Adds two arms under `parent`: hands at `right_hand` and `left_hand`
## (parent's local space), forearms reaching back toward the shoulders.
## `to_camera` is the parent's transform relative to the camera at rest.
## `grip` turns the right hand's fingers (pistol grip vs. shoulder tube).
static func attach(parent: Node3D, to_camera: Transform3D, right_hand: Vector3, left_hand: Vector3) -> Node3D:
	var arms := Node3D.new()
	arms.name = "Hands"
	parent.add_child(arms)
	var inv := to_camera.affine_inverse()
	arms.add_child(arm(right_hand, inv * RIGHT_SHOULDER, inv.basis))
	arms.add_child(arm(left_hand, inv * LEFT_SHOULDER, inv.basis))
	return arms


## One arm: a gloved hand at `hand` with fingers wrapped forward, and a
## sleeved forearm toward `shoulder`. `cam_basis` maps camera axes into the
## parent's space so the hand stays upright whatever the parent's rotation.
static func arm(hand: Vector3, shoulder: Vector3, cam_basis := Basis()) -> Node3D:
	_mats()
	var root := Node3D.new()
	root.name = "Arm"
	var s := cam_basis.get_scale().x if cam_basis.get_scale().x > 0.0 else 1.0
	# Hand: a palm block and a row of finger knuckles wrapped round the grip.
	var palm := _box(Vector3(0.05, 0.085, 0.1) * s, _glove_mat)
	palm.position = hand
	palm.basis = cam_basis.orthonormalized()
	root.add_child(palm)
	for i in 4:
		var finger := _box(Vector3(0.06, 0.018, 0.022) * s, _glove_mat)
		finger.position = Vector3(-0.03, 0.03 - i * 0.021, -0.035)
		palm.add_child(finger)
	var thumb := _box(Vector3(0.018, 0.018, 0.05) * s, _glove_mat)
	thumb.position = Vector3(-0.035, 0.04, -0.02)
	palm.add_child(thumb)
	# Wrist cuff and forearm sleeve.
	var to_shoulder := shoulder - hand
	var length := minf(to_shoulder.length(), 0.55 * s)
	var dir := to_shoulder.normalized()
	var wrist := hand + dir * 0.06 * s
	var sleeve := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.034 * s
	cyl.bottom_radius = 0.042 * s
	cyl.height = length
	cyl.radial_segments = 10
	sleeve.mesh = cyl
	sleeve.material_override = _sleeve_mat
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleeve.basis = Basis(Quaternion(Vector3.DOWN, dir))
	sleeve.position = wrist + dir * length / 2.0
	root.add_child(sleeve)
	return root


static func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The grenade throw: the right arm swings up and forward from below the
## view, releasing a grenade, then drops away. Frees itself. Returns the node.
static func throw_swing(camera: Camera3D) -> Node3D:
	_mats()
	var pivot := Node3D.new()
	pivot.name = "ThrowArm"
	pivot.position = Vector3(0.3, -0.45, 0.15)
	camera.add_child(pivot)
	var hand := Vector3(0.0, 0.0, -0.6)
	var a := arm(hand, Vector3.ZERO)
	pivot.add_child(a)
	var nade := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.04
	ball.height = 0.09
	nade.mesh = ball
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.22, 0.27, 0.16)
	nade.material_override = green
	nade.position = hand + Vector3(-0.05, 0.03, -0.07)
	pivot.add_child(nade)
	# Wound up over the shoulder, then the throw.
	pivot.rotation = Vector3(1.9, 0.5, 0.0)
	var tw := pivot.create_tween()
	tw.tween_property(pivot, "rotation", Vector3(0.6, 0.21, 0.0), 0.2).set_ease(Tween.EASE_OUT)
	tw.tween_callback(nade.hide)
	tw.tween_interval(0.06)
	tw.tween_property(pivot, "rotation", Vector3(-0.9, -0.1, 0.0), 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(pivot.queue_free)
	return pivot
