class_name TouchControls
extends CanvasLayer
## On-screen control pad. Works with the MOUSE on PC and with multi-touch on phones.
## Every button simply presses the same "p1_*" actions as the keyboard.
##   left   : F forward / B back / < > turn  (+ floating stick on touch screens)
##   right  : GRAB(G)  RUN(R)  JUMP  TOOL(T)  ROPE(C)  HELP!  - context aware (car / boat / on foot)
##   top    : SOUND  MAP  INVITE  PAD (hide / show this pad)

const STICK_RADIUS := 90.0
const NO_FINGER := -99

signal map_pressed
signal invite_pressed

var shown := true                      # the player can hide the pad with the PAD button

var _canvas: Control
var _stick_finger := NO_FINGER
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _is_touch := false
var _btns: Array[Dictionary] = []
var _font: Font
var _style_up: StyleBoxFlat
var _style_dn: StyleBoxFlat
var _style_util: StyleBoxFlat
var _press_ms := {}
var _riding := false
var _latch := {}                       # action -> true while a latch button is ON
var _main: Node


func _ready() -> void:
	layer = 5
	_is_touch = DisplayServer.is_touchscreen_available()
	_font = SystemFont.new()
	(_font as SystemFont).font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "Segoe UI", "Arial"])
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	_style_up = _mk_style(Color(0.05, 0.07, 0.11, 0.62), Color(1, 1, 1, 0.35))
	_style_dn = _mk_style(Color(0.96, 0.76, 0.24, 0.85), Color(1, 1, 1, 0.9))
	_style_util = _mk_style(Color(0.05, 0.07, 0.11, 0.7), Color(0.16, 0.86, 0.84, 0.7))
	visible = false
	visibility_changed.connect(_on_visibility_changed)
	_main = get_tree().get_first_node_in_group("main")


func _mk_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(14)
	s.set_border_width_all(2)
	s.border_color = border
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 5
	return s


func _p1() -> Player:
	if _main == null:
		_main = get_tree().get_first_node_in_group("main")
	return _main.p1 if _main != null else null


func _process(_d: float) -> void:
	if visible:
		_layout()
		_canvas.queue_redraw()


func _on_visibility_changed() -> void:
	if not visible:
		_release_everything()


# ------------------------------------------------------------------- layout --
func _layout() -> void:
	var size := _canvas.get_viewport_rect().size
	var sc := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.75, 1.5)
	var p := _p1()
	var riding := p != null and p.vehicle != null
	var is_driver := riding and p.vehicle.driver == p
	if riding != _riding:
		_riding = riding
		for a in _latch.keys():
			Input.action_release(a)
		_latch.clear()
	var old := {}
	for b in _btns:
		old[b["id"]] = b
	_btns.clear()
	var u := 62.0 * sc
	# utility buttons (always)
	var ux := size.x - 22.0 * sc - 46.0 * sc
	var uy := 272.0 * sc
	_add("sound", "SND", "N", "", Rect2(ux, uy, 46 * sc, 46 * sc), true, old, "util")
	_add("map", "MAP", "H", "", Rect2(ux, uy + 54 * sc, 46 * sc, 46 * sc), true, old, "util")
	_add("invite", "INV", "", "", Rect2(ux, uy + 108 * sc, 46 * sc, 46 * sc), true, old, "util")
	_add("pad", "PAD", "F2", "", Rect2(ux, uy + 162 * sc, 46 * sc, 46 * sc), true, old, "util")
	if not shown:
		return
	# movement pad
	var c := Vector2(30.0 * sc + 1.5 * u + 10.0 * sc, size.y - 40.0 * sc - 1.5 * u)
	var fwd_label := "F" if not riding else "GAS"
	var back_label := "B" if not riding else "REV"
	_add("up", fwd_label, "", "forward" if not riding else "tap = go", Rect2(c.x - u * 0.5, c.y - u * 1.55, u, u), false, old, "p1_move_up")
	_add("down", back_label, "", "back" if not riding else "tap = reverse", Rect2(c.x - u * 0.5, c.y + u * 0.55, u, u), false, old, "p1_move_down")
	_add("auto", "STOP" if riding else "AUTO", "", "brake" if riding else "keep going", Rect2(c.x - u * 0.5, c.y - u * 0.5, u, u), false, old, "p1_move_up")
	_add("left", "<", "", "left", Rect2(c.x - u * 1.6, c.y - u * 0.5, u, u), false, old, "p1_move_left")
	_add("right", ">", "", "right", Rect2(c.x + u * 0.6, c.y - u * 0.5, u, u), false, old, "p1_move_right")
	# action grid (right)
	var w := 96.0 * sc
	var h := 64.0 * sc
	var gx := size.x - 20.0 * sc - w
	var gy := size.y - 24.0 * sc - h
	var gap := 8.0 * sc
	var col := func(i: int) -> float: return gx - i * (w + gap)
	var row := func(i: int) -> float: return gy - i * (h + gap)
	if riding:
		_add("grab", "EXIT", "E", "get out", Rect2(col.call(0), row.call(0), w, h), false, old, "p1_interact")
		if is_driver:
			_add("run", "BOOST", "R", "speed up", Rect2(col.call(1), row.call(0), w, h), false, old, "p1_sprint")
		else:
			_add("tool", "GUN", "T", "cover fire", Rect2(col.call(1), row.call(0), w, h), false, old, "p1_fire")
		_add("help", "HELP!", "1", "", Rect2(col.call(0), row.call(1), w, h), false, old, "p1_chat0")
	else:
		var gl := "GRAB"
		var sub := "together"
		if p != null:
			var t := p.prompt_text()
			if t.find("RIDE") >= 0:
				gl = "RIDE"
				sub = "get in car"
			elif t.find("Get in") >= 0:
				gl = "ENTER"
				sub = "vehicle"
			elif t.find("revive") >= 0:
				gl = "REVIVE"
				sub = "hold"
			elif t.find("put") >= 0 or t.find("down") >= 0:
				gl = "DROP"
				sub = "crate"
		_add("grab", gl, "G", sub, Rect2(col.call(0), row.call(0), w, h), false, old, "p1_interact")
		_add("run", "RUN", "R", "hold", Rect2(col.call(1), row.call(0), w, h), false, old, "p1_sprint")
		_add("jump", "JUMP", "SPACE", "or board boat", Rect2(col.call(2), row.call(0), w, h), false, old, "p1_jump")
		_add("tool", "GUN", "T", "stun", Rect2(col.call(0), row.call(1), w, h), false, old, "p1_fire")
		_add("rope", "ROPE", "C", "climb", Rect2(col.call(1), row.call(1), w, h), false, old, "p1_rope")
		_add("help", "HELP!", "1", "shout", Rect2(col.call(2), row.call(1), w, h), false, old, "p1_chat0")
		_add("whistle", "CALL", "Q", "bot", Rect2(col.call(0), row.call(2), w, h), false, old, "p1_whistle")


func _add(id: String, label: String, key: String, sub: String, r: Rect2, util: bool, old: Dictionary, action: String) -> void:
	var b := {"id": id, "label": label, "key": key, "sub": sub, "rect": r, "util": util, "action": action, "finger": NO_FINGER}
	if old.has(id):
		b["finger"] = old[id]["finger"]
	_btns.append(b)


# -------------------------------------------------------------------- input --
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _press(event.index, event.position):
				get_viewport().set_input_as_handled()
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _press(100, event.position):
				get_viewport().set_input_as_handled()
		else:
			_release(100)
	elif event is InputEventMouseMotion:
		_hover = event.position


var _hover := Vector2(-1, -1)


func _press(finger: int, pos: Vector2) -> bool:
	for b in _btns:
		var r: Rect2 = (b["rect"] as Rect2).grow(6.0)
		if b["finger"] == NO_FINGER and r.has_point(pos):
			b["finger"] = finger
			if b["util"]:
				_util(b["id"])
			elif _riding and b["id"] == "auto":
				_stop_vehicle()
			elif _is_latch(b["id"]):
				# mouse users have ONE pointer: these stay on until clicked again
				var on: bool = not _latch.get(b["action"], false)
				if on and _riding and b["id"] == "up":
					_unlatch("p1_move_down")
				elif on and _riding and b["id"] == "down":
					_unlatch("p1_move_up")
				_latch[b["action"]] = on
				if on:
					Input.action_press(b["action"])
				else:
					Input.action_release(b["action"])
			else:
				_press_action(b["action"])
			return true
	if _is_touch and shown and _stick_finger == NO_FINGER and pos.x < _canvas.get_viewport_rect().size.x * 0.4:
		_stick_finger = finger
		_stick_origin = pos
		_stick_pos = pos
		return true
	return false


func _is_latch(id: String) -> bool:
	return id == "run" or (id == "auto" and not _riding) or (_riding and (id == "up" or id == "down"))


func _unlatch(action: String) -> void:
	if _latch.get(action, false):
		_latch[action] = false
		Input.action_release(action)


func _stop_vehicle() -> void:
	_unlatch("p1_move_up")
	_unlatch("p1_move_down")
	# STOP = active brake for a moment, then let go (so the car doesn't reverse)
	Input.action_press("p1_move_down")
	get_tree().create_timer(0.8).timeout.connect(func():
		if not _latch.get("p1_move_down", false):
			Input.action_release("p1_move_down"))


func _press_action(action: String) -> void:
	_press_ms[action] = Time.get_ticks_msec()
	Input.action_press(action)


func _release_action(action: String) -> void:
	var held := Time.get_ticks_msec() - int(_press_ms.get(action, 0))
	if held < 140:
		get_tree().create_timer(0.14 - held / 1000.0).timeout.connect(func(): Input.action_release(action))
	else:
		Input.action_release(action)


func _util(id: String) -> void:
	match id:
		"sound":
			Sfx.toggle_mute()
		"map":
			map_pressed.emit()
		"invite":
			invite_pressed.emit()
		"pad":
			shown = not shown
			if not shown:
				_release_everything()


func _drag(finger: int, pos: Vector2) -> void:
	if finger == _stick_finger:
		_stick_pos = pos
		_apply_stick()


func _release(finger: int) -> void:
	for b in _btns:
		if b["finger"] == finger:
			b["finger"] = NO_FINGER
			if not b["util"] and not _is_latch(b["id"]) and not (_riding and b["id"] == "auto"):
				_release_action(b["action"])
	if finger == _stick_finger:
		_stick_finger = NO_FINGER
		_apply_stick()


func _release_everything() -> void:
	for a in _latch.keys():
		Input.action_release(a)
	_latch.clear()
	for b in _btns:
		if b["finger"] != NO_FINGER and not b["util"]:
			Input.action_release(b["action"])
		b["finger"] = NO_FINGER
	_stick_finger = NO_FINGER
	_apply_stick()


func _stick_vector() -> Vector2:
	if _stick_finger == NO_FINGER:
		return Vector2.ZERO
	return (_stick_pos - _stick_origin).limit_length(STICK_RADIUS) / STICK_RADIUS


func _apply_stick() -> void:
	var v := _stick_vector()
	_axis("p1_move_right", maxf(v.x, 0.0))
	_axis("p1_move_left", maxf(-v.x, 0.0))
	_axis("p1_move_down", maxf(v.y, 0.0))
	_axis("p1_move_up", maxf(-v.y, 0.0))


func _axis(action: String, strength: float) -> void:
	if strength > 0.05:
		Input.action_press(action, strength)
	elif _stick_finger == NO_FINGER and not _any_btn_holds(action):
		Input.action_release(action)


func _any_btn_holds(action: String) -> bool:
	for b in _btns:
		if b["action"] == action and b["finger"] != NO_FINGER:
			return true
	return false


# --------------------------------------------------------------------- draw --
func _on_draw() -> void:
	if _stick_finger != NO_FINGER:
		_canvas.draw_circle(_stick_origin, STICK_RADIUS, Color(1, 1, 1, 0.12))
		_canvas.draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
		_canvas.draw_circle(_stick_origin + _stick_vector() * STICK_RADIUS, 36.0, Color(1, 1, 1, 0.5))
	for b in _btns:
		var r: Rect2 = b["rect"]
		var down: bool = b["finger"] != NO_FINGER or (_latch.get(b["action"], false) and _is_latch(b["id"]))
		var hot := not _is_touch and r.has_point(_hover)
		var st := _style_dn if down else (_style_util if b["util"] else _style_up)
		_canvas.draw_style_box(st, r)
		if hot and not down:
			_canvas.draw_rect(r, Color(0.16, 0.86, 0.84, 0.18))
		var col := Color(0.08, 0.06, 0.02) if down else Color.WHITE
		var lbl: String = b["label"]
		if b["id"] == "sound" and Sfx.muted:
			lbl = "MUTE"
		var fs := int(r.size.y * (0.34 if lbl.length() > 3 else 0.46))
		var ty := r.position.y + r.size.y * (0.52 if b["sub"] != "" else 0.62)
		_canvas.draw_string(_font, Vector2(r.position.x, ty), lbl, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)
		if b["sub"] != "":
			_canvas.draw_string(_font, Vector2(r.position.x, r.position.y + r.size.y * 0.82), b["sub"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(r.size.y * 0.19), Color(col.r, col.g, col.b, 0.75))
		if b["key"] != "" and not b["util"]:
			_canvas.draw_string(_font, Vector2(r.position.x + 6, r.position.y + 14), b["key"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(r.size.y * 0.2), Color(0.96, 0.76, 0.24, 0.0 if down else 0.9))
