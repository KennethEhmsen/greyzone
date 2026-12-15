class_name ScoreBoardPanel
extends Control
## The scoreboard: campaign totals, every mission's best score and, for the
## mission you pick, its top runs (ScoreBoard.top_runs) with rank, time,
## kills, accuracy, difficulty and date. Opens over the main menu, the lobby
## (before a mission) and the results screen (after one, with the run you
## just played marked). Full screen: a dim layer with the board centred.

signal closed

const HEADERS: Array[String] = ["#", "Score", "Rank", "Time", "Kills", "Acc.", "Difficulty", "Date", "Soldier"]
const MARK := Color(1.0, 0.86, 0.45)

var selected := 0
var _mark_mission := -1   # the mission whose board has a run marked
var _mark_place := -1     # its row (0 = top)
var _mission_buttons: Array[Button] = []
var _totals: Label
var _title: Label
var _summary: Label
var _grid: GridContainer
var _empty: Label
var _back: Button


func _ready() -> void:
	name = "Scoreboard"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS   # usable over the paused results screen
	theme = UiTheme.get_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1240, 680)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)

	var heading := Label.new()
	heading.text = "SCOREBOARD"
	heading.add_theme_font_size_override("font_size", 34)
	page.add_child(heading)
	_totals = Label.new()
	_totals.name = "Totals"
	_totals.add_theme_color_override("font_color", UiTheme.DIM)
	page.add_child(_totals)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 28)
	page.add_child(columns)
	_build_list(columns)
	_build_board(columns)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(bottom)
	_back = Button.new()
	_back.name = "Back"
	_back.text = "Back"
	_back.custom_minimum_size = Vector2(200, 50)
	_back.pressed.connect(close)
	bottom.add_child(_back)
	Sounds.hook_button(_back)
	visible = false


func _build_list(parent: Container) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var act := -1
	for i in MissionCatalog.count():
		var m := MissionCatalog.mission(i)
		if int(m["act"]) != act and MissionCatalog.count() > 4:
			act = int(m["act"])
			var act_label := Label.new()
			act_label.text = "Act %d" % act
			act_label.add_theme_color_override("font_color", UiTheme.DIM)
			list.add_child(act_label)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(370, 38)
		b.add_theme_font_size_override("font_size", 16)
		b.toggle_mode = true
		b.pressed.connect(select_mission.bind(i))
		b.focus_entered.connect(select_mission.bind(i))
		list.add_child(b)
		Sounds.hook_button(b)
		_mission_buttons.append(b)


func _build_board(parent: Container) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	parent.add_child(col)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	_summary = Label.new()
	_summary.add_theme_color_override("font_color", UiTheme.DIM)
	col.add_child(_summary)
	col.add_child(HSeparator.new())
	_grid = GridContainer.new()
	_grid.name = "Board"
	_grid.columns = HEADERS.size()
	_grid.add_theme_constant_override("h_separation", 22)
	_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(_grid)
	_empty = Label.new()
	_empty.text = "No completed runs yet. Finish this mission to get on the board."
	_empty.add_theme_color_override("font_color", UiTheme.DIM)
	col.add_child(_empty)


## Shows the board on mission `index` (-1: the one you last looked at), with
## row `mark` of that mission's board marked as your latest run (-1: none).
func open(index := -1, mark := -1) -> void:
	_mark_mission = index if mark >= 0 else -1
	_mark_place = mark
	_refresh_list()
	_totals.text = totals_text()
	visible = true
	select_mission(index if index >= 0 else selected)
	_mission_buttons[selected].grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func select_mission(index: int) -> void:
	selected = clampi(index, 0, MissionCatalog.count() - 1)
	var m := MissionCatalog.mission(selected)
	var id := MissionCatalog.id_of(selected)
	_title.text = "%02d  %s" % [m["number"], m["name"]]
	var runs := ScoreBoard.top_runs(id)
	var par := int(m["par_time"])
	_summary.text = "Par time %d:%02d    Completed %d of %d attempts" % [par / 60, par % 60, ScoreBoard.plays(id), ScoreBoard.attempts(id)]
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_empty.visible = runs.is_empty()
	if not runs.is_empty():
		for h in HEADERS:
			_cell(h, UiTheme.GOLD.darkened(0.1), 17)
		var rows := board_rows(selected)
		for r in rows.size():
			var marked := selected == _mark_mission and r == _mark_place
			for c in rows[r].size():
				var text: String = rows[r][c]
				if marked and c == 0:
					text = "> " + text
				_cell(text, MARK if marked else UiTheme.TEXT, 18)
	for i in _mission_buttons.size():
		_mission_buttons[i].button_pressed = i == selected


## The board of mission `index` as text, one row per run: the columns of HEADERS.
func board_rows(index: int) -> Array[Array]:
	var rows: Array[Array] = []
	var runs := ScoreBoard.top_runs(MissionCatalog.id_of(index))
	for i in runs.size():
		var r := runs[i]
		var t := int(r.get("time", 0.0))
		rows.append([
			str(i + 1), str(int(r.get("score", 0))), String(r.get("rank", "D")),
			"%d:%02d" % [t / 60, t % 60],
			str(int(r["kills"])) if r.has("kills") else "-",
			("%d%%" % int(r["accuracy"])) if r.has("accuracy") else "-",
			GameSettings.DIFFICULTY_NAMES[clampi(int(r.get("difficulty", 1)), 0, GameSettings.DIFFICULTY_NAMES.size() - 1)],
			String(r.get("date", "")), String(r.get("callsign", "")),
		])
	return rows


## The line over the board: missions done, the sum of the best scores, S ranks, kills.
static func totals_text() -> String:
	var t := Story.totals()
	var secs := int(t["time"])
	return "Campaign: %d of %d missions completed    Total best score %d    S ranks %d    Kills %d    Time %d:%02d:%02d" % [
		t["completed"], t["missions"], t["score"], t["s_ranks"], t["kills"], secs / 3600, (secs / 60) % 60, secs % 60]


func _refresh_list() -> void:
	for i in _mission_buttons.size():
		var m := MissionCatalog.mission(i)
		var best := ScoreBoard.best(m["id"])
		var tail := ""
		if not best.is_empty():
			tail = "   %s  %d" % [best["rank"], best["best"]]
		_mission_buttons[i].text = "%02d  %s%s" % [m["number"], m["name"], tail]
		_mission_buttons[i].modulate = Color(1, 1, 1) if not best.is_empty() else Color(0.65, 0.65, 0.65)


func _cell(text: String, color: Color, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_grid.add_child(l)
