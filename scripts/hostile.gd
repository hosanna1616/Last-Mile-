class_name Hostile
extends CharacterBody3D
## Base class for everything that hunts the couriers on foot: angry neighbours,
## wolves, boars, bears and bats. Subclasses implement _build() and _ai().
## All hostiles can be stunned with the pulse blaster (group "targets").

var hp := 2
var max_hp := 2
var walk_speed := 2.0
var run_speed := 5.5
var aggro_range := 18.0
var give_up_range := 40.0
var gravity_on := true
var home := Vector3.ZERO
var stun_left := 0.0
var state := "idle"
var target: Player = null
var active_range := 80.0
var puppet := false
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_speed := 0.0

var _t := randf() * 10.0
var _body: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _bubble: Label3D
var _bubble_left := 0.0
var _move_speed := 0.0
var _awake := false


func _ready() -> void:
	add_to_group("targets")
	add_to_group("hostiles")
	collision_layer = Box.LAYER_HOSTILE
	collision_mask = Box.LAYER_WORLD
	floor_snap_length = 0.5
	home = global_position
	_body = Node3D.new()
	add_child(_body)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.5
	cs.shape = cap
	cs.position = Vector3(0, 0.8, 0)
	add_child(cs)
	_build()
	_bubble = Label3D.new()
	_bubble.top_level = true
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.font_size = 44
	_bubble.pixel_size = 0.009
	_bubble.outline_size = 12
	_bubble.modulate = Color(1.0, 0.82, 0.7)
	_bubble.visible = false
	add_child(_bubble)


func _build() -> void:
	pass


func _ai(_delta: float) -> void:
	pass


func hit() -> void:
	hp -= 1
	Sfx.play("hit", 1.3)
	if hp <= 0:
		hp = max_hp
		stun_left = 6.0
	else:
		stun_left = 2.4
	state = "stunned"
	_body.scale = Vector3(1.2, 0.8, 1.2)


func say(text: String, secs: float = 2.2) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_left = secs


## Nearest living courier we can see/smell. Fast vehicles are out of reach.
func find_target(max_d: float) -> Player:
	var best: Player = null
	var bd := max_d
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p == null or p.dead or p.downed:
			continue
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if absf(p.global_position.y - global_position.y) > 6.0 and gravity_on:
			continue
		if d < bd:
			bd = d
			best = p
	return best


func can_reach(p: Player) -> bool:
	if p.vehicle != null and absf(p.vehicle.speed) > 9.0:
		return false
	return true


func flat_to(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0.0
	return d


func face(dir: Vector3, delta: float, rate: float = 10.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-rate * delta))


func move_flat(dir: Vector3, speed: float, delta: float) -> void:
	var d := dir
	d.y = 0.0
	var tgt := d.normalized() * speed if d.length_squared() > 0.0001 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, tgt.x, 40.0 * delta)
	velocity.z = move_toward(velocity.z, tgt.z, 40.0 * delta)
	_move_speed = Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	_t += delta
	if puppet:
		if net_pos != Vector3.ZERO:
			global_position = global_position.lerp(net_pos, 1.0 - exp(-14.0 * delta))
			rotation.y = lerp_angle(rotation.y, net_yaw, 1.0 - exp(-12.0 * delta))
		_move_speed = net_speed
		_bubble.global_position = global_position + Vector3(0, 2.6, 0)
		_animate(delta)
		return
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			_bubble.visible = false
	_bubble.global_position = global_position + Vector3(0, 2.6, 0)
	# sleep when nobody is near (saves CPU and keeps the route fair)
	var near := false
	for n in get_tree().get_nodes_in_group("players"):
		if global_position.distance_to((n as Node3D).global_position) < active_range:
			near = true
			break
	_awake = near
	if not near:
		return
	if stun_left > 0.0:
		stun_left -= delta
		if stun_left <= 0.0:
			state = "idle"
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		_move_speed = 0.0
	else:
		_ai(delta)
	if gravity_on:
		velocity.y = -1.0 if is_on_floor() else velocity.y - 28.0 * delta
	move_and_slide()
	_body.scale = _body.scale.lerp(Vector3.ONE, 1.0 - exp(-8.0 * delta))
	_animate(delta)


func _animate(delta: float) -> void:
	var moving := clampf(_move_speed / maxf(run_speed, 0.1), 0.0, 1.0)
	var cyc := 9.0 + moving * 8.0
	for i in _legs.size():
		var sgn := 1.0 if i % 2 == 0 else -1.0
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, sin(_t * cyc) * 0.9 * moving * sgn, 1.0 - exp(-14.0 * delta))
	for i in _arms.size():
		if i == 1 and (state == "windup" or state == "lunge"):
			continue
		var sgn := 1.0 if i % 2 == 0 else -1.0
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, -sin(_t * cyc) * 0.8 * moving * sgn, 1.0 - exp(-14.0 * delta))
	_body.position.y = absf(sin(_t * cyc)) * 0.05 * moving
