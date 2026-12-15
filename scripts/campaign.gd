class_name Campaign
extends RefCounted
## The campaign: all missions in the order they're played. See docs/campaign.md.
##
## Each entry has:
##   id        stable string, the key for scores, unlocks and saves
##   number    1..25, as shown to the player
##   name      title shown in menus and on the results screen
##   act       1..5
##   map       res:// path of the map scene
##   briefing  one or two sentences for the lobby and the start of the mission
##   time      "day", "dusk", "night" or "dawn"
##   weather   "" (use the Settings choice), "overcast", "rain" or "fog"
##   par_time  seconds; finishing faster earns a time bonus
##   enemies   about how many enemies the mission has, for the kill percentage
##   coop      whether it suits online co-op
##   builtin   for the hand-coded missions: their Mission id (0, 1, 2)
##   script    for the rest: the res:// path of their MissionScript
## Missions whose map or script doesn't exist yet are listed but not
## playable (see available()).

const FARMLAND := "res://scenes/maps/farmland_village.tscn"
const CITY := "res://scenes/maps/city.tscn"
const RIVER := "res://scenes/maps/forest_river.tscn"
const JUNCTION := "res://scenes/maps/rail_junction.tscn"
const SCRIPTS := "res://scripts/missions/"
const MAPS := "res://scenes/maps/"

const ACTS: Array[String] = ["", "The Line", "Ironbridge", "The River", "The Junction", "The Greyspine"]

## Basic training: outside the campaign (no number, no score, no unlock).
## Started from the menu's "Basic training" or offered on the first Play.
const TRAINING := {"id": "m00_training", "number": 0, "name": "Basic Training", "act": 0, "map": MAPS + "m00_training_ground.tscn",
	"time": "day", "weather": "overcast", "par_time": 600, "enemies": 0, "coop": false, "script": SCRIPTS + "m00_training.gd",
	"briefing": "The training ground behind the lines. Learn to move, shoot, throw, use the launcher, bandage and fly a drone, one step at a time. Nobody shoots back."}

const MISSIONS: Array[Dictionary] = [
	# Act 1: The Line (farmland village)
	{"id": "m01_tree_line", "number": 1, "name": "Tree Line", "act": 1, "map": FARMLAND, "time": "day", "weather": "",
		"briefing": "Push up to the tree line, knock out the supply truck, clear the village and fall back.",
		"par_time": 600, "enemies": 7, "coop": true, "builtin": 0},
	{"id": "m02_hold_the_line", "number": 2, "name": "Hold the Line", "act": 1, "map": MAPS + "m02_trench_line.tscn", "time": "dusk", "weather": "",
		"briefing": "Dusk. Enemy infantry is massing in the village. Hold the trench against three waves; the last brings an IFV. Don't let it reach the line.",
		"par_time": 420, "enemies": 17, "coop": true, "builtin": 1},
	{"id": "m03_night_eyes", "number": 3, "name": "Night Eyes", "act": 1, "map": MAPS + "m03_steppe.tscn", "time": "night", "weather": "",
		"briefing": "Night recon. Get close and mark four enemy positions with your binoculars or a drone camera, then get back to the trench. Stay quiet: if they see you, they'll come looking.",
		"par_time": 540, "enemies": 11, "coop": true, "script": SCRIPTS + "m03_night_eyes.gd"},
	{"id": "m04_casevac", "number": 4, "name": "Casevac", "act": 1, "map": MAPS + "m04_shelled_street.tscn", "time": "day", "weather": "overcast",
		"briefing": "A patrol from Wolf One is down in the shelled houses. Take two medics to them, hold while they work, and bring everyone home.",
		"par_time": 600, "enemies": 13, "coop": true, "script": SCRIPTS + "m04_casevac.gd"},
	{"id": "m05_counterbattery", "number": 5, "name": "Counterbattery", "act": 1, "map": MAPS + "m05_ridges.tscn", "time": "dawn", "weather": "",
		"briefing": "Three enemy mortar teams on the rise past the village are shelling the trench. Knock them all out before they wreck the line. The longer they stand, the harder they hit.",
		"par_time": 480, "enemies": 13, "coop": true, "script": SCRIPTS + "m05_counterbattery.gd"},
	{"id": "m06_breakout", "number": 6, "name": "Breakout", "act": 1, "map": MAPS + "m06_orchard_road.tscn", "time": "day", "weather": "",
		"briefing": "We're going forward. Stay with our IFV as it drives through the village to the rise, and kill the anti-tank teams before they kill it.",
		"par_time": 600, "enemies": 16, "coop": true, "script": SCRIPTS + "m06_breakout.gd"},
	# Act 2: Ironbridge (city)
	{"id": "m07_outskirts", "number": 7, "name": "Outskirts", "act": 2, "map": MAPS + "m07_city_edge.tscn", "time": "day", "weather": "",
		"briefing": "Into Ironbridge. Three apartment blocks on the edge of town are held. Clear them room by room, then hold the first crossroads.",
		"par_time": 600, "enemies": 14, "coop": true, "script": SCRIPTS + "m07_outskirts.gd"},
	{"id": "m08_rooftops", "number": 8, "name": "Rooftops", "act": 2, "map": MAPS + "m08_boulevard.tscn", "time": "day", "weather": "",
		"briefing": "Get up on a rooftop overlooking the boulevard and cover the squad as they cross.",
		"par_time": 480, "enemies": 14, "coop": true, "script": SCRIPTS + "m08_rooftops.gd"},
	{"id": "m09_tower_block", "number": 9, "name": "Tower Block", "act": 2, "map": CITY, "time": "dusk", "weather": "",
		"briefing": "Block 14 is a five-storey strongpoint. Clear it floor by floor.",
		"par_time": 600, "enemies": 16, "coop": true, "builtin": 2},
	{"id": "m10_supply_run", "number": 10, "name": "Supply Run", "act": 2, "map": CITY, "time": "night", "weather": "",
		"briefing": "A platoon is cut off near the square. Get the supply truck through the streets to them at night. Watch the sky.",
		"par_time": 600, "enemies": 15, "coop": true, "script": SCRIPTS + "m10_supply_run.gd"},
	{"id": "m11_hospital", "number": 11, "name": "Hospital", "act": 2, "map": MAPS + "m11_clinic.tscn", "time": "day", "weather": "rain",
		"briefing": "An enemy squad is in the yard of the clinic west of the square, among the wounded. Clear it without hitting a patient, hold until the ambulance gets through, then cover them out.",
		"par_time": 540, "enemies": 18, "coop": true, "script": SCRIPTS + "m11_hospital.gd"},
	{"id": "m12_the_square", "number": 12, "name": "The Square", "act": 2, "map": MAPS + "m12_square.tscn", "time": "dusk", "weather": "",
		"briefing": "Take the central square and hold it against their counter-attack: infantry, tanks, drones and mortars.",
		"par_time": 720, "enemies": 24, "coop": true, "script": SCRIPTS + "m12_the_square.gd"},
	# Act 3: The River (forest and river)
	{"id": "m13_silent_crossing", "number": 13, "name": "Silent Crossing", "act": 3, "map": RIVER, "time": "night", "weather": "",
		"briefing": "Cross the river at night and get into the woods without raising the alarm.",
		"par_time": 540, "enemies": 12, "coop": true, "script": SCRIPTS + "m13_silent_crossing.gd"},
	{"id": "m14_the_bridge", "number": 14, "name": "The Bridge", "act": 3, "map": MAPS + "m14_river_bridge.tscn", "time": "day", "weather": "",
		"briefing": "Take the road bridge, then blow it when their armour comes.",
		"par_time": 600, "enemies": 16, "coop": true, "script": SCRIPTS + "m14_the_bridge.gd"},
	{"id": "m15_drone_hunters", "number": 15, "name": "Drone Hunters", "act": 3, "map": MAPS + "m15_deep_forest.tscn", "time": "day", "weather": "overcast",
		"briefing": "Three enemy drone teams are hiding in the woods. Follow their signal and destroy them.",
		"par_time": 600, "enemies": 14, "coop": true, "script": SCRIPTS + "m15_drone_hunters.gd"},
	{"id": "m16_forest_road", "number": 16, "name": "Forest Road", "act": 3, "map": MAPS + "m16_forest_road.tscn", "time": "dawn", "weather": "",
		"briefing": "A supply column uses the forest road at first light. Set up the ambush and spring it.",
		"par_time": 480, "enemies": 16, "coop": true, "script": SCRIPTS + "m16_forest_road.gd"},
	# Act 4: The Junction (rail junction)
	{"id": "m17_lost_patrol", "number": 17, "name": "Lost Patrol", "act": 4, "map": JUNCTION, "time": "day", "weather": "fog",
		"briefing": "A patrol went quiet in the rail yard last night. Find all three in the fog and bring them back to our line.",
		"par_time": 600, "enemies": 16, "coop": true, "script": SCRIPTS + "m17_lost_patrol.gd"},
	{"id": "m18_signal_box", "number": 18, "name": "Signal Box", "act": 4, "map": MAPS + "m18_signal_cutting.tscn", "time": "night", "weather": "",
		"briefing": "A jammer in the signal box grounds our drones. Destroy it, then hit the depot.",
		"par_time": 600, "enemies": 16, "coop": true, "script": SCRIPTS + "m18_signal_box.gd"},
	{"id": "m19_grain_elevator", "number": 19, "name": "Grain Elevator", "act": 4, "map": MAPS + "m19_grain_elevator.tscn", "time": "day", "weather": "",
		"briefing": "Clear the grain elevator, climb to the roof and mark their armour, mortars and trucks for our artillery. Then hold the roof.",
		"par_time": 600, "enemies": 18, "coop": true, "script": SCRIPTS + "m19_grain_elevator.gd"},
	{"id": "m20_grey_zone", "number": 20, "name": "Grey Zone", "act": 4, "map": MAPS + "m20_junction_village.tscn", "time": "dusk", "weather": "",
		"briefing": "Take the junction and hold it against everything they have left.",
		"par_time": 900, "enemies": 30, "coop": true, "script": SCRIPTS + "m20_grey_zone.gd"},
	# Act 5: The Greyspine (mountains)
	{"id": "m21_valley_town", "number": 21, "name": "Valley Town", "act": 5, "map": MAPS + "m21_valley_town.tscn", "time": "day", "weather": "",
		"briefing": "A market town on the floor of a mountain valley. Two observation posts on the slopes call their mortars down on it: knock them out, clear the town hall and the hotel, then hold the square.",
		"par_time": 780, "enemies": 30, "coop": true, "script": SCRIPTS + "m21_valley_town.gd"},
	{"id": "m22_the_mine", "number": 22, "name": "The Mine", "act": 5, "map": MAPS + "m22_mine.tscn", "time": "dusk", "weather": "",
		"briefing": "Their ammunition is stored in an old mine. Take the yard, clear both levels of tunnels, set charges in the magazine and get out before they blow.",
		"par_time": 720, "enemies": 33, "coop": true, "script": SCRIPTS + "m22_the_mine.gd"},
	{"id": "m23_eagles_nest", "number": 23, "name": "Eagle's Nest", "act": 5, "map": MAPS + "m23_mountain_base.tscn", "time": "dawn", "weather": "",
		"briefing": "Their radar base sits on a plateau 70 m up the mountain. Fight up the road, destroy the radar mast, clear the headquarters and hold the base.",
		"par_time": 840, "enemies": 38, "coop": true, "script": SCRIPTS + "m23_eagles_nest.gd"},
	{"id": "m24_gorge_bridge", "number": 24, "name": "Gorge Bridge", "act": 5, "map": MAPS + "m24_gorge_bridge.tscn", "time": "day", "weather": "overcast",
		"briefing": "The bridge over the gorge is wired to blow. Cut the three charges before time runs out, take the checkpoint on the far rim and hold it against their tank.",
		"par_time": 600, "enemies": 22, "coop": true, "script": SCRIPTS + "m24_gorge_bridge.gd"},
	{"id": "m25_high_town", "number": 25, "name": "High Town", "act": 5, "map": MAPS + "m25_high_town.tscn", "time": "dusk", "weather": "",
		"briefing": "A town built up the mountainside in five terraces. Fight up it wall by wall, storm the monastery at the top and climb the bell tower.",
		"par_time": 900, "enemies": 45, "coop": true, "script": SCRIPTS + "m25_high_town.gd"},
]


static func count() -> int:
	return MISSIONS.size()


static func get_mission(id: String) -> Dictionary:
	var i := index_of(id)
	return MISSIONS[i] if i >= 0 else {}


static func index_of(id: String) -> int:
	for i in MISSIONS.size():
		if MISSIONS[i]["id"] == id:
			return i
	return -1


## The hand-coded Mission id for campaign mission `index`, or -1 if it's a
## scripted mission.
static func builtin(index: int) -> int:
	return int(MISSIONS[index].get("builtin", -1)) if index >= 0 and index < MISSIONS.size() else -1


## "Mission 3: Night Eyes"
static func title(index: int) -> String:
	var m: Dictionary = MISSIONS[index]
	return "Mission %d: %s" % [m["number"], m["name"]]


## The free demo (the "Windows Demo" export preset, feature tag "demo")
## plays Act 1 only. Tests can set `force_demo`.
const DEMO_MISSIONS := 6
static var force_demo := false


static func is_demo() -> bool:
	return force_demo or OS.has_feature("demo")


## Whether mission `index` is held back for the full game in the demo.
static func demo_locked(index: int) -> bool:
	return is_demo() and index >= DEMO_MISSIONS


## Whether the mission can be played yet: its map and its script exist (and
## in the demo, it's in Act 1).
static func available(index: int) -> bool:
	if index < 0 or index >= MISSIONS.size() or demo_locked(index):
		return false
	var m: Dictionary = MISSIONS[index]
	if not ResourceLoader.exists(m["map"]):
		return false
	if m.has("builtin"):
		return true
	return ResourceLoader.exists(m.get("script", ""))
