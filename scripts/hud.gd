class_name Hud
extends CanvasLayer
## On-screen info: soldier status, drone telemetry, objective, messages,
## damage flash and the noisy FPV video overlay, plus the pause menu and the
## results screen. Runs while the game is paused so its buttons work.

signal resume_pressed
signal restart_pressed
signal menu_pressed
signal continue_pressed   ## "Continue from checkpoint" on the end screen
signal next_pressed       ## "Next mission" on the end screen
signal scoreboard_pressed ## "Scoreboard" on the end screen

const FEED_SHADER := """
shader_type canvas_item;
uniform float noise_amount : hint_range(0.0, 1.0) = 0.1;

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float n = rand(floor(uv * vec2(480.0, 270.0)) + vec2(TIME * 37.0, TIME * 91.0));
	float lines = step(0.5, fract(uv.y * 160.0 + TIME * 3.0)) * 0.06;
	float vignette = smoothstep(0.45, 1.0, length(uv - 0.5) * 1.5);
	float a = noise_amount * 0.9 * n + lines * (0.4 + noise_amount) + vignette * 0.7;
	COLOR = vec4(mix(vec3(n), vec3(0.0), vignette), clamp(a, 0.0, 1.0));
}
"""

## Cold world in dull greys (the sky darkest), warm bodies glowing white.
const THERMAL_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float hot = smoothstep(0.9, 0.99, min(min(c.r, c.g), c.b));
	float blue = clamp(c.b - c.r, 0.0, 1.0);   // sky and haze read as cold
	float cold = clamp(lum * 0.55 + 0.08 - blue * 0.6, 0.02, 0.6);
	float halo = smoothstep(0.75, 0.98, min(min(textureLod(screen_tex, SCREEN_UV, 2.0).r, textureLod(screen_tex, SCREEN_UV, 2.0).g), textureLod(screen_tex, SCREEN_UV, 2.0).b));
	float v = max(mix(cold, 1.0, hot), cold + halo * 0.35);
	COLOR = vec4(vec3(v), 1.0);
}
"""

var _status: Label
var _drone_info: Label
var _message: Label
var _crosshair: Label
var _optics: OpticsOverlay
var combat: CombatHud
var minimap: TacticalMap
var full_map: TacticalMap
var _feed: ColorRect
var _feed_mat: ShaderMaterial
var _thermal: ColorRect
var _damage: ColorRect
var _message_time := 0.0
var _objective: Label
var _pause: Control
var _pause_buttons: VBoxContainer
var _settings: SettingsPanel
var _end: Control
var _end_title: Label
var _end_stats: Label
var _radio: Label
var _end_buttons: VBoxContainer
var _scoreboard: ScoreBoardPanel


var fps_label: Label   ## frame counter, shown when Settings > Show FPS is on


func _ready() -> void:
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_thermal = ColorRect.new()
	_thermal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_thermal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thermal_shader := Shader.new()
	thermal_shader.code = THERMAL_SHADER
	var thermal_mat := ShaderMaterial.new()
	thermal_mat.shader = thermal_shader
	_thermal.material = thermal_mat
	_thermal.visible = false
	add_child(_thermal)

	_feed = ColorRect.new()
	_feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = FEED_SHADER
	_feed_mat = ShaderMaterial.new()
	_feed_mat.shader = shader
	_feed.material = _feed_mat
	_feed.visible = false
	add_child(_feed)

	_damage = ColorRect.new()
	_damage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage.color = Color(0.6, 0.0, 0.0, 0.0)
	add_child(_damage)

	_optics = OpticsOverlay.new()
	add_child(_optics)
	combat = CombatHud.new()
	add_child(combat)
	minimap = TacticalMap.new()
	add_child(minimap)
	_crosshair = _label("+", 28)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_status = _label("", 20)
	_status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_status.offset_left = 24
	_status.offset_right = 600
	_status.offset_top = -140
	_status.offset_bottom = -16
	_status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

	_drone_info = _label("", 20)
	_drone_info.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_drone_info.offset_left = 24
	_drone_info.offset_top = 24
	_drone_info.offset_right = 700
	_drone_info.offset_bottom = 120
	_drone_info.visible = false

	_message = _label("", 26)
	_message.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_message.offset_left = 0
	_message.offset_right = 0
	_message.offset_top = 140
	_message.offset_bottom = 260
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_objective = _label("", 22)
	_objective.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_objective.offset_left = -700
	_objective.offset_right = -24
	_objective.offset_top = 24
	_objective.offset_bottom = 90
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))

	_radio = _label("", 22)
	_radio.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_radio.offset_left = 0
	_radio.offset_right = 0
	_radio.offset_top = -230
	_radio.offset_bottom = -170
	_radio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7))

	full_map = TacticalMap.new()
	full_map.mode = TacticalMap.Mode.FULL
	add_child(full_map)

	fps_label = _label("", 16)
	fps_label.position = Vector2(8, 4)
	fps_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))

	_build_pause_menu()
	_build_end_screen()


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	add_child(l)
	return l


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message.text = ""
	_damage.color.a = move_toward(_damage.color.a, 0.0, delta * 1.2)
	fps_label.visible = GameSettings.show_fps
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func show_message(text: String, seconds := 3.0) -> void:
	_message.text = text
	_message_time = seconds


## Radio subtitle; an empty string hides it.
func show_radio(text: String) -> void:
	_radio.text = ("RADIO  " + text) if text != "" else ""
	# Subtitle size from Settings > Accessibility; an outline keeps it readable on snow and sky.
	var size := GameSettings.SUBTITLE_SIZES[GameSettings.subtitle_size]
	_radio.add_theme_font_size_override("font_size", size)
	_radio.add_theme_constant_override("outline_size", maxi(4, size / 4))
	_radio.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_radio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio.offset_top = -170 - size * 3


func radio_text() -> String:
	return _radio.text


## Shot feedback (called through the "hud" group by weapons and explosions).
func hit_marker(kill := false) -> void:
	combat.hit_marker(kill)


func damage_from(from: Vector3) -> void:
	combat.damage_from(from)


## Compass, minimap and full map, every frame from main.gd.
func set_view(pos: Vector3, yaw: float, objective: Variant, crates: PackedVector3Array, grenade: Variant = null) -> void:
	combat.set_view(pos, yaw, objective, grenade)
	minimap.set_view(pos, yaw, objective, crates)
	full_map.set_view(pos, yaw, objective, crates)


func set_breath(fraction: float) -> void:
	_optics.breath = fraction


func toggle_map() -> void:
	full_map.visible = not full_map.visible
	minimap.visible = not full_map.visible and not _feed.visible


func flash_damage() -> void:
	_damage.color.a = 0.35


func set_drone_mode(on: bool) -> void:
	_feed.visible = on
	_drone_info.visible = on
	_status.visible = not on
	combat.visible = not on
	minimap.visible = not on
	full_map.visible = false
	_crosshair.text = "[  ]" if on else "+"


func update_soldier(health: float, ammo: int, reserve: int, reloading: bool, drones_left: int, weapon_line := "", grenades := 0, bandages := -1, bombers := -1) -> void:
	var ammo_text := "RELOADING" if reloading else "%d / %d" % [ammo, reserve]
	if weapon_line == "":
		weapon_line = "RIFLE  " + ammo_text
	var heal := "" if bandages < 0 else "   BANDAGES %d [%s]" % [bandages, KeyBindings.hint("bandage")]
	_status.text = "HEALTH %d%s\n%s\nGRENADES %d   [%s] throw\nDRONES %d   [%s] launch%s" % [roundi(health), heal, weapon_line,
			grenades, KeyBindings.hint("grenade"), drones_left, KeyBindings.hint("toggle_drone"),
			"" if bombers < 0 else "   BOMBER %d [%s]" % [bombers, KeyBindings.hint("toggle_bomber")]]


func update_drone(throttle: float, battery: float, signal_quality: float, speed: float, altitude: float, controls := "[LMB] detonate   [RMB] thermal   [F] abandon") -> void:
	_feed_mat.set_shader_parameter("noise_amount", 1.0 - signal_quality)
	_drone_info.text = "THR %3d%%   BAT %3ds   LINK %3d%%\nSPD %3d km/h   ALT %3d m\n%s" % [
		roundi(throttle * 100.0), roundi(battery), roundi(signal_quality * 100.0),
		roundi(speed * 3.6), roundi(altitude), controls]


## White-hot thermal picture over the drone feed (ThermalView marks what's warm).
func set_thermal(on: bool) -> void:
	_thermal.visible = on


func is_thermal_on() -> bool:
	return _thermal.visible


func set_objective(text: String) -> void:
	_objective.text = text


# --- pause menu ---------------------------------------------------------------

func _build_pause_menu() -> void:
	_pause = _overlay(Color(0, 0, 0, 0.6))
	_pause.theme = UiTheme.get_theme()
	var column := _pause.get_child(1).get_child(0) as VBoxContainer
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	column.add_child(title)
	_pause_buttons = VBoxContainer.new()
	_pause_buttons.add_theme_constant_override("separation", 10)
	column.add_child(_pause_buttons)
	_menu_button(_pause_buttons, "Resume", func() -> void: resume_pressed.emit())
	_menu_button(_pause_buttons, "Settings", _open_settings)
	_menu_button(_pause_buttons, "Restart mission", func() -> void:
		ConfirmBox.ask(_pause, "Restart the mission? Progress since the start is lost.", "Restart", func() -> void: restart_pressed.emit()))
	_menu_button(_pause_buttons, "Quit to menu", func() -> void:
		ConfirmBox.ask(_pause, "Quit to the main menu? Progress in this mission is lost.", "Quit to menu", func() -> void: menu_pressed.emit()))
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_on_settings_closed)
	column.add_child(_settings)


func _open_settings() -> void:
	_pause_buttons.visible = false
	_settings.visible = true
	_settings.focus_first()


func _on_settings_closed() -> void:
	_pause_buttons.visible = true
	(_pause_buttons.get_child(0) as Button).grab_focus()


func show_pause(on: bool) -> void:
	_pause.visible = on
	_pause_buttons.visible = true
	_settings.visible = false
	if on:
		(_pause_buttons.get_child(0) as Button).grab_focus()


func is_paused_menu_open() -> bool:
	return _pause.visible


# --- results screen -------------------------------------------------------------

func _build_end_screen() -> void:
	_end = _overlay(Color(0, 0, 0, 0.75))
	_end.theme = UiTheme.get_theme()
	var column := _end.get_child(1).get_child(0) as VBoxContainer
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 52)
	column.add_child(_end_title)
	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 22)
	column.add_child(_end_stats)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	_end_buttons = buttons
	_menu_button(buttons, "Continue from checkpoint", func() -> void: continue_pressed.emit())
	_menu_button(buttons, "Next mission", func() -> void: next_pressed.emit())
	_menu_button(buttons, "Play again", func() -> void: restart_pressed.emit())
	_menu_button(buttons, "Scoreboard", func() -> void: scoreboard_pressed.emit())
	_menu_button(buttons, "Main menu", func() -> void: menu_pressed.emit())


## `continues` > 0 shows "Continue from checkpoint (n left)" first; `next`
## names the next mission and shows a button for it (after a win).
func show_end_screen(title: String, stats: String, continues := 0, next := "") -> void:
	_end_title.text = title
	_end_stats.text = stats
	_end.visible = true
	_pause.visible = false
	var cont := _end_buttons.get_child(0) as Button
	cont.visible = continues > 0
	cont.text = "Continue from checkpoint (%d left)" % continues
	var next_button := _end_buttons.get_child(1) as Button
	next_button.visible = next != ""
	next_button.text = "Next: %s" % next
	if continues > 0:
		cont.grab_focus()
	elif next != "":
		next_button.grab_focus()
	else:
		(_end_buttons.get_child(2) as Button).grab_focus()


## The "Next mission" button's text, or "" when it's hidden.
func next_mission_text() -> String:
	var b := _end_buttons.get_child(1) as Button
	return b.text if b.visible else ""


func hide_end_screen() -> void:
	_end.visible = false
	if _scoreboard:
		_scoreboard.visible = false


## The scoreboard over the results screen: mission `index`, with row `mark`
## (the run you just played, -1 if it didn't make the board) marked.
func open_scoreboard(index: int, mark := -1) -> void:
	if _scoreboard == null:
		_scoreboard = ScoreBoardPanel.new()
		add_child(_scoreboard)
		_scoreboard.closed.connect(func() -> void: (_end_buttons.get_child(3) as Button).grab_focus())
	_scoreboard.open(maxi(index, 0), mark)


func is_scoreboard_open() -> bool:
	return _scoreboard != null and _scoreboard.visible


func is_end_screen_open() -> bool:
	return _end.visible


# --- helpers --------------------------------------------------------------------

## Full-screen dimmed layer with a centred column. Children: [dim, center].
func _overlay(dim_color: Color) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = dim_color
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	return root


func _menu_button(parent: Container, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 50)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	parent.add_child(b)
	Sounds.hook_button(b)


## Scope or binoculars view: 0 none, 1 scope, 2 binoculars (Player.Optic),
## 3 sniper scope.
func set_optic(mode: int, zoom := 0.0) -> void:
	_optics.mode = mode as OpticsOverlay.Mode
	_optics.zoom = zoom
	_crosshair.visible = mode == 0
