class_name NightVision
extends CanvasLayer
## Night vision goggles (N, or the touchpad on a PlayStation pad; rebindable).
## Turning them on raises the camera's exposure and draws the picture green,
## grainy and darker towards the edges, like an image-intensifier tube. It
## sits under the HUD, so a rifle or sniper scope looked through while they
## are on becomes a night scope, and the drone camera goes green too.

const EXPOSURE_GAIN := 3.5   ## the camera's exposure is multiplied by this while on

signal toggled(on: bool)

var on := false
var _rect: ColorRect
var _env: Environment
var _base_exposure := 1.0
var _click: AudioStreamPlayer

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
uniform float gain = 1.9;
uniform float grain = 0.10;

float rand(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = 1.0 - exp(-l * gain * 2.0);
	vec2 px = floor(SCREEN_UV / SCREEN_PIXEL_SIZE * 0.5);
	l += (rand(px + floor(TIME * 30.0)) - 0.5) * grain;
	vec2 d = SCREEN_UV - 0.5;
	d.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float v = mix(0.25, 1.0, smoothstep(0.72, 0.38, length(d)));
	vec3 green = vec3(0.32, 1.0, 0.42);
	COLOR = vec4(green * clamp(l, 0.0, 1.0) * v + vec3(0.0, 0.025, 0.005), 1.0);
}
"""


func _ready() -> void:
	layer = -1   # over the 3D view, under the HUD (scope masks, text)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.name = "Goggles"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	_rect.material = mat
	_rect.visible = false
	add_child(_rect)
	_click = AudioStreamPlayer.new()
	_click.stream = load("res://assets/audio/radio_on.wav")
	_click.volume_db = -14.0
	_click.pitch_scale = 1.6
	add_child(_click)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("night_vision") and not get_tree().paused:
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	set_on(not on)


func set_on(value: bool) -> void:
	if value == on:
		return
	on = value
	_rect.visible = on
	if on:
		_env = _find_environment()
		if _env:
			_base_exposure = _env.tonemap_exposure
			_env.tonemap_exposure = _base_exposure * EXPOSURE_GAIN
	elif _env:
		_env.tonemap_exposure = _base_exposure
		_env = null
	if is_inside_tree() and _click.stream:
		_click.play()
	toggled.emit(on)


func _find_environment() -> Environment:
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment:
			return we.environment
	return null


func _exit_tree() -> void:
	if on and _env:
		_env.tonemap_exposure = _base_exposure
