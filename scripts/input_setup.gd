class_name InputSetup
extends RefCounted
## Registers all input actions in code (keyboard + gamepad) so the input map in
## project.godot never has to be edited by hand.
##
## Every player gets prefixed actions: p1_move_left, p2_jump, ...
##   Player 1: WASD + Space / E / F / Q(whistle)   or gamepad #0 (stick, A / X / B / Y)
##   Player 2: Arrows + , / . / /                  or gamepad #1

const DEADZONE := 0.25


static func register() -> void:
	_register_player(1, 0, {
		"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S,
		"jump": KEY_SPACE, "interact": KEY_E, "throw": KEY_Y, "fire": KEY_T, "sprint": KEY_SHIFT,
		"chat": [KEY_1, KEY_2, KEY_3, KEY_4],
		# friendly letter aliases for mouse + keyboard players:  F forward, B back, R run, G grab together
		"rope": KEY_C, "alt_up": KEY_F, "alt_down": KEY_B, "alt_sprint": KEY_R, "alt_interact": KEY_G,
	})
	_register_player(2, 1, {
		"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
		"jump": KEY_COMMA, "interact": KEY_PERIOD, "rope": KEY_APOSTROPHE, "throw": KEY_SLASH, "fire": KEY_SEMICOLON, "sprint": KEY_M,
		"chat": [KEY_7, KEY_8, KEY_9, KEY_0],
	})
	# Whistle commands the robot helper (player 1 only).
	_set_action("ui_mute", [_key(KEY_N)])
	_set_action("ui_map", [_key(KEY_H)])
	_set_action("p1_whistle", [_key(KEY_Q), _pad_button(JOY_BUTTON_Y, 0)])
	# Camera orbit: Z / X keys or the right stick (mouse drag is handled in main.gd).
	_set_action("cam_left", [_key(KEY_Z), _pad_axis(JOY_AXIS_RIGHT_X, -1.0, 0)])
	_set_action("cam_right", [_key(KEY_X), _pad_axis(JOY_AXIS_RIGHT_X, 1.0, 0)])


static func _register_player(id: int, pad: int, keys: Dictionary) -> void:
	var p := "p%d_" % id
	_set_action(p + "move_left", [
		_key(keys["left"]), _pad_axis(JOY_AXIS_LEFT_X, -1.0, pad), _pad_button(JOY_BUTTON_DPAD_LEFT, pad)])
	_set_action(p + "move_right", [
		_key(keys["right"]), _pad_axis(JOY_AXIS_LEFT_X, 1.0, pad), _pad_button(JOY_BUTTON_DPAD_RIGHT, pad)])
	_set_action(p + "move_up", [
		_key(keys["up"]), _key(keys.get("alt_up", KEY_NONE)), _pad_axis(JOY_AXIS_LEFT_Y, -1.0, pad), _pad_button(JOY_BUTTON_DPAD_UP, pad)])
	_set_action(p + "move_down", [
		_key(keys["down"]), _key(keys.get("alt_down", KEY_NONE)), _pad_axis(JOY_AXIS_LEFT_Y, 1.0, pad), _pad_button(JOY_BUTTON_DPAD_DOWN, pad)])
	_set_action(p + "rope", [_key(keys["rope"]), _pad_button(JOY_BUTTON_LEFT_SHOULDER, pad)])
	_set_action(p + "jump", [_key(keys["jump"]), _pad_button(JOY_BUTTON_A, pad)])
	_set_action(p + "interact", [_key(keys["interact"]), _key(keys.get("alt_interact", KEY_NONE)), _pad_button(JOY_BUTTON_X, pad)])
	_set_action(p + "throw", [_key(keys["throw"]), _pad_button(JOY_BUTTON_B, pad)])
	_set_action(p + "fire", [_key(keys["fire"]), _pad_button(JOY_BUTTON_RIGHT_SHOULDER, pad)])
	_set_action(p + "sprint", [_key(keys["sprint"]), _key(keys.get("alt_sprint", KEY_NONE)), _pad_button(JOY_BUTTON_LEFT_STICK, pad)])
	for i in 4:
		_set_action(p + "chat%d" % i, [_key(keys["chat"][i])])


## Creates (or re-creates, e.g. after a scene reload) one action with its events.
static func _set_action(action: String, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, DEADZONE)
	for e in events:
		if e != null:
			InputMap.action_add_event(action, e)


static func _key(code: int) -> InputEventKey:
	if code == 0:
		return null
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	return e


static func _pad_button(button: int, device: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button as JoyButton
	e.device = device
	return e


static func _pad_axis(axis: int, value: float, device: int) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = value
	e.device = device
	return e
