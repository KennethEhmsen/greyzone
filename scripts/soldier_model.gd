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
const ANIMS := {
	"idle": "res://assets/cole/anims/idle.res",
	"walk": "res://assets/cole/anims/walk.res",
	"run": "res://assets/cole/anims/run.res",
	"dead": "res://assets/cole/anims/death.res",
	"gun_shot": "res://assets/Blake/Animations/gun_shot.res",
}
const HEIGHT := 1.8   ## metres; the model is 1.65 m
const MODEL_HEIGHT := 1.65
const BLEND := 0.2

## A coloured band round both upper arms (squad mates wear blue); clear = none.
var armband := Color(0, 0, 0, 0)
var _anim: AnimationPlayer
var _body: Node3D
var _action := ""
var _dead := false
static var _library: AnimationLibrary


func _ready() -> void:
	_body = SCENE.instantiate()
	_body.rotation.y = PI
	_body.scale = Vector3.ONE * HEIGHT / MODEL_HEIGHT
	add_child(_body)
	_anim = AnimationPlayer.new()
	_anim.name = "AnimationPlayer"
	_body.add_child(_anim)
	_anim.root_node = NodePath("..")
	_anim.add_animation_library("", _shared_library())
	if armband.a > 0.0:
		_add_armbands()
	play_idle()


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
	_loop("idle")


## Walk or run to match the speed (m/s).
func play_move(speed: float) -> void:
	if speed > 3.2:
		_loop("run", speed / 5.5)
	else:
		_loop("walk", maxf(speed / 1.6, 0.6))


## One shot, then back to whatever loop was playing.
func play_shot() -> void:
	if _dead:
		return
	_action = "gun_shot"
	_anim.speed_scale = 1.0
	_anim.play("gun_shot", 0.05)
	_anim.seek(0.0, true)
	get_tree().create_timer(_anim.get_animation("gun_shot").length).timeout.connect(_on_finished.bind(&"gun_shot"))


func play_death() -> void:
	_dead = true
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
