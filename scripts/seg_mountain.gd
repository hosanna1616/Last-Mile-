class_name SegMountain
extends RefCounted
## Chapter 5: the ascent. Three switchback legs (each climbs 18 m) with rockfall.
## Leg 0: x 840..900, z -11..11  (rises east,  y 0 -> 18)
## Leg 1: x 840..900, z -33..-11 (rises west,  y 18 -> 36)
## Leg 2: x 840..900, z -55..-33 (rises east,  y 36 -> 54)
## Summit plateau: x 900..990, z -80..-33 at y 54.


static func build(w: WorldBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	var rock := Mats.rock(Color(0.3, 0.29, 0.3), Color(0.62, 0.56, 0.5), 0.045, 1.1, 0.45)
	var path := Mats.rock(Color(0.5, 0.42, 0.34), Color(0.66, 0.57, 0.46), 0.1, 0.3, 0.0)

	# foreground ground around the mountain
	w.solid(Vector3(1010, -1.0, -40), Vector3(240, 2, 400), Mats.grass(Color(0.18, 0.32, 0.13), Color(0.3, 0.42, 0.18)))

	# leg 0
	w.wedge(Vector3(870, 9, 0), Vector3(60, 18, 22), path)
	# platform A
	w.solid(Vector3(908, 9, -11), Vector3(16, 18, 44), rock)
	w.solid(Vector3(908, 18.05, -11), Vector3(16, 0.1, 44), path, false)
	# leg 1 (base block + flipped wedge)
	w.solid(Vector3(870, 9, -22), Vector3(60, 18, 22), rock)
	w.wedge(Vector3(870, 27, -22), Vector3(60, 18, 22), path, true)
	# platform B
	w.solid(Vector3(832, 18, -33), Vector3(16, 36, 44), rock)
	w.solid(Vector3(832, 36.05, -33), Vector3(16, 0.1, 44), path, false)
	# leg 2
	w.solid(Vector3(870, 18, -44), Vector3(60, 36, 22), rock)
	w.wedge(Vector3(870, 45, -44), Vector3(60, 18, 22), path)
	# summit block
	w.solid(Vector3(945, 27, -56.5), Vector3(90, 54, 47), rock)

	# guard rails along the open edges (wooden fence that follows the slope)
	_rail(w, Vector3(840, 0.0, 11.0), Vector3(900, 18.0, 11.0))
	_rail(w, Vector3(900, 18.0, 11.0), Vector3(916, 18.0, 11.0))
	_rail(w, Vector3(916, 18.0, 11.0), Vector3(916, 18.0, -33.0))
	_rail(w, Vector3(916, 18.0, -33.0), Vector3(900, 18.0, -33.0))
	_rail(w, Vector3(900, 18.0, -33.0), Vector3(900, 18.0, -33.0))
	_rail(w, Vector3(824, 36.0, -11.0), Vector3(840, 36.0, -11.0))
	_rail(w, Vector3(824, 36.0, -11.0), Vector3(824, 36.0, -55.0))
	_rail(w, Vector3(824, 36.0, -55.0), Vector3(840, 36.0, -55.0))
	_rail(w, Vector3(840, 36.0, -55.0), Vector3(900, 54.0, -55.0))

	# flags / cairns marking the trail
	for i in 6:
		var x := 850.0 + i * 10.0
		_flag(w, Vector3(x, (x - 840.0) * 0.3, 9.6))
		_flag(w, Vector3(x, 18.0 + (900.0 - x) * 0.3, -31.6))
		_flag(w, Vector3(x, 36.0 + (x - 840.0) * 0.3, -53.6))

	# the camp is watched by a lion; snakes in the grass
	w.hostile_specs.append({"type": "lion", "pos": Vector3(838, 0.2, 18)})
	for sp in [Vector3(846, 0.2, 15), Vector3(826, 0.2, -3), Vector3(818, 0.2, 12)]:
		w.hostile_specs.append({"type": "snake", "pos": sp})
	# base camp at the foot of the trail
	var tent := PrismMesh.new()
	tent.size = Vector3(4.2, 2.6, 3.6)
	var tn := MeshInstance3D.new()
	tn.mesh = tent
	tn.material_override = Mats.matte(Color(0.9, 0.42, 0.1), 0.8)
	tn.position = Vector3(832, 1.3, 20)
	w.add_child(tn)
	w.solid(Vector3(826.5, 0.25, 22), Vector3(0.9, 0.5, 0.9), Mats.rock(Color(0.2, 0.2, 0.2), Color(0.35, 0.3, 0.28)), false)
	w.omni(Vector3(826.5, 1.2, 22), Color(1.0, 0.55, 0.2), 3.0, 12.0)
	var fire := CPUParticles3D.new()
	fire.position = Vector3(826.5, 0.5, 22)
	fire.amount = 24
	fire.lifetime = 0.9
	fire.direction = Vector3.UP
	fire.spread = 14.0
	fire.initial_velocity_min = 1.2
	fire.initial_velocity_max = 2.4
	fire.gravity = Vector3(0, 0.5, 0)
	var fm := SphereMesh.new()
	fm.radius = 0.12
	fm.height = 0.24
	fm.material = Mats.emissive(Color(1.0, 0.5, 0.1), 5.0)
	fire.mesh = fm
	w.add_child(fire)
	var sign := w.solid(Vector3(838, 1.6, 12.8), Vector3(3.6, 1.6, 0.2), Mats.wood(Color(0.35, 0.24, 0.14)), false)
	w.label3d(sign, "SUMMIT  54 m\nWATCH FOR ROCKFALL", Vector3(0, 0, 0.12), 52, Color(1.0, 0.92, 0.7), 0.01)
	w.solid(Vector3(838, 0.6, 12.8), Vector3(0.2, 1.2, 0.2), Mats.wood(Color(0.3, 0.2, 0.12)), false)

	# pines on the lower slopes
	for i in 34:
		var px := rng.randf_range(830.0, 1000.0)
		var pz := rng.randf_range(16.0, 90.0)
		if px > 828.0 and px < 840.0 and pz < 26.0:
			continue
		w.pine(Vector3(px, 0.0, pz), rng.randf_range(7.0, 13.0), Color(0.08, 0.24, 0.12))
	for i in 12:
		w.pine(Vector3(rng.randf_range(920.0, 1000.0), 0.0, rng.randf_range(-130.0, -90.0)), rng.randf_range(9.0, 15.0), Color(0.07, 0.22, 0.11))
	# boulders strewn about
	var bmat := Mats.rock(Color(0.3, 0.29, 0.3), Color(0.56, 0.5, 0.46), 0.1, 0.6, 0.4)
	for i in 14:
		var s := rng.randf_range(1.2, 3.2)
		var b := w.solid(Vector3(rng.randf_range(836.0, 930.0), s * 0.4, rng.randf_range(14.0, 60.0)), Vector3(s, s * 0.8, s * 1.1), bmat)
		b.rotation_degrees = Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 180), rng.randf_range(-12, 12))

	# rockfall lanes (downhill direction of each leg)
	w.boulder_specs.append({"x_from": 897.0, "x_to": 843.0, "z0": -9.0, "z1": 9.0, "y_from": 17.1, "dy_dx": 0.3, "period": 5.5})
	w.boulder_specs.append({"x_from": 843.0, "x_to": 897.0, "z0": -31.0, "z1": -13.0, "y_from": 35.1, "dy_dx": -0.3, "period": 5.0})
	w.boulder_specs.append({"x_from": 897.0, "x_to": 843.0, "z0": -53.0, "z1": -35.0, "y_from": 53.1, "dy_dx": 0.3, "period": 4.6})

	w.chapter_starts.append({"pos": Vector3(830.0, 0.1, 6.0), "crate": Vector3(833.0, 0.6, 7.0)})


## A wooden fence run from a to b following the slope.
static func _rail(w: WorldBuilder, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.5:
		return
	var body := StaticBody3D.new()
	body.collision_layer = Box.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.3, 1.6, len)
	cs.shape = bs
	body.add_child(cs)
	var wood := Mats.wood(Color(0.36, 0.25, 0.15))
	var mid := (a + b) * 0.5
	w.add_child(body)
	body.transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), mid + Vector3(0, 0.8, 0))
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.12, 0.14, len)
	top.mesh = tm
	top.material_override = wood
	top.position = Vector3(0, 0.55, 0)
	body.add_child(top)
	var mid_r := MeshInstance3D.new()
	mid_r.mesh = tm
	mid_r.material_override = wood
	mid_r.position = Vector3(0, 0.1, 0)
	body.add_child(mid_r)
	var n := int(len / 3.0) + 1
	for i in n + 1:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.18, 1.5, 0.18)
		post.mesh = pm
		post.material_override = wood
		post.position = Vector3(0, 0.0, -len * 0.5 + len * float(i) / float(n))
		body.add_child(post)


static func _flag(w: WorldBuilder, pos: Vector3) -> void:
	w.cylinder(pos + Vector3(0, 1.6, 0), 0.05, 3.2, Mats.wood(Color(0.3, 0.2, 0.12)), false)
	var f := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.5, 0.03)
	f.mesh = bm
	f.material_override = Mats.emissive(Color(1.0, 0.45, 0.08), 1.2)
	f.position = pos + Vector3(0.5, 2.9, 0)
	w.add_child(f)
