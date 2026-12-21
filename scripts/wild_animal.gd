class_name WildAnimal
extends Hostile
## Wildlife that lives in the abandoned metro: wolf pack, charging boars, a guard
## bear and bats. Bites do not kill - they knock a courier DOWN, and the partner
## has to hold E to get them back up (or the animal finishes the job).

var kind := "wolf"
var _timer := 0.0
var _dir := Vector3.ZERO
var _cool := 0.0
var _roar := 0.0
var _wings: Array[Node3D] = []
var _hover_y := 0.0


func _init() -> void:
	pass


func setup(k: String) -> void:
	kind = k
	match kind:
		"wolf":
			hp = 2
			max_hp = 2
			walk_speed = 2.0
			run_speed = 8.6
			aggro_range = 17.0
		"boar":
			hp = 3
			max_hp = 3
			walk_speed = 1.6
			run_speed = 5.0
			aggro_range = 15.0
		"bear":
			hp = 6
			max_hp = 6
			walk_speed = 1.8
			run_speed = 6.0
			aggro_range = 16.0
		"snake":
			hp = 1
			max_hp = 1
			walk_speed = 1.0
			run_speed = 7.2
			aggro_range = 9.5
		"lion":
			hp = 5
			max_hp = 5
			walk_speed = 2.0
			run_speed = 9.6
			aggro_range = 22.0
		"giraffe":
			hp = 99
			max_hp = 99
			walk_speed = 1.4
			run_speed = 1.4
			aggro_range = 0.0
		"bat":
			hp = 1
			max_hp = 1
			walk_speed = 3.0
			run_speed = 7.5
			aggro_range = 20.0
			gravity_on = false


func _ready() -> void:
	super._ready()
	_hover_y = global_position.y
	if kind == "giraffe":
		remove_from_group("hostiles")          # gentle giant: shows on no danger list


func _build() -> void:
	match kind:
		"wolf":
			_build_wolf()
		"boar":
			_build_boar()
		"bear":
			_build_bear()
		"bat":
			_build_bat()
		"snake":
			_build_snake()
		"lion":
			_build_lion()
		"giraffe":
			_build_giraffe()


var _segs: Array[Node3D] = []
var _tongue: Node3D


func _build_snake() -> void:
	var scale_a := Color(0.5, 0.38, 0.16)
	var scale_b := Color(0.17, 0.12, 0.07)
	var n := 16
	for i in n:
		var seg := Node3D.new()
		_body.add_child(seg)
		var r := lerpf(0.13, 0.04, pow(float(i) / float(n - 1), 0.8)) if i > 0 else 0.15
		var m := Toon.add(seg, Toon.sphere_mesh(r), Vector3.ZERO, scale_a if i % 2 == 0 else scale_b)
		if i == 0:
			m.scale = Vector3(1.0, 0.75, 1.5)
			Toon.add(seg, Toon.sphere_mesh(0.035), Vector3(-0.09, 0.07, -0.12), Color(1.0, 0.85, 0.1), 3.0)
			Toon.add(seg, Toon.sphere_mesh(0.035), Vector3(0.09, 0.07, -0.12), Color(1.0, 0.85, 0.1), 3.0)
			_tongue = Node3D.new()
			_tongue.position = Vector3(0, -0.02, -0.2)
			seg.add_child(_tongue)
			Toon.add(_tongue, Toon.box_mesh(Vector3(0.02, 0.012, 0.14)), Vector3(0, 0, -0.07), Color(0.9, 0.1, 0.15))
		_segs.append(seg)
	_animate_snake(0.0)


func _animate_snake(delta: float) -> void:
	var angry := state == "chase" or state == "windup" or state == "retreat"
	var amp := 0.2 if _move_speed > 0.5 else 0.08
	var freq := 7.0 if _move_speed > 0.5 else 2.0
	for i in _segs.size():
		var r := 0.13 if i == 0 else lerpf(0.13, 0.04, pow(float(i) / float(_segs.size() - 1), 0.8))
		var y := r
		if angry and i < 5:
			y += (1.0 - float(i) / 5.0) * 0.5          # rears up to strike
		_segs[i].position = Vector3(sin(_t * freq - i * 0.75) * amp * (0.5 + i * 0.06), y, i * 0.2)
	if _tongue != null:
		_tongue.scale.z = 0.4 + absf(sin(_t * 14.0)) * 1.0


func _build_lion() -> void:
	var fur := Color(0.78, 0.55, 0.26)
	var light := Color(0.9, 0.74, 0.46)
	var mane := Color(0.42, 0.2, 0.07)
	var b := _body
	var torso := Toon.add(b, Toon.capsule_mesh(0.38, 1.5), Vector3(0, 1.0, 0.05), fur)
	torso.rotation_degrees.x = 90
	var chest := Toon.add(b, Toon.sphere_mesh(0.42), Vector3(0, 1.05, -0.5), fur)
	chest.scale = Vector3(0.95, 1.0, 1.0)
	_quad_legs(b, 0.2, -0.5, 0.58, 0.72, fur.darkened(0.08), 0.12)
	# mane
	for i in 9:
		var a := float(i) / 9.0 * TAU
		Toon.add(b, Toon.sphere_mesh(0.2), Vector3(cos(a) * 0.3, 1.45 + sin(a) * 0.3, -0.98), mane if i % 2 == 0 else mane.lightened(0.15))
	Toon.add(b, Toon.sphere_mesh(0.34), Vector3(0, 1.45, -0.92), mane.lightened(0.1))
	Toon.add(b, Toon.sphere_mesh(0.24), Vector3(0, 1.42, -1.12), fur)
	var snout := Toon.add(b, Toon.box_mesh(Vector3(0.18, 0.15, 0.2)), Vector3(0, 1.34, -1.33), light)
	Toon.add(b, Toon.sphere_mesh(0.045), Vector3(0, 1.38, -1.44), Color(0.1, 0.05, 0.05))
	for sx in [-1.0, 1.0]:
		Toon.add(b, Toon.sphere_mesh(0.07), Vector3(sx * 0.17, 1.66, -1.08), fur)
	_eyes(b, Vector3(0, 1.5, -1.3), 0.1, Color(1.0, 0.75, 0.1), 0.04)
	var tail := Toon.add(b, Toon.capsule_mesh(0.05, 0.9), Vector3(0, 1.1, 0.95), fur)
	tail.rotation_degrees.x = -40
	Toon.add(b, Toon.sphere_mesh(0.12), Vector3(0, 1.45, 1.25), mane)
	_body.scale = Vector3.ONE * 1.05


func _build_giraffe() -> void:
	var fur := Color(0.92, 0.7, 0.34)
	var spot := Color(0.55, 0.28, 0.1)
	var b := _body
	var torso := Toon.add(b, Toon.capsule_mesh(0.45, 1.5), Vector3(0, 1.9, 0.0), fur)
	torso.rotation_degrees.x = 90
	_quad_legs(b, 0.22, -0.5, 0.5, 1.5, fur.lightened(0.1), 0.1)
	var neck := Toon.add(b, Toon.capsule_mesh(0.15, 2.3), Vector3(0, 3.0, -0.75), fur)
	neck.rotation_degrees.x = 20
	var head := Toon.add(b, Toon.sphere_mesh(0.22), Vector3(0, 4.15, -1.1), fur)
	head.scale = Vector3(0.9, 0.9, 1.3)
	Toon.add(b, Toon.box_mesh(Vector3(0.16, 0.14, 0.2)), Vector3(0, 4.07, -1.35), fur.lightened(0.15))
	for sx in [-1.0, 1.0]:
		Toon.add(b, Toon.cylinder_mesh(0.03, 0.03, 0.22), Vector3(sx * 0.09, 4.42, -1.05), fur)
		Toon.add(b, Toon.sphere_mesh(0.05), Vector3(sx * 0.09, 4.55, -1.05), Color(0.2, 0.12, 0.08))
		var ear := Toon.add(b, Toon.cylinder_mesh(0.0, 0.07, 0.22), Vector3(sx * 0.22, 4.22, -1.0), fur)
		ear.rotation_degrees.z = -sx * 70.0
	_eyes(b, Vector3(0, 4.2, -1.27), 0.13, Color(0.05, 0.03, 0.02), 0.04)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 22:
		var pos := Vector3(rng.randf_range(-0.38, 0.38), 0.0, 0.0)
		var yy := rng.randf_range(1.5, 2.4)
		var zz := rng.randf_range(-0.7, 0.7)
		var ang := rng.randf_range(0.0, TAU)
		var sp := Toon.add(b, Toon.sphere_mesh(0.16), Vector3(cos(ang) * 0.44, 1.9 + sin(ang) * 0.44 * 0.9, zz), spot)
		sp.scale = Vector3(0.5, 1.0, 1.0)
		sp.rotation.z = ang
	for i in 9:
		var t := float(i) / 8.0
		var sp2 := Toon.add(b, Toon.sphere_mesh(0.1), Vector3(rng.randf_range(-0.12, 0.12), lerpf(2.4, 4.0, t), lerpf(-0.6, -1.05, t) - 0.12), spot)
		sp2.scale = Vector3(1.0, 1.0, 0.5)
	var tail := Toon.add(b, Toon.capsule_mesh(0.03, 0.9), Vector3(0, 1.7, 0.85), fur)
	tail.rotation_degrees.x = -12
	_body.scale = Vector3.ONE * 1.0


func _ai_giraffe(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(3.0, 7.0)
		var a := randf() * TAU
		_dir = (home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 9.0)) - global_position
		_dir.y = 0.0
		if randf() < 0.3:
			_dir = Vector3.ZERO
	if _dir.length() > 1.0:
		move_flat(_dir, walk_speed, delta)
		face(_dir, delta, 3.0)
		_dir = (_dir.normalized() * maxf(_dir.length() - walk_speed * delta, 0.0))
	else:
		move_flat(Vector3.ZERO, 0.0, delta)


func _scare() -> void:
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p != null and p.global_position.distance_to(global_position) < 18.0:
			p.shout_funny(kind)
	get_tree().call_group("main", "encounter", kind)


func _quad_legs(parent: Node3D, spread_x: float, front_z: float, back_z: float, length: float, col: Color, thick: float = 0.07) -> void:
	for i in 4:
		var leg := Node3D.new()
		var sx := -spread_x if i % 2 == 0 else spread_x
		var sz := front_z if i < 2 else back_z
		leg.position = Vector3(sx, length, sz)
		parent.add_child(leg)
		Toon.add(leg, Toon.capsule_mesh(thick, length * 1.15), Vector3(0, -length * 0.5, 0), col)
		_legs.append(leg)


func _eyes(parent: Node3D, pos: Vector3, spread: float, col: Color, r: float = 0.03) -> void:
	for sx in [-1.0, 1.0]:
		Toon.add(parent, Toon.sphere_mesh(r), pos + Vector3(sx * spread, 0, 0), col, 4.0)


func _build_wolf() -> void:
	var fur := Color(0.34, 0.34, 0.37)
	var light := Color(0.62, 0.62, 0.65)
	var b := _body
	var torso := Toon.add(b, Toon.capsule_mesh(0.26, 1.05), Vector3(0, 0.78, 0), fur)
	torso.rotation_degrees.x = 90
	var chest := Toon.add(b, Toon.sphere_mesh(0.3), Vector3(0, 0.8, -0.32), light)
	chest.scale = Vector3(0.85, 1.0, 0.9)
	_quad_legs(b, 0.14, -0.35, 0.38, 0.55, fur.darkened(0.1))
	var neck := Toon.add(b, Toon.capsule_mesh(0.14, 0.45), Vector3(0, 0.98, -0.62), fur)
	neck.rotation_degrees.x = 55
	Toon.add(b, Toon.sphere_mesh(0.2), Vector3(0, 1.1, -0.85), fur)
	var snout := Toon.add(b, Toon.box_mesh(Vector3(0.13, 0.12, 0.3)), Vector3(0, 1.05, -1.07), light)
	snout.rotation_degrees.x = -8
	Toon.add(b, Toon.sphere_mesh(0.04), Vector3(0, 1.08, -1.22), Color(0.03, 0.03, 0.03))
	for sx in [-1.0, 1.0]:
		var ear := Toon.add(b, Toon.cylinder_mesh(0.0, 0.07, 0.2), Vector3(sx * 0.1, 1.34, -0.8), fur.darkened(0.1))
		ear.rotation_degrees.z = -sx * 10.0
	_eyes(b, Vector3(0, 1.16, -0.98), 0.08, Color(1.0, 0.8, 0.1), 0.035)
	var tail := Toon.add(b, Toon.capsule_mesh(0.07, 0.6), Vector3(0, 0.95, 0.78), fur)
	tail.rotation_degrees.x = -50
	_body.scale = Vector3.ONE * 1.05


func _build_boar() -> void:
	var fur := Color(0.22, 0.15, 0.11)
	var b := _body
	var torso := Toon.add(b, Toon.sphere_mesh(0.5), Vector3(0, 0.75, 0), fur)
	torso.scale = Vector3(0.9, 0.95, 1.5)
	var hump := Toon.add(b, Toon.sphere_mesh(0.4), Vector3(0, 1.05, -0.3), fur.lightened(0.05))
	hump.scale = Vector3(1.0, 0.8, 1.0)
	_quad_legs(b, 0.26, -0.45, 0.45, 0.42, fur.darkened(0.2), 0.1)
	Toon.add(b, Toon.sphere_mesh(0.34), Vector3(0, 0.78, -0.95), fur)
	var snout := Toon.add(b, Toon.cylinder_mesh(0.14, 0.18, 0.28), Vector3(0, 0.7, -1.28), Color(0.55, 0.4, 0.38))
	snout.rotation_degrees.x = 90
	for sx in [-1.0, 1.0]:
		var tusk := Toon.add(b, Toon.cylinder_mesh(0.0, 0.05, 0.3), Vector3(sx * 0.17, 0.62, -1.2), Color(0.95, 0.92, 0.8))
		tusk.rotation_degrees = Vector3(-35, 0, sx * 12.0)
		var ear := Toon.add(b, Toon.cylinder_mesh(0.0, 0.1, 0.2), Vector3(sx * 0.2, 1.1, -0.85), fur)
		ear.rotation_degrees.z = -sx * 25.0
	_eyes(b, Vector3(0, 0.9, -1.2), 0.15, Color(1.0, 0.25, 0.1), 0.04)
	var tail := Toon.add(b, Toon.capsule_mesh(0.03, 0.3), Vector3(0, 0.85, 0.78), fur.darkened(0.2))
	tail.rotation_degrees.x = -40


func _build_bear() -> void:
	var fur := Color(0.3, 0.18, 0.1)
	var b := _body
	var torso := Toon.add(b, Toon.sphere_mesh(0.75), Vector3(0, 1.15, 0), fur)
	torso.scale = Vector3(0.95, 1.0, 1.4)
	var hump := Toon.add(b, Toon.sphere_mesh(0.55), Vector3(0, 1.65, -0.45), fur)
	hump.scale = Vector3(1.1, 0.9, 1.0)
	_quad_legs(b, 0.38, -0.65, 0.65, 0.7, fur.darkened(0.15), 0.19)
	Toon.add(b, Toon.sphere_mesh(0.42), Vector3(0, 1.55, -1.25), fur)
	var snout := Toon.add(b, Toon.sphere_mesh(0.2), Vector3(0, 1.45, -1.62), Color(0.62, 0.45, 0.32))
	snout.scale = Vector3(0.9, 0.7, 1.2)
	Toon.add(b, Toon.sphere_mesh(0.06), Vector3(0, 1.5, -1.8), Color(0.03, 0.03, 0.03))
	for sx in [-1.0, 1.0]:
		Toon.add(b, Toon.sphere_mesh(0.12), Vector3(sx * 0.3, 1.9, -1.15), fur)
	_eyes(b, Vector3(0, 1.64, -1.58), 0.17, Color(1.0, 0.3, 0.1), 0.05)
	_body.scale = Vector3.ONE * 1.15


func _build_bat() -> void:
	var fur := Color(0.1, 0.09, 0.12)
	var b := _body
	var torso := Toon.add(b, Toon.sphere_mesh(0.22), Vector3(0, 0, 0), fur)
	torso.scale = Vector3(0.8, 0.8, 1.2)
	Toon.add(b, Toon.sphere_mesh(0.14), Vector3(0, 0.08, -0.28), fur)
	for sx in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(sx * 0.1, 0.05, 0)
		b.add_child(wing)
		var mem := Toon.add(wing, Toon.box_mesh(Vector3(0.9, 0.02, 0.5)), Vector3(sx * 0.45, 0, 0.02), Color(0.15, 0.12, 0.17))
		mem.rotation_degrees.z = sx * -6.0
		_wings.append(wing)
		Toon.add(b, Toon.cylinder_mesh(0.0, 0.04, 0.12), Vector3(sx * 0.07, 0.22, -0.3), fur)
	_eyes(b, Vector3(0, 0.1, -0.4), 0.06, Color(1.0, 0.1, 0.1), 0.025)


func _animate(delta: float) -> void:
	if kind == "snake":
		_animate_snake(delta)
		return
	if kind == "bat":
		for i in _wings.size():
			var sgn := 1.0 if i == 0 else -1.0
			_wings[i].rotation.z = sin(_t * 22.0) * 0.8 * sgn
		_body.position.y = sin(_t * 3.0) * 0.12
		return
	super._animate(delta)


func _ai(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if kind == "bat":
		_ai_bat(delta)
		return
	if kind == "giraffe":
		_ai_giraffe(delta)
		return
	if state == "idle" or state == "return":
		var t := find_target(aggro_range)
		if t != null and can_reach(t):
			target = t
			state = "windup" if kind == "boar" else "chase"
			_timer = 0.9
			if kind == "snake" or kind == "lion":
				say("HSSSSS!" if kind == "snake" else "GRRROAAR!", 1.6)
				Sfx.play("hiss" if kind == "snake" else "roar", 1.0 if kind == "snake" else 0.7, -2.0)
				_scare()
			elif kind == "bear":
				say("ROAAAR!", 1.5)
				Sfx.play("roar", 0.6 if kind == "bear" else 1.0, -2.0)
			elif kind == "wolf":
				Sfx.play("roar", 1.4, -6.0)
	match state:
		"idle":
			move_flat(Vector3.ZERO, 0.0, delta)
		"return":
			var back := flat_to(home)
			if back.length() < 1.0:
				state = "idle"
			else:
				move_flat(back, walk_speed * 1.5, delta)
				face(back, delta)
		"chase":
			if not _target_ok():
				return
			var to := flat_to(target.global_position)
			move_flat(to, run_speed, delta)
			face(to, delta)
			var bite_r := 1.7 if kind == "wolf" else (1.5 if kind == "snake" else 2.4)
			if to.length() < bite_r and _cool <= 0.0:
				_bite(target)
		"windup":
			if not _target_ok():
				return
			var to2 := flat_to(target.global_position)
			move_flat(Vector3.ZERO, 0.0, delta)
			face(to2, delta, 14.0)
			_dir = to2.normalized()
			_timer -= delta
			_body.position.y = absf(sin(_t * 18.0)) * 0.06          # pawing the ground
			if _timer <= 0.0:
				state = "charge"
				_timer = 1.1
		"charge":
			move_flat(_dir, 15.5, delta)
			face(_dir, delta, 20.0)
			_timer -= delta
			for n in get_tree().get_nodes_in_group("players"):
				var p := n as Player
				if p != null and not p.dead and not p.downed and flat_to(p.global_position).length() < 1.6 and absf(p.global_position.y - global_position.y) < 2.0 and can_reach(p):
					_bite(p)
					state = "stunned"
					stun_left = 1.4
					return
			if _timer <= 0.0 or (is_on_wall() and Vector2(velocity.x, velocity.z).length() < 3.0):
				state = "chase" if _target_ok() else "return"
				if is_on_wall():
					state = "stunned"
					stun_left = 1.3
					Sfx.play("hit", 0.8)
		"retreat":
			var away := -flat_to(target.global_position) if target != null and is_instance_valid(target) else flat_to(home)
			move_flat(away, run_speed * 0.8, delta)
			face(away, delta)
			_timer -= delta
			if _timer <= 0.0:
				state = "chase"
		"stunned":
			pass


func _target_ok() -> bool:
	if target == null or not is_instance_valid(target) or target.dead or target.downed or flat_to(target.global_position).length() > give_up_range or not can_reach(target):
		# pick another living courier (the other one is being revived)
		var t := find_target(give_up_range * 0.6)
		if t != null and can_reach(t):
			target = t
			return true
		state = "return"
		target = null
		return false
	return true


func _bite(p: Player) -> void:
	Sfx.play("roar", 1.6 if kind == "wolf" else 0.7)
	_cool = 2.5
	var away := p.global_position - global_position
	away.y = 0.0
	match kind:
		"wolf":
			p.down("Wolf bite")
			p.launch(away.normalized() * 4.0 + Vector3.UP * 2.0)
		"boar":
			p.down("Gored by a boar")
			p.launch(away.normalized() * 9.0 + Vector3.UP * 5.0)
		"snake":
			p.down("Snake bite", 8.0)
			p.launch(away.normalized() * 3.0 + Vector3.UP * 3.5)
		"lion":
			p.down("Mauled by a lion")
			p.launch(away.normalized() * 10.0 + Vector3.UP * 5.0)
		"bear":
			p.down("Bear attack")
			p.launch(away.normalized() * 10.0 + Vector3.UP * 5.0)
	state = "retreat"
	_timer = 2.6
	target = p


func _ai_bat(delta: float) -> void:
	if state == "idle" or state == "return":
		var t := find_target(aggro_range)
		if t != null:
			target = t
			state = "chase"
			Sfx.play("zap", 2.0, -8.0)
		else:
			var circle := home + Vector3(cos(_t * 0.8) * 4.0, 0, sin(_t * 0.8) * 4.0)
			var to := circle - global_position
			to.y = _hover_y - global_position.y
			velocity = velocity.lerp(to.normalized() * walk_speed, 1.0 - exp(-3.0 * delta))
			face(Vector3(velocity.x, 0, velocity.z), delta)
		return
	if target == null or not is_instance_valid(target) or target.dead or target.downed:
		state = "return"
		target = null
		return
	var goal := target.global_position + Vector3(0, 1.4, 0)
	if state == "retreat":
		goal = global_position + Vector3(0, 3.0, 0) + (global_position - target.global_position).normalized() * 5.0
		_timer -= delta
		if _timer <= 0.0:
			state = "chase"
	var dv := goal - global_position
	velocity = velocity.lerp(dv.normalized() * run_speed, 1.0 - exp(-5.0 * delta))
	face(Vector3(velocity.x, 0, velocity.z), delta)
	if state == "chase" and dv.length() < 1.2 and _cool <= 0.0:
		_cool = 3.0
		state = "retreat"
		_timer = 1.6
		target.stun(1.4, "BATS!")
		Sfx.play("hit", 1.6)
