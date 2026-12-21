class_name Traffic
extends Node3D
## City traffic. Kinematic cars loop along lanes (avenue + cross streets). Anyone
## on foot who is clipped dies; a vehicle that is clipped is wrecked.

var _cars: Array[Dictionary] = []


func setup(specs: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var colors := [Color(0.95, 0.75, 0.1), Color(0.15, 0.3, 0.7), Color(0.75, 0.12, 0.12), Color(0.85, 0.85, 0.88),
		Color(0.1, 0.1, 0.12), Color(0.2, 0.55, 0.35), Color(0.55, 0.15, 0.55), Color(0.9, 0.45, 0.1)]
	for spec in specs:
		var a: float = spec["a"]
		var b: float = spec["b"]
		var count: int = spec["count"]
		var slot := (b - a) / float(count)
		for i in count:
			var car := Node3D.new()
			var big := rng.randf() < 0.22
			if big:
				car.add_child(_truck(colors[rng.randi() % colors.size()]))
			else:
				car.add_child(Vehicle.make_visual(0, colors[rng.randi() % colors.size()]))
			var along := a + slot * (float(i) + rng.randf_range(0.15, 0.85))
			var dir: float = spec["dir"]
			var lane: float = spec["lane"]
			var axis: int = spec["axis"]
			if axis == 0:
				car.position = Vector3(along, 0.0, lane)
				car.rotation.y = -dir * PI * 0.5
			else:
				car.position = Vector3(lane, 0.0, along)
				car.rotation.y = PI if dir > 0.0 else 0.0
			add_child(car)
			var sp: Array = spec["speed"]
			_cars.append({"node": car, "axis": axis, "dir": dir, "lane": lane, "a": a, "b": b, "along": along,
				"speed": rng.randf_range(sp[0], sp[1]), "honk": 0.0, "big": big})


func _truck(color: Color) -> Node3D:
	var root := Node3D.new()
	var cab := Vehicle.make_visual(0, color)
	root.add_child(cab)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.1, 2.2, 4.0)
	box.mesh = bm
	box.material_override = Mats.paint(Color(0.92, 0.92, 0.9), 0.1, 0.5)
	box.position = Vector3(0, 2.2, 1.2)
	root.add_child(box)
	return root


func _physics_process(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("players")
	var vehicles := get_tree().get_nodes_in_group("vehicles")
	var boxes := get_tree().get_nodes_in_group("boxes")
	for c in _cars:
		var car: Node3D = c["node"]
		var d: float = c["dir"]
		c["along"] += d * c["speed"] * delta
		if c["along"] > c["b"]:
			c["along"] = c["a"]
		elif c["along"] < c["a"]:
			c["along"] = c["b"]
		if c["axis"] == 0:
			car.position.x = c["along"]
		else:
			car.position.z = c["along"]
		# only test when a courier is anywhere near (cheap broad phase)
		var near := false
		for n in players:
			if car.global_position.distance_to((n as Node3D).global_position) < 40.0:
				near = true
				break
		if not near:
			continue
		c["honk"] = maxf(0.0, c["honk"] - delta)
		var inv := car.global_transform.affine_inverse()
		for n in players:
			var p := n as Player
			if p == null or p.dead or p.vehicle != null:
				continue
			var l: Vector3 = inv * p.global_position
			if c["honk"] <= 0.0 and absf(l.x) < 2.0 and l.z < 0.0 and l.z > -16.0:
				c["honk"] = 3.0
				Sfx.play("honk", randf_range(0.9, 1.1), -4.0)
			if absf(l.x) < 1.35 and absf(l.z) < 2.7 and l.y > -0.6 and l.y < 2.2:
				p.kill("Hit by a car")
		for n in vehicles:
			var v := n as Vehicle
			if v == null or v.wrecked:
				continue
			var lv: Vector3 = inv * v.global_position
			if absf(lv.x) < 2.0 and absf(lv.z) < 4.2 and absf(lv.y) < 2.5:
				v.wreck("Crashed into traffic")
		for n in boxes:
			var b := n as Box
			if b == null or b.is_held:
				continue
			var lb: Vector3 = inv * b.global_position
			if absf(lb.x) < 1.6 and absf(lb.z) < 2.9 and lb.y < 2.0 and lb.y > -1.5 and Time.get_ticks_msec() > int(b.get_meta("hit_ms", 0)):
				b.set_meta("hit_ms", Time.get_ticks_msec() + 900)
				b.apply_central_impulse(Vector3(d * 9.0, 5.0, 3.0) * b.mass)
				Sfx.play("hit")
