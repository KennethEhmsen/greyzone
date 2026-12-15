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

## A generated map's spec to follow instead of RiverLayout ("" = the river map).
@export var spec_id := ""

var _mesh: MeshInstance3D


func _ready() -> void:
	_build()


func _build() -> void:
	if _mesh:
		_mesh.queue_free()
	var spec := MapSpec.load_spec(spec_id) if spec_id != "" else null
	var half := (spec.river_half_width + spec.river_bank * 0.6) if spec else RiverLayout.RIVER_HALF_WIDTH + RiverLayout.BANK * 0.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := float(spec.origin.x) if spec else FROM_X
	var to_x := float(spec.origin.x + spec.size) if spec else TO_X
	while x < to_x:
		var x2 := x + STEP
		var z1 := spec.river_z(x) if spec else RiverLayout.river_z(x)
		var z2 := spec.river_z(x2) if spec else RiverLayout.river_z(x2)
		var y := spec.water_level if spec else RiverLayout.WATER_LEVEL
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
