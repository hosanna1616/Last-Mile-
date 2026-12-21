class_name SegHome
extends RefCounted
## Chapter 6: the summit build site. Once the crate lands on the pad, the
## "Modern Eco House" (timber + glass, solar roof, water wheel, waterfall) rises
## out of the ground. Inspired by the Build House reference screen.

const Y0 := 54.0
const H := Vector3(956.0, 54.0, -57.0)


static func build(w: WorldBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var stone := Mats.rock(Color(0.42, 0.4, 0.37), Color(0.7, 0.65, 0.58), 0.09, 0.8, 0.2)
	var timber := Mats.wood(Color(0.52, 0.33, 0.18))
	var timber_dark := Mats.wood(Color(0.32, 0.2, 0.12))
	var white := Mats.matte(Color(0.93, 0.92, 0.88), 0.7)
	var glass := Mats.glass(Color(0.2, 0.32, 0.38), 0.3)
	var warm := Mats.emissive(Color(1.0, 0.72, 0.4), 1.8)

	# ---- plateau dressing -----------------------------------------------------
	w.solid(Vector3(945, 54.05, -56.5), Vector3(90, 0.1, 47), Mats.grass(Color(0.2, 0.36, 0.12), Color(0.34, 0.5, 0.18)), false)
	# summit rails and the cliff / waterfall backdrop
	SegMountain._rail(w, Vector3(900, Y0, -33), Vector3(990, Y0, -33))
	SegMountain._rail(w, Vector3(990, Y0, -33), Vector3(990, Y0, -80))
	SegMountain._rail(w, Vector3(900, Y0, -80), Vector3(930, Y0, -80))
	var cliff := Mats.rock(Color(0.34, 0.33, 0.35), Color(0.58, 0.52, 0.47), 0.04, 0.9, 0.5)
	w.solid(Vector3(965, 57, -91), Vector3(76, 114, 22), cliff)
	var fall := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(7.0, 58.0)
	fall.mesh = qm
	fall.material_override = Mats.waterfall()
	fall.position = Vector3(973.0, 83.0, -79.8)
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(fall)
	var mist := CPUParticles3D.new()
	mist.position = Vector3(973.0, Y0 + 0.6, -77.5)
	mist.amount = 40
	mist.lifetime = 2.2
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(3.2, 0.2, 1.0)
	mist.direction = Vector3.UP
	mist.spread = 25.0
	mist.initial_velocity_min = 1.0
	mist.initial_velocity_max = 3.0
	mist.gravity = Vector3(0, 0.2, 0.4)
	var mm := SphereMesh.new()
	mm.radius = 0.9
	mm.height = 1.8
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_color = Color(1, 1, 1, 0.14)
	mm.material = mmat
	mist.mesh = mm
	w.add_child(mist)
	# pond below the fall + creek past the wheel
	w.add_water(955.0, 989.0, -79.5, -70.0, Y0 + 0.06, Vector3.ZERO, Color(0.2, 0.7, 0.72), Color(0.04, 0.3, 0.38))
	WorldBuilder.water_zones.pop_back()          # decorative, not swimmable
	for i in 10:
		var r := rng.randf_range(0.5, 1.2)
		w.solid(Vector3(rng.randf_range(955.0, 989.0), Y0 + r * 0.3, -69.6 + rng.randf_range(-0.4, 0.4)), Vector3(r * 1.6, r * 0.7, r), stone, true)
	w.omni(Vector3(973, Y0 + 3.0, -73), Color(0.5, 0.85, 1.0), 2.0, 14.0)

	# ---- the build site pad (zone marker is created by DeliveryManager) -------
	w.zone_center = Vector3(928.0, Y0, -50.0)
	var pad := Mats.emissive(Color(0.3, 1.0, 0.5), 0.5)
	w.solid(Vector3(928, Y0 + 0.08, -50), Vector3(7.0, 0.04, 7.0), Mats.concrete(Color(0.5, 0.5, 0.5)), false)
	# path of flat stones + lanterns up to the steps
	for i in 11:
		var px := 904.0 + i * 3.0
		w.solid(Vector3(px, Y0 + 0.1, -49.0 + sin(i * 0.9) * 1.2), Vector3(1.8, 0.14, 1.4), stone, false)
	for i in 6:
		var lx := 908.0 + i * 6.0
		for sz in [-54.0, -45.0]:
			w.solid(Vector3(lx, Y0 + 0.5, sz), Vector3(0.12, 1.0, 0.12), timber_dark, false)
			w.solid(Vector3(lx, Y0 + 1.1, sz), Vector3(0.28, 0.28, 0.28), Mats.emissive(Color(1.0, 0.7, 0.35), 4.0), false)
		if i % 2 == 0:
			w.omni(Vector3(lx, Y0 + 1.6, -49.5), Color(1.0, 0.7, 0.4), 1.4, 9.0)

	# ---- flowers, shrubs, trees -----------------------------------------------
	var flower_cols := [Color(0.6, 0.3, 0.95), Color(0.72, 0.5, 1.0), Color(1.0, 0.98, 0.98), Color(0.95, 0.4, 0.7)]
	for k in 12:
		var c := Vector3(rng.randf_range(930.0, 984.0), Y0, rng.randf_range(-76.0, -38.0))
		if c.x > 944.0 and c.x < 968.0 and c.z > -64.0 and c.z < -49.0:
			continue
		var col: Color = flower_cols[rng.randi() % flower_cols.size()]
		for j in 7:
			var f := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.2
			sm.height = 0.36
			f.mesh = sm
			f.material_override = Mats.matte(col, 0.6)
			f.position = c + Vector3(rng.randf_range(-1.1, 1.1), 0.5, rng.randf_range(-1.1, 1.1))
			w.add_child(f)
		var bush := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.9
		bm.height = 1.2
		bush.mesh = bm
		bush.material_override = Mats.foliage(Color(0.14, 0.32, 0.12))
		bush.position = c + Vector3(0, 0.3, 0)
		w.add_child(bush)
	for p in [Vector3(932, Y0, -73), Vector3(984, Y0, -41), Vector3(940, Y0, -37), Vector3(975, Y0, -38), Vector3(922, Y0, -75)]:
		w.tree(p, rng.randf_range(6.0, 8.5), Color(0.18, 0.38, 0.14))
	for p in [Vector3(988, Y0, -50), Vector3(986, Y0, -62), Vector3(912, Y0, -76), Vector3(986, Y0, -36)]:
		w.pine(p, rng.randf_range(9.0, 13.0), Color(0.08, 0.26, 0.13))

	# ---- build-site scaffold (shown until the crate arrives) ------------------
	var scaffold := Node3D.new()
	w.add_child(scaffold)
	w.scaffold_root = scaffold
	for cx in [-8.0, 8.0]:
		for cz in [-5.5, 5.5]:
			w.add_mesh(scaffold, _bm(0.22, 9.0, 0.22), H + Vector3(cx, 4.5, cz), timber_dark)
	for lvl in [3.0, 6.0, 9.0]:
		w.add_mesh(scaffold, _bm(16.4, 0.18, 0.18), H + Vector3(0, lvl, -5.5), timber_dark)
		w.add_mesh(scaffold, _bm(16.4, 0.18, 0.18), H + Vector3(0, lvl, 5.5), timber_dark)
		w.add_mesh(scaffold, _bm(0.18, 0.18, 11.4), H + Vector3(-8, lvl, 0), timber_dark)
		w.add_mesh(scaffold, _bm(0.18, 0.18, 11.4), H + Vector3(8, lvl, 0), timber_dark)
	w.add_mesh(scaffold, _bm(16.0, 0.2, 11.0), H + Vector3(0, 1.0, 0), timber)
	_vis(scaffold, Vector3(931, Y0 + 2.6, -57.5), Vector3(4.6, 1.6, 0.2), Mats.wood(Color(0.3, 0.2, 0.12)))
	var bl := Label3D.new()
	bl.text = "BUILD SITE\nDeliver the crate"
	bl.font_size = 52
	bl.pixel_size = 0.009
	bl.outline_size = 10
	bl.position = Vector3(931, Y0 + 2.6, -57.35)
	scaffold.add_child(bl)
	# the stone foundation is always there
	w.solid(H + Vector3(0, 0.5, 0), Vector3(17, 1.0, 12), stone)

	# ---- the house itself (hidden until built) --------------------------------
	var house := Node3D.new()
	house.visible = false
	house.position.y = -14.0
	w.add_child(house)
	w.house_root = house
	# ground floor
	var gf := _solid_in(house, H + Vector3(0, 2.7, 0), Vector3(16, 3.4, 11), timber)
	_vis(house, H + Vector3(-8.01, 2.6, 0), Vector3(0.12, 2.8, 9.6), warm)
	_vis(house, H + Vector3(-8.08, 2.6, 0), Vector3(0.1, 2.9, 9.8), glass)
	for i in 7:
		_vis(house, H + Vector3(-8.12, 2.6, -4.8 + i * 1.6), Vector3(0.12, 2.9, 0.1), Mats.metal(Color(0.1, 0.1, 0.11), 0.4))
	_vis(house, H + Vector3(-8.1, 4.45, 0), Vector3(0.3, 0.2, 11.2), timber_dark)
	# stone chimney / fireplace
	_solid_in(house, H + Vector3(5.5, 5.5, -3.6), Vector3(2.2, 9.0, 2.2), stone)
	# upper floor (set back) + balcony
	var uf := _solid_in(house, H + Vector3(2.0, 5.9, 0), Vector3(11.5, 3.0, 9.0), timber_dark)
	_vis(house, H + Vector3(-3.78, 6.1, 0), Vector3(0.12, 2.5, 8.0), warm)
	_vis(house, H + Vector3(-3.84, 6.1, 0), Vector3(0.1, 2.6, 8.2), glass)
	for i in 6:
		_vis(house, H + Vector3(-3.9, 6.1, -3.5 + i * 1.4), Vector3(0.12, 2.6, 0.1), Mats.metal(Color(0.1, 0.1, 0.11), 0.4))
	_vis(house, H + Vector3(-6.0, 4.5, 0), Vector3(4.4, 0.2, 10.4), timber)
	_vis(house, H + Vector3(-8.1, 5.15, 0), Vector3(0.06, 1.1, 10.4), glass)
	# side windows
	for sz in [-1.0, 1.0]:
		for i in 3:
			_vis(house, H + Vector3(-5.0 + i * 3.6, 2.9, sz * 5.52), Vector3(2.2, 1.6, 0.1), warm)
			_vis(house, H + Vector3(-1.0 + i * 3.2, 6.2, sz * 4.52), Vector3(1.8, 1.4, 0.1), warm)
	# roof (ridge along X) + solar panels
	var prism := PrismMesh.new()
	prism.size = Vector3(10.6, 3.4, 13.4)
	var roof := MeshInstance3D.new()
	roof.mesh = prism
	roof.material_override = Mats.matte(Color(0.16, 0.15, 0.17), 0.6)
	roof.position = H + Vector3(2.0, 7.4 + 1.7, 0)
	roof.rotation.y = PI * 0.5
	house.add_child(roof)
	var panel_mat := Mats.paint(Color(0.05, 0.12, 0.3), 0.9, 0.18)
	var ang := rad_to_deg(atan2(3.4, 5.3))
	for i in 3:
		var pn := MeshInstance3D.new()
		pn.mesh = _bm(3.5, 0.1, 5.2)
		pn.material_override = panel_mat
		pn.position = H + Vector3(-1.6 + i * 3.6, 9.15 + 0.12, 2.65)
		pn.rotation_degrees.x = ang
		house.add_child(pn)
		var frame := MeshInstance3D.new()
		frame.mesh = _bm(3.6, 0.06, 0.06)
		frame.material_override = Mats.metal(Color(0.75, 0.76, 0.8), 0.3)
		frame.position = pn.position + Vector3(0, 0.08, 2.6).rotated(Vector3.RIGHT, deg_to_rad(ang))
		frame.rotation_degrees.x = ang
		house.add_child(frame)
	# front deck + steps (collidable ramp)
	_solid_in(house, H + Vector3(-11.0, 1.15, 0), Vector3(6.0, 0.3, 13.0), timber)
	_solid_in(house, H + Vector3(-11.0, 1.4, 6.6), Vector3(6.0, 1.0, 0.1), timber_dark)
	for sz in [-6.4, 6.4]:
		for i in 4:
			_vis(house, H + Vector3(-13.5 + i * 1.6, 1.8, sz), Vector3(0.1, 0.9, 0.1), timber_dark)
		_vis(house, H + Vector3(-11.0, 2.25, sz), Vector3(6.0, 0.08, 0.08), timber_dark)
	var step_ramp := w.wedge(H + Vector3(-15.6, 0.65, 0), Vector3(3.2, 1.3, 5.0), stone, false)
	step_ramp.get_parent().remove_child(step_ramp)
	house.add_child(step_ramp)
	# patio table + chairs, lanterns
	_solid_in(house, H + Vector3(-11.0, 1.7, -3.0), Vector3(1.6, 0.8, 1.6), white)
	for c in [Vector3(-12.2, 0, -3), Vector3(-9.8, 0, -3), Vector3(-11, 0, -4.2), Vector3(-11, 0, -1.8)]:
		_vis(house, H + c + Vector3(0, 1.6, 0), Vector3(0.6, 0.5, 0.6), timber_dark)
	for z in [-5.0, 5.0]:
		_vis(house, H + Vector3(-13.6, 2.7, z), Vector3(0.3, 0.3, 0.3), Mats.emissive(Color(1.0, 0.7, 0.35), 4.5))
		var ol := OmniLight3D.new()
		ol.position = H + Vector3(-13.6, 2.7, z)
		ol.light_color = Color(1.0, 0.7, 0.4)
		ol.light_energy = 2.2
		ol.omni_range = 12.0
		house.add_child(ol)
	var inside := OmniLight3D.new()
	inside.position = H + Vector3(-3.0, 3.0, 0)
	inside.light_color = Color(1.0, 0.76, 0.5)
	inside.light_energy = 3.0
	inside.omni_range = 14.0
	house.add_child(inside)
	# water wheel on the side wall
	var wheel_pivot := Spinner.new()
	wheel_pivot.axis = Vector3(0, 0, 1)
	wheel_pivot.rate = 0.7
	wheel_pivot.position = H + Vector3(3.0, 3.4, 6.5)
	house.add_child(wheel_pivot)
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 2.6
	for zz in [-0.7, 0.7]:
		var ring := MeshInstance3D.new()
		ring.mesh = tm
		ring.material_override = timber_dark
		ring.rotation_degrees.x = 90
		ring.position = Vector3(0, 0, zz)
		wheel_pivot.add_child(ring)
	for i in 14:
		var a := TAU * i / 14.0
		var paddle := MeshInstance3D.new()
		paddle.mesh = _bm(0.14, 0.9, 1.5)
		paddle.material_override = timber
		paddle.position = Vector3(cos(a) * 2.5, sin(a) * 2.5, 0)
		paddle.rotation.z = a
		wheel_pivot.add_child(paddle)
		var spoke := MeshInstance3D.new()
		spoke.mesh = _bm(2.5, 0.1, 0.12)
		spoke.material_override = timber_dark
		spoke.position = Vector3(cos(a) * 1.25, sin(a) * 1.25, 0)
		spoke.rotation.z = a
		wheel_pivot.add_child(spoke)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.3
	hm.bottom_radius = 0.3
	hm.height = 1.8
	hub.mesh = hm
	hub.material_override = Mats.metal(Color(0.3, 0.3, 0.32), 0.4)
	hub.rotation_degrees.x = 90
	wheel_pivot.add_child(hub)
	_vis(house, H + Vector3(3.0, 0.9, 6.8), Vector3(5.5, 0.12, 2.6), Mats.water(Color(0.2, 0.7, 0.72), Color(0.04, 0.3, 0.38), Vector2(0.02, 0.0)))
	_vis(house, H + Vector3(-0.6, 5.8, 6.5), Vector3(5.0, 0.3, 0.9), timber)
	var drip := CPUParticles3D.new()
	drip.position = H + Vector3(3.0, 5.4, 6.5)
	drip.amount = 24
	drip.lifetime = 0.9
	drip.direction = Vector3(0, -1, 0)
	drip.spread = 8.0
	drip.initial_velocity_min = 1.0
	drip.initial_velocity_max = 2.0
	drip.gravity = Vector3(0, -9, 0)
	var dm := SphereMesh.new()
	dm.radius = 0.07
	dm.height = 0.14
	dm.material = Mats.emissive(Color(0.7, 0.92, 1.0), 1.2)
	drip.mesh = dm
	house.add_child(drip)
	var plate := Label3D.new()
	plate.text = "MODERN ECO HOUSE"
	plate.font_size = 46
	plate.pixel_size = 0.009
	plate.outline_size = 8
	plate.modulate = Color(1.0, 0.9, 0.6)
	plate.position = H + Vector3(-8.4, 4.0, 3.5)
	plate.rotation.y = -PI * 0.5
	house.add_child(plate)
	w.chapter_starts.append({"pos": Vector3(903.0, Y0 + 0.1, -44.0), "crate": Vector3(906.0, Y0 + 0.6, -43.0)})


static func _bm(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func _vis(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _bm(size.x, size.y, size.z)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _solid_in(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = Box.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _bm(size.x, size.y, size.z)
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)
	return body
