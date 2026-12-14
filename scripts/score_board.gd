class_name ScoreBoard
extends RefCounted
## Best scores per mission and which missions are unlocked, saved in
## user://scores.cfg. Keyed by the mission's id from MissionCatalog, so
## reordering the campaign keeps the scores. Only completed runs are recorded;
## completing a mission unlocks the next one.

const DEFAULT_PATH := "user://scores.cfg"

static var path := DEFAULT_PATH   ## tests point this somewhere else
static var unlock_all := false    ## "Unlock all missions" in the lobby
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
	if not score.completed:
		return false
	var cfg := _file()
	var best := best_score(mission_id)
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
