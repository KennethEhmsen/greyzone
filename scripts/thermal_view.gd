class_name ThermalView
extends RefCounted
## White-hot thermal imaging for the drone camera. Warm things (people,
## vehicles, enemy drones) get a glowing overlay material so they burn
## through the grey, cold picture that Hud's thermal filter makes of the rest.

const HOT_GROUPS: Array[String] = ["enemy", "friendly", "civilian", "enemy_vehicle", "friendly_vehicle", "enemy_drone"]

static var on := false
static var _hot: StandardMaterial3D


static func hot_material() -> StandardMaterial3D:
	if _hot == null:
		_hot = StandardMaterial3D.new()
		_hot.albedo_color = Color(0, 0, 0)
		_hot.emission_enabled = true
		_hot.emission = Color(1, 1, 1)
		_hot.emission_energy_multiplier = 8.0
	return _hot


## Turns thermal on or off for everything warm in `tree`. Call again (with
## the same value) to catch things that spawned since.
static func apply(tree: SceneTree, enable: bool) -> int:
	on = enable
	var count := 0
	for group in HOT_GROUPS:
		for node in tree.get_nodes_in_group(group):
			if not node is Node3D or node.get("dead") == true:
				continue
			for g in (node as Node).find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).material_overlay = hot_material() if enable else null
				count += 1
	return count
