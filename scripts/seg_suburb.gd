class_name SegSuburb
extends RefCounted
## Chapter 3: a quiet cul-de-sac. The neighbours are furious (x 450 .. 600).


static func build(w: WorldBuilder) -> void:
	var P := Loadout.get_env()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var lawn := Mats.grass(Color(0.2, 0.38, 0.12), Color(0.34, 0.5, 0.16))
	w.solid(Vector3(530, -1.0, 0), Vector3(160, 2, 200), lawn)
	w.solid(Vector3(530, 0.02, 0), Vector3(160, 0.04, 12), Mats.road(false, 0.0, 6.0, 99.0), false)
	var walk := Mats.concrete(Color(0.66, 0.64, 0.6))
	for s in [1.0, -1.0]:
		w.solid(Vector3(530, 0.02, s * 8.0), Vector3(160, 0.04, 3.2), walk, false)

	var walls := [Color(0.88, 0.82, 0.7), Color(0.72, 0.8, 0.86), Color(0.86, 0.72, 0.68), Color(0.74, 0.82, 0.7), Color(0.92, 0.9, 0.84), Color(0.6, 0.64, 0.7)]
	var roofs := [Color(0.22, 0.2, 0.22), Color(0.4, 0.18, 0.14), Color(0.25, 0.28, 0.32), Color(0.3, 0.24, 0.2)]
	var xs := [470.0, 492.0, 514.0, 536.0, 558.0, 580.0]
	var styles := 0
	for s in [1.0, -1.0]:
		for i in xs.size():
			var x: float = xs[i] + (4.0 if s < 0.0 else 0.0)
			var size := Vector3(rng.randf_range(10.0, 13.0), rng.randf_range(5.6, 7.0), rng.randf_range(9.0, 11.0))
			_house(w, Vector3(x, 0, s * 26.0), size, walls[rng.randi() % walls.size()], roofs[rng.randi() % roofs.size()], s, P["lit"])
			# front fence + hedges with a gap at the path
			_fence(w, x, s, size.x)
			# trees and flower beds
			w.tree(Vector3(x - size.x * 0.5 - 3.0, 0, s * rng.randf_range(15.0, 20.0)), rng.randf_range(5.0, 7.0), Color(0.2, 0.4, 0.15))
			_flowers(w, rng, Vector3(x + size.x * 0.5 - 1.5, 0.0, s * 17.0))
			# mailbox
			w.solid(Vector3(x + 3.5, 0.5, s * 10.2), Vector3(0.14, 1.0, 0.14), Mats.wood(Color(0.3, 0.22, 0.15)), false)
			w.solid(Vector3(x + 3.5, 1.1, s * 10.2), Vector3(0.5, 0.35, 0.35), Mats.paint(Color(0.15, 0.25, 0.55), 0.3, 0.4), false)
			# neighbour waiting on the lawn
			w.hostile_specs.append({"type": "neighbor", "pos": Vector3(x + 1.5, 0.2, s * 15.0), "style": styles % 5})
			styles += 1
			# driveway parked car (decor)
			if i % 2 == 0:
				# a real, drivable parked car (press E / G or the RIDE button next to it)
				w.vehicle_specs.append({"kind": 0, "pos": Vector3(x - size.x * 0.5 - 1.6, 0.2, s * 20.0), "yaw": 0.0 if s > 0.0 else PI,
					"color": [Color(0.7, 0.1, 0.1), Color(0.85, 0.85, 0.88), Color(0.12, 0.22, 0.45)][rng.randi() % 3]})
	# the village is wild: snakes in the gardens, giraffes grazing behind the houses
	var si := 0
	for sx in [478.0, 508.0, 540.0, 570.0, 592.0]:
		w.hostile_specs.append({"type": "snake", "pos": Vector3(sx, 0.2, 11.0 if si % 2 == 0 else -11.0)})
		si += 1
	for gp in [Vector3(500, 0.2, -52), Vector3(536, 0.2, -60), Vector3(566, 0.2, 54)]:
		w.hostile_specs.append({"type": "giraffe", "pos": gp})
	# street lamps
	for x in [462.0, 492.0, 522.0, 552.0, 582.0]:
		for s in [1.0, -1.0]:
			w.lamp_post(Vector3(x, 0, s * 9.4), 6.0, Color(1.0, 0.82, 0.55), -s, true)
	# stop sign / welcome board
	var board := w.solid(Vector3(452, 2.4, 10.5), Vector3(5.0, 2.0, 0.25), Mats.wood(Color(0.32, 0.22, 0.14)), false)
	w.label3d(board, "MAPLE COURT\nNeighbourhood Watch", Vector3(0, 0, 0.16), 56, Color(0.95, 0.92, 0.8), 0.011)
	w.solid(Vector3(450.5, 1.2, 10.5), Vector3(0.2, 2.4, 0.2), Mats.wood(Color(0.25, 0.18, 0.12)), false)
	# gateway to the river
	var gate := w.solid(Vector3(598, 6.0, 0), Vector3(1.2, 1.0, 16.0), Mats.wood(Color(0.3, 0.2, 0.12)), false)
	w.label3d(gate, "RED CANYON RIVER  >>", Vector3(0.65, 0, 0), 70, Color(1.0, 0.8, 0.5), 0.012).rotation.y = PI * 0.5
	for s in [1.0, -1.0]:
		w.solid(Vector3(598, 3.0, s * 8.0), Vector3(1.2, 6.0, 1.2), Mats.wood(Color(0.3, 0.2, 0.12)), true)

	for x in [520.0, 575.0]:
		w.drone_homes.append(Vector3(x, 9.0, rng.randf_range(-6.0, 6.0)))
	w.chapter_starts.append({"pos": Vector3(453.0, 0.1, 2.0), "crate": Vector3(456.0, 0.6, 3.0)})
	w.vehicle_specs.append({"kind": 0, "pos": Vector3(459.0, 0.2, -3.0), "yaw": -PI * 0.5, "color": Color(0.1, 0.7, 0.78)})


static func _house(w: WorldBuilder, base: Vector3, size: Vector3, wall: Color, roof: Color, s: float, lit: float) -> void:
	var body := w.solid(base + Vector3(0, size.y * 0.5, 0), size, Mats.matte(wall, 0.9))
	var prism := PrismMesh.new()
	prism.size = Vector3(size.z + 1.2, 3.2, size.x + 1.4)
	var rm := w.add_mesh(body, prism, Vector3(0, size.y * 0.5 + 1.6, 0), Mats.matte(roof, 0.8))
	rm.rotation.y = PI * 0.5
	var front := -s * (size.z * 0.5 + 0.03)
	# door
	w.add_mesh(body, w.box_mesh(Vector3(1.3, 2.3, 0.12)), Vector3(size.x * 0.2, -size.y * 0.5 + 1.15, front), Mats.paint(Color(0.35, 0.12, 0.1), 0.0, 0.5))
	w.add_mesh(body, w.box_mesh(Vector3(1.8, 0.2, 0.9)), Vector3(size.x * 0.2, -size.y * 0.5 + 0.1, front - s * 0.4), Mats.concrete(Color(0.6, 0.6, 0.6)))
	# windows (warm glow when it is late)
	var glow := 0.5 + lit * 2.2
	for wx in [-size.x * 0.28, size.x * 0.02]:
		w.add_mesh(body, w.box_mesh(Vector3(1.6, 1.4, 0.1)), Vector3(wx, 0.4 - 0.0, front), Mats.emissive(Color(1.0, 0.82, 0.55), glow))
		w.add_mesh(body, w.box_mesh(Vector3(1.9, 0.12, 0.22)), Vector3(wx, -0.35, front - s * 0.05), Mats.matte(Color(0.95, 0.95, 0.92)))
	# garage
	w.add_mesh(body, w.box_mesh(Vector3(3.0, 2.3, 0.1)), Vector3(size.x * 0.0 - size.x * 0.32, -size.y * 0.5 + 1.15, front), Mats.matte(Color(0.84, 0.84, 0.82)))
	# chimney
	w.add_mesh(body, w.box_mesh(Vector3(0.9, 2.4, 0.9)), Vector3(size.x * 0.3, size.y * 0.5 + 2.4, 0), Mats.concrete(Color(0.45, 0.2, 0.15)))


static func _fence(w: WorldBuilder, x: float, s: float, width: float) -> void:
	var white := Mats.matte(Color(0.94, 0.94, 0.92), 0.7)
	# two fence runs with a gap in the middle for the path
	for off in [-width * 0.5 - 1.0, width * 0.5 + 1.0]:
		var half := width * 0.5 - 1.8
		var cx: float = x + off * 0.5 - (width * 0.25 if off < 0 else -width * 0.25) * 0.0
		var seg_x := x + (-1.0 if off < 0 else 1.0) * (width * 0.25 + 1.4)
		w.solid(Vector3(seg_x, 0.5, s * 12.0), Vector3(maxf(half, 2.0), 1.0, 0.12), white)
		var n := int(maxf(half, 2.0) / 0.6)
		for i in n:
			w.solid(Vector3(seg_x - maxf(half, 2.0) * 0.5 + i * 0.6 + 0.3, 0.62, s * 12.0), Vector3(0.14, 1.24, 0.1), white, false)
	# hedge on the side
	w.solid(Vector3(x - width * 0.5 - 2.4, 0.85, s * 13.0), Vector3(1.0, 1.7, 10.0), Mats.foliage(Color(0.1, 0.3, 0.1)))


static func _flowers(w: WorldBuilder, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var cols := [Color(0.9, 0.2, 0.4), Color(0.95, 0.8, 0.15), Color(0.6, 0.35, 0.9), Color(1.0, 0.95, 0.95)]
	w.solid(pos + Vector3(0, 0.18, 0), Vector3(3.0, 0.36, 1.0), Mats.wood(Color(0.3, 0.2, 0.12)), false)
	for i in 8:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.3
		m.mesh = sm
		m.material_override = Mats.matte(cols[rng.randi() % cols.size()], 0.6)
		m.position = pos + Vector3(-1.2 + i * 0.34, 0.5, rng.randf_range(-0.3, 0.3))
		w.add_child(m)
