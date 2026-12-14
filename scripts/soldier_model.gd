class_name SoldierModel
extends Node3D
## The animated soldier body for enemies: "Blake" by Manneko (free to use in
## games, no resale of the model itself; see assets/Blake/LICENSE.txt).
## Wraps the model's AnimationPlayer so enemy.gd just says what it's doing.
## The model faces +Z; enemies look down -Z, so it is turned around here.

const SCENE := preload("res://assets/Blake/blake.tscn")
const RIFLE := preload("res://assets/quaternius/meshes/ak_rifle_wood.res")   ## Quaternius, CC0
const UNIFORM_SHADER := preload("res://assets/shaders/soldier_uniform.gdshader")
const HEIGHT := 1.8   ## metres; the model is 1.89 m
const BLEND := 0.2

var _anim: AnimationPlayer
var _body: Node3D
var _action := ""
var _dead := false


func _ready() -> void:
	_body = SCENE.instantiate()
	_body.rotation.y = PI
	_body.scale = Vector3.ONE * HEIGHT / 1.89
	add_child(_body)
	_anim = _body.find_child("AnimationPlayer", true, false)
	# The pack's meshes come with an empty skeleton path, which leaves them in
	# the A-pose whatever the animation does. Point them at their skeleton.
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			mi.skeleton = NodePath("..")
	var body := _body.find_child("Blake_visual", true, false) as MeshInstance3D
	body.material_override = _uniform_material()
	# Swap the pistol for a rifle: same hand, longer gun.
	var pistol := _body.find_child("mock_gun", true, false).get_child(0) as MeshInstance3D
	pistol.visible = false
	var rifle := MeshInstance3D.new()
	rifle.name = "Rifle"
	rifle.mesh = RIFLE
	pistol.get_parent().add_child(rifle)
	# The pistol mesh sits in its bone's frame with the barrel along +Z; the
	# rifle mesh points its muzzle down -Z, so turn it round.
	rifle.transform = pistol.transform * Transform3D(Basis(Vector3.UP, PI), Vector3(-0.105, 1.43, 0.48))
	play_idle()


static var _uniform: ShaderMaterial


## One shared material for every soldier: the original textures with the
## shirt dyed olive.
static func _uniform_material() -> ShaderMaterial:
	if _uniform == null:
		_uniform = ShaderMaterial.new()
		_uniform.shader = UNIFORM_SHADER
		_uniform.set_shader_parameter("albedo_tex", load("res://assets/Blake/Textures/Blake_ALBEDO.png"))
		_uniform.set_shader_parameter("normal_tex", load("res://assets/Blake/Textures/Blake_normal.png"))
		_uniform.set_shader_parameter("orm_tex", load("res://assets/Blake/Textures/Blake_AO-Roughness-Metalness.png"))
	return _uniform


func play_idle() -> void:
	_loop("gun_idle")


## Walk or run to match the speed (m/s).
func play_move(speed: float) -> void:
	if speed > 3.2:
		_loop("run", speed / 5.5)
	else:
		_loop("walk", maxf(speed / 2.2, 0.6))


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
	_anim.play(["dead", "dead_2"].pick_random(), 0.1)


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
