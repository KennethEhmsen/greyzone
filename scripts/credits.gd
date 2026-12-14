class_name Credits
extends PanelContainer
## The Credits page in the main menu: who made what, and the asset licences.
## Keep this in step with "Credits and asset licences" in the README.

signal closed

const LINES: Array = [
	["GREY ZONE", ""],
	["Design and direction", "Kenneth"],
	["Code, missions and maps", "Built with Claude (Anthropic)"],
	["", ""],
	["ENGINE AND TOOLS", ""],
	["Godot Engine", "Juan Linietsky, Ariel Manzur and contributors (MIT)"],
	["godot-rust (gdext)", "godot-rust contributors (MPL 2.0)"],
	["Terrain3D", "Cory Petkovsek, Roope Palmroos and contributors (MIT)"],
	["", ""],
	["ART", ""],
	["Soldier Cole", "Grigory Petrov"],
	["Blake model and animations", "Manoel da Rocha de Oliveira (Manneko)"],
	["Tanks and armour (Steelfront)", "Bluefrost"],
	["Guns and tank wrecks", "Quaternius (CC0)"],
	["Forest vegetation", "Renard Noir (MIT)"],
	["Ground textures", "ambientCG (CC0)"],
	["PSX characters", "Elbolilloduro"],
	["Explosions and fire (PYROLUX Lite)", "gennai"],
	["Inter typeface", "Rasmus Andersson (SIL Open Font License)"],
	["", ""],
	["SOUND", ""],
	["Game Sound Pack", "Soundza"],
	["Music and radio voices", "Generated with Suno"],
	["", ""],
	["", "All places, units and people in this game are fictional."],
]


func _ready() -> void:
	custom_minimum_size = Vector2(900, 600)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	add_child(outer)
	var title := Label.new()
	title.text = "CREDITS"
	title.add_theme_font_size_override("font_size", 28)
	outer.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for line: Array in LINES:
		var role := Label.new()
		role.text = line[0]
		var heading: bool = line[1] == "" and line[0] != ""
		if heading:
			role.add_theme_font_size_override("font_size", 20)
			role.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
		else:
			role.add_theme_color_override("font_color", Color(0.7, 0.72, 0.66))
		grid.add_child(role)
		var who := Label.new()
		who.text = line[1]
		grid.add_child(who)
	var back := Button.new()
	back.name = "Back"
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(close)
	outer.add_child(back)
	Sounds.hook_button(back)


func open() -> void:
	visible = true
	(find_child("Back", true, false) as Button).grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
