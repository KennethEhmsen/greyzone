class_name LoadingScreen
extends Control
## Shown between the lobby and the game: the mission's name, briefing and a
## tip while the game scene, the map and the mission script load on a
## background thread, so the window never freezes on "not responding".

const SCENE := "res://scenes/loading.tscn"
const GAME_SCENE := "res://scenes/main.tscn"
## Show the screen at least this long so the briefing can be read.
const MIN_SECONDS := 1.2

const TIPS: Array[String] = [
	"Bandage [{bandage}] stops bleeding. Hold it on a downed squad mate to revive him.",
	"Enemy drones can be heard before they're seen. Get under cover or shoot them down.",
	"The launcher [{weapon_launcher}] knocks holes in walls as well as armour.",
	"Binoculars [{binoculars}] reach further than any scope. Spot first, then move.",
	"Lean [{lean_left}]/[{lean_right}] round corners to show the enemy as little as you can.",
	"Prone [{prone}] steadies the sniper rifle; hold [{sprint}] to hold your breath.",
	"The map [{map}] shows your objective and the ground around it.",
	"An FPV drone [{toggle_drone}] is one shot. Fly low and pick the target before you dive.",
	"Craters are cover. Get into one when the mortars start.",
	"Check your targets: civilians are still in the towns and the village.",
	"Grenades [{grenade}] clear rooms. Enemies throw them back at you, so don't stand still.",
	"A suppressed soldier shoots badly. Keep his head down while a mate moves up.",
]

## What the threads are loading, and what has finished. The loaded resources
## stay referenced here so the game scene finds them in the cache.
static var _held: Array[Resource] = []

var mission_index := 0
var _paths: Array[String] = []
var _shown := 0.0
var _bar: ProgressBar
var _done := false


## Opens the loading screen for campaign mission `index`, which then starts it.
static func go(tree: SceneTree, index: int) -> void:
	Mission.selected = index
	Main.training = false
	tree.paused = false
	tree.change_scene_to_file(SCENE)


## Opens the loading screen for Training (main menu > Training).
static func go_training(tree: SceneTree) -> void:
	Mission.selected = 0
	Main.training = true
	tree.paused = false
	tree.change_scene_to_file(SCENE)


## A random tip with the player's own key names filled in.
static func tip(i := -1) -> String:
	var text: String = TIPS[i if i >= 0 else randi() % TIPS.size()]
	for action in KeyBindings.ACTIONS:
		var key := "{%s}" % action[0]
		if key in text:
			text = text.replace(key, KeyBindings.hint(action[0]))
	return text


## The files mission `index` needs: game scene, map, and its script if any.
static func paths_for(index: int) -> Array[String]:
	var out: Array[String] = [GAME_SCENE]
	if Main.training:
		out.append_array([Campaign.FARMLAND, Main.TRAINING_SCRIPT])
		return out
	if index >= 0 and index < Campaign.count():
		var m: Dictionary = Campaign.MISSIONS[index]
		if ResourceLoader.exists(m.get("map", "")):
			out.append(m["map"])
		if m.has("script") and ResourceLoader.exists(m["script"]):
			out.append(m["script"])
	return out


func _ready() -> void:
	GameSettings.ensure_loaded()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mission_index = clampi(Mission.selected, 0, Campaign.count() - 1)
	_held.clear()
	_build()
	_paths = paths_for(mission_index)
	for p in _paths:
		ResourceLoader.load_threaded_request(p, "", true)


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(820, 0)
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)

	var m: Dictionary = Campaign.MISSIONS[mission_index]
	if Main.training:
		m = {"act": 0, "time": "day", "briefing": "The basics, one step at a time: moving, shooting, grenades, the launcher, binoculars, the FPV drone and bandages. Nothing shoots back, and nothing here is scored."}
	var act := Label.new()
	act.text = "TRAINING" if Main.training else "ACT %d  %s" % [m["act"], Campaign.ACTS[m["act"]].to_upper()]
	act.add_theme_color_override("font_color", Color(0.65, 0.68, 0.6))
	column.add_child(act)
	var title := Label.new()
	title.name = "Title"
	title.text = "Training range" if Main.training else Campaign.title(mission_index)
	title.add_theme_font_size_override("font_size", 46)
	column.add_child(title)
	var info := Label.new()
	info.text = String(m.get("time", "day")).capitalize()
	info.add_theme_color_override("font_color", Color(0.65, 0.68, 0.6))
	column.add_child(info)
	var briefing := Label.new()
	briefing.text = m.get("briefing", "")
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	briefing.add_theme_font_size_override("font_size", 20)
	column.add_child(briefing)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	column.add_child(_bar)
	var tip_label := Label.new()
	tip_label.name = "Tip"
	tip_label.text = "Tip: " + tip()
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.add_theme_color_override("font_color", Color(0.8, 0.78, 0.6))
	column.add_child(tip_label)


func _process(delta: float) -> void:
	if _done:
		return
	_shown += delta
	var total := 0.0
	var all_loaded := true
	for p in _paths:
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(p, progress)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				total += 1.0
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				total += float(progress[0]) if not progress.is_empty() else 0.0
				all_loaded = false
			_:
				# Failed or not requested: let the game scene load it the slow way.
				total += 1.0
	_bar.value = total / maxf(_paths.size(), 1)
	if all_loaded and _shown >= MIN_SECONDS:
		_start()


func progress() -> float:
	return _bar.value


func _start() -> void:
	_done = true
	var game: PackedScene = null
	for p in _paths:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(p)
			_held.append(res)
			if p == GAME_SCENE:
				game = res as PackedScene
	if game:
		get_tree().change_scene_to_packed(game)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)
