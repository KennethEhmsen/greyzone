class_name Mission
extends Node
## The missions: each is a short sequence of objectives. main.gd checks the
## current objective's condition every frame and calls advance() when it's met.
##   Mission 1, "Tree Line": push up, destroy the truck, clear the village, fall back.
##   Mission 2, "Hold the Line": at dusk, hold the trench against three waves of
##   infantry; the last comes with an IFV that must not reach the trench.

signal objective_changed(text: String)
signal completed

enum Goal { REACH_TREE_LINE, DESTROY_TRUCK, CLEAR_VILLAGE, RETURN_TO_TRENCH, HOLD_1, HOLD_2, HOLD_3 }

const NAMES: Array[String] = ["Mission 1: Tree Line", "Mission 2: Hold the Line"]
const BRIEFINGS: Array[String] = [
	"Push up to the tree line, knock out the supply truck, clear the village and fall back.",
	"Dusk. Enemy infantry is massing in the village. Hold the trench against three waves; the last brings an IFV. Don't let it reach the line.",
]
const TEXT := {
	Goal.REACH_TREE_LINE: "Move up to the tree line",
	Goal.DESTROY_TRUCK: "Destroy the supply truck in the village: FPV drone [F] or launcher [2]",
	Goal.CLEAR_VILLAGE: "Clear the village",
	Goal.RETURN_TO_TRENCH: "Fall back to your trench",
	Goal.HOLD_1: "Hold the trench: wave 1 of 3",
	Goal.HOLD_2: "Hold the trench: wave 2 of 3",
	Goal.HOLD_3: "Hold the trench: wave 3 of 3. Stop the IFV: launcher [2] or FPV drone [F]",
}
const ORDERS: Array = [
	[Goal.REACH_TREE_LINE, Goal.DESTROY_TRUCK, Goal.CLEAR_VILLAGE, Goal.RETURN_TO_TRENCH],
	[Goal.HOLD_1, Goal.HOLD_2, Goal.HOLD_3],
]
## Kept for older callers: Mission 1's objectives.
const ORDER: Array = [Goal.REACH_TREE_LINE, Goal.DESTROY_TRUCK, Goal.CLEAR_VILLAGE, Goal.RETURN_TO_TRENCH]

## Which mission the next game runs (set by the main menu).
static var selected := 0

var id := 0
var index := 0
var done := false


func _init(mission_id := -1) -> void:
	id = selected if mission_id < 0 else mission_id


func order() -> Array:
	return ORDERS[id]


func current() -> Goal:
	return order()[mini(index, order().size() - 1)]


func current_text() -> String:
	return "Mission complete" if done else "%d/%d  %s" % [index + 1, order().size(), TEXT[current()]]


func advance() -> void:
	if done:
		return
	index += 1
	if index >= order().size():
		done = true
		completed.emit()
	else:
		objective_changed.emit(current_text())
