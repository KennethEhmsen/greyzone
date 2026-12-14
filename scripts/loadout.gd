class_name Loadout
extends RefCounted
## What you take into the mission, picked in the lobby. Every item has a
## weight in kit points and the total can't go over BUDGET, so more drones
## means fewer grenades. The defaults are the kit the game always gave you.
## Saved in user://loadout.cfg; main.gd applies it when the mission starts.

const DEFAULT_PATH := "user://loadout.cfg"
const ORDER: Array[String] = ["sniper", "grenades", "rockets", "fpv_drones", "bomber_drones", "bandages"]
const ITEMS := {
	"sniper": {"label": "Sniper rifle", "cost": 3, "min": 0, "max": 1, "default": 1},
	"grenades": {"label": "Hand grenades", "cost": 1, "min": 0, "max": 8, "default": 4},
	"rockets": {"label": "Launcher rockets", "cost": 2, "min": 0, "max": 6, "default": 3},
	"fpv_drones": {"label": "FPV strike drones", "cost": 2, "min": 0, "max": 6, "default": 3},
	"bomber_drones": {"label": "Bomb-drop drones", "cost": 3, "min": 0, "max": 2, "default": 1},
	"bandages": {"label": "Bandages", "cost": 1, "min": 1, "max": 6, "default": 3},
}

static var path := DEFAULT_PATH
static var values := {}
static var _loaded := false


## The default kit costs exactly the budget: 3 + 4 + 6 + 6 + 3 + 3.
static func budget() -> int:
	var sum := 0
	for key: String in ORDER:
		sum += ITEMS[key]["cost"] * ITEMS[key]["default"]
	return sum


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	reset()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	var saved := {}
	for key: String in ORDER:
		saved[key] = clampi(int(cfg.get_value("kit", key, values[key])), ITEMS[key]["min"], ITEMS[key]["max"])
	if _cost_of(saved) <= budget():
		values = saved


static func reset() -> void:
	values = {}
	for key: String in ORDER:
		values[key] = ITEMS[key]["default"]


static func get_count(key: String) -> int:
	ensure_loaded()
	return values[key]


static func cost() -> int:
	ensure_loaded()
	return _cost_of(values)


static func points_left() -> int:
	return budget() - cost()


## Sets an item if it's in range and the kit stays within budget.
static func set_count(key: String, count: int) -> bool:
	ensure_loaded()
	var item: Dictionary = ITEMS[key]
	if count < item["min"] or count > item["max"]:
		return false
	var next := values.duplicate()
	next[key] = count
	if _cost_of(next) > budget():
		return false
	values = next
	return true


static func save() -> void:
	var cfg := ConfigFile.new()
	for key: String in ORDER:
		cfg.set_value("kit", key, values[key])
	cfg.save(path)


## Gives the soldier and the mission the kit.
static func apply(main: Main) -> void:
	ensure_loaded()
	var p := main.player
	p.grenades = get_count("grenades")
	p.start_grenades = p.grenades
	p.bandages = get_count("bandages")
	p.start_bandages = p.bandages
	p.launcher.rockets = get_count("rockets")
	p.launcher.start_rockets = p.launcher.rockets
	p.launcher.loaded = p.launcher.rockets > 0
	p.has_sniper = get_count("sniper") > 0
	main.drones_left = get_count("fpv_drones")
	main.bombers_left = get_count("bomber_drones")


static func _cost_of(kit: Dictionary) -> int:
	var sum := 0
	for key: String in ORDER:
		sum += ITEMS[key]["cost"] * int(kit.get(key, 0))
	return sum
