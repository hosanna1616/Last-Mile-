class_name SecurityDrone
extends Node3D
## Patrolling security drone. Chases couriers, telegraphs a red beam and ring on
## the ground for ~1 s, then zaps: anyone still standing in the ring DIES.
## Couriers fight back with the (non-lethal) pulse blaster: 3 hits = disabled.

var hp := 3
var home := Vector3.ZERO
var _target: Player = null
var _state := "patrol"            # patrol / chase / telegraph / dead
var _t := 0.0
var _aim := Vector3.ZERO
var _rotors: Array[Node3D] = []
var _eye: MeshInstance3D
var _beam: MeshInstance3D
var _ring: MeshInstance3D
var _fall_v := 0.0
var _wander := Vector3.ZERO
var _bob := randf() * 6.0
var _fire_in := 2.0


func _ready() -> void:
	add_to_group("drones")
	add_to_group("targets")
	home = global_position
	var body := Toon.add(self, Toon.sphere_mesh(0.45), Vector3.ZERO, Color(0.16, 0.17, 0.2), 0.0, true)
	body.scale = Vector3(1.0, 0.55, 1.0)
	_eye = Toon.add(self, Toon.sphere_mesh(0.14), Vector3(0, -0.02, -0.4), Color(0.2, 1.0, 0.5), 2.0)
	Toon.add(self, Toon.box_mesh(Vector3(0.6, 0.06, 0.2)), Vector3(0, 0.22, 0), Color(0.9, 0.7, 0.1))
	for a in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var arm := Toon.add(self, Toon.cylinder_mesh(0.03, 0.03, 0.5), Vector3(a.x * 0.35, 0.05, a.y * 0.35), Color(0.3, 0.3, 0.34))
		arm.rotation_degrees.z = a.x * 70.0
		var r := Node3D.new()
		r.position = Vector3(a.x * 0.6, 0.25, a.y * 0.6)
		add_child(r)
		Toon.add(r, Toon.box_mesh(Vector3(0.7, 0.015, 0.08)), Vector3.ZERO, Color(0.8, 0.8, 0.85))
		_rotors.append(r)
	_beam = MeshInstance3D.new()
	_beam.mesh = Toon.box_mesh(Vector3(0.08, 0.08, 1.0))
	_beam.material_override = Toon.glass(Color(1.0, 0.1, 0.1, 0.8))
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)
	_ring = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 2.0
	rm.bottom_radius = 2.0
	rm.height = 0.05
	_ring.mesh = rm
	_ring.material_override = Toon.glass(Color(1.0, 0.1, 0.05, 0.4))
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)
	_wander = global_position


func hit() -> void:
	if _state == "dead":
		return
	hp -= 1
	Sfx.play("hit", 1.4)
	if hp <= 0:
		_state = "dead"
		remove_from_group("targets")
		remove_from_group("drones")
		_eye.material_override = Toon.mat(Color(1, 0.2, 0.1), 3.0)
		_beam.visible = false
		_ring.visible = false
		get_tree().call_group("main", "shake_cam", 0.12)


func _physics_process(delta: float) -> void:
	_t += delta
	_bob += delta
	for r in _rotors:
		r.rotation.y += delta * 40.0
	if _state == "dead":
		_fall_v += 20.0 * delta
		position.y -= _fall_v * delta
		rotation.z += delta * 4.0
		if position.y <= -20.0 or _fall_v > 40.0:
			queue_free()
		return

	if _target == null or not is_instance_valid(_target) or _target.dead or _target.downed or global_position.distance_to(_target.global_position) > 38.0:
		_target = _nearest_player(30.0)
		if _target == null:
			_state = "patrol"

	match _state:
		"patrol":
			_eye.material_override = Toon.mat(Color(0.2, 1.0, 0.5), 2.0)
			if global_position.distance_to(_wander) < 1.0 or randf() < 0.004:
				_wander = home + Vector3(randf_range(-22, 22), randf_range(-1.0, 1.0), randf_range(-8, 8))
			_move_toward(_wander, 3.5, delta)
			if _target != null:
				_state = "chase"
		"chase":
			if _target == null:
				_state = "patrol"
				return
			_eye.material_override = Toon.mat(Color(1.0, 0.7, 0.1), 2.0)
			var goal := _target.global_position + Vector3(0, 6.5, 0)
			var flat := goal - global_position
			flat.y = 0.0
			_fire_in -= delta
			if flat.length() > 6.0:
				_move_toward(goal, 7.0, delta)
			else:
				_move_toward(Vector3(global_position.x, goal.y, global_position.z), 2.0, delta)
				if _fire_in <= 0.0:                       # fire every ~3.6 s
					_state = "telegraph"
					_t = 0.0
					_fire_in = 3.6
					_aim = _target.global_position
					if _target.vehicle != null:
						_aim += _target.vehicle.velocity * 0.9
					Sfx.play("whistle", 2.0, -6.0)
		"telegraph":
			_eye.material_override = Toon.mat(Color(1.0, 0.1, 0.05), 4.0)
			_show_beam(_aim)
			_ring.visible = true
			_ring.global_position = _aim + Vector3(0, 0.1, 0)
			_ring.scale = Vector3.ONE * (1.0 + sin(_t * 18.0) * 0.04)
			if _t > 1.15:
				_zap()
				_state = "chase"
	position.y += sin(_bob * 3.0) * 0.004
	if _state != "patrol" and _target != null and _state != "dead":
		var look := _target.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-4.0 * delta))


func _move_toward(goal: Vector3, speed: float, delta: float) -> void:
	var to := goal - global_position
	if to.length() > 0.1:
		global_position += to.normalized() * minf(speed * delta, to.length())


func _nearest_player(max_d: float) -> Player:
	var best: Player = null
	var best_d := max_d
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p == null or p.dead or p.downed:
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _show_beam(at: Vector3) -> void:
	_beam.visible = true
	var from := global_position
	var mid := (from + at) * 0.5
	_beam.global_position = mid
	if (at - mid).length() > 0.01:
		_beam.look_at(at, Vector3.UP)
	_beam.scale = Vector3(1, 1, from.distance_to(at))


func _zap() -> void:
	_beam.visible = false
	_ring.visible = false
	Sfx.play("zap", 0.6)
	var fx := MeshInstance3D.new()
	fx.mesh = Toon.sphere_mesh(2.0)
	fx.material_override = Toon.glass(Color(1.0, 0.4, 0.2, 0.55))
	fx.top_level = true
	get_parent().add_child(fx)
	fx.global_position = _aim + Vector3(0, 0.8, 0)
	get_tree().create_timer(0.2).timeout.connect(fx.queue_free)
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p == null or p.dead or p.vehicle != null:
			continue
		if Vector2(p.global_position.x - _aim.x, p.global_position.z - _aim.z).length() < 2.0 and absf(p.global_position.y - _aim.y) < 3.0:
			p.kill("Drone strike")
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v != null and not v.wrecked and Vector2(v.global_position.x - _aim.x, v.global_position.z - _aim.z).length() < 3.2:
			v.wreck("Drone strike")
