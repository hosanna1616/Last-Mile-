class_name NetPlayer
extends Player
## The remote friend's avatar on the HOST's machine. It plays exactly like a human
## Player, but its inputs arrive over the network instead of the keyboard.

const F_JUMP := 1
const F_INTERACT := 2
const F_THROW := 4
const F_FIRE := 8
const F_SPRINT := 16
const F_ROPE := 32
const F_CHAT := 64            # + 64 << index (4 bits)

var raw := Vector2.ZERO       # stick as typed (used for steering a vehicle)
var world := Vector2.ZERO     # on-foot direction already in world space
var cur := 0
var _prev := 0
var _edge := 0


func _ready() -> void:
	world_input = true
	super._ready()


func _think(_delta: float) -> void:
	_edge = cur & ~_prev
	_prev = cur


func _read_move() -> Vector2:
	return raw if vehicle != null else world


func _jump_pressed() -> bool:
	return (_edge & F_JUMP) != 0


func _interact_pressed() -> bool:
	return (_edge & F_INTERACT) != 0


func _interact_held() -> bool:
	return (cur & F_INTERACT) != 0


func _throw_pressed() -> bool:
	return (_edge & F_THROW) != 0


func _fire_pressed() -> bool:
	return (cur & F_FIRE) != 0


func _sprint_pressed() -> bool:
	return (cur & F_SPRINT) != 0


func _rope_pressed() -> bool:
	return (_edge & F_ROPE) != 0


func _chat_pressed() -> int:
	for i in 4:
		if (_edge & (F_CHAT << i)) != 0:
			return i
	return -1
