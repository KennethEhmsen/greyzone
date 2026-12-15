class_name Lobby
extends Control
## The pre-mission lobby: pick a mission from the campaign list (locked ones
## open as you finish the one before), read its briefing and your best score
## (Scoreboard shows every run on the board),
## pack your kit within the kit-point budget, choose how many squad mates come
## along and the difficulty, then deploy. Missions come from MissionCatalog,
## so new ones show up here without changes.

const SCENE := "res://scenes/lobby.tscn"
const GAME_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
## Option 0 is solo, option i is a squad of i + 1 (2 to 8, medic included).
const SQUAD_CHOICES: Array[String] = ["Solo", "Squad of 2 (rifleman + medic)", "Squad of 3", "Squad of 4", "Squad of 5", "Squad of 6 (two medics)", "Squad of 7", "Squad of 8"]

## The mission to open the lobby on (the results screen's "Next mission");
## -1 picks the furthest open mission you haven't finished.
static var preselect := -1

var selected := 0
var _mission_buttons: Array[Button] = []
var _title: Label
var _info: Label
var _briefing: Label
var _best: Label
var _points: Label
var _counts := {}
var _squad: OptionButton
var _squad_names: Label
var _difficulty: OptionButton
var _unlock_all: CheckBox
var _deploy: Button
var _soldier: PanelContainer
var _soldier_panel: AvatarPanel
var _soldier_button: Button
var _scoreboard: ScoreBoardPanel
var _scoreboard_button: Button


func _ready() -> void:
	GameSettings.ensure_loaded()
	Loadout.ensure_loaded()
	Music.play(get_tree(), Music.THEME)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.11, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)

	var heading := Label.new()
	heading.text = "MISSION LOBBY"
	heading.add_theme_font_size_override("font_size", 40)
	page.add_child(heading)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 32)
	page.add_child(columns)
	_build_missions(columns)
	_build_briefing(columns)
	_build_kit(columns)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(bottom)
	_button(bottom, "Back", back_to_menu)
	_scoreboard_button = _button(bottom, "Scoreboard", open_scoreboard)
	_scoreboard_button.name = "ScoreboardButton"
	_soldier_button = _button(bottom, "Your soldier...", open_soldier)
	_deploy = _button(bottom, "DEPLOY", deploy)
	_deploy.custom_minimum_size = Vector2(260, 56)

	var start := preselect if preselect >= 0 and preselect < MissionCatalog.count() else first_open_mission()
	preselect = -1
	select_mission(start)
	_mission_buttons[selected].grab_focus.call_deferred()


## The scoreboard over the lobby, on the selected mission.
func open_scoreboard() -> void:
	if _scoreboard == null:
		_scoreboard = ScoreBoardPanel.new()
		add_child(_scoreboard)
		_scoreboard.closed.connect(func() -> void: _scoreboard_button.grab_focus())
	_scoreboard.open(selected)


func is_scoreboard_open() -> bool:
	return _scoreboard != null and _scoreboard.visible


## The Soldier page over the lobby: your look and call sign.
func open_soldier() -> void:
	if _soldier == null:
		_soldier = PanelContainer.new()
		_soldier.name = "SoldierPage"
		add_child(_soldier)
		_soldier.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_soldier.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_soldier.grow_vertical = Control.GROW_DIRECTION_BOTH
		var m := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + side, 24)
		_soldier.add_child(m)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		m.add_child(v)
		_soldier_panel = AvatarPanel.new()
		_soldier_panel.custom_minimum_size = Vector2(760, 0)
		v.add_child(_soldier_panel)
		var done := _button(v, "Done", close_soldier)
		done.size_flags_horizontal = Control.SIZE_SHRINK_END
	_soldier.visible = true
	_soldier_panel.focus_first()


func close_soldier() -> void:
	if _soldier:
		_soldier.visible = false
	_soldier_button.grab_focus()


func is_soldier_open() -> bool:
	return _soldier != null and _soldier.visible


# --- columns ------------------------------------------------------------------

func _build_missions(parent: Container) -> void:
	var col := _column(parent, "Missions", 420)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	var act := -1
	for i in MissionCatalog.count():
		var m := MissionCatalog.mission(i)
		if int(m["act"]) != act and MissionCatalog.count() > 4:
			act = int(m["act"])
			var act_label := Label.new()
			act_label.text = "Act %d" % act
			act_label.add_theme_color_override("font_color", Color(0.65, 0.68, 0.6))
			list.add_child(act_label)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(380, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(select_mission.bind(i))
		b.focus_entered.connect(select_mission.bind(i))
		list.add_child(b)
		Sounds.hook_button(b)
		_mission_buttons.append(b)
	_unlock_all = CheckBox.new()
	_unlock_all.text = "Unlock all missions"
	_unlock_all.button_pressed = ScoreBoard.unlock_all
	_unlock_all.toggled.connect(func(on: bool) -> void:
		ScoreBoard.set_unlock_all(on)
		_refresh_missions()
		select_mission(selected))
	col.add_child(_unlock_all)
	_refresh_missions()


func _build_briefing(parent: Container) -> void:
	var col := _column(parent, "Briefing", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	_info = Label.new()
	_info.add_theme_color_override("font_color", Color(0.7, 0.72, 0.65))
	col.add_child(_info)
	_briefing = Label.new()
	_briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_briefing.add_theme_font_size_override("font_size", 19)
	col.add_child(_briefing)
	_best = Label.new()
	_best.add_theme_font_size_override("font_size", 20)
	_best.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	col.add_child(_best)


func _build_kit(parent: Container) -> void:
	var col := _column(parent, "Kit", 400)
	_points = Label.new()
	col.add_child(_points)
	for key: String in Loadout.ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		var name_label := Label.new()
		name_label.text = "%s  (%d pt)" % [Loadout.ITEMS[key]["label"], Loadout.ITEMS[key]["cost"]]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		_small_button(row, "-", change_item.bind(key, -1))
		var count := Label.new()
		count.custom_minimum_size = Vector2(36, 0)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count)
		_counts[key] = count
		_small_button(row, "+", change_item.bind(key, 1))
	_button(col, "Standard kit", func() -> void:
		Loadout.reset()
		Loadout.save()
		_refresh_kit())

	col.add_child(HSeparator.new())
	Main.squad_size = squad_size_for(squad_choice_for(Main.squad_size))
	_squad = _option(col, "Squad", SQUAD_CHOICES, squad_choice_for(Main.squad_size))
	_squad.item_selected.connect(func(i: int) -> void:
		Main.squad_size = squad_size_for(i)
		_refresh_kit())
	_squad_names = Label.new()
	_squad_names.add_theme_color_override("font_color", Color(0.7, 0.72, 0.65))
	_squad_names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_squad_names)

	var names: Array[String] = []
	for i in GameSettings.DIFFICULTY_NAMES.size():
		names.append("%s  (score x%.2f)" % [GameSettings.DIFFICULTY_NAMES[i], Score.DIFFICULTY_MULT[i]])
	_difficulty = _option(col, "Difficulty", names, GameSettings.difficulty)
	_difficulty.item_selected.connect(func(i: int) -> void:
		GameSettings.difficulty = i
		GameSettings.save_settings())
	_refresh_kit()


# --- actions ------------------------------------------------------------------

func select_mission(index: int) -> void:
	selected = clampi(index, 0, MissionCatalog.count() - 1)
	var m := MissionCatalog.mission(selected)
	var built := MissionCatalog.is_available(selected)
	var open := ScoreBoard.is_unlocked(selected) and built
	_title.text = "%02d  %s" % [m["number"], m["name"]]
	_info.text = "Act %d    %s    Par time %d:%02d" % [m["act"], String(m["time"]).capitalize(), int(m["par_time"]) / 60, int(m["par_time"]) % 60]
	if Campaign.demo_locked(selected):
		_briefing.text = "In the full game. The demo is Act 1: The Line.\n\n" + m["briefing"]
	elif not built:
		_briefing.text = "Coming soon: this mission isn't built yet."
	elif not open:
		_briefing.text = "Locked. Complete the mission before it to open this one."
	else:
		_briefing.text = m["briefing"]
	var best := ScoreBoard.best(m["id"])
	if best.is_empty():
		_best.text = "Best score: none yet"
	else:
		_best.text = "Best score: %d   Rank %s   Time %d:%02d   %s" % [best["best"], best["rank"], int(best["time"]) / 60, int(best["time"]) % 60, GameSettings.DIFFICULTY_NAMES[clampi(best["difficulty"], 0, 2)]]
		var runs := ScoreBoard.top_runs(m["id"])
		var tops: Array[String] = []
		for r in runs.slice(0, 3):
			tops.append("%d. %d (%s)" % [tops.size() + 1, int(r["score"]), r["rank"]])
		_best.text += "\nTop runs: %s    Completed %d time(s)" % ["   ".join(tops), ScoreBoard.plays(m["id"])]
	_deploy.disabled = not open
	for i in _mission_buttons.size():
		_mission_buttons[i].button_pressed = i == selected


func change_item(key: String, step: int) -> bool:
	var ok := Loadout.set_count(key, Loadout.get_count(key) + step)
	if ok:
		Loadout.save()
	_refresh_kit()
	return ok


func deploy() -> void:
	if not ScoreBoard.is_unlocked(selected) or not MissionCatalog.is_available(selected):
		return
	Loadout.save()
	# The first time: the prologue before Mission 1, an act's intro before its first mission.
	StoryCards.play(get_tree(), Story.cards_before(selected), StoryCards.After.MISSION, selected, Story.keys_before(selected))


func back_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


# --- refresh ------------------------------------------------------------------

func _refresh_missions() -> void:
	for i in _mission_buttons.size():
		var m := MissionCatalog.mission(i)
		var built := MissionCatalog.is_available(i)
		var open := ScoreBoard.is_unlocked(i) and built
		var best := ScoreBoard.best(m["id"])
		var tail := ""
		if Campaign.demo_locked(i):
			tail = "   [full game]"
		elif not built:
			tail = "   [coming soon]"
		elif not open:
			tail = "   [locked]"
		elif not best.is_empty():
			tail = "   %s  %d" % [best["rank"], best["best"]]
		_mission_buttons[i].text = "%02d  %s%s" % [m["number"], m["name"], tail]
		_mission_buttons[i].toggle_mode = true
		_mission_buttons[i].modulate = Color(1, 1, 1) if open else Color(0.6, 0.6, 0.6)


func _refresh_kit() -> void:
	_points.text = "Kit points left: %d of %d" % [Loadout.points_left(), Loadout.budget()]
	for key: String in Loadout.ORDER:
		var n := Loadout.get_count(key)
		(_counts[key] as Label).text = ("yes" if n > 0 else "no") if key == "sniper" else str(n)
	var mates: Array[String] = []
	for m: Array in Main.SQUAD.slice(0, Main.squad_size):
		mates.append(m[0])
	_squad_names.text = ("With you: " + ", ".join(mates)) if mates else "Going in alone: nobody to revive you."


## Squad size for lobby option `i`: 0 = solo, else i + 1.
static func squad_size_for(i: int) -> int:
	return 0 if i <= 0 else clampi(i + 1, Main.SQUAD_MIN, Main.SQUAD_MAX)


## Lobby option for a squad size (1 rounds up to 2).
static func squad_choice_for(size: int) -> int:
	return 0 if size <= 0 else clampi(size, Main.SQUAD_MIN, Main.SQUAD_MAX) - 1


static func first_open_mission() -> int:
	# The furthest mission you've opened that you haven't finished yet.
	var pick := 0
	for i in MissionCatalog.count():
		if ScoreBoard.is_unlocked(i) and MissionCatalog.is_available(i):
			pick = i
			if not ScoreBoard.is_completed(MissionCatalog.id_of(i)):
				break
	return pick


# --- widgets ------------------------------------------------------------------

func _column(parent: Container, heading: String, width: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size.x = width
	parent.add_child(col)
	var h := Label.new()
	h.text = heading.to_upper()
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", Color(0.8, 0.82, 0.72))
	col.add_child(h)
	return col


func _button(parent: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(180, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	parent.add_child(b)
	Sounds.hook_button(b)
	return b


func _small_button(parent: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(40, 36)
	b.pressed.connect(action)
	parent.add_child(b)
	Sounds.hook_button(b)
	return b


func _option(parent: Container, label: String, names: Array[String], current: int) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 110
	row.add_child(l)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for n in names:
		o.add_item(n)
	o.select(current)
	row.add_child(o)
	Sounds.hook_button(o)
	return o
