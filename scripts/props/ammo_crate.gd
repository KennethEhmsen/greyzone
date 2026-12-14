@tool
class_name AmmoCrate
extends Node3D
## An ammunition crate. Walk up to it and you're restocked: full rifle
## reserve, grenades and rockets, as much as you set out with. It needs no
## button, so it works the same on keyboard and controller. Each crate can
## restock you again after `cooldown` seconds. Solid cover too, and it
## stops bullets like any wooden box.

const REACH := 1.8   ## metres from the crate's centre

## The crate's stock is endless, but you have to wait this long between restocks.
@export var cooldown := 10.0
## Long crate with a lid, or a short stack of two ammo boxes.
@export var stacked := false:
	set(v):
		stacked = v
		_rebuild()

var restocks := 0   ## how often someone took from it (for tests)
var _wait := 0.0


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	PropBuilder.clear(self)
	if stacked:
		_box(Vector3(0, 0.2, 0), Vector3(0.9, 0.4, 0.5), 0.0)
		_box(Vector3(0.05, 0.6, 0.02), Vector3(0.9, 0.4, 0.5), 0.12)
	else:
		_box(Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 0.7), 0.0)
		PropBuilder.box(self, Vector3(0, 0.62, 0), Vector3(1.46, 0.06, 0.76), "planks")   # lid
	var label := Label3D.new()
	label.text = "AMMO"
	label.font_size = 64
	label.pixel_size = 0.004
	label.modulate = Color(0.9, 0.85, 0.55)
	label.outline_size = 0
	label.position = Vector3(0, 0.3, 0.36) if not stacked else Vector3(0, 0.2, 0.26)
	add_child(label)


func _box(pos: Vector3, size: Vector3, yaw: float) -> void:
	var b := PropBuilder.box(self, pos, size, "planks", Vector3(0, yaw, 0))
	for edge in [-1.0, 1.0]:   # dark metal bands
		PropBuilder.box(b, Vector3(edge * size.x * 0.38, 0, 0), Vector3(0.05, size.y + 0.01, size.z + 0.01), "rust", Vector3.ZERO, false)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.is_dead:
		return
	var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
	if d < REACH and restock(player):
		_wait = cooldown


## Tops the player up. Returns false when there was nothing to give.
func restock(player: Player) -> bool:
	var got: PackedStringArray = []
	for w in player.guns():
		if w.reserve_ammo < w.start_reserve:
			w.reserve_ammo = w.start_reserve
			if not got.has("rifle ammo"):
				got.append("rifle ammo")
	if player.grenades < player.start_grenades:
		player.grenades = player.start_grenades
		got.append("grenades")
	if player.bandages < player.start_bandages:
		player.bandages = player.start_bandages
		got.append("bandages")
	var l := player.launcher
	if l and l.rockets < l.start_rockets:
		l.rockets = l.start_rockets
		got.append("rockets")
		if not l.loaded and not l.reloading:
			l.reload()
	if got.is_empty():
		return false
	restocks += 1
	Sounds.play_3d(get_parent() as Node3D, Sounds.RELOAD, global_position + Vector3.UP * 0.6, -2.0, 0.05, 30.0)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_message"):
		hud.call("show_message", "Restocked: " + ", ".join(got), 2.5)
	return true
