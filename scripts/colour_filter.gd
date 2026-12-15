class_name ColourFilter
extends CanvasLayer
## Settings > Accessibility > Colour filter: a full-window daltonisation pass
## on top of everything (3D view, HUD and menus). One lives under the root
## while a filter is on; mode 0 removes it.

const SHADER := preload("res://assets/shaders/colour_filter.gdshader")
const NODE_NAME := "ColourFilter"

static var _instance: ColourFilter

var mode := 0
var _rect: ColorRect


static func apply(tree: SceneTree, filter_mode: int) -> void:
	if not is_instance_valid(_instance) or _instance.is_queued_for_deletion():
		_instance = null
	if filter_mode <= 0:
		if _instance:
			_instance.queue_free()
			_instance = null
		return
	if _instance == null:
		_instance = ColourFilter.new()
		_instance.name = NODE_NAME
		tree.root.add_child.call_deferred(_instance)
	_instance.set_mode(filter_mode)


## The filter now on screen, or null.
static func current() -> ColourFilter:
	return _instance if is_instance_valid(_instance) else null


func _init() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_rect.material = m
	add_child(_rect)


func set_mode(filter_mode: int) -> void:
	mode = filter_mode
	(_rect.material as ShaderMaterial).set_shader_parameter("mode", mode)
