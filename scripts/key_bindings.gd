class_name KeyBindings
extends RefCounted
## Player key rebinding, saved to user://controls.cfg next to settings.cfg.
## Static (not an autoload) so headless -s tests can use it.
##
## Every action has two slots: keyboard/mouse ("kbm") and controller ("pad").
## The defaults live in InputSetup. A slot the player rebinds is stored here
## and replaces that slot's default events in the InputMap; the other slot
## keeps its defaults. Pause (Esc / Start) is fixed so you can always get out.

const KBM := "kbm"
const PAD := "pad"
const DEFAULT_PATH := "user://controls.cfg"

## Path of the saved bindings; tests point it somewhere else.
static var path := DEFAULT_PATH

## [action, label] in the order the Controls page lists them.
const ACTIONS: Array = [
	["move_forward", "Move forward"],
	["move_back", "Move back"],
	["move_left", "Move left"],
	["move_right", "Move right"],
	["look_up", "Look up (controller)"],
	["look_down", "Look down (controller)"],
	["look_left", "Look left (controller)"],
	["look_right", "Look right (controller)"],
	["jump", "Jump / vault"],
	["sprint", "Sprint / hold breath"],
	["crouch", "Crouch"],
	["prone", "Prone"],
	["lean_left", "Lean left"],
	["lean_right", "Lean right"],
	["fire", "Fire"],
	["aim", "Aim / scope / thermal"],
	["reload", "Reload"],
	["switch_weapon", "Switch weapon"],
	["weapon_rifle", "Rifle"],
	["weapon_launcher", "Launcher"],
	["weapon_sniper", "Sniper rifle"],
	["scope_zoom", "Sniper zoom"],
	["grenade", "Throw grenade"],
	["melee", "Melee"],
	["bandage", "Bandage / revive"],
	["binoculars", "Binoculars"],
	["night_vision", "Night vision goggles"],
	["squad_orders", "Squad orders menu"],
	["third_person", "Third-person view"],
	["map", "Map"],
	["toggle_drone", "FPV drone"],
	["toggle_bomber", "Bomber drone"],
]

## Saved overrides: action -> {"kbm": [event dicts], "pad": [event dicts]}.
static var _overrides := {}
static var _loaded := false

const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Left mouse",
	MOUSE_BUTTON_RIGHT: "Right mouse",
	MOUSE_BUTTON_MIDDLE: "Middle mouse",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
	MOUSE_BUTTON_WHEEL_LEFT: "Wheel left",
	MOUSE_BUTTON_WHEEL_RIGHT: "Wheel right",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4",
	MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}

## Xbox names; PlayStation in brackets.
const JOY_NAMES := {
	JOY_BUTTON_A: "A [Cross]",
	JOY_BUTTON_B: "B [Circle]",
	JOY_BUTTON_X: "X [Square]",
	JOY_BUTTON_Y: "Y [Triangle]",
	JOY_BUTTON_BACK: "Back [Share]",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_START: "Start [Options]",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB [L1]",
	JOY_BUTTON_RIGHT_SHOULDER: "RB [R1]",
	JOY_BUTTON_DPAD_UP: "D-pad up",
	JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share / Capture",
	JOY_BUTTON_PADDLE1: "Paddle 1",
	JOY_BUTTON_PADDLE2: "Paddle 2",
	JOY_BUTTON_PADDLE3: "Paddle 3",
	JOY_BUTTON_PADDLE4: "Paddle 4",
	JOY_BUTTON_TOUCHPAD: "Touchpad",
}

## How far a stick or trigger must move while listening to count as a choice.
const AXIS_PICK := 0.6


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_bindings()


static func load_bindings() -> void:
	_overrides.clear()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for action in cfg.get_sections():
		if not is_rebindable(action):
			continue
		var entry := {}
		for slot in [KBM, PAD]:
			if cfg.has_section_key(action, slot):
				var list = cfg.get_value(action, slot)
				if list is Array:
					entry[slot] = list
		if not entry.is_empty():
			_overrides[action] = entry


static func save_bindings() -> void:
	var cfg := ConfigFile.new()
	for action: String in _overrides:
		for slot: String in _overrides[action]:
			cfg.set_value(action, slot, _overrides[action][slot])
	if _overrides.is_empty():
		# Nothing rebound: remove the file so defaults win cleanly.
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	cfg.save(path)


static func is_rebindable(action: String) -> bool:
	for a in ACTIONS:
		if a[0] == action:
			return true
	return false


static func label(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return a[1]
	return action


## Writes defaults plus the saved overrides into the InputMap.
## InputSetup calls this after registering the defaults.
static func apply() -> void:
	ensure_loaded()
	for a in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_set_slot_events(action, KBM, _events_for(action, KBM))
		_set_slot_events(action, PAD, _events_for(action, PAD))


## The events a slot should have: the override if there is one, else the default.
static func _events_for(action: String, slot: String) -> Array[InputEvent]:
	if _overrides.has(action) and _overrides[action].has(slot):
		var out: Array[InputEvent] = []
		for d in _overrides[action][slot]:
			var ev := event_from_dict(d)
			if ev:
				out.append(ev)
		return out
	return default_events(action, slot)


static func default_events(action: String, slot: String) -> Array[InputEvent]:
	var setup := load("res://scripts/input_setup.gd")
	var out: Array[InputEvent] = []
	if slot == KBM:
		for key: Key in setup.KEY_ACTIONS.get(action, []):
			var k := InputEventKey.new()
			k.physical_keycode = key
			out.append(k)
		if setup.MOUSE_ACTIONS.has(action):
			var m := InputEventMouseButton.new()
			m.button_index = setup.MOUSE_ACTIONS[action]
			out.append(m)
	else:
		if setup.JOY_BUTTONS.has(action):
			var b := InputEventJoypadButton.new()
			b.button_index = setup.JOY_BUTTONS[action]
			out.append(b)
		if setup.JOY_AXES.has(action):
			var j := InputEventJoypadMotion.new()
			j.axis = setup.JOY_AXES[action][0]
			j.axis_value = setup.JOY_AXES[action][1]
			out.append(j)
	return out


static func slot_of(ev: InputEvent) -> String:
	if ev is InputEventKey or ev is InputEventMouseButton:
		return KBM
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		return PAD
	return ""


static func _set_slot_events(action: String, slot: String, events: Array[InputEvent]) -> void:
	for ev in InputMap.action_get_events(action):
		if slot_of(ev) == slot:
			InputMap.action_erase_event(action, ev)
	for ev in events:
		InputMap.action_add_event(action, ev)


## Current events of one slot, read from the InputMap.
static func current_events(action: String, slot: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if slot_of(ev) == slot:
				out.append(ev)
	return out


static func is_rebound(action: String, slot: String) -> bool:
	return _overrides.has(action) and _overrides[action].has(slot)


## Binds `ev` to the action's slot, replacing what was there. If another action
## already used that input, it gets this action's old binding instead (a swap),
## so nothing is left doing two jobs. Returns the action it was taken from, or "".
static func rebind(action: String, ev: InputEvent) -> String:
	var slot := slot_of(ev)
	if slot == "" or not is_rebindable(action):
		return ""
	var clean := normalized(ev)
	var old := current_events(action, slot)
	var taken_from := ""
	for a in ACTIONS:
		var other: String = a[0]
		if other == action:
			continue
		var others := current_events(other, slot)
		var kept: Array[InputEvent] = []
		var hit := false
		for o in others:
			if same_input(o, clean):
				hit = true
			else:
				kept.append(o)
		if hit:
			taken_from = other
			if kept.is_empty():
				for o in old:
					if not same_input(o, clean):
						kept.append(o)
			_store(other, slot, kept)
	_store(action, slot, [clean])
	return taken_from


## Clears a slot so the action has no binding there.
static func unbind(action: String, slot: String) -> void:
	_store(action, slot, [])


static func _store(action: String, slot: String, events: Array[InputEvent]) -> void:
	var dicts: Array = []
	for ev in events:
		dicts.append(event_to_dict(ev))
	if not _overrides.has(action):
		_overrides[action] = {}
	_overrides[action][slot] = dicts
	_set_slot_events(action, slot, events)


## Back to the InputSetup defaults for every action.
static func reset_all() -> void:
	_overrides.clear()
	apply()


static func reset_action(action: String) -> void:
	_overrides.erase(action)
	_set_slot_events(action, KBM, default_events(action, KBM))
	_set_slot_events(action, PAD, default_events(action, PAD))


## A fresh event holding only what identifies the input (no pressed state,
## no modifiers, any device), so it matches the way the defaults do.
static func normalized(ev: InputEvent) -> InputEvent:
	return event_from_dict(event_to_dict(ev))


static func same_input(a: InputEvent, b: InputEvent) -> bool:
	return event_to_dict(a) == event_to_dict(b)


static func event_to_dict(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return {"type": "key", "code": int(code)}
	if ev is InputEventMouseButton:
		return {"type": "mouse", "button": int((ev as InputEventMouseButton).button_index)}
	if ev is InputEventJoypadButton:
		return {"type": "joy_button", "button": int((ev as InputEventJoypadButton).button_index)}
	if ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		return {"type": "joy_axis", "axis": int(m.axis), "dir": 1.0 if m.axis_value >= 0.0 else -1.0}
	return {}


static func event_from_dict(d) -> InputEvent:
	if not d is Dictionary:
		return null
	match d.get("type", ""):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(d.get("code", 0)) as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(d.get("button", 1)) as MouseButton
			return m
		"joy_button":
			var b := InputEventJoypadButton.new()
			b.button_index = int(d.get("button", 0)) as JoyButton
			return b
		"joy_axis":
			var j := InputEventJoypadMotion.new()
			j.axis = int(d.get("axis", 0)) as JoyAxis
			j.axis_value = 1.0 if float(d.get("dir", 1.0)) >= 0.0 else -1.0
			return j
	return null


## Turns a raw event from _input into a binding candidate, or null when it's
## not a deliberate press (releases, mouse motion, small stick wobble).
static func capture(ev: InputEvent) -> InputEvent:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode != KEY_NONE or k.keycode != KEY_NONE):
			return normalized(k)
	elif ev is InputEventMouseButton:
		if (ev as InputEventMouseButton).pressed:
			return normalized(ev)
	elif ev is InputEventJoypadButton:
		if (ev as InputEventJoypadButton).pressed:
			return normalized(ev)
	elif ev is InputEventJoypadMotion:
		if absf((ev as InputEventJoypadMotion).axis_value) >= AXIS_PICK:
			return normalized(ev)
	return null


static func event_name(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if DisplayServer.get_name() != "headless" and k.physical_keycode != KEY_NONE:
			var local := DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
			if local != KEY_NONE:
				code = local
		return OS.get_keycode_string(code)
	if ev is InputEventMouseButton:
		var b := (ev as InputEventMouseButton).button_index
		return MOUSE_NAMES.get(b, "Mouse %d" % b)
	if ev is InputEventJoypadButton:
		var j := (ev as InputEventJoypadButton).button_index
		return JOY_NAMES.get(j, "Button %d" % j)
	if ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		var neg := m.axis_value < 0.0
		match m.axis:
			JOY_AXIS_LEFT_X:
				return "Left stick " + ("left" if neg else "right")
			JOY_AXIS_LEFT_Y:
				return "Left stick " + ("up" if neg else "down")
			JOY_AXIS_RIGHT_X:
				return "Right stick " + ("left" if neg else "right")
			JOY_AXIS_RIGHT_Y:
				return "Right stick " + ("up" if neg else "down")
			JOY_AXIS_TRIGGER_LEFT:
				return "LT [L2]"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT [R2]"
		return "Axis %d %s" % [m.axis, "-" if neg else "+"]
	return "?"


## "Ctrl / C" style text for a slot; "-" when nothing is bound.
static func slot_text(action: String, slot: String) -> String:
	var names: Array[String] = []
	for ev in current_events(action, slot):
		names.append(event_name(ev))
	return " / ".join(names) if not names.is_empty() else "-"


## Short key name for HUD hints, e.g. "G" for grenade; the first keyboard or
## mouse binding.
static func hint(action: String) -> String:
	var evs := current_events(action, KBM)
	if evs.is_empty():
		return "unbound"
	var n := event_name(evs[0])
	return n.replace("Left mouse", "LMB").replace("Right mouse", "RMB").replace("Middle mouse", "MMB")
