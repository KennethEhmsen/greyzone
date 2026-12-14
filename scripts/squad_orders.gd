class_name SquadOrders
extends CanvasLayer
## Orders for your squad. Tab (rebindable) opens the menu; a number key (or
## the D-pad and A on a controller) picks an order, Tab or Esc closes it.
##   1 Follow me     back into the wedge behind you
##   2 Hold here     stay where they are and fight from cover
##   3 Move there    go to the point you're looking at and hold it
##   4 Flank left    go round the left of what you're looking at, then attack
##   5 Flank right   the same on the right
##   6 Suppress      fire at the point you're looking at for a few seconds
##   7 Regroup       run back to you
## The medic follows, holds and regroups but doesn't flank or suppress:
## he stays with you to treat the wounded.

enum Pick { FOLLOW, HOLD, MOVE, FLANK_LEFT, FLANK_RIGHT, SUPPRESS, REGROUP }
const NAMES: Array[String] = ["Follow me", "Hold here", "Move there", "Flank left", "Flank right", "Suppress there", "Regroup on me"]
const REPLIES: Array[String] = ["On you.", "Holding.", "Moving!", "Moving left!", "Moving right!", "Suppressing!", "Coming to you!"]

var player: Player
var squad: Array[Friendly] = []
var open := false
var last_pick := -1
var _panel: PanelContainer
var _list: VBoxContainer
var _cursor := 0


func _ready() -> void:
	layer = 5
	_panel = PanelContainer.new()
	_panel.name = "OrdersMenu"
	_panel.theme = UiTheme.get_theme()
	_panel.anchor_left = 0.03
	_panel.anchor_top = 0.32
	_panel.visible = false
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	var title := Label.new()
	title.text = "SQUAD ORDERS"
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	col.add_child(title)
	_list = VBoxContainer.new()
	col.add_child(_list)
	for i in NAMES.size():
		var l := Label.new()
		l.text = "%d  %s" % [i + 1, NAMES[i]]
		_list.add_child(l)
	var hint := Label.new()
	hint.text = "Number key or D-pad + A.  Tab: close"
	hint.add_theme_color_override("font_color", UiTheme.DIM)
	hint.add_theme_font_size_override("font_size", 14)
	col.add_child(hint)


func set_open(on: bool) -> void:
	open = on
	_panel.visible = on
	if player:
		player.orders_open = on
	_cursor = 0
	_highlight()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or player == null or player.is_dead:
		return
	if event.is_action_pressed("squad_orders"):
		set_open(not open)
		get_viewport().set_input_as_handled()
		return
	if not open:
		return
	if event.is_action_pressed("pause"):
		set_open(false)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_7:
			give(k - KEY_1)
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP:
				_cursor = posmod(_cursor - 1, NAMES.size())
				_highlight()
			JOY_BUTTON_DPAD_DOWN:
				_cursor = posmod(_cursor + 1, NAMES.size())
				_highlight()
			JOY_BUTTON_A:
				give(_cursor)
			JOY_BUTTON_B:
				set_open(false)
		get_viewport().set_input_as_handled()


func _highlight() -> void:
	for i in _list.get_child_count():
		(_list.get_child(i) as Label).add_theme_color_override("font_color", UiTheme.GOLD if i == _cursor else UiTheme.TEXT)


func alive() -> Array[Friendly]:
	return squad.filter(func(f: Friendly) -> bool: return is_instance_valid(f) and f.state != Friendly.State.DEAD and f.state != Friendly.State.DOWN)


## Gives order `pick` (Pick) to everyone who can take it.
func give(pick: int) -> void:
	set_open(false)
	last_pick = pick
	if player == null:
		return
	var look := player.look_point()
	var here := player.global_position
	var nav := player.get_world_3d().navigation_map
	var riflemen := alive().filter(func(f: Friendly) -> bool: return not f.is_medic())
	var everyone := alive()
	var first: Friendly = null
	match pick:
		Pick.FOLLOW, Pick.REGROUP:
			for f in everyone:
				f.set_order(Friendly.Order.FOLLOW)
		Pick.HOLD:
			for f in everyone:
				f.set_order(Friendly.Order.HOLD, f.global_position, look)
		Pick.MOVE:
			var i := 0
			var spread := (riflemen.size() - 1) * 1.25
			var m := 0
			for f in everyone:
				var off := Vector3(-spread + 2.5 * i, 0, 0)
				if f.is_medic():
					off = Vector3(-1.5 + 3.0 * m, 0, 3)
					m += 1
				else:
					i += 1
				f.set_order(Friendly.Order.MOVE, look + off, look)
		Pick.FLANK_LEFT, Pick.FLANK_RIGHT:
			var side := -1 if pick == Pick.FLANK_LEFT else 1
			var target := _flank_target(look)
			var spot := Friendly.flank_point(here, target, side, nav)
			var i := 0
			for f in riflemen:
				f.set_order(Friendly.Order.FLANK, spot + Vector3(i * 2.5, 0, i * 1.5), target)
				i += 1
		Pick.SUPPRESS:
			for f in riflemen:
				f.set_order(Friendly.Order.SUPPRESS, f.global_position, look)
	var who: Array = riflemen if pick in [Pick.FLANK_LEFT, Pick.FLANK_RIGHT, Pick.SUPPRESS] else everyone
	if not who.is_empty():
		first = who[0]
		get_tree().call_group("hud", "show_message", "%s: %s" % [first.callsign.to_upper(), REPLIES[pick]], 2.5)


## What a flank goes round: the enemy nearest the point you're looking at
## (if one is within 25 m of it), otherwise the point itself.
func _flank_target(look: Vector3) -> Vector3:
	var best := look
	var best_d := 25.0
	for e in get_tree().get_nodes_in_group("enemy"):
		var d := (e as Node3D).global_position.distance_to(look)
		if d < best_d:
			best_d = d
			best = (e as Node3D).global_position
	return best
