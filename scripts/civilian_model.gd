class_name CivilianModel
extends Node3D
## The animated body for villagers and rescue crews: low-poly PSX characters
## (Characters_psx 1.2 / Extras 01, baked by tools/import_assets.gd) playing
## Blake's humanoid animations, which fit them through Godot's bone map.
## The models face +Z; civilians look down -Z, so they are turned around.

const DIR := "res://assets/psx_characters/"
const VILLAGERS := [
	"Character_01", "Character_03", "Character_05", "Character_08", "Character_11", "Character_14",
	"Character_Female_02", "Character_Female_05", "Character_Female_08", "Character_Female_11", "Character_Female_14",
]
const MEDICS := ["Character_25_Doctor", "Character_23_Female_Doctor"]
const FIREFIGHTERS := ["Character_23_Firefighter", "Character_21_Female_Firefighter"]
const ANIMS := {
	"idle": "res://assets/Blake/Animations/idle.res",
	"walk": "res://assets/Blake/Animations/walk.res",
	"run": "res://assets/Blake/Animations/run.res",
	"cower": "res://assets/Blake/Animations/jump_landing.res",
	"dead": "res://assets/Blake/Animations/dead.res",
	"dead_2": "res://assets/Blake/Animations/dead_2.res",
}
const BLEND := 0.25

## Which character to wear: a file name from the lists above.
@export var character := "Character_01"

var _anim: AnimationPlayer
var _dead := false
static var _library: AnimationLibrary


func _ready() -> void:
	var body: Node3D = load(DIR + character + ".scn").instantiate()
	body.rotation.y = PI
	add_child(body)
	_anim = AnimationPlayer.new()
	_anim.name = "AnimationPlayer"
	body.add_child(_anim)
	_anim.root_node = NodePath("..")
	_anim.add_animation_library("", _shared_library())
	play_idle()


static func _shared_library() -> AnimationLibrary:
	if _library == null:
		_library = AnimationLibrary.new()
		for anim: String in ANIMS:
			_library.add_animation(anim, load(ANIMS[anim]))
	return _library


func play_idle() -> void:
	_loop("idle")


## Walk or run to match the speed (m/s).
func play_move(speed: float) -> void:
	if speed > 3.0:
		_loop("run", speed / 5.5)
	else:
		_loop("walk", maxf(speed / 2.0, 0.6))


## Crouched low with the head down, held still.
func play_cower() -> void:
	if _dead or _anim.current_animation == "cower":
		return
	_anim.play("cower", BLEND)
	_anim.speed_scale = 1.0
	_anim.seek(_anim.get_animation("cower").length * 0.35, true)
	_anim.pause()


func play_death() -> void:
	_dead = true
	_anim.speed_scale = 1.0
	_anim.play(["dead", "dead_2"].pick_random(), 0.1)


func current() -> String:
	return _anim.current_animation if _anim.is_playing() or _anim.current_animation != "" else _anim.assigned_animation


func _loop(anim: String, speed := 1.0) -> void:
	if _dead:
		return
	if _anim.current_animation != anim or not _anim.is_playing():
		_anim.play(anim, BLEND)
	_anim.speed_scale = speed
