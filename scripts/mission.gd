class_name Mission
extends Node
## Mission 1, "Tree Line": a short sequence of objectives. main.gd checks the
## current objective's condition every frame and calls advance() when it's met.

signal objective_changed(text: String)
signal completed

enum Goal { REACH_TREE_LINE, DESTROY_TRUCK, CLEAR_VILLAGE, RETURN_TO_TRENCH }

const TEXT := {
	Goal.REACH_TREE_LINE: "Move up to the tree line",
	Goal.DESTROY_TRUCK: "Destroy the supply truck in the village: FPV drone [F] or launcher [2]",
	Goal.CLEAR_VILLAGE: "Clear the village",
	Goal.RETURN_TO_TRENCH: "Fall back to your trench",
}
const ORDER: Array[Goal] = [Goal.REACH_TREE_LINE, Goal.DESTROY_TRUCK, Goal.CLEAR_VILLAGE, Goal.RETURN_TO_TRENCH]

var index := 0
var done := false


func current() -> Goal:
	return ORDER[mini(index, ORDER.size() - 1)]


func current_text() -> String:
	return "Mission complete" if done else "%d/%d  %s" % [index + 1, ORDER.size(), TEXT[current()]]


func advance() -> void:
	if done:
		return
	index += 1
	if index >= ORDER.size():
		done = true
		completed.emit()
	else:
		objective_changed.emit(current_text())
