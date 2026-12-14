class_name Avatar
## Your own soldier: body, uniform colour, armband and call sign. Picked on
## the Soldier page (lobby, co-op lobby and Settings), saved in
## user://avatar.cfg, worn by your body in third person and sent to your
## co-op team mates so they see you as you dressed.

const BODIES: Array[Dictionary] = [
	{"id": "cole", "name": "Assault (helmet, plate carrier)"},
	{"id": "blake", "name": "Field shirt (no helmet)"},
]
const UNIFORMS: Array[Dictionary] = [
	{"id": "standard", "name": "Standard issue", "tint": Color(1, 1, 1)},
	{"id": "olive", "name": "Olive", "tint": Color(0.85, 0.95, 0.62)},
	{"id": "desert", "name": "Desert", "tint": Color(1.35, 1.15, 0.8)},
	{"id": "urban", "name": "Urban grey", "tint": Color(0.82, 0.86, 0.92)},
	{"id": "winter", "name": "Winter", "tint": Color(1.8, 1.8, 1.8)},
	{"id": "night", "name": "Night black", "tint": Color(0.42, 0.44, 0.48)},
]
## No white: that's the medics'.
const ARMBANDS: Array[Dictionary] = [
	{"id": "green", "name": "Green", "color": Color(0.2, 0.85, 0.3)},
	{"id": "blue", "name": "Blue", "color": Color(0.2, 0.45, 1.0)},
	{"id": "yellow", "name": "Yellow", "color": Color(1.0, 0.85, 0.15)},
	{"id": "orange", "name": "Orange", "color": Color(1.0, 0.5, 0.1)},
	{"id": "red", "name": "Red", "color": Color(0.9, 0.15, 0.15)},
	{"id": "none", "name": "None", "color": Color(0, 0, 0, 0)},
]

static var path := "user://avatar.cfg"
static var body := "cole"
static var uniform := "standard"
static var armband := "green"
static var callsign := "Soldier"
static var _loaded := false


static func load_saved() -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	apply_dict(cfg.get_value("avatar", "look", {}))


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("avatar", "look", to_dict())
	cfg.save(path)


static func ensure_loaded() -> void:
	if not _loaded:
		load_saved()


## What you look like, as sent to team mates.
static func to_dict() -> Dictionary:
	return {"body": body, "uniform": uniform, "armband": armband, "callsign": callsign}


static func apply_dict(d: Dictionary) -> void:
	body = _valid(BODIES, d.get("body", body), "cole")
	uniform = _valid(UNIFORMS, d.get("uniform", uniform), "standard")
	armband = _valid(ARMBANDS, d.get("armband", armband), "green")
	callsign = clean_callsign(str(d.get("callsign", callsign)))


static func clean_callsign(text: String) -> String:
	var n := text.strip_edges().substr(0, 16)
	return n if n != "" else "Soldier"


static func _valid(list: Array[Dictionary], id: Variant, fallback: String) -> String:
	if typeof(id) != TYPE_STRING:
		return fallback
	for e in list:
		if e["id"] == id:
			return id
	return fallback


static func index_of(list: Array[Dictionary], id: String) -> int:
	for i in list.size():
		if list[i]["id"] == id:
			return i
	return 0


static func names(list: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for e in list:
		out.append(e["name"])
	return out


## A soldier body dressed as `look` (a to_dict() dictionary; yours if empty).
## Add it to the tree after this.
static func make_model(look: Dictionary = {}) -> SoldierModel:
	ensure_loaded()
	var d := look if not look.is_empty() else to_dict()
	var m := SoldierModel.new()
	m.body = _valid(BODIES, d.get("body", "cole"), "cole")
	m.uniform = UNIFORMS[index_of(UNIFORMS, d.get("uniform", "standard"))]["tint"]
	m.armband = ARMBANDS[index_of(ARMBANDS, d.get("armband", "green"))]["color"]
	return m
