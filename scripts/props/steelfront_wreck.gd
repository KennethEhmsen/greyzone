@tool
class_name SteelfrontWreck
extends Node3D
## A burnt-out armoured vehicle from Bluefrost Lowpoly's Steelfront pack
## (assets/steelfront/LICENSE.txt: use in games, no redistribution of the
## files). Solid cover; bullets ring off it like metal.

enum Kind { TANK_HEAVY, TANK_MEDIUM_EAST, TANK_MEDIUM_WEST, TANK_LIGHT, IFV, APC_TRACKED, APC_8X8, APC_6X6 }

const DIR := "res://assets/steelfront/source/"
const FILES := {
	Kind.TANK_HEAVY: "SM_Veh_Tank_Heavy_02_Destroyed",
	Kind.TANK_MEDIUM_EAST: "SM_Veh_Tank_Medium_02_Destroyed",
	Kind.TANK_MEDIUM_WEST: "SM_Veh_Tank_Medium_01_Destroyed",
	Kind.TANK_LIGHT: "SM_Veh_Tank_Light_01_Destroyed",
	Kind.IFV: "SM_Veh_IFV_01_Destroyed",
	Kind.APC_TRACKED: "SM_Veh_APC_Tracked_01_Destroyed",
	Kind.APC_8X8: "SM_Veh_APC_Wheeled_01_Destroyed",
	Kind.APC_6X6: "SM_Veh_APC_Wheeled_02_Destroyed",
}

@export var kind := Kind.TANK_MEDIUM_EAST:
	set(v):
		kind = v
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	var model: Node3D = load(DIR + FILES[kind] + ".gltf").instantiate()
	model.rotation.y = PI   # the pack's vehicles face +Z; ours face -Z
	add_child(model)
	add_child(ArmouredVehicle.hull_body(model))

