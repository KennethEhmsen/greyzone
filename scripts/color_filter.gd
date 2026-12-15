class_name ColorFilter
extends CanvasLayer
## The colour-blind filter: one full-screen layer above everything (menus,
## HUD, the game), kept on the root so it survives scene changes. Off means
## the layer is hidden and costs nothing. GameSettings.apply() calls apply().

const SHADER := "res://assets/shaders/color_filter.gdshader"
const LAYER := 120

var rect: ColorRect


## Creates the layer the first time a filter is switched on, and updates it.
static func apply(tree: SceneTree) -> ColorFilter:
	var f := tree.root.get_node_or_null("ColorFilter") as ColorFilter
	if f == null:
		if GameSettings.color_filter == 0:
			return null
		f = ColorFilter.new()
		f.name = "ColorFilter"
		tree.root.add_child.call_deferred(f)
		f._build()
	f.update()
	return f


func _build() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER)
	rect.material = mat
	add_child(rect)


func update() -> void:
	var on := GameSettings.color_filter > 0
	visible = on
	var mat := rect.material as ShaderMaterial
	mat.set_shader_parameter("mode", GameSettings.color_filter)
	mat.set_shader_parameter("strength", GameSettings.color_filter_strength)


func is_on() -> bool:
	return visible
