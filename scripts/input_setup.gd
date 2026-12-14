extends Node
## Registers the input actions in code, so the project runs without touching
## Project Settings. These are the defaults: players rebind them in
## Settings > Controls, and KeyBindings layers their choices on top.
##
## Every action also has a gamepad binding (Xbox names; PlayStation in
## brackets): left stick move, right stick look, RT [R2] fire, LT [L2] aim,
## A [Cross] jump, B [Circle] crouch, X [Square] reload, Y [Triangle] FPV
## drone, RB [R1] grenade, LB [L1] switch weapon, L3 sprint, D-pad up binoculars,
## D-pad down prone, D-pad right sniper zoom (8x / 12x / 18x), D-pad left
## bandage, Back [Share] map, Share/Capture (Xbox Series) bomber drone,
## touchpad (PlayStation) night vision, Start pause.
## Menus use the D-pad or left stick and A to press.

const KEY_ACTIONS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"jump": [KEY_SPACE],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"reload": [KEY_R],
	"toggle_drone": [KEY_F],
	"toggle_bomber": [KEY_J],
	"grenade": [KEY_G],
	"weapon_rifle": [KEY_1],
	"weapon_launcher": [KEY_2],
	"weapon_sniper": [KEY_3],
	"switch_weapon": [KEY_X],
	"lean_left": [KEY_Q],
	"lean_right": [KEY_E],
	"pause": [KEY_ESCAPE],
	"binoculars": [KEY_B],
	"prone": [KEY_Z],
	"scope_zoom": [KEY_V],
	"map": [KEY_M],
	"bandage": [KEY_H],
	"melee": [KEY_T],
	"night_vision": [KEY_N],
	"squad_orders": [KEY_TAB],
	"third_person": [KEY_F5],
}

const MOUSE_ACTIONS := {
	"fire": MOUSE_BUTTON_LEFT,
	"aim": MOUSE_BUTTON_RIGHT,
	"scope_zoom": MOUSE_BUTTON_WHEEL_UP,
}


const JOY_BUTTONS := {
	"jump": JOY_BUTTON_A,
	"crouch": JOY_BUTTON_B,
	"reload": JOY_BUTTON_X,
	"toggle_drone": JOY_BUTTON_Y,
	"grenade": JOY_BUTTON_RIGHT_SHOULDER,
	"switch_weapon": JOY_BUTTON_LEFT_SHOULDER,
	"sprint": JOY_BUTTON_LEFT_STICK,
	"pause": JOY_BUTTON_START,
	"binoculars": JOY_BUTTON_DPAD_UP,
	"prone": JOY_BUTTON_DPAD_DOWN,
	"scope_zoom": JOY_BUTTON_DPAD_RIGHT,
	"map": JOY_BUTTON_BACK,
	"toggle_bomber": JOY_BUTTON_MISC1,   # Share / Capture button
	"bandage": JOY_BUTTON_DPAD_LEFT,
	"melee": JOY_BUTTON_RIGHT_STICK,
	"night_vision": JOY_BUTTON_TOUCHPAD,   # PlayStation touchpad; Xbox players rebind it
}

## [axis, direction] pairs. Sticks and triggers.
const JOY_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"aim": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}

const STICK_DEADZONE := 0.2


func _ready() -> void:
	for action: String in KEY_ACTIONS:
		_ensure_action(action)
		for key: Key in KEY_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in MOUSE_ACTIONS:
		_ensure_action(action, not KEY_ACTIONS.has(action))
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_ACTIONS[action]
		InputMap.action_add_event(action, ev)
	for action: String in JOY_BUTTONS:
		_ensure_action(action, false)
		var ev := InputEventJoypadButton.new()
		ev.button_index = JOY_BUTTONS[action]
		InputMap.action_add_event(action, ev)
	for action: String in JOY_AXES:
		_ensure_action(action, false)
		InputMap.action_set_deadzone(action, STICK_DEADZONE)
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXES[action][0]
		ev.axis_value = JOY_AXES[action][1]
		InputMap.action_add_event(action, ev)
	KeyBindings.apply()   # the player's own bindings from Settings > Controls


## Creates the action, or clears it when `reset` is true (the first binding
## pass), so running this twice doesn't stack duplicate events.
func _ensure_action(action: String, reset := true) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	elif reset:
		InputMap.action_erase_events(action)
