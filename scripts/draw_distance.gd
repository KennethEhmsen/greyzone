class_name DrawDistance
extends RefCounted
## Draw distances for the map's own props by Graphics quality: small things
## (crates, rubble, furniture, fence posts) stop being drawn far away, where
## they're a few pixels anyway, which saves a lot of draw calls on the city
## and rail maps. Only static map meshes are touched (things under a "level"
## node), never soldiers, vehicles or anything you carry, never breakable
## walls, and never a mesh that already has its own range (building
## interiors, the forest).

## Longest side in metres -> draw distance per quality (Low, Medium, High,
## Ultra); 0 means always drawn.
const BANDS := [
	[1.5, [50.0, 80.0, 120.0, 180.0]],
	[4.0, [90.0, 140.0, 200.0, 300.0]],
	[10.0, [180.0, 260.0, 380.0, 0.0]],
]
const META := &"gz_draw_band"     ## which band we put a mesh in (-1: left alone)
const SHADOW_META := &"gz_shadow"  ## its own shadow setting, to put back


## Applies the distances for `quality` to every level in the tree. Returns
## how many meshes got a distance.
static func apply(tree: SceneTree, quality: int) -> int:
	var n := 0
	for level in tree.get_nodes_in_group("level"):
		for node in (level as Node).find_children("*", "MeshInstance3D", true, false):
			if _apply_one(node as MeshInstance3D, quality):
				n += 1
	return n


static func _apply_one(mi: MeshInstance3D, quality: int) -> bool:
	var band: int = mi.get_meta(META, -2)
	if band == -2:
		band = _band_for(mi)
		mi.set_meta(META, band)
		mi.set_meta(SHADOW_META, mi.cast_shadow)
	if band < 0:
		return false
	var end: float = BANDS[band][1][clampi(quality, 0, 3)]
	mi.visibility_range_end = end
	mi.visibility_range_end_margin = end * 0.1
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	# On Low the smallest things don't cast shadows either.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (band == 0 and quality == 0) else mi.get_meta(SHADOW_META)
	return end > 0.0


static func _band_for(mi: MeshInstance3D) -> int:
	if mi.mesh == null or mi.visibility_range_end > 0.0 or mi.skeleton != NodePath("") and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
		return -1
	# Pieces of breakable walls are parts of houses: a house mustn't lose
	# its walls in the distance.
	var up: Node = mi.get_parent()
	for i in 4:
		if up == null:
			break
		if up.is_in_group("destructible"):
			return -1
		up = up.get_parent()
	var size := mi.get_aabb().size * mi.global_transform.basis.get_scale()
	var longest := maxf(absf(size.x), maxf(absf(size.y), absf(size.z)))
	for i in BANDS.size():
		if longest < BANDS[i][0]:
			return i
	return -1
