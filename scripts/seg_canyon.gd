class_name SegCanyon
extends RefCounted
## Chapter 4: red-rock canyon and a turquoise river. Take the jet boat.
## River x 620..800 (z -15..15), water surface y = -2, flowing east.

const WATER_Y := -2.0
const X0 := 618.0
const X1 := 798.0
const HALF := 15.0


static func build(w: WorldBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var sand := Mats.rock(Color(0.74, 0.58, 0.36), Color(0.86, 0.7, 0.46), 0.08, 0.4, 0.0)
	var cliff := Mats.rock(Color(0.5, 0.2, 0.12), Color(0.86, 0.42, 0.22), 0.04, 1.5, 0.15)
	var cliff_dark := Mats.rock(Color(0.38, 0.14, 0.1), Color(0.7, 0.3, 0.17), 0.05, 1.7, 0.1)
	var bed := Mats.rock(Color(0.3, 0.26, 0.2), Color(0.46, 0.4, 0.3), 0.1, 0.5, 0.0)

	# river bed + banks
	w.solid(Vector3((X0 + X1) * 0.5, -7.0, 0), Vector3(X1 - X0 + 4.0, 2, HALF * 2.0 + 2.0), bed)
	w.add_water(X0 - 2.0, X1 + 2.0, -HALF, HALF, WATER_Y, Vector3(2.0, 0, 0), Color(0.16, 0.82, 0.76), Color(0.02, 0.3, 0.4))
	# shore land before/after
	w.solid(Vector3(610.5, -1.0, 0), Vector3(11, 2, 200), Mats.grass(Color(0.3, 0.42, 0.14), Color(0.48, 0.52, 0.2), Color(0.7, 0.56, 0.3)))
	w.solid(Vector3(845.0, -1.0, 0), Vector3(90, 2, 200), sand)
	# side land top (behind the cliffs)
	for s in [1.0, -1.0]:
		w.solid(Vector3((X0 + X1) * 0.5, 23.0, s * (HALF + 40.0)), Vector3(X1 - X0 + 4.0, 2, 80), cliff)

	# cliff walls: stacked, jittered layers of red sandstone
	for s in [1.0, -1.0]:
		var x := X0 - 4.0
		while x < X1 + 4.0:
			var segw := rng.randf_range(10.0, 18.0)
			var layers := 4
			var inset := 0.0
			var y := -8.0
			for l in layers:
				var lh := rng.randf_range(6.5, 9.0)
				var lw := segw * rng.randf_range(0.9, 1.15)
				var depth := 8.0 + rng.randf_range(0.0, 6.0)
				var zc: float = s * (HALF + depth * 0.5 - inset)
				var m := w.solid(Vector3(x + segw * 0.5 + rng.randf_range(-1.5, 1.5), y + lh * 0.5, zc), Vector3(lw, lh, depth), cliff if l % 2 == 0 else cliff_dark)
				m.rotation_degrees.y = rng.randf_range(-3.0, 3.0)
				y += lh
				inset += rng.randf_range(0.5, 2.6)
			# vines hanging over the lip
			if rng.randf() < 0.6:
				var vine := w.solid(Vector3(x + segw * 0.5, y - 5.0, s * (HALF - 0.1 - inset * 0.0)), Vector3(0.5, 9.0, 0.4), Mats.foliage(Color(0.14, 0.36, 0.12)), false)
			x += segw - 1.0
		# jungle on the top
		for i in 22:
			w.tree(Vector3(rng.randf_range(X0, X1), 24.0, s * rng.randf_range(HALF + 14.0, HALF + 60.0)), rng.randf_range(5.0, 8.0), Color(0.14, 0.34, 0.12), i % 3 == 0)

	# rocks to dodge (collidable), bank vegetation
	var rock_mat := Mats.rock(Color(0.28, 0.26, 0.26), Color(0.5, 0.44, 0.4), 0.12, 0.7, 0.35)
	var rock_spots := [
		Vector3(650, 0, 4.0), Vector3(662, 0, -6.0), Vector3(676, 0, 8.0), Vector3(684, 0, -2.0), Vector3(700, 0, -8.5),
		Vector3(712, 0, 5.0), Vector3(722, 0, 10.5), Vector3(728, 0, -4.0), Vector3(744, 0, 2.0), Vector3(752, 0, -9.0),
		Vector3(764, 0, 7.5), Vector3(772, 0, -3.0), Vector3(782, 0, 4.0)]
	for p in rock_spots:
		var r := rng.randf_range(1.5, 2.8)
		var rock := StaticBody3D.new()
		rock.position = Vector3(p.x, WATER_Y + r * 0.2, p.z)
		rock.collision_layer = Box.LAYER_WORLD
		rock.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = r * 0.95
		cs.shape = sp
		rock.add_child(cs)
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 1.6
		var mi := w.add_mesh(rock, sm, Vector3.ZERO, rock_mat)
		mi.scale = Vector3(1.1, 1.0, 1.0)
		w.add_child(rock)
	# fallen log gate (leave a gap)
	var log_mat := Mats.wood(Color(0.4, 0.28, 0.16))
	var logm := CylinderMesh.new()
	logm.top_radius = 0.7
	logm.bottom_radius = 0.7
	logm.height = 18.0
	var lg := StaticBody3D.new()
	lg.position = Vector3(735.0, WATER_Y + 0.2, -6.5)
	lg.rotation_degrees = Vector3(90, 0, 8)
	lg.collision_layer = Box.LAYER_WORLD
	lg.collision_mask = 0
	var lcs := CollisionShape3D.new()
	var lsh := CylinderShape3D.new()
	lsh.radius = 0.7
	lsh.height = 18.0
	lcs.shape = lsh
	lg.add_child(lcs)
	w.add_mesh(lg, logm, Vector3.ZERO, log_mat)
	w.add_child(lg)

	# boost rings (like the concept art): fly through for speed
	for p in [Vector3(660, WATER_Y + 1.2, 0), Vector3(706, WATER_Y + 1.2, 0), Vector3(757, WATER_Y + 1.2, 1.0), Vector3(790, WATER_Y + 1.2, 0)]:
		_ring(w, p)
		WorldBuilder.boost_rings.append(p)
	# channel buoys
	for i in 8:
		var bx := 640.0 + i * 22.0
		for s in [1.0, -1.0]:
			var buoy := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.18
			bm.bottom_radius = 0.34
			bm.height = 0.9
			buoy.mesh = bm
			buoy.material_override = Mats.paint(Color(1.0, 0.45, 0.05) if s > 0 else Color(0.95, 0.95, 0.9), 0.0, 0.4)
			buoy.position = Vector3(bx, WATER_Y + 0.4, s * 13.2)
			w.add_child(buoy)

	# road barrier: cars stop here, the boats take over
	var barrier := StaticBody3D.new()
	barrier.position = Vector3(601.0, 0.9, 0.0)
	barrier.collision_layer = 32
	barrier.collision_mask = 0
	var bsh := CollisionShape3D.new()
	var bbx := BoxShape3D.new()
	bbx.size = Vector3(1.0, 1.8, 40.0)
	bsh.shape = bbx
	barrier.add_child(bsh)
	w.add_child(barrier)
	for i in 14:
		var jb := w.solid(Vector3(601.0, 0.45, -13.0 + i * 2.0), Vector3(0.6, 0.9, 1.8), Mats.concrete(Color(0.62, 0.62, 0.6)), false)
		w.solid(Vector3(600.68, 0.62, -13.0 + i * 2.0), Vector3(0.04, 0.2, 1.7), Mats.emissive(Color(1.0, 0.55, 0.05), 0.9) if i % 2 == 0 else Mats.matte(Color(0.1, 0.1, 0.1)), false)
	var rs := w.solid(Vector3(599.0, 2.6, 0.0), Vector3(0.2, 1.6, 9.0), Mats.matte(Color(0.04, 0.07, 0.1)), false)
	w.label3d(rs, "RIVER CROSSING\nLEAVE THE CAR - TAKE A BOAT", Vector3(-0.12, 0, 0), 46, Color(1.0, 0.85, 0.3), 0.012).rotation.y = -PI * 0.5
	# jungle edge: snakes in the reeds
	for sp in [Vector3(604, 0.2, -9), Vector3(603, 0.2, 11), Vector3(813, 0.2, 10), Vector3(815, 0.2, -8)]:
		w.hostile_specs.append({"type": "snake", "pos": sp})
	# docks
	_dock(w, Vector3(608.0, 0.0, 0.0))
	_dock(w, Vector3(810.0, 0.0, 0.0))
	WorldBuilder.docks.append(Vector3(611.0, 0.3, 6.0))
	WorldBuilder.docks.append(Vector3(808.0, 0.3, 6.0))

	# boat waiting at the first dock (orange jet boat, like the concept art)
	w.vehicle_specs.append({"kind": 1, "pos": Vector3(621.0, WATER_Y + 0.15, 5.0), "yaw": -PI * 0.5, "color": Color(1.0, 0.45, 0.06)})
	w.vehicle_specs.append({"kind": 1, "pos": Vector3(621.0, WATER_Y + 0.15, -5.0), "yaw": -PI * 0.5, "color": Color(0.1, 0.55, 0.8)})
	w.chapter_starts.append({"pos": Vector3(606.0, 0.1, 6.0), "crate": Vector3(609.0, 0.6, 7.0)})
	w.omni(Vector3(608, 4.0, 0), Color(1.0, 0.8, 0.5), 2.0, 16.0)


static func _ring(w: WorldBuilder, p: Vector3) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 2.9
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = Mats.emissive(Color(0.2, 1.0, 0.55), 3.5)
	mi.position = p + Vector3(0, 1.0, 0)
	mi.rotation_degrees = Vector3(0, 0, 90)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mi)


static func _dock(w: WorldBuilder, pos: Vector3) -> void:
	var wood := Mats.wood(Color(0.46, 0.3, 0.17))
	w.solid(pos + Vector3(0, -0.15, 0), Vector3(18, 0.3, 16), wood)
	for x in [-8.0, -3.0, 2.0, 7.0]:
		for z in [-7.5, 7.5]:
			w.cylinder(pos + Vector3(x, -3.0, z), 0.25, 5.8, wood, false)
	for z in [-8.0, 8.0]:
		w.solid(pos + Vector3(0, 0.6, z), Vector3(18, 0.1, 0.1), Mats.metal(Color(0.6, 0.6, 0.62), 0.4), false)
	w.omni(pos + Vector3(0, 3.5, 0), Color(1.0, 0.8, 0.5), 1.4, 14.0)
