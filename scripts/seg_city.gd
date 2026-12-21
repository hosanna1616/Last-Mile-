class_name SegCity
extends RefCounted
## Chapter 0-1: the depot yard and the downtown avenue (x -70 .. 250).
## Avenue lanes (z): -7.5 / -2.5 drive WEST (oncoming), 2.5 / 7.5 drive EAST.

const CROSS := [90.0, 150.0, 210.0]


static func _near_cross(x: float, w: float) -> bool:
	for c in CROSS:
		if absf(x - c) < 7.0 + w * 0.5 + 2.0:
			return true
	return false


static func build(w: WorldBuilder) -> void:
	var P := Loadout.get_env()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	# ---- ground, avenue and cross streets -----------------------------------
	var ground_mat := Mats.concrete(Color(0.42, 0.42, 0.43))
	w.solid(Vector3(90, -1.0, 0), Vector3(320, 2, 200), ground_mat)
	w.solid(Vector3(90, 0.02, 0), Vector3(320, 0.04, 20), Mats.road(false, 0.0, 10.0, 5.0), false)
	for c in CROSS:
		for s in [1.0, -1.0]:
			w.solid(Vector3(c, 0.025, s * 40.0), Vector3(14, 0.04, 60), Mats.road(true, c, 7.0, 99.0), false)
	# sidewalks (flat, lighter) either side of the avenue
	var walk := Mats.concrete(Color(0.62, 0.61, 0.6))
	for s in [1.0, -1.0]:
		w.solid(Vector3(90, 0.015, s * 14.0), Vector3(320, 0.03, 8), walk, false)

	# ---- depot yard ---------------------------------------------------------
	w.solid(Vector3(-25, 0.015, 4), Vector3(70, 0.03, 32), Mats.asphalt(Color(0.14, 0.14, 0.15)), false)
	var wh := w.solid(Vector3(-28, 7, -34), Vector3(46, 14, 26), Mats.facade(Color(0.36, 0.38, 0.42), 0.0, 3.0, 1.0, 7.0))
	w.solid(Vector3(-28, 14.4, -34), Vector3(47, 0.8, 27), Mats.matte(Color(0.12, 0.13, 0.15)), false)
	for x in [-42.0, -28.0, -14.0]:
		w.solid(Vector3(x, 2.6, -20.9), Vector3(7, 5.2, 0.3), Mats.matte(Color(0.2, 0.22, 0.26)), false)
		w.solid(Vector3(x, 5.4, -20.7), Vector3(7.4, 0.35, 0.4), Mats.emissive(Color(1.0, 0.55, 0.1), 3.5), false)
	var sign := w.solid(Vector3(-28, 11.0, -20.8), Vector3(22, 2.2, 0.3), Mats.matte(Color(0.05, 0.06, 0.08)), false)
	w.label3d(sign, "LAST MILE  LOGISTICS", Vector3(0, 0, 0.2), 90, Color(0.2, 0.95, 0.95), 0.016)
	var cont_cols := [Color(0.75, 0.22, 0.16), Color(0.15, 0.4, 0.55), Color(0.85, 0.55, 0.12), Color(0.2, 0.45, 0.3), Color(0.5, 0.52, 0.56)]
	var ci := 0
	for p in [Vector2(-56, -8), Vector2(-56, -14), Vector2(-50, -10), Vector2(8, -10), Vector2(8, -17), Vector2(14, -12)]:
		var h := 2.6
		var stack := 1 if p.y > -9 or p.x > 0 else 1
		w.solid(Vector3(p.x, h * 0.5, p.y), Vector3(6.2, h, 2.5), Mats.paint(cont_cols[ci % 5], 0.2, 0.55))
		if ci % 2 == 0:
			w.solid(Vector3(p.x, h * 1.5, p.y), Vector3(6.2, h, 2.5), Mats.paint(cont_cols[(ci + 2) % 5], 0.2, 0.55))
		ci += stack
	# pallets, drums, cones
	for p in [Vector2(-34, -12), Vector2(-33, -10.5), Vector2(-4, -12)]:
		w.solid(Vector3(p.x, 0.4, p.y), Vector3(1.3, 0.8, 1.3), Mats.wood(Color(0.55, 0.4, 0.22)))
	for p in [Vector2(-20, -8), Vector2(-19, -8.8), Vector2(0, 14.5)]:
		w.cylinder(Vector3(p.x, 0.55, p.y), 0.42, 1.1, Mats.paint(Color(0.15, 0.35, 0.7), 0.4, 0.4))
	# yard floodlights + warm bay lights
	for x in [-50.0, -30.0, -10.0, 8.0]:
		w.lamp_post(Vector3(x, 0, 13.5), 9.0, Color(1.0, 0.82, 0.55), -1.0 if x < -20 else 1.0, x == -30.0)
	# fence along the south edge of the yard
	for i in 18:
		w.solid(Vector3(-58 + i * 3.4, 0.9, 20.6), Vector3(3.3, 1.8, 0.1), Mats.metal(Color(0.3, 0.32, 0.35), 0.5), false)
	for i in 19:
		w.solid(Vector3(-59.7 + i * 3.4, 0.95, 20.6), Vector3(0.12, 1.9, 0.12), Mats.metal(Color(0.2, 0.2, 0.22), 0.5), false)

	# ---- downtown buildings -------------------------------------------------
	var walls := [Color(0.62, 0.6, 0.58), Color(0.48, 0.5, 0.55), Color(0.72, 0.64, 0.55), Color(0.36, 0.4, 0.46), Color(0.8, 0.78, 0.74), Color(0.3, 0.33, 0.38)]
	var neon := [Color(1.0, 0.25, 0.55), Color(0.15, 0.9, 0.95), Color(1.0, 0.65, 0.12), Color(0.55, 0.4, 1.0), Color(0.3, 1.0, 0.5)]
	var seed_i := 0
	for s in [1.0, -1.0]:
		var x := 42.0
		while x < 240.0:
			var width := rng.randf_range(20.0, 28.0)
			if _near_cross(x + width * 0.5, width):
				x += 6.0
				continue
			var height := rng.randf_range(24.0, 78.0)
			var depth := rng.randf_range(22.0, 30.0)
			var cx := x + width * 0.5
			var near_z: float = s * 20.0
			var cz: float = near_z + s * depth * 0.5
			var wall: Color = walls[rng.randi() % walls.size()]
			var mat := Mats.facade(wall, P["lit"], float(seed_i) * 3.7, P["glow"])
			w.solid(Vector3(cx, height * 0.5, cz), Vector3(width, height, depth), mat)
			_roof(w, rng, Vector3(cx, height, cz), Vector2(width, depth), height > 55.0)
			# shopfront: glass + neon band facing the avenue
			var face_z: float = s * 19.85
			w.solid(Vector3(cx, 1.9, face_z), Vector3(width * 0.88, 3.4, 0.25), Mats.emissive(Color(1.0, 0.78, 0.5), 0.9), false)
			var ncol: Color = neon[rng.randi() % neon.size()]
			w.solid(Vector3(cx, 4.3, face_z), Vector3(width * 0.7, 0.45, 0.3), Mats.emissive(ncol, 3.2), false)
			w.solid(Vector3(cx, 3.75, s * 19.4), Vector3(width * 0.9, 0.14, 1.3), Mats.matte(Color(0.1, 0.1, 0.12)), false)
			seed_i += 1
			x += width + rng.randf_range(2.0, 6.0)
		# far skyline row (visual only)
		x = 20.0
		while x < 290.0:
			var wd := rng.randf_range(24.0, 40.0)
			var hh := rng.randf_range(70.0, 190.0)
			var zz: float = s * rng.randf_range(78.0, 125.0)
			var m2 := Mats.facade(walls[rng.randi() % walls.size()].darkened(0.1), P["lit"] + 0.15, float(seed_i) * 1.3, P["glow"], 4.2)
			w.solid(Vector3(x + wd * 0.5, hh * 0.5, zz), Vector3(wd, hh, wd * 0.9), m2, false)
			seed_i += 1
			x += wd + rng.randf_range(4.0, 22.0)

	# ---- street furniture ---------------------------------------------------
	var x2 := 36.0
	while x2 < 246.0:
		for s in [1.0, -1.0]:
			var is_cross := _near_cross(x2, 1.0)
			if not is_cross:
				w.lamp_post(Vector3(x2, 0, s * 11.4), 8.0, Color(1.0, 0.84, 0.58), -s, int(x2 / 24.0) % 3 == 0)
				w.tree(Vector3(x2 + 12.0, 0, s * 12.4), rng.randf_range(4.6, 6.2), Color(0.24, 0.42, 0.18))
		x2 += 24.0
	for c in CROSS:
		_traffic_light(w, Vector3(c - 8.5, 0, 10.8))
		_traffic_light(w, Vector3(c + 8.5, 0, -10.8))
		# zebra crossings on the avenue
		for i in 8:
			for xs in [-9.0, 9.0]:
				w.solid(Vector3(c + xs, 0.05, -8.4 + i * 2.4), Vector3(3.0, 0.02, 1.2), Mats.emissive(Color(0.88, 0.88, 0.84), 0.15), false)
	# bus shelters, benches, hydrants
	for p in [Vector2(70, 12.2), Vector2(176, -12.2)]:
		_shelter(w, Vector3(p.x, 0, p.y), signf(p.y))

	# billboard over the avenue + pedestrian bridge (visual landmark)
	var bridge_x := 118.0
	w.solid(Vector3(bridge_x, 9.0, 0), Vector3(5.0, 0.6, 28.0), Mats.concrete(Color(0.5, 0.5, 0.52)), false)
	for s in [1.0, -1.0]:
		w.solid(Vector3(bridge_x, 4.5, s * 13.5), Vector3(1.6, 9, 1.6), Mats.concrete(Color(0.5, 0.5, 0.52)), true)
		w.solid(Vector3(bridge_x - 2.4, 10.1, s * 0.0), Vector3(0.12, 1.5, 28.0), Mats.glass(Color(0.2, 0.3, 0.35), 0.4), false)
		w.solid(Vector3(bridge_x + 2.4, 10.1, s * 0.0), Vector3(0.12, 1.5, 28.0), Mats.glass(Color(0.2, 0.3, 0.35), 0.4), false)
	var ad := w.solid(Vector3(bridge_x, 12.5, 0), Vector3(0.4, 4.0, 14.0), Mats.matte(Color(0.04, 0.05, 0.08)), false)
	w.label3d(ad, "WELCOME TO\nTHE LAST MILE", Vector3(-0.3, 0, 0), 90, Color(0.3, 0.95, 1.0), 0.013).rotation.y = -PI * 0.5

	# ---- spawns / specs -----------------------------------------------------
	w.crate_spawn = Vector3(-24.0, 0.6, 7.0)
	w.player_spawns = [Vector3(-30.0, 0.1, 10.0), Vector3(-28.0, 0.1, 12.5), Vector3(-31.0, 0.1, 12.5)]
	w.chapter_starts.append({"pos": Vector3(-30.0, 0.1, 10.0), "crate": Vector3(-24.0, 0.6, 7.0)})
	w.chapter_starts.append({"pos": Vector3(38.0, 0.1, 12.6), "crate": Vector3(41.0, 0.6, 13.6)})
	w.vehicle_specs.append({"kind": 0, "pos": Vector3(-14.0, 0.2, 5.0), "yaw": -PI * 0.5, "color": Color(0.1, 0.7, 0.78)})
	w.vehicle_specs.append({"kind": 0, "pos": Vector3(48.0, 0.2, 14.5), "yaw": -PI * 0.5, "color": Color(0.9, 0.38, 0.08)})
	# parked cars along the kerb - walk up and press RIDE
	var pcols := [Color(0.8, 0.12, 0.1), Color(0.9, 0.9, 0.92), Color(0.1, 0.3, 0.6), Color(0.95, 0.75, 0.1), Color(0.2, 0.5, 0.3), Color(0.3, 0.3, 0.35)]
	var pi := 0
	for px in [66.0, 112.0, 172.0, 232.0]:
		w.vehicle_specs.append({"kind": 0, "pos": Vector3(px, 0.2, 12.4), "yaw": -PI * 0.5, "color": pcols[pi % 6]})
		w.vehicle_specs.append({"kind": 0, "pos": Vector3(px + 14.0, 0.2, -12.4), "yaw": PI * 0.5, "color": pcols[(pi + 3) % 6]})
		pi += 1
	for x in [60.0, 125.0, 185.0, 232.0]:
		w.drone_homes.append(Vector3(x, 8.0, rng.randf_range(-8.0, 8.0)))

	# traffic lanes
	w.traffic_specs.append({"axis": 0, "lane": -7.5, "dir": -1.0, "speed": [12.0, 15.0], "a": 44.0, "b": 252.0, "count": 6})
	w.traffic_specs.append({"axis": 0, "lane": -2.5, "dir": -1.0, "speed": [10.0, 13.0], "a": 44.0, "b": 252.0, "count": 5})
	w.traffic_specs.append({"axis": 0, "lane": 2.5, "dir": 1.0, "speed": [8.0, 10.0], "a": 44.0, "b": 252.0, "count": 4})
	w.traffic_specs.append({"axis": 0, "lane": 7.5, "dir": 1.0, "speed": [7.0, 9.0], "a": 44.0, "b": 252.0, "count": 4})
	for c in CROSS:
		w.traffic_specs.append({"axis": 1, "lane": c - 3.5, "dir": 1.0, "speed": [9.0, 12.0], "a": -70.0, "b": 70.0, "count": 2})
		w.traffic_specs.append({"axis": 1, "lane": c + 3.5, "dir": -1.0, "speed": [9.0, 12.0], "a": -70.0, "b": 70.0, "count": 2})


static func _roof(w: WorldBuilder, rng: RandomNumberGenerator, top: Vector3, size: Vector2, tall: bool) -> void:
	var dark := Mats.matte(Color(0.1, 0.11, 0.13))
	w.solid(top + Vector3(0, 0.3, 0), Vector3(size.x + 0.4, 0.6, size.y + 0.4), dark, false)
	for i in rng.randi_range(2, 4):
		var p := top + Vector3(rng.randf_range(-size.x * 0.35, size.x * 0.35), 1.1, rng.randf_range(-size.y * 0.35, size.y * 0.35))
		w.solid(p, Vector3(rng.randf_range(1.6, 3.2), 1.6, rng.randf_range(1.6, 3.0)), Mats.metal(Color(0.5, 0.52, 0.55), 0.5), false)
	if tall:
		var a := w.solid(top + Vector3(0, 6.5, 0), Vector3(0.18, 12.0, 0.18), Mats.metal(Color(0.7, 0.7, 0.72), 0.3), false)
		w.solid(top + Vector3(0, 12.6, 0), Vector3(0.5, 0.5, 0.5), Mats.emissive(Color(1.0, 0.1, 0.05), 6.0), false)


static func _traffic_light(w: WorldBuilder, pos: Vector3) -> void:
	var metal := Mats.metal(Color(0.1, 0.11, 0.12), 0.45)
	w.cylinder(pos + Vector3(0, 2.6, 0), 0.07, 5.2, metal, false)
	var head := w.solid(pos + Vector3(0, 5.0, 0), Vector3(0.5, 1.5, 0.45), metal, false)
	for i in 3:
		var col: Color = [Color(1.0, 0.1, 0.05), Color(1.0, 0.75, 0.05), Color(0.1, 1.0, 0.3)][i]
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.3
		m.mesh = sm
		m.material_override = Mats.emissive(col, 3.0 if i == 0 else 0.6)
		m.position = Vector3(0, 0.45 - i * 0.45, 0.22)
		head.add_child(m)


static func _shelter(w: WorldBuilder, pos: Vector3, side: float) -> void:
	var m := Mats.metal(Color(0.15, 0.17, 0.2), 0.4)
	w.solid(pos + Vector3(0, 2.6, 0), Vector3(5.0, 0.12, 2.2), m, false)
	for x in [-2.3, 2.3]:
		w.solid(pos + Vector3(x, 1.3, 0), Vector3(0.1, 2.6, 2.0), Mats.glass(Color(0.4, 0.6, 0.7), 0.35), false)
	w.solid(pos + Vector3(0, 0.5, side * 0.9), Vector3(3.0, 0.1, 0.5), Mats.wood(Color(0.5, 0.35, 0.2)), true)
	w.solid(pos + Vector3(0, 1.6, -side * 0.95), Vector3(3.6, 2.2, 0.1), Mats.emissive(Color(0.4, 0.8, 1.0), 1.6), false)
