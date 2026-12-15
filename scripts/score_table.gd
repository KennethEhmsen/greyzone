class_name ScoreTable
extends PanelContainer
## The scoreboard panels, as tables rather than lines of text.
##
## Before a mission (lobby): act_board() lists every mission of an act with its
## best rank, score, time and difficulty, plus the campaign totals.
## After a mission (results screen): results_board() shows this run's points
## line by line, the difficulty multiplier, the total and rank, how it compares
## with your previous best and, in co-op, the team's scores.
##
## Every value label is named, so tests can read them: "Total", "Rank",
## "Best", "Team", "Row<index>" (lobby rows), "CampaignTotal".

const GOLD := Color(1.0, 0.86, 0.45)
const DIM := Color(0.66, 0.68, 0.62)
const GOOD := Color(0.55, 0.85, 0.5)
const BAD := Color(0.9, 0.45, 0.4)
const RANK_COLOURS := {"S": Color(1.0, 0.82, 0.3), "A": Color(0.6, 0.9, 0.55), "B": Color(0.55, 0.75, 1.0), "C": Color(0.85, 0.85, 0.8), "D": Color(0.7, 0.6, 0.55)}

var _body: VBoxContainer


func _init() -> void:
	name = "ScoreTable"
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.045, 0.04, 0.82)
	box.border_color = Color(0.86, 0.72, 0.38, 0.55)
	box.set_border_width_all(1)
	box.set_content_margin_all(18)
	add_theme_stylebox_override("panel", box)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	add_child(_body)


## The results screen's board. `previous` is ScoreBoard.best() from before this
## run was recorded ({} if none). `team` is CoopSync.team_rows() ([] solo).
static func results_board(score: Score, previous: Dictionary, new_best: bool, team: Array = []) -> ScoreTable:
	var t := ScoreTable.new()
	t._heading("SCOREBOARD")

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	t._body.add_child(top)
	var total := t._label(str(score.total()), 44, GOLD, "Total")
	top.add_child(total)
	var rank := t._label("Rank %s  %s" % [score.rank(), score.rank_title()], 30, RANK_COLOURS.get(score.rank(), Color.WHITE), "Rank")
	top.add_child(rank)

	# The breakdown, two label/points pairs per row so it stays short.
	var lines := score.breakdown()
	if lines.is_empty():
		t._body.add_child(t._label("No points this time.", 18, DIM))
	else:
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 4)
		t._body.add_child(grid)
		for i in lines.size():
			if i % 2 == 1:
				grid.add_child(t._spacer(24))
			grid.add_child(t._label(lines[i][0], 18))
			var pts: int = lines[i][1]
			var p := t._label("%+d" % pts, 18, GOOD if pts >= 0 else BAD)
			p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			p.custom_minimum_size.x = 70
			grid.add_child(p)
		if lines.size() % 2 == 1:
			for k in 3:
				grid.add_child(t._spacer(0))
	t._body.add_child(HSeparator.new())
	var sums := t._label("Points %d   x%.2f %s   = %d" % [score.subtotal(), score.multiplier(),
		GameSettings.DIFFICULTY_NAMES[clampi(score.difficulty, 0, GameSettings.DIFFICULTY_NAMES.size() - 1)], score.total()], 18, DIM)
	sums.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t._body.add_child(sums)

	var best_text := ""
	var best_colour := DIM
	if not score.completed:
		best_text = "Mission failed: the score isn't saved."
		if not previous.is_empty():
			best_text += "   Your best: %d (%s)" % [previous["best"], previous["rank"]]
	elif new_best and previous.is_empty():
		best_text = "NEW BEST  (first clear)"
		best_colour = GOLD
	elif new_best:
		best_text = "NEW BEST   %+d on your old best of %d (%s)" % [score.total() - int(previous["best"]), previous["best"], previous["rank"]]
		best_colour = GOLD
	elif not previous.is_empty():
		best_text = "Your best: %d (%s)   %d short" % [previous["best"], previous["rank"], int(previous["best"]) - score.total()]
	var best := t._label(best_text, 20, best_colour, "Best")
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t._body.add_child(best)

	if not team.is_empty():
		t._body.add_child(HSeparator.new())
		var team_total := 0
		for r: Dictionary in team:
			team_total += int(r["total"])
		t._body.add_child(t._label("TEAM  %d" % team_total, 20, GOLD, "Team"))
		var tg := GridContainer.new()
		tg.columns = 3
		tg.add_theme_constant_override("h_separation", 24)
		t._body.add_child(tg)
		for r: Dictionary in team:
			tg.add_child(t._label(r["name"], 18))
			var v := t._label(str(r["total"]), 18)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tg.add_child(v)
			tg.add_child(t._label(r["rank"], 18, RANK_COLOURS.get(r["rank"], Color.WHITE)))
	return t


## The lobby's board for one act: a row per mission, the selected one marked,
## and the campaign totals under it.
static func act_board(act: int, selected: int) -> ScoreTable:
	var t := ScoreTable.new()
	t._heading("SCOREBOARD   Act %d" % act)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 4)
	t._body.add_child(grid)
	for h in ["Mission", "Rank", "Best", "Time", "Difficulty"]:
		grid.add_child(t._label(h, 16, DIM))
	for i in MissionCatalog.count():
		var m := MissionCatalog.mission(i)
		if int(m["act"]) != act:
			continue
		var b := ScoreBoard.best(m["id"])
		var colour := GOLD if i == selected else Color(0.92, 0.91, 0.86)
		grid.add_child(t._label("%02d  %s" % [m["number"], m["name"]], 18, colour, "Row%d" % i))
		if b.is_empty():
			grid.add_child(t._label("-", 18, DIM))
			grid.add_child(t._label("not cleared" if ScoreBoard.is_unlocked(i) else "locked", 18, DIM))
			grid.add_child(t._label("", 18))
			grid.add_child(t._label("", 18))
		else:
			grid.add_child(t._label(b["rank"], 18, RANK_COLOURS.get(b["rank"], Color.WHITE)))
			grid.add_child(t._label(str(b["best"]), 18, colour))
			grid.add_child(t._label("%d:%02d" % [int(b["time"]) / 60, int(b["time"]) % 60], 18))
			grid.add_child(t._label(GameSettings.DIFFICULTY_NAMES[clampi(int(b["difficulty"]), 0, GameSettings.DIFFICULTY_NAMES.size() - 1)], 18))
	t._body.add_child(HSeparator.new())
	var c := campaign_totals()
	t._body.add_child(t._label("Campaign  %d points    %d of %d cleared    %d S rank%s" % [
		c["score"], c["cleared"], c["missions"], c["s_ranks"], "" if c["s_ranks"] == 1 else "s"], 18, GOLD, "CampaignTotal"))
	return t


## {score, cleared, missions, s_ranks} over every mission's best.
static func campaign_totals() -> Dictionary:
	var out := {"score": 0, "cleared": 0, "missions": MissionCatalog.count(), "s_ranks": 0}
	for i in MissionCatalog.count():
		var b := ScoreBoard.best(MissionCatalog.id_of(i))
		if b.is_empty():
			continue
		out["score"] += int(b["best"])
		out["cleared"] += 1
		if b["rank"] == "S":
			out["s_ranks"] += 1
	return out


## The text of a named value label ("" if there's none).
func value(label_name: String) -> String:
	var l := find_child(label_name, true, false) as Label
	return l.text if l else ""


func _heading(text: String) -> void:
	var h := _label(text, 22, Color(0.8, 0.82, 0.72))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(h)


func _label(text: String, font_size: int, colour := Color(0.92, 0.91, 0.86), label_name := "") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	if label_name != "":
		l.name = label_name
	return l


func _spacer(width: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = width
	return c
