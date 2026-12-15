class_name Credits
extends PanelContainer
## The Credits page in the main menu: who made what, and the asset licences.
## Keep this in step with "Credits and asset licences" in the README and
## THIRD_PARTY_NOTICES.txt. "Licences" shows the full notices, then the Godot
## Engine's licence and the licences of the libraries built into it.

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
	["Logo", "Kenneth"],
	["", ""],
	["SOUND", ""],
	["Game Sound Pack", "Soundza"],
	["Music and radio voices", "Generated with Suno"],
	["", ""],
	["", "All places, units and people in this game are fictional."],
	["", "Full licences: press Licences below."],
]

const NOTICES := "res://THIRD_PARTY_NOTICES.txt"
## Optional addons: credited only when the project has them.
const OPTIONAL: Array = [
	["res://addons/destructible_maker", "Destroy Anything", "Blythe Rutherford (CC BY 4.0)"],
]

var _grid_scroll: ScrollContainer
var _licences: TextEdit
var _licences_button: Button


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
	for line: Array in lines():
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
	_grid_scroll = scroll
	_licences = TextEdit.new()
	_licences.name = "Licences"
	_licences.editable = false
	_licences.add_theme_color_override("font_readonly_color", UiTheme.TEXT)
	_licences.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_licences.custom_minimum_size = Vector2(0, 480)
	_licences.visible = false
	_licences.add_theme_font_size_override("font_size", 14)
	outer.add_child(_licences)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	outer.add_child(row)
	_licences_button = Button.new()
	_licences_button.name = "LicencesButton"
	_licences_button.text = "Licences"
	_licences_button.custom_minimum_size = Vector2(200, 44)
	_licences_button.pressed.connect(toggle_licences)
	row.add_child(_licences_button)
	var back := Button.new()
	back.name = "Back"
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 44)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(close)
	row.add_child(back)
	Sounds.hook_button(back)
	Sounds.hook_button(_licences_button)


## The credit lines, with optional addons added when they are installed.
static func lines() -> Array:
	var out := LINES.duplicate()
	var extra: Array = []
	for o: Array in OPTIONAL:
		if DirAccess.dir_exists_absolute(o[0]):
			extra.append([o[1], o[2]])
	if not extra.is_empty():
		var at := out.find(["SOUND", ""]) - 1
		for e: Array in extra:
			out.insert(at, e)
			at += 1
	return out


## Every licence the game ships under: our notices file, then the Godot
## Engine licence and its third-party components.
static func licence_text() -> String:
	var parts: PackedStringArray = []
	if FileAccess.file_exists(NOTICES):
		parts.append(FileAccess.get_file_as_string(NOTICES))
	parts.append("\n\nGODOT ENGINE\n============\n\n" + Engine.get_license_text())
	parts.append("\n\nTHIRD-PARTY COMPONENTS IN THE GODOT ENGINE\n==========================================\n")
	for info: Dictionary in Engine.get_copyright_info():
		parts.append("\n" + str(info["name"]))
		for part: Dictionary in info["parts"]:
			for c: String in part["copyright"]:
				parts.append("  (c) " + c)
			parts.append("  License: " + str(part["license"]))
	parts.append("\n\nLICENCE TEXTS\n=============\n")
	var texts: Dictionary = Engine.get_license_info()
	for name: String in texts:
		parts.append("\n--- " + name + " ---\n" + str(texts[name]))
	return "\n".join(parts)


func toggle_licences() -> void:
	var opening := not _licences.visible
	if opening and _licences.text == "":
		_licences.text = licence_text()
	_licences.visible = opening
	_grid_scroll.visible = not opening
	_licences_button.text = "Credits" if opening else "Licences"
	if opening:
		_licences.scroll_vertical = 0


func open() -> void:
	visible = true
	(find_child("Back", true, false) as Button).grab_focus()


func close() -> void:
	if _licences.visible:
		toggle_licences()
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
