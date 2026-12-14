class_name MissionCatalog
extends RefCounted
## The list of missions the lobby shows, in campaign order. It reads
## Campaign.MISSIONS from res://scripts/campaign.gd when that file exists, so
## new missions plug in by adding an entry there; otherwise it falls back to
## the two built-in missions. Mission.selected is an index into this list.
##
## Each entry is a Dictionary with at least: "id" (stable string, the key for
## saved scores and unlocks), "number", "name", "briefing", "time", "par_time"
## (seconds), "enemies" (expected kills), "coop" (bool), "act".

const CAMPAIGN_PATH := "res://scripts/campaign.gd"
const DEFAULTS := {
	"id": "", "number": 0, "name": "", "act": 1, "map": "", "briefing": "",
	"time": "day", "par_time": 600.0, "enemies": 0, "coop": true,
}

static var _cache: Array = []
static var _campaign: Script = null


static func missions() -> Array:
	if _cache.is_empty():
		var source: Array = []
		if ResourceLoader.exists(CAMPAIGN_PATH):
			var script := load(CAMPAIGN_PATH) as Script
			if script:
				_campaign = script
				source = script.get_script_constant_map().get("MISSIONS", [])
		if source.is_empty():
			source = _built_in()
		for i in source.size():
			var m: Dictionary = DEFAULTS.duplicate()
			m.merge(source[i], true)
			if m["number"] == 0:
				m["number"] = i + 1
			if m["id"] == "":
				m["id"] = "m%02d" % (i + 1)
			_cache.append(m)
	return _cache


static func count() -> int:
	return missions().size()


static func mission(index: int) -> Dictionary:
	var all := missions()
	return all[clampi(index, 0, all.size() - 1)]


static func id_of(index: int) -> String:
	return mission(index)["id"]


static func index_of(id: String) -> int:
	var all := missions()
	for i in all.size():
		if all[i]["id"] == id:
			return i
	return -1


## Whether the mission is built and playable. Campaign.available(i) decides
## when campaign.gd has it; listed-but-unbuilt missions show as coming soon.
static func is_available(index: int) -> bool:
	missions()
	if _campaign == null or index < 0 or index >= count():
		return index >= 0 and index < count()
	for m: Dictionary in _campaign.get_script_method_list():
		if m["name"] == "available":
			return bool(_campaign.call("available", index))
	return true


## Forget the cached list (tests, or after campaign.gd changes).
static func reload() -> void:
	_cache.clear()
	_campaign = null


static func _built_in() -> Array:
	return [
		{"id": "m01_tree_line", "number": 1, "name": Mission.NAMES[0], "briefing": Mission.BRIEFINGS[0],
			"time": "day", "par_time": 600.0, "enemies": 7, "coop": true, "act": 1},
		{"id": "m02_hold_the_line", "number": 2, "name": Mission.NAMES[1], "briefing": Mission.BRIEFINGS[1],
			"time": "dusk", "par_time": 420.0, "enemies": 17, "coop": true, "act": 1},
	]
