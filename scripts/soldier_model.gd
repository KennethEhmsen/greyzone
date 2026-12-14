class_name SoldierModel
extends Node3D
## The animated soldier body for enemies: "Soldier Cole" by Grigory Petrov
## (royalty-free for games; see assets/cole/LICENSE.txt), baked by
## tools/import_assets.gd. Cole's own idle, walk, run and death animations,
## plus Blake's firing pose (Manneko), which fit Cole
## because both skeletons are mapped to Godot's humanoid profile.
## Wraps the AnimationPlayer so enemy.gd just says what it's doing.
## The model faces +Z; enemies look down -Z, so it is turned around here.

const SCENE := preload("res://assets/cole/cole.scn")
## The second body players can pick for their avatar: "Blake" by Manneko,
## with his blue shirt dyed to a field shirt.
const BLAKE_SCENE := "res://assets/Blake/blake.tscn"
const BLAKE_HEIGHT := 1.89
const UNIFORM_SHADER := "res://assets/shaders/soldier_uniform.gdshader"
const ANIMS := {
	"idle": "res://assets/cole/anims/idle.res",
	"walk": "res://assets/cole/anims/walk.res",
	"run": "res://assets/cole/anims/run.res",
	"dead": "res://assets/cole/anims/death.res",
	"gun_shot": "res://assets/Blake/Animations/gun_shot.res",
	"gun_idle": "res://assets/Blake/Animations/gun_idle.res",
}
const RIFLE := "res://assets/quaternius/meshes/ak_rifle.res"
## The rifle rig, in a frame at his upper chest looking where he faces
## (-Z forward, +X right, +Y up), in metres. Tuned by eye with tools/pose_shots.gd.
const CHEST_HEIGHT := 1.36   ## upper chest above his feet, standing
const CROUCH_LEAN := 0.14    ## how far the chest moves forward when crouched
const SHOULDER := Vector3(0.16, 0.12, -0.05)      ## the stock's butt, from the upper chest
const RIFLE_MESH_OFFSET := Vector3(0.0, 0.0, -0.44)
const RIFLE_ROTATION := Vector3(0.0, 0.0, 0.0)    ## degrees
const GRIP := Vector3(0.0, -0.08, -0.22)
const HANDGUARD := Vector3(0.0, -0.04, -0.5)
const RIGHT_ELBOW := Vector3(0.35, -0.4, 0.0)
const LEFT_ELBOW := Vector3(-0.2, -0.5, -0.2)
const HEIGHT := 1.8   ## metres; the model is 1.65 m
const MODEL_HEIGHT := 1.65
const BLEND := 0.2

## A coloured band round both upper arms (squad mates wear blue); clear = none.
var armband := Color(0, 0, 0, 0)
## Which body: "cole" (everyone by default) or "blake" (avatars only).
var body := "cole"
## Uniform colour: multiplies the clothes' texture (white = as made).
var uniform := Color.WHITE
static var _tinted := {}
var _anim: AnimationPlayer
var _body: Node3D
var _action := ""
var _dead := false
var _rifle: Node3D
var _rig: Node3D
var _recoil := 0.0
var _ik: SkeletonModifier3D
var _kneel: KneelModifier
var _aiming := false
## In a fight: the rifle stays up while he moves and stands (set by the AI).
var combat_ready := false
## Crouched: knees bent and hips down (a SkeletonModifier3D on top of the animation).
var crouched := false:
	set(v):
		crouched = v
		if _kneel:
			_kneel.target = 1.0 if v else 0.0
static var _library: AnimationLibrary


func _ready() -> void:
	if body == "blake":
		_make_blake()
	else:
		_body = SCENE.instantiate()
		_body.rotation.y = PI
		_body.scale = Vector3.ONE * HEIGHT / MODEL_HEIGHT
		add_child(_body)
		_anim = AnimationPlayer.new()
		_anim.name = "AnimationPlayer"
		_body.add_child(_anim)
		_anim.root_node = NodePath("..")
		_anim.add_animation_library("", _shared_library())
		if uniform != Color.WHITE:
			for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
				if mi.material_override is BaseMaterial3D:
					mi.material_override = _tint(mi.material_override as BaseMaterial3D, uniform)
					continue
				for i in mi.mesh.get_surface_count() if mi.mesh else 0:
					var mat := mi.get_active_material(i)
					if mat is BaseMaterial3D:
						mi.set_surface_override_material(i, _tint(mat as BaseMaterial3D, uniform))
	if armband.a > 0.0:
		_add_armbands()
	_add_kneel()
	_add_rifle()
	play_idle()


## Blake with his own animations (same names as ours), the pistol put away
## and the shirt dyed to the uniform colour.
func _make_blake() -> void:
	_body = (load(BLAKE_SCENE) as PackedScene).instantiate()
	_body.rotation.y = PI
	_body.scale = Vector3.ONE * HEIGHT / BLAKE_HEIGHT
	add_child(_body)
	_anim = _body.find_child("AnimationPlayer", true, false)
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			mi.skeleton = NodePath("..")   # the pack leaves it empty: stuck in the A-pose
	var gun := _body.find_child("mock_gun", true, false) as Node3D
	if gun:
		gun.visible = false
	var shirt := _body.find_child("Blake_visual", true, false) as MeshInstance3D
	if shirt:
		var m := ShaderMaterial.new()
		m.shader = load(UNIFORM_SHADER)
		m.set_shader_parameter("albedo_tex", load("res://assets/Blake/Textures/Blake_ALBEDO.png"))
		m.set_shader_parameter("normal_tex", load("res://assets/Blake/Textures/Blake_normal.png"))
		m.set_shader_parameter("orm_tex", load("res://assets/Blake/Textures/Blake_AO-Roughness-Metalness.png"))
		var olive := Color(0.30, 0.33, 0.21)
		m.set_shader_parameter("shirt_color", Color(olive.r * uniform.r, olive.g * uniform.g, olive.b * uniform.b))
		m.set_shader_parameter("trouser_tint", Color(0.72 * uniform.r, 0.74 * uniform.g, 0.58 * uniform.b))
		shirt.material_override = m


## A copy of `mat` with its colour multiplied by `tint` (one per tint).
static func _tint(mat: BaseMaterial3D, tint: Color) -> BaseMaterial3D:
	var key := "%s|%s" % [mat.get_instance_id(), tint.to_html()]
	if not _tinted.has(key):
		var m := mat.duplicate() as BaseMaterial3D
		m.albedo_color = Color(mat.albedo_color.r * tint.r, mat.albedo_color.g * tint.g, mat.albedo_color.b * tint.b, mat.albedo_color.a)
		_tinted[key] = m
	return _tinted[key]


func _skeleton() -> Skeleton3D:
	var skel := _body.find_children("*", "Skeleton3D", true, false)
	return skel[0] as Skeleton3D if not skel.is_empty() else null


## The rifle he fights with: held at the shoulder in front of his chest,
## both hands put on it by two-bone IK (TwoBoneIK3D). Shown while he's
## ready to fight (aiming or shooting); the rest of the time only the rifle
## slung on his chest is there.
func _add_rifle() -> void:
	var skeleton := _skeleton()
	if skeleton == null or skeleton.find_bone("RightHand") < 0 or not ClassDB.class_exists("TwoBoneIK3D"):
		return
	_rig = Node3D.new()
	_rig.name = "RifleRig"
	_rig.top_level = true
	add_child(_rig)
	var m := MeshInstance3D.new()
	m.name = "Rifle"
	m.mesh = load(RIFLE)
	m.rotation_degrees = RIFLE_ROTATION
	m.position = RIFLE_MESH_OFFSET
	_rig.add_child(m)
	_rifle = m
	var grip := Node3D.new()
	grip.name = "Grip"
	grip.position = GRIP
	_rig.add_child(grip)
	var guard := Node3D.new()
	guard.name = "Handguard"
	guard.position = HANDGUARD
	_rig.add_child(guard)
	var right_pole := Node3D.new()
	right_pole.name = "RightElbow"
	right_pole.position = RIGHT_ELBOW
	_rig.add_child(right_pole)
	var left_pole := Node3D.new()
	left_pole.name = "LeftElbow"
	left_pole.position = LEFT_ELBOW
	_rig.add_child(left_pole)
	_ik = ClassDB.instantiate("TwoBoneIK3D")
	_ik.name = "ArmsIK"
	skeleton.add_child(_ik)
	_ik.set("setting_count", 2)
	var arms := [["Right", grip, right_pole], ["Left", guard, left_pole]]
	for i in 2:
		var side: String = arms[i][0]
		_ik.call("set_root_bone_name", i, side + "UpperArm")
		_ik.call("set_middle_bone_name", i, side + "LowerArm")
		_ik.call("set_end_bone_name", i, side + "Hand")
		_ik.call("set_target_node", i, _ik.get_path_to(arms[i][1]))
		_ik.call("set_pole_node", i, _ik.get_path_to(arms[i][2]))
	_set_ready(false)


## Puts the rifle at his right shoulder, pointing where he faces. Worked
## out from his feet (not read back from the skeleton) so crouching, which
## lowers the hips and leans the spine, moves it down and forward too.
func _place_rifle() -> void:
	var k := _kneel.amount if _kneel else 0.0
	var b := global_basis.orthonormalized()
	var basis := Basis.looking_at(-b.z, Vector3.UP)
	var chest := Vector3(0, CHEST_HEIGHT - KneelModifier.HIP_DROP * HEIGHT / MODEL_HEIGHT * k, -CROUCH_LEAN * k)
	_rig.global_transform = Transform3D(basis, global_position + basis * (chest + SHOULDER + Vector3(0, 0.01, 0.05) * _recoil))


func _process(delta: float) -> void:
	_recoil = move_toward(_recoil, 0.0, delta * 10.0)
	if _rig and _rig.visible:
		_place_rifle()


func _add_kneel() -> void:
	var skeleton := _skeleton()
	if skeleton == null:
		return
	_kneel = KneelModifier.new()
	_kneel.name = "Kneel"
	skeleton.add_child(_kneel)
	_kneel.target = 1.0 if crouched else 0.0


## True while the rifle is up in his hands.
func is_armed() -> bool:
	return _rig != null and _rig.visible


func _add_armbands() -> void:
	var skel := _body.find_children("*", "Skeleton3D", true, false)
	if skel.is_empty():
		return
	var skeleton := skel[0] as Skeleton3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = armband
	mat.emission_enabled = true
	mat.emission = armband * 0.4
	var band := CylinderMesh.new()
	band.top_radius = 0.068
	band.bottom_radius = 0.068
	band.height = 0.07
	band.radial_segments = 10
	band.material = mat
	for bone in ["LeftUpperArm", "RightUpperArm"]:
		if skeleton.find_bone(bone) < 0:
			continue
		var at := BoneAttachment3D.new()
		at.bone_name = bone
		skeleton.add_child(at)
		var m := MeshInstance3D.new()
		m.mesh = band
		m.position = Vector3(0, 0.1, 0)
		at.add_child(m)


static func _shared_library() -> AnimationLibrary:
	if _library == null:
		_library = AnimationLibrary.new()
		for anim: String in ANIMS:
			_library.add_animation(anim, load(ANIMS[anim]))
	return _library


## Standing alert. Cole's rifle is slung on his chest; he raises his arms
## into the firing pose only for each shot.
func play_idle() -> void:
	_set_ready(combat_ready)
	_loop("idle")


## Rifle up at the ready, looking down the sights (held until he moves).
func play_aim() -> void:
	_set_ready(true)
	_loop("idle")


func _set_ready(on: bool) -> void:
	_aiming = on
	if _rig:
		_rig.visible = on and not _dead
		_ik.active = _rig.visible
		if _rig.visible:
			_place_rifle()


## Walk or run to match the speed (m/s).
func play_move(speed: float) -> void:
	_set_ready(combat_ready and speed < 4.5)   # sprinting: rifle down
	if speed > 3.2:
		_loop("run", speed / 5.5)
	else:
		_loop("walk", maxf(speed / 1.6, 0.6))


## One shot: rifle up if it wasn't, and a kick of recoil.
func play_shot() -> void:
	if _dead:
		return
	if _rig == null:
		_old_shot()
		return
	if not _aiming:
		_set_ready(true)
		_loop("idle")
	_recoil = 1.0


## Without the IK rig (no TwoBoneIK3D): Blake's firing pose, once.
func _old_shot() -> void:
	_action = "gun_shot"
	_anim.speed_scale = 1.0
	_anim.play("gun_shot", 0.05)
	_anim.seek(0.0, true)
	get_tree().create_timer(_anim.get_animation("gun_shot").length).timeout.connect(_on_finished.bind(&"gun_shot"))


func play_death() -> void:
	_dead = true
	_set_ready(false)
	crouched = false
	_anim.speed_scale = 1.0
	_anim.play("dead", 0.1)


func _loop(anim: String, speed := 1.0) -> void:
	if _dead or _action != "":
		return
	if _anim.current_animation != anim:
		_anim.play(anim, BLEND)
	_anim.speed_scale = speed


func _on_finished(_name: StringName) -> void:
	if _action == _name:
		_action = ""



func current() -> String:
	return _anim.current_animation
