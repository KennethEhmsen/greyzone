class_name ScoreBoard
extends RefCounted
## Best scores per mission, each mission's top runs (the scoreboard) and
## which missions are unlocked, saved in user://scores.cfg. Keyed by the
## mission's id from MissionCatalog, so reordering the campaign keeps the
## scores. Only completed runs go on the board; completing a mission unlocks
## the next one. Failed runs only count as attempts.

const DEFAULT_PATH := "user://scores.cfg"
## How many runs each mission's scoreboard keeps.
const MAX_RUNS := 10

static var path := DEFAULT_PATH   ## tests point this somewhere else
static var unlock_all := false    ## "Unlock all missions" in the lobby
## Where the last recorded run landed on its mission's board (0 = top), or -1
## when it didn't make the board (failed, or below the top MAX_RUNS).
static var last_place := -1
static var _cfg: ConfigFile
static var _loaded_from := ""


static func _file() -> ConfigFile:
	if _cfg == null or _loaded_from != path:
		_cfg = ConfigFile.new()
		_cfg.load(path)   # a missing file is fine: no scores yet
		_loaded_from = path
		unlock_all = _cfg.get_value("options", "unlock_all", false)
	return _cfg


static func _save() -> void:
	_file().save(path)


## Campaign-wide counters (for the "Campaign complete" screen).
const TOTALS := "_totals"


## Kills over every completed mission run.
static func total_kills() -> int:
	return int(_file().get_value(TOTALS, "kills", 0))


## Records a run. Returns true when it's a new best for the mission.
static func record(mission_id: String, score: Score) -> bool:
	last_place = -1
	var cfg := _file()
	cfg.set_value(mission_id, "attempts", int(cfg.get_value(mission_id, "attempts", 0)) + 1)
	if not score.completed:
		_save()
		return false
	var best := best_score(mission_id)
	last_place = _add_run(mission_id, run_entry(score))
	cfg.set_value(mission_id, "completed", true)
	cfg.set_value(mission_id, "plays", int(cfg.get_value(mission_id, "plays", 0)) + 1)
	cfg.set_value(TOTALS, "kills", int(cfg.get_value(TOTALS, "kills", 0)) + score.kills)
	var is_best := score.total() > best
	if is_best:
		cfg.set_value(mission_id, "best", score.total())
		cfg.set_value(mission_id, "rank", score.rank())
		cfg.set_value(mission_id, "time", score.elapsed)
		cfg.set_value(mission_id, "difficulty", score.difficulty)
		cfg.set_value(mission_id, "date", Time.get_date_string_from_system())
	_save()
	return is_best


## One row of the scoreboard for a finished run.
static func run_entry(score: Score) -> Dictionary:
	Avatar.ensure_loaded()
	return {
		"score": score.total(), "rank": score.rank(), "time": score.elapsed,
		"kills": score.kills, "headshots": score.headshots,
		"accuracy": roundi(score.accuracy() * 100.0), "difficulty": score.difficulty,
		"squad": score.squad_total, "date": Time.get_date_string_from_system(),
		"callsign": Avatar.callsign,
	}


## Puts a run on the mission's board, highest score first (a tie goes below
## the older run). Returns its place, or -1 if it fell off the bottom.
static func _add_run(mission_id: String, entry: Dictionary) -> int:
	var runs := top_runs(mission_id)
	var at := runs.size()
	for i in runs.size():
		if int(entry["score"]) > int(runs[i]["score"]):
			at = i
			break
	runs.insert(at, entry)
	if runs.size() > MAX_RUNS:
		runs.resize(MAX_RUNS)
	_file().set_value(mission_id, "runs", runs)
	return at if at < MAX_RUNS else -1


## The mission's scoreboard: up to MAX_RUNS runs, best first. Scores saved
## before the board existed show their best run as the only row.
static func top_runs(mission_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cfg := _file()
	for r: Variant in cfg.get_value(mission_id, "runs", []):
		if r is Dictionary:
			out.append((r as Dictionary).duplicate())
	if out.is_empty() and cfg.has_section_key(mission_id, "best"):
		var b := best(mission_id)
		out.append({"score": b["best"], "rank": b["rank"], "time": b["time"], "difficulty": b["difficulty"], "date": b["date"]})
	return out


## Completed runs of the mission.
static func plays(mission_id: String) -> int:
	return int(_file().get_value(mission_id, "plays", 0))


## Every run of the mission, won or lost.
static func attempts(mission_id: String) -> int:
	return maxi(plays(mission_id), int(_file().get_value(mission_id, "attempts", 0)))


## -1 if the mission has never been completed.
static func best_score(mission_id: String) -> int:
	return int(_file().get_value(mission_id, "best", -1))


## {best, rank, time, difficulty, date}, or {} if never completed.
static func best(mission_id: String) -> Dictionary:
	var cfg := _file()
	if not cfg.has_section_key(mission_id, "best"):
		return {}
	return {
		"best": cfg.get_value(mission_id, "best"), "rank": cfg.get_value(mission_id, "rank", "D"),
		"time": cfg.get_value(mission_id, "time", 0.0), "difficulty": cfg.get_value(mission_id, "difficulty", 1),
		"date": cfg.get_value(mission_id, "date", ""),
	}


static func is_completed(mission_id: String) -> bool:
	return _file().get_value(mission_id, "completed", false)


## The first mission is always open; after that, finish one to open the next.
static func is_unlocked(index: int) -> bool:
	_file()
	if index <= 0 or unlock_all:
		return true
	return is_completed(MissionCatalog.id_of(index - 1))


static func set_unlock_all(on: bool) -> void:
	_file().set_value("options", "unlock_all", on)
	unlock_all = on
	_save()


## Wipes every score (tests, or a future "reset progress" button).
static func clear() -> void:
	_cfg = ConfigFile.new()
	_loaded_from = path
	unlock_all = false
	_save()
