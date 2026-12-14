@tool
class_name RiverWater
extends Node3D
## The river's surface: a strip of water following RiverLayout's centre line
## at RiverLayout.WATER_LEVEL, wide enough to meet the banks. Drawn only; it
## doesn't block anything, so you wade across on the bed (deeper in the middle,
## knee deep at the ford).

const SHADER := preload("res://assets/shaders/water.gdshader")
const FROM_X := -420.0
const TO_X := 420.0
const STEP := 3.0

var _mesh: MeshInstance3D


func _ready() -> void:
	_build()


func _build() -> void:
	if _mesh:
		_mesh.queue_free()
	var half := RiverLayout.RIVER_HALF_WIDTH + RiverLayout.BANK * 0.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := FROM_X
	while x < TO_X:
		var x2 := x + STEP
		var z1 := RiverLayout.river_z(x)
		var z2 := RiverLayout.river_z(x2)
		var y := RiverLayout.WATER_LEVEL
		var quad := [Vector3(x, y, z1 - half), Vector3(x2, y, z2 - half), Vector3(x2, y, z2 + half), Vector3(x, y, z1 + half)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = quad[i]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v - global_position)
		x = x2
	st.generate_tangents()
	_mesh = MeshInstance3D.new()
	_mesh.name = "Surface"
	_mesh.mesh = st.commit()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 6.0
	tex.width = 256
	tex.height = 256
	mat.set_shader_parameter("ripples", tex)
	_mesh.material_override = mat
	add_child(_mesh)


## Whether a world position is under the river's surface.
static func is_under(p: Vector3) -> bool:
	return p.y < RiverLayout.WATER_LEVEL and RiverLayout.river_offset(p.x, p.z) < RiverLayout.RIVER_HALF_WIDTH + RiverLayout.BANK
