class_name SegMetro
extends RefCounted
## Chapter 2: an abandoned metro line that has been reclaimed by wild animals.
## Descent ramp x 250..300, tunnel x 300..400 (floor y -10), exit ramp x 400..450.

const FLOOR_Y := -10.0
const HALF_W := 11.0


static func build(w: WorldBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var plaza := Mats.concrete(Color(0.4, 0.4, 0.41))
	var wall_mat := Mats.concrete(Color(0.3, 0.31, 0.33))
	var rock := Mats.rock(Color(0.16, 0.17, 0.19), Color(0.3, 0.29, 0.28), 0.06, 0.9, 0.0)
	var floor_mat := Mats.concrete(Color(0.2, 0.21, 0.23))

	# surface either side + roof
	for s in [1.0, -1.0]:
		w.solid(Vector3(350, -1.0, s * (HALF_W + 0.5 + 44.0)), Vector3(200, 2, 88), plaza)
	w.solid(Vector3(350, -0.5, 0), Vector3(100, 1, HALF_W * 2.0 + 1.0), rock)

	# descent trench
	w.wedge(Vector3(275, -5, 0), Vector3(50, 10, HALF_W * 2.0), floor_mat, true)
	w.wedge(Vector3(425, -5, 0), Vector3(50, 10, HALF_W * 2.0), floor_mat, false)
	for s in [1.0, -1.0]:
		w.solid(Vector3(275, -5.5, s * (HALF_W + 0.5)), Vector3(50, 11, 1), wall_mat)
		w.solid(Vector3(425, -5.5, s * (HALF_W + 0.5)), Vector3(50, 11, 1), wall_mat)
		# tunnel side walls (rock) + ceiling-height wall faces
		w.solid(Vector3(350, -5.5, s * (HALF_W + 0.5)), Vector3(100, 11, 1), rock)
	# drivable lane through the tunnel (cracked asphalt, z 0.5..9.5)
	w.solid(Vector3(350, FLOOR_Y + 0.03, 5.0), Vector3(100, 0.06, 9.0), Mats.asphalt(Color(0.13, 0.13, 0.14)), false)
	# tunnel floor
	w.solid(Vector3(350, -11.0, 0), Vector3(100, 2, HALF_W * 2.0 + 2.0), floor_mat)

	# entrance gantry
	var gantry := w.solid(Vector3(255, 5.0, 0), Vector3(1.2, 1.4, HALF_W * 2.0 + 3.0), Mats.matte(Color(0.04, 0.05, 0.07)), false)
	var gl := w.label3d(gantry, "METRO  LINE 7", Vector3(0.65, 0, 0), 80, Color(0.3, 1.0, 0.85), 0.014)
	gl.rotation.y = PI * 0.5
	for s in [1.0, -1.0]:
		w.solid(Vector3(255, 2.5, s * (HALF_W + 1.2)), Vector3(1.2, 5, 1.2), wall_mat, true)
	# warning stripes at the entrance
	w.solid(Vector3(262, 0.05, 0), Vector3(1.4, 0.03, HALF_W * 2.0), Mats.emissive(Color(1.0, 0.7, 0.0), 0.6), false)

	# rails (decor) + sleepers merged into few meshes
	for z in [-2.4, 2.4]:
		w.solid(Vector3(350, FLOOR_Y + 0.12, z), Vector3(100, 0.12, 0.14), Mats.metal(Color(0.5, 0.45, 0.4), 0.45), false)
	for i in 50:
		w.solid(Vector3(301 + i * 2.0, FLOOR_Y + 0.04, 0), Vector3(0.35, 0.07, 6.0), Mats.wood(Color(0.25, 0.18, 0.12)), false)

	# support columns
	for x in [312.0, 332.0, 352.0, 372.0, 392.0]:
		for s in [1.0, -1.0]:
			w.cylinder(Vector3(x, FLOOR_Y + 4.5, s * 8.0), 0.75, 9.0, Mats.concrete(Color(0.34, 0.34, 0.36)))
	# derelict train car
	var train := w.solid(Vector3(348, FLOOR_Y + 1.9, -5.6), Vector3(14.0, 3.8, 3.2), Mats.paint(Color(0.2, 0.28, 0.34), 0.5, 0.55))
	for i in 5:
		w.solid(Vector3(343.5 + i * 2.2, FLOOR_Y + 2.4, -3.95), Vector3(1.5, 1.1, 0.1), Mats.emissive(Color(0.9, 0.85, 0.6), 0.25), false)
	w.solid(Vector3(348, FLOOR_Y + 3.9, -5.6), Vector3(13.6, 0.3, 3.0), Mats.matte(Color(0.1, 0.11, 0.12)), false)
	# cave-in near the exit: leaves a gap on the north side
	for p in [Vector3(382, FLOOR_Y + 1.4, -4.5), Vector3(384, FLOOR_Y + 2.0, -2.2), Vector3(381, FLOOR_Y + 1.0, -8.0), Vector3(383, FLOOR_Y + 3.4, -6.0)]:
		var r := w.solid(p, Vector3(rng.randf_range(3.0, 4.6), rng.randf_range(2.4, 4.0), rng.randf_range(3.0, 4.4)), rock)
		r.rotation_degrees = Vector3(rng.randf_range(-10, 10), rng.randf_range(0, 90), rng.randf_range(-8, 8))
	# stalagmites / debris
	for i in 14:
		var x := rng.randf_range(306.0, 396.0)
		var z := rng.randf_range(-HALF_W + 1.5, HALF_W - 1.5)
		if z > 0.5 and z < 9.5:
			z = -z - 0.5            # keep the driving lane (z 0.5..9.5) free
		var h := rng.randf_range(1.2, 3.6)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = rng.randf_range(0.5, 1.0)
		cone.height = h
		cone.radial_segments = 8
		var body := StaticBody3D.new()
		body.position = Vector3(x, FLOOR_Y + h * 0.5, z)
		body.collision_layer = Box.LAYER_WORLD
		body.collision_mask = 0
		var sh := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = cone.bottom_radius * 0.6
		cyl.height = h
		sh.shape = cyl
		body.add_child(sh)
		w.add_mesh(body, cone, Vector3.ZERO, rock)
		w.add_child(body)
	for i in 16:
		var x := rng.randf_range(304.0, 398.0)
		var z := rng.randf_range(-HALF_W + 1.0, HALF_W - 1.0)
		var h := rng.randf_range(1.5, 3.4)
		var cone := CylinderMesh.new()
		cone.top_radius = rng.randf_range(0.4, 0.8)
		cone.bottom_radius = 0.04
		cone.height = h
		cone.radial_segments = 8
		w.add_mesh(w, cone, Vector3(x, -1.0 - h * 0.5, z), rock)

	# emergency lighting
	for x in [310.0, 328.0, 346.0, 364.0, 382.0, 396.0]:
		for s in [1.0, -1.0]:
			w.solid(Vector3(x, FLOOR_Y + 5.2, s * (HALF_W - 0.1)), Vector3(2.4, 0.22, 0.14), Mats.emissive(Color(1.0, 0.42, 0.12), 5.0), false)
		w.omni(Vector3(x, FLOOR_Y + 5.0, 0), Color(1.0, 0.5, 0.2), 3.2, 20.0)
	w.omni(Vector3(300, FLOOR_Y + 3.0, 0), Color(0.6, 0.8, 1.0), 2.5, 16.0)
	w.omni(Vector3(402, FLOOR_Y + 3.0, 0), Color(1.0, 0.85, 0.6), 3.0, 18.0)
	# exit sign
	var ex := w.solid(Vector3(405, FLOOR_Y + 6.0, 0), Vector3(0.3, 1.0, 5.0), Mats.emissive(Color(0.15, 1.0, 0.45), 3.0), false)
	w.label3d(ex, "EXIT >", Vector3(0.2, 0, 0), 70, Color.BLACK, 0.012).rotation.y = PI * 0.5

	# plaza trees above (cosmetic)
	for i in 10:
		w.tree(Vector3(rng.randf_range(262.0, 438.0), 0.0, (HALF_W + rng.randf_range(4.0, 30.0)) * (1.0 if i % 2 == 0 else -1.0)), rng.randf_range(4.0, 6.5), Color(0.22, 0.4, 0.17))

	# wild animals: wolf pack, boars, a bear guarding the exit, bats
	for p in [Vector3(326, FLOOR_Y + 0.5, 4.0), Vector3(330, FLOOR_Y + 0.5, -2.0), Vector3(338, FLOOR_Y + 0.5, 6.0)]:
		w.hostile_specs.append({"type": "wolf", "pos": p})
	for p in [Vector3(318, FLOOR_Y + 0.5, -7.0), Vector3(366, FLOOR_Y + 0.5, 5.5)]:
		w.hostile_specs.append({"type": "boar", "pos": p})
	w.hostile_specs.append({"type": "bear", "pos": Vector3(390, FLOOR_Y + 0.5, 3.0)})
	for p in [Vector3(314, FLOOR_Y + 5.0, 0), Vector3(344, FLOOR_Y + 5.5, 2), Vector3(372, FLOOR_Y + 5.0, -3)]:
		w.hostile_specs.append({"type": "bat", "pos": p})

	w.chapter_starts.append({"pos": Vector3(253.0, 0.1, 3.0), "crate": Vector3(256.0, 0.6, 4.0)})
	w.vehicle_specs.append({"kind": 0, "pos": Vector3(259.0, 0.2, -3.0), "yaw": -PI * 0.5, "color": Color(0.14, 0.15, 0.2)})
