class_name Mission
extends Node
## The missions: each is a short sequence of objectives. main.gd checks the
## current objective's condition every frame and calls advance() when it's met.
##   Mission 1, "Tree Line": push up, destroy the truck, clear the village, fall back.
##   Mission 2, "Hold the Line": at dusk, hold the trench against three waves of
##   infantry; the last comes with an IFV that must not reach the trench.
##   Mission 9, "Tower Block": the city. Fight through the private houses,
##   clear Block 14 floor by floor, take the tower's roof, knock out the IFV on
##   the square and clear the town hall.

signal objective_changed(text: String)
signal completed

enum Goal { REACH_TREE_LINE, DESTROY_TRUCK, CLEAR_VILLAGE, RETURN_TO_TRENCH, HOLD_1, HOLD_2, HOLD_3,
		CITY_REACH, CITY_CLEAR_BLOCK, CITY_TAKE_TOWER, CITY_DESTROY_IFV, CITY_CLEAR_SQUARE }

const NAMES: Array[String] = ["Mission 1: Tree Line", "Mission 2: Hold the Line", "Mission 9: Tower Block"]
## The map each mission is played on.
const MAPS: Array[String] = [
	"res://scenes/maps/farmland_village.tscn",
	"res://scenes/maps/farmland_village.tscn",
	"res://scenes/maps/city.tscn",
]
const BRIEFINGS: Array[String] = [
	"Push up to the tree line, knock out the supply truck, clear the village and fall back.",
	"Dusk. Enemy infantry is massing in the village. Hold the trench against three waves; the last brings an IFV. Don't let it reach the line.",
	"The city. Push in past the private houses, clear Block 14 floor by floor, take the tower roof, knock out the IFV on the square and clear the town hall. People are still sheltering in the yards: check your targets.",
]
const TEXT := {
	Goal.REACH_TREE_LINE: "Move up to the tree line",
	Goal.DESTROY_TRUCK: "Destroy the supply truck in the village: FPV drone [F] or launcher [2]",
	Goal.CLEAR_VILLAGE: "Clear the village",
	Goal.RETURN_TO_TRENCH: "Fall back to your trench",
	Goal.HOLD_1: "Hold the trench: wave 1 of 3",
	Goal.HOLD_2: "Hold the trench: wave 2 of 3",
	Goal.HOLD_3: "Hold the trench: wave 3 of 3. Stop the IFV: launcher [2] or FPV drone [F]",
	Goal.CITY_REACH: "Push through the private houses to the first crossroads",
	Goal.CITY_CLEAR_BLOCK: "Clear Block 14, floor by floor, roof included",
	Goal.CITY_TAKE_TOWER: "Take the tower: fight up the stairs to the roof",
	Goal.CITY_DESTROY_IFV: "Knock out the IFV on the square: launcher [2] or FPV drone [F]",
	Goal.CITY_CLEAR_SQUARE: "Clear the square and the town hall",
}
const ORDERS: Array = [
	[Goal.REACH_TREE_LINE, Goal.DESTROY_TRUCK, Goal.CLEAR_VILLAGE, Goal.RETURN_TO_TRENCH],
	[Goal.HOLD_1, Goal.HOLD_2, Goal.HOLD_3],
	[Goal.CITY_REACH, Goal.CITY_CLEAR_BLOCK, Goal.CITY_TAKE_TOWER, Goal.CITY_DESTROY_IFV, Goal.CITY_CLEAR_SQUARE],
]
## Kept for older callers: Mission 1's objectives.
const ORDER: Array = [Goal.REACH_TREE_LINE, Goal.DESTROY_TRUCK, Goal.CLEAR_VILLAGE, Goal.RETURN_TO_TRENCH]

## Which mission the next game runs (set by the main menu): an index into
## Campaign.MISSIONS. Missions 1 and 2 are indices 0 and 1.
static var selected := 0
## The next game is basic training (Campaign.TRAINING), not a campaign mission.
static var training := false
## Story.seen(TRAINING_KEY) once basic training has been finished.
const TRAINING_KEY := "training_done"

## The hand-coded mission this is (0, 1, 2), or -1 for a scripted mission
## (scripts/missions/), whose MissionScript sets its objectives.
var id := 0
## Where it sits in Campaign.MISSIONS.
var campaign_index := 0
var index := 0
var done := false
## This one is basic training.
var is_training := false
## Scripted missions: the objective texts, in order.
var texts: Array[String] = []


## With no argument: the mission picked in the menu. With one: that
## hand-coded mission (tests use Mission.new(1)).
func _init(mission_id := -1) -> void:
	if mission_id >= 0:
		id = mission_id
		campaign_index = maxi(0, _campaign_index_of_builtin(mission_id))
	else:
		campaign_index = clampi(selected, 0, Campaign.count() - 1)
		id = Campaign.builtin(campaign_index)


static func _campaign_index_of_builtin(builtin_id: int) -> int:
	for i in Campaign.count():
		if Campaign.builtin(i) == builtin_id:
			return i
	return -1


func is_scripted() -> bool:
	return id < 0


## The campaign entry (id, name, map, briefing...).
func info() -> Dictionary:
	return Campaign.TRAINING if is_training else Campaign.MISSIONS[campaign_index]


## "Mission 9: Tower Block": numbered by its place in the campaign.
func title() -> String:
	return Campaign.TRAINING["name"] if is_training else Campaign.title(campaign_index)


func briefing() -> String:
	if id >= 0 and id < BRIEFINGS.size():
		return BRIEFINGS[id]
	return info()["briefing"]


func set_objectives(objective_texts: Array[String]) -> void:
	texts = objective_texts


func order() -> Array:
	if is_scripted():
		return range(texts.size())
	return ORDERS[id]


func current() -> Goal:
	return order()[mini(index, order().size() - 1)]


func current_text() -> String:
	if done:
		return "Mission complete"
	if is_scripted():
		return "%d/%d  %s" % [index + 1, texts.size(), texts[mini(index, texts.size() - 1)]]
	return "%d/%d  %s" % [index + 1, order().size(), TEXT[current()]]


## Scripted missions: change the text of the objective shown now (for counts
## like "2/4 marked"). The caller updates the HUD.
func set_current_text(text: String) -> void:
	if is_scripted() and index < texts.size():
		texts[index] = text


func advance() -> void:
	if done:
		return
	index += 1
	if index >= order().size():
		done = true
		completed.emit()
	else:
		objective_changed.emit(current_text())
