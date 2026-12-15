class_name Story
## The story frame (docs/story.md): the prologue before Mission 1, an intro
## card when each act starts, a debrief after every mission and the ending
## after the last mission. Also remembers which of them you have already seen
## (user://story.cfg) so each plays once; Extras in the menu replays them.
##
## Voice lines, when recorded, go in res://assets/audio/story/<key>.wav
## (prologue_1..5, act_1..5, debrief_m01_tree_line.., ending_1..4).

const DEFAULT_PATH := "user://story.cfg"
const VOICE_DIR := "res://assets/audio/story/"
const IMAGE_DIR := "res://assets/story/"

static var path := DEFAULT_PATH

const PROLOGUE: Array[String] = [
	"The Lowmarch. A year ago it grew wheat. Now it grows craters.",
	"Between our trenches and theirs lies a strip of ground nobody holds. We call it the grey zone.",
	"For four months, Wolf Two has held this line. Nobody has moved more than a few hundred metres.",
	"Tonight that changes. Battalion has been ordered forward: first the village, then Ironbridge, then the river.",
	"Wolf Two, this is Anvil. Move up to the tree line. Over.",
]

const ACTS := {
	1: {"title": "Act 1: The Line", "text": "The village at Hollow Farm has changed hands six times. Take it, hold it, and then break out of the grey zone."},
	2: {"title": "Act 2: Ironbridge", "text": "The road from the farmland ends in Ironbridge. The enemy has turned its apartment blocks into fortresses, and there are still people living in the cellars."},
	3: {"title": "Act 3: The River", "text": "Ironbridge is ours. To go further we have to cross the Vell, where the woods on the far bank hide their drone teams and their supply road."},
	4: {"title": "Act 4: The Junction", "text": "Every train that feeds their front passes through Kettle Junction. Take it, and the whole front in the Lowmarch shifts."},
	5: {"title": "Act 5: The Greyspine", "text": "Without the railway they fell back into the Greyspine mountains: one road, a few passes, and every height in their hands. To end it, we have to go up after them."},
}

const DEBRIEFS := {
	"m01_tree_line": "The supply truck is gone and the village is ours, for tonight. Expect them back.",
	"m02_hold_the_line": "Three waves broke on the trench. The IFV is a burnt-out shell in the field, and the line held.",
	"m03_night_eyes": "Four positions marked. Battalion now knows where they are thin, and where the breakout will go.",
	"m04_casevac": "Wolf One's patrol made it back alive. The medics say two of them will walk again.",
	"m05_counterbattery": "The mortars on the rise are silent. For the first time in months, the trench can stand up.",
	"m06_breakout": "The IFV is through the village and over the rise. We're out of the grey zone. Next stop is Ironbridge.",
	"m07_outskirts": "The first blocks of Ironbridge are clear and the crossroads is held. It took all day to go three hundred metres.",
	"m08_rooftops": "The squad crossed the boulevard without a loss. Their snipers have learned to stay off the roofs.",
	"m09_tower_block": "Block 14 has fallen, floor by floor. From its roof you can see the square.",
	"m10_supply_run": "Wolf One has ammunition, water and medicine. They'll hold until morning.",
	"m11_hospital": "The ambulance got through and every patient is out. The clinic will open again someday.",
	"m12_the_square": "Their counter-attack broke in the square. Ironbridge is ours.",
	"m13_silent_crossing": "Wolf Two is across the Vell and nobody knows it yet. The woods are quiet.",
	"m14_the_bridge": "The bridge is in the river, and so is their armour. They can't bring tanks across now.",
	"m15_drone_hunters": "Three drone teams fewer. The sky over the river is ours for a while.",
	"m16_forest_road": "The column is burning on the forest road. Whatever was going to Kettle Junction isn't getting there.",
	"m17_lost_patrol": "All three men are home. One of them had been counting the trains.",
	"m18_signal_box": "The jammer is scrap and the depot is burning. Our drones are flying again.",
	"m19_grain_elevator": "The artillery did the rest. From the elevator roof you can see the whole junction, and it is nearly empty.",
	"m20_grey_zone": "Kettle Junction is ours. The railway is cut.",
	"m21_valley_town": "Their mortars are blind and the valley town is ours. The road climbs from here.",
	"m22_the_mine": "The mine is a hole in a mountain full of rubble. Their guns in the valley are rationing shells.",
	"m23_eagles_nest": "The radar on Eagle's Nest is scrap. For the first time, our drones own the mountain sky.",
	"m24_gorge_bridge": "The bridge still stands, and our tanks are crossing it.",
	"m25_high_town": "Wolf Two stands on the bell tower of High Town. Below it, the last valley before the border is quiet.",
}

const ENDING: Array[String] = [
	"The trains stopped and the mountain passes fell. Within a month, the whole enemy front had pulled back to the border.",
	"Hollow Farm, Ironbridge, the river and the Greyspine are behind our line now. People are coming back to the cellars, and then to the houses.",
	"Out east, past the junction, there is a new strip of shelled ground that nobody holds. The grey zone didn't end. It moved.",
	"Wolf Two, this is Anvil. You're relieved. Come home. Anvil out.",
]


# --- cards ----------------------------------------------------------------------
# A card is {key, text, title, image, act (front map, 0 = none), voice}.

static func _card(key: String, text: String, title := "", act := 0) -> Dictionary:
	var image := IMAGE_DIR + key + ".jpg"
	var voice := VOICE_DIR + key + ".wav"
	return {
		"key": key, "text": text, "title": title, "act": act,
		"image": image if ResourceLoader.exists(image) else "",
		"voice": voice if ResourceLoader.exists(voice) else "",
	}


static func prologue_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in PROLOGUE.size():
		out.append(_card("prologue_%d" % (i + 1), PROLOGUE[i], "Prologue" if i == 0 else ""))
	return out


static func act_card(act: int) -> Dictionary:
	return _card("act_%d" % act, ACTS[act]["text"], ACTS[act]["title"], act)


## The ending: four cards, the front map with the line moved east (act 6).
static func ending_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in ENDING.size():
		var c := _card("ending_%d" % (i + 1), ENDING[i], "Epilogue" if i == 0 else "")
		out.append(c)
	out.insert(3, _card("ending_map", "", "The new front", 6))
	return out


## The debrief line for a mission id ("" if none).
static func debrief(mission_id: String) -> String:
	return DEBRIEFS.get(mission_id, "")


## Cards to show before campaign mission `index` the first time: the prologue
## before Mission 1, and the act's intro before the first mission of an act.
static func cards_before(index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if index < 0 or index >= Campaign.count():
		return out
	if index == 0 and not seen("prologue"):
		out.append_array(prologue_cards())
	var act := int(Campaign.MISSIONS[index]["act"])
	if is_act_start(index) and ACTS.has(act) and not seen("act_%d" % act):
		out.append(act_card(act))
	return out


## The keys cards_before() would mark as seen.
static func keys_before(index: int) -> PackedStringArray:
	var keys: PackedStringArray = []
	if index == 0:
		keys.append("prologue")
	if index >= 0 and index < Campaign.count() and is_act_start(index):
		keys.append("act_%d" % int(Campaign.MISSIONS[index]["act"]))
	return keys


static func is_act_start(index: int) -> bool:
	return index == 0 or int(Campaign.MISSIONS[index]["act"]) != int(Campaign.MISSIONS[index - 1]["act"])


## True for the last campaign mission (its win leads to the ending).
static func is_final(index: int) -> bool:
	return index == Campaign.count() - 1


# --- seen flags -----------------------------------------------------------------

static func _cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(path)
	return cfg


static func seen(key: String) -> bool:
	return bool(_cfg().get_value("seen", key, false))


static func mark_seen(key: String) -> void:
	var cfg := _cfg()
	cfg.set_value("seen", key, true)
	cfg.save(path)


static func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- campaign totals ------------------------------------------------------------

## {completed, missions, score, time, kills, s_ranks} over the whole campaign.
static func totals() -> Dictionary:
	var t := {"completed": 0, "missions": Campaign.count(), "score": 0, "time": 0.0, "kills": ScoreBoard.total_kills(), "s_ranks": 0}
	for i in Campaign.count():
		var b := ScoreBoard.best(Campaign.MISSIONS[i]["id"])
		if b.is_empty():
			continue
		t["completed"] += 1
		t["score"] += int(b["best"])
		t["time"] += float(b["time"])
		if String(b["rank"]) == "S":
			t["s_ranks"] += 1
	return t
