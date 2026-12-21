class_name Vehicle
extends CharacterBody3D
## Drivable pickup truck and jet boat. Two seats (driver + passenger) and a cargo
## bed that holds the crate. Arcade handling on a CharacterBody3D.
##
## Drive:   W / S throttle + brake, A / D steer.   E = get out.
## Passenger can use the pulse blaster (G) to cover the driver.

enum Kind { CAR, BOAT }

var kind: int = Kind.CAR
var paint_color := Color(0.1, 0.7, 0.78)
var driver: Player = null
var passenger: Player = null
var cargo: Box = null
var speed := 0.0
var boost_t := 0.0
var nitro := 1.0                # manual speed-up reserve (hold RUN / BOOST)
var nitro_on := false
var wrecked := false
var enter_radius := 4.5
var vname := "Pickup"

var _visual: Node3D
var _wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _spray: CPUParticles3D
var _bow: CPUParticles3D
var _t := randf() * 10.0
var _roll := 0.0
var _engine: AudioStreamPlayer3D
var _ring_cd := {}
var _smoke: CPUParticles3D

const CAR_SEATS := [Vector3(-0.46, 0.8, -0.35), Vector3(0.46, 0.8, -0.35)]
const BOAT_SEATS := [Vector3(0.45, 0.95, -0.35), Vector3(-0.45, 0.95, -0.35)]


static func make(kind_v: int, pos: Vector3, yaw: float, color: Color) -> Vehicle:
	var v := Vehicle.new()
	v.kind = kind_v
	v.paint_color = color
	v.position = pos
	v.rotation.y = yaw
	return v


func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = Box.LAYER_VEHICLE
	collision_mask = Box.LAYER_WORLD | 32
	floor_snap_length = 0.7
	floor_max_angle = deg_to_rad(40.0)
	if kind == Kind.BOAT:
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		enter_radius = 8.0
		vname = "Jet Boat"
	else:
		enter_radius = 4.8
		vname = "Pickup"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 1.1, 4.6) if kind == Kind.CAR else Vector3(1.9, 0.9, 4.8)
	cs.shape = bs
	cs.position = Vector3(0, 0.9 if kind == Kind.CAR else 0.5, 0)
	add_child(cs)
	_visual = make_visual(kind, paint_color)
	add_child(_visual)
	for n in _visual.get_children():
		if n.name.begins_with("wheel"):
			_wheels.append(n)
			if n.name.begins_with("wheelF"):
				_front_wheels.append(n)
	if kind == Kind.CAR:
		var sp := SpotLight3D.new()
		sp.position = Vector3(0, 0.9, -2.3)
		sp.rotation_degrees.x = -4.0
		sp.spot_range = 38.0
		sp.spot_angle = 34.0
		sp.light_energy = 4.0
		sp.light_color = Color(1.0, 0.95, 0.85)
		add_child(sp)
	else:
		_spray = _make_spray(Vector3(0, 0.3, 2.4), Vector3(0, 0.6, 1.0))
		_bow = _make_spray(Vector3(0, 0.3, -2.0), Vector3(0, 0.5, -0.6))
	_smoke = CPUParticles3D.new()
	_smoke.position = Vector3(0, 1.0, -1.4)
	_smoke.emitting = false
	_smoke.amount = 30
	_smoke.lifetime = 1.8
	_smoke.direction = Vector3.UP
	_smoke.spread = 20.0
	_smoke.initial_velocity_min = 1.5
	_smoke.initial_velocity_max = 3.5
	_smoke.gravity = Vector3(0, 1.5, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.08, 0.08, 0.08, 0.5)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	_smoke.mesh = sm
	add_child(_smoke)
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = Sfx.loop_stream(0 if kind == Kind.CAR else 1)
	_engine.volume_db = -6.0
	_engine.unit_size = 14.0
	_engine.max_distance = 80.0
	add_child(_engine)
	process_physics_priority = -5


func _make_spray(pos: Vector3, dir: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 60
	p.lifetime = 0.9
	p.emitting = false
	p.direction = dir.normalized()
	p.spread = 28.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -7, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radius = 0.16
	m.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 1.0, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	add_child(p)
	return p


# ------------------------------------------------------------------ seats ----
func seat_transform(i: int) -> Transform3D:
	var seats: Array = CAR_SEATS if kind == Kind.CAR else BOAT_SEATS
	return global_transform * Transform3D(Basis.IDENTITY, seats[i])


func cargo_local() -> Transform3D:
	if kind == Kind.CAR:
		return Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 1.35))
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 1.05))


func has_free_seat() -> bool:
	return not wrecked and (driver == null or passenger == null)


func board(p: Player) -> bool:
	if not has_free_seat():
		return false
	if driver == null:
		driver = p
	else:
		passenger = p
	p.vehicle = self
	Sfx.play("pickup", 0.8, -4.0)
	return true


func leave(p: Player) -> void:
	if driver == p:
		driver = null
	if passenger == p:
		passenger = null
	if driver == null and passenger != null:
		driver = passenger
		passenger = null
	p.vehicle = null
	p.global_position = _exit_point(p)
	p.velocity = Vector3.ZERO
	if driver == null and passenger == null and cargo != null and is_instance_valid(cargo):
		var spot := global_position + global_basis.z * 3.4 + Vector3(0, 0.8, 0)
		if kind == Kind.BOAT:
			spot = _dock_near(global_position) + Vector3(0, 0.8, 0) if _dock_near(global_position) != Vector3.INF else spot
		cargo.unload(spot)
		cargo = null


func _dock_near(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 16.0
	for d in WorldBuilder.docks:
		var dist := Vector2(p.x - d.x, p.z - d.z).length()
		if dist < bd:
			bd = dist
			best = d
	return best


func _exit_point(p: Player) -> Vector3:
	var side := 1.0 if p == driver or driver == null else -1.0
	if kind == Kind.BOAT:
		var d := _dock_near(global_position)
		if d != Vector3.INF:
			return d + Vector3(randf_range(-1.5, 1.5), 0.2, randf_range(-1.0, 1.0))
		return global_position + global_basis.x * 2.2 * side + Vector3(0, 0.2, 0)
	return global_position + global_basis.x * 2.6 * side + Vector3(0, 0.4, 0)


func load_cargo(b: Box) -> bool:
	if cargo != null and is_instance_valid(cargo):
		return false
	cargo = b
	b.load_into(self, cargo_local())
	return true


# ---------------------------------------------------------------- physics ----
func _physics_process(delta: float) -> void:
	_t += delta
	boost_t = maxf(0.0, boost_t - delta)
	if wrecked:
		speed = move_toward(speed, 0.0, 12.0 * delta)
		return
	if kind == Kind.CAR and (WorldBuilder.in_water(global_position) or global_position.y < -40.0):
		wreck("Drove into the river")
		return
	_update_ride_label()
	var inp := Vector2.ZERO
	if driver != null and is_instance_valid(driver) and driver.input_enabled and not driver.dead and not driver.downed:
		inp = driver._read_move()
	var throttle := -inp.y
	nitro_on = driver != null and is_instance_valid(driver) and driver.input_enabled and driver._sprint_pressed() and nitro > 0.04 and throttle > 0.05
	if nitro_on:
		nitro = maxf(0.0, nitro - delta * 0.28)
	else:
		nitro = minf(1.0, nitro + delta * 0.12)
	var max_fwd := (26.0 if kind == Kind.CAR else 21.0) * (1.55 if boost_t > 0.0 else 1.0) * (1.35 if nitro_on else 1.0)
	var accel := (12.0 if kind == Kind.CAR else 9.0) * (1.7 if nitro_on else 1.0)
	if boost_t > 0.0:
		accel *= 2.5
		if speed < max_fwd * 0.9:
			throttle = maxf(throttle, 0.8)
	if throttle > 0.05:
		speed += (accel * (2.0 if speed < 0.0 else 1.0)) * throttle * delta
	elif throttle < -0.05:
		if speed > 0.5:
			speed -= 26.0 * delta
		else:
			speed += throttle * 6.0 * delta
	else:
		speed = move_toward(speed, 0.0, (4.0 if kind == Kind.CAR else 2.4) * delta)
	speed = clampf(speed, -7.0, max_fwd)

	var steer_rate := (1.9 if kind == Kind.CAR else 1.5) / (1.0 + absf(speed) * 0.035)
	rotation.y -= inp.x * steer_rate * delta * clampf(speed / 4.0, -1.0, 1.0)
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()

	if kind == Kind.CAR:
		velocity.x = fwd.x * speed
		velocity.z = fwd.z * speed
		velocity.y = -1.0 if is_on_floor() else velocity.y - 30.0 * delta
	else:
		var water := WorldBuilder.water_level(global_position)
		var target := fwd * speed + WorldBuilder.water_flow(global_position)
		var lat := Vector3(velocity.x, 0.0, velocity.z).lerp(target, 1.0 - exp(-2.4 * delta))
		velocity = Vector3(lat.x, 0.0, lat.z)
		if water > WorldBuilder.NO_WATER:
			global_position.y = lerpf(global_position.y, water + 0.14 + sin(_t * 2.2) * 0.05, 1.0 - exp(-8.0 * delta))
		else:
			speed = move_toward(speed, 0.0, 22.0 * delta)
			velocity.y = -4.0
	move_and_slide()
	var along := get_real_velocity().dot(fwd)
	if absf(speed) > 7.0 and absf(along) < absf(speed) * 0.5:
		_crash(absf(speed) - absf(along))
		speed = along
	_check_rings()
	_animate(delta, inp)
	_place_riders()
	if _engine != null:
		var active := driver != null and not wrecked
		if active and not _engine.playing:
			_engine.play()
		elif not active and _engine.playing:
			_engine.stop()
		_engine.pitch_scale = 0.55 + absf(speed) / 24.0 * 1.4 + (0.3 if (boost_t > 0.0 or nitro_on) else 0.0)


var _ride_label: Label3D


## Floating "RIDE" tag above a free vehicle when someone on foot is close.
func _update_ride_label() -> void:
	if _ride_label == null:
		_ride_label = Label3D.new()
		_ride_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_ride_label.no_depth_test = true
		_ride_label.font_size = 54
		_ride_label.pixel_size = 0.009
		_ride_label.outline_size = 14
		_ride_label.modulate = Color(0.4, 1.0, 0.6)
		_ride_label.top_level = true
		add_child(_ride_label)
	var show := false
	if has_free_seat() and not wrecked:
		for n in get_tree().get_nodes_in_group("players"):
			var pl := n as Player
			if pl != null and pl.vehicle == null and not pl.dead and pl.global_position.distance_to(global_position) < enter_radius * 2.2:
				show = true
				break
	_ride_label.visible = show
	if show:
		_ride_label.text = "E / G  RIDE" if kind == Kind.CAR else "SPACE  JUMP IN"
		_ride_label.global_position = global_position + Vector3(0, 2.6, 0)


func _check_rings() -> void:
	for i in WorldBuilder.boost_rings.size():
		var r: Vector3 = WorldBuilder.boost_rings[i]
		_ring_cd[i] = maxf(0.0, float(_ring_cd.get(i, 0.0)) - get_physics_process_delta_time())
		if _ring_cd[i] <= 0.0 and Vector2(global_position.x - r.x, global_position.z - r.z).length() < 3.6 and absf(global_position.y - r.y) < 3.5:
			_ring_cd[i] = 4.0
			boost_t = 2.4
			Sfx.play("whistle", 1.6, -3.0)
			get_tree().call_group("main", "notify", "BOOST!")


func _crash(impact: float) -> void:
	Sfx.play("hit", 0.7)
	get_tree().call_group("main", "shake_cam", clampf(impact * 0.02, 0.1, 0.5))
	if cargo != null and is_instance_valid(cargo):
		cargo.integrity = maxf(0.0, cargo.integrity - impact * 1.2)
	if impact > 16.0:
		for p in [driver, passenger]:
			if p != null and is_instance_valid(p):
				p.stun(1.2, "HOLD ON!")


func _animate(delta: float, inp: Vector2) -> void:
	for wl in _wheels:
		wl.rotation.x += speed * delta / 0.42
	for fw in _front_wheels:
		fw.rotation.y = lerpf(fw.rotation.y, -inp.x * 0.45, 1.0 - exp(-10.0 * delta))
	var roll_target := inp.x * clampf(speed / 24.0, -1.0, 1.0) * (0.08 if kind == Kind.CAR else 0.2)
	_roll = lerpf(_roll, roll_target, 1.0 - exp(-6.0 * delta))
	_visual.rotation.z = _roll
	if kind == Kind.CAR:
		var n := get_floor_normal() if is_on_floor() else Vector3.UP
		var fwd := -global_basis.z
		_visual.rotation.x = lerpf(_visual.rotation.x, -asin(clampf(n.dot(fwd), -1.0, 1.0)), 1.0 - exp(-8.0 * delta))
		_visual.position.y = absf(sin(_t * 18.0)) * 0.01 * clampf(speed / 20.0, 0.0, 1.0)
	else:
		_visual.rotation.x = lerpf(_visual.rotation.x, -clampf(speed / 21.0, 0.0, 1.0) * 0.1 + sin(_t * 1.7) * 0.015, 1.0 - exp(-4.0 * delta))
		var fast := absf(speed) > 3.0
		_spray.emitting = fast
		_bow.emitting = absf(speed) > 6.0
	_smoke.emitting = wrecked


func _place_riders() -> void:
	for i in 2:
		var p: Player = driver if i == 0 else passenger
		if p == null or not is_instance_valid(p):
			continue
		p.global_position = seat_transform(0 if p == driver else 1).origin
		p.velocity = Vector3.ZERO
		p._visual.rotation.y = rotation.y


## A traffic car / drone strike wrecks the vehicle and kills what is inside.
func wreck(cause: String) -> void:
	if wrecked:
		return
	wrecked = true
	Sfx.play("boom", 0.8)
	get_tree().call_group("main", "shake_cam", 0.6)
	_smoke.emitting = true
	for p in [driver, passenger]:
		if p != null and is_instance_valid(p):
			var pp: Player = p
			pp.vehicle = null
			pp.kill(cause)
	driver = null
	passenger = null
	if cargo != null and is_instance_valid(cargo):
		cargo.integrity = maxf(0.0, cargo.integrity - 35.0)
		cargo.unload(global_position + global_basis.z * 3.0 + Vector3(0, 1.0, 0))
		cargo = null
	if _engine != null:
		_engine.stop()
	for c in _visual.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_overlay = Mats.matte(Color(0.02, 0.02, 0.02, 0.6), 1.0)


static func nearest(tree: SceneTree, pos: Vector3) -> Vehicle:
	var best: Vehicle = null
	var bd := 1e9
	for n in tree.get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or v.wrecked or not v.has_free_seat():
			continue
		var d := v.global_position.distance_to(pos)
		if d < v.enter_radius and d < bd:
			bd = d
			best = v
	return best


# ----------------------------------------------------------------- visuals ----
static func make_visual(kind_v: int, color: Color) -> Node3D:
	if kind_v == Kind.BOAT:
		return _boat_visual(color)
	return _car_visual(color)


static func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m


static func _bx(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _car_visual(color: Color) -> Node3D:
	var root := Node3D.new()
	var paint := Mats.paint(color, 0.75, 0.24)
	var dark := Mats.matte(Color(0.04, 0.045, 0.05), 0.6)
	var glass := Mats.glass(Color(0.04, 0.07, 0.1), 0.78)
	var chrome := Mats.metal(Color(0.78, 0.8, 0.84), 0.2)
	# lower body (hood + bed)
	var body := Loft.hull([
		{"z": -2.3, "y0": 0.42, "y1": 0.78, "hb": 0.84, "ht": 0.8},
		{"z": -1.8, "y0": 0.32, "y1": 1.04, "hb": 0.95, "ht": 0.9},
		{"z": -0.3, "y0": 0.32, "y1": 1.08, "hb": 0.98, "ht": 0.95},
		{"z": 0.5, "y0": 0.32, "y1": 1.08, "hb": 0.98, "ht": 0.95},
		{"z": 0.55, "y0": 0.32, "y1": 1.0, "hb": 0.98, "ht": 0.95},
		{"z": 2.3, "y0": 0.34, "y1": 1.0, "hb": 0.97, "ht": 0.94},
	])
	var bm := _mi(root, body, Vector3.ZERO, paint)
	# cabin (glass) + roof
	var cab := Loft.hull([
		{"z": -1.15, "y0": 1.0, "y1": 1.02, "hb": 0.93, "ht": 0.9},
		{"z": -0.35, "y0": 1.0, "y1": 1.98, "hb": 0.93, "ht": 0.82},
		{"z": 0.45, "y0": 1.0, "y1": 1.98, "hb": 0.95, "ht": 0.84},
		{"z": 0.62, "y0": 1.0, "y1": 1.04, "hb": 0.95, "ht": 0.92},
	])
	_mi(root, cab, Vector3.ZERO, glass)
	_mi(root, _bx(1.5, 0.08, 0.95), Vector3(0, 2.0, 0.05), paint)
	for sx in [-0.9, 0.9]:
		_mi(root, _bx(0.07, 0.95, 0.09), Vector3(sx * 0.95, 1.5, -0.4), paint).rotation_degrees.z = sx * -6.0
		_mi(root, _bx(0.07, 0.95, 0.09), Vector3(sx * 0.95, 1.5, 0.55), paint).rotation_degrees.z = sx * -6.0
	# bed rails + roll bar
	for sx in [-0.93, 0.93]:
		_mi(root, _bx(0.08, 0.3, 1.7), Vector3(sx, 1.15, 1.45), paint)
	_mi(root, _bx(1.9, 0.3, 0.08), Vector3(0, 1.15, 2.28), paint)
	_mi(root, _bx(1.7, 0.08, 1.7), Vector3(0, 1.02, 1.45), dark)
	_mi(root, _bx(1.9, 0.06, 0.06), Vector3(0, 1.75, 0.9), chrome)
	for sx in [-0.88, 0.88]:
		_mi(root, _bx(0.06, 0.78, 0.06), Vector3(sx, 1.38, 0.9), chrome)
	# brand stripe, bumpers, grille
	for sx in [-0.99, 0.99]:
		_mi(root, _bx(0.03, 0.12, 3.9), Vector3(sx, 0.7, 0.2), Mats.emissive(Color(1.0, 0.55, 0.1), 0.6))
	_mi(root, _bx(1.9, 0.28, 0.2), Vector3(0, 0.46, -2.3), dark)
	_mi(root, _bx(1.9, 0.26, 0.2), Vector3(0, 0.44, 2.32), dark)
	_mi(root, _bx(1.2, 0.3, 0.06), Vector3(0, 0.76, -2.3), dark)
	# lights
	for sx in [-0.62, 0.62]:
		_mi(root, _bx(0.4, 0.16, 0.06), Vector3(sx, 0.82, -2.32), Mats.emissive(Color(1.0, 0.96, 0.85), 6.0))
		_mi(root, _bx(0.34, 0.14, 0.05), Vector3(sx, 0.9, 2.31), Mats.emissive(Color(1.0, 0.08, 0.04), 3.0))
	# mirrors
	for sx in [-1.08, 1.08]:
		_mi(root, _bx(0.12, 0.16, 0.22), Vector3(sx, 1.35, -0.9), dark)
	# wheels
	var tire := Mats.matte(Color(0.02, 0.02, 0.025), 0.9)
	var rim := Mats.metal(Color(0.6, 0.62, 0.66), 0.25)
	for wp in [Vector3(-0.98, 0.43, -1.45), Vector3(0.98, 0.43, -1.45), Vector3(-0.98, 0.43, 1.5), Vector3(0.98, 0.43, 1.5)]:
		var pivot := Node3D.new()
		pivot.name = "wheelF%d" % int(wp.x * 10) if wp.z < 0.0 else "wheelR%d" % int(wp.x * 10)
		pivot.position = wp
		root.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "wheelSpin"
		pivot.add_child(spin)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.43
		cyl.bottom_radius = 0.43
		cyl.height = 0.34
		cyl.radial_segments = 20
		var t := _mi(spin, cyl, Vector3.ZERO, tire)
		t.rotation_degrees.z = 90
		var rm := CylinderMesh.new()
		rm.top_radius = 0.26
		rm.bottom_radius = 0.26
		rm.height = 0.36
		rm.radial_segments = 14
		_mi(spin, rm, Vector3.ZERO, rim).rotation_degrees.z = 90
	return root


static func _boat_visual(color: Color) -> Node3D:
	var root := Node3D.new()
	var hull_mat := Mats.paint(color, 0.35, 0.3)
	var navy := Mats.paint(Color(0.07, 0.1, 0.2), 0.4, 0.35)
	var dark := Mats.matte(Color(0.05, 0.055, 0.065), 0.55)
	var white := Mats.paint(Color(0.94, 0.95, 0.96), 0.2, 0.35)
	var hull := Loft.hull([
		{"z": -2.7, "y0": 0.28, "y1": 0.62, "hb": 0.04, "ht": 0.07},
		{"z": -2.1, "y0": 0.08, "y1": 0.8, "hb": 0.5, "ht": 0.72},
		{"z": -0.9, "y0": -0.1, "y1": 0.88, "hb": 0.82, "ht": 1.05},
		{"z": 1.0, "y0": -0.12, "y1": 0.88, "hb": 0.9, "ht": 1.1},
		{"z": 2.3, "y0": -0.02, "y1": 0.88, "hb": 0.88, "ht": 1.02},
	])
	_mi(root, hull, Vector3.ZERO, hull_mat)
	# navy chine / bottom strip and white gunwale trim
	var keel := Loft.hull([
		{"z": -2.0, "y0": -0.06, "y1": 0.2, "hb": 0.42, "ht": 0.5},
		{"z": -0.9, "y0": -0.16, "y1": 0.18, "hb": 0.86, "ht": 0.9},
		{"z": 1.0, "y0": -0.18, "y1": 0.18, "hb": 0.94, "ht": 0.98},
		{"z": 2.32, "y0": -0.08, "y1": 0.18, "hb": 0.9, "ht": 0.94},
	])
	_mi(root, keel, Vector3.ZERO, navy)
	for sx in [-1.0, 1.0]:
		_mi(root, _bx(0.08, 0.1, 3.8), Vector3(sx * 1.05, 0.88, 0.1), white)
	# seats
	for sx in [-0.46, 0.46]:
		_mi(root, _bx(0.7, 0.28, 0.75), Vector3(sx, 0.98, -0.2), dark)
		_mi(root, _bx(0.7, 0.62, 0.14), Vector3(sx, 1.28, 0.2), dark)
	# console, screen, wheel
	_mi(root, _bx(1.8, 0.5, 0.6), Vector3(0, 1.1, -1.0), dark).rotation_degrees.x = -10
	_mi(root, _bx(0.7, 0.3, 0.04), Vector3(0, 1.38, -1.12), Mats.emissive(Color(0.2, 0.9, 0.9), 2.2)).rotation_degrees.x = -30
	_mi(root, _bx(0.45, 0.04, 0.45), Vector3(0.46, 1.38, -0.78), dark).rotation_degrees.x = -35
	# windscreen
	_mi(root, _bx(1.95, 0.5, 0.05), Vector3(0, 1.42, -1.35), Mats.glass(Color(0.25, 0.45, 0.55), 0.35)).rotation_degrees.x = -28
	_mi(root, _bx(2.0, 0.06, 0.08), Vector3(0, 1.2, -1.22), Mats.metal(Color(0.8, 0.82, 0.85), 0.3))
	# rear deck + engine cowl + jet nozzle
	_mi(root, _bx(1.6, 0.34, 0.9), Vector3(0, 1.0, 2.0), navy)
	var nozzle := CylinderMesh.new()
	nozzle.top_radius = 0.32
	nozzle.bottom_radius = 0.38
	nozzle.height = 0.5
	_mi(root, nozzle, Vector3(0, 0.3, 2.45), dark).rotation_degrees.x = 90
	var grille := CylinderMesh.new()
	grille.top_radius = 0.26
	grille.bottom_radius = 0.26
	grille.height = 0.05
	_mi(root, grille, Vector3(0, 0.3, 2.72), Mats.emissive(Color(0.2, 0.8, 1.0), 1.2)).rotation_degrees.x = 90
	# JET lettering
	for sx in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "JET"
		l.font_size = 120
		l.pixel_size = 0.004
		l.modulate = Color(1.0, 1.0, 1.0)
		l.outline_modulate = Color(0.05, 0.1, 0.25)
		l.outline_size = 14
		l.position = Vector3(sx * 1.0, 0.6, -0.6)
		l.rotation_degrees.y = 90.0 * sx
		root.add_child(l)
	# cargo rails
	_mi(root, _bx(1.7, 0.22, 0.06), Vector3(0, 1.0, 0.45), white)
	# nav lights
	_mi(root, _bx(0.06, 0.06, 0.06), Vector3(-0.95, 1.0, -1.7), Mats.emissive(Color(1.0, 0.1, 0.1), 3.0))
	_mi(root, _bx(0.06, 0.06, 0.06), Vector3(0.95, 1.0, -1.7), Mats.emissive(Color(0.1, 1.0, 0.2), 3.0))
	return root
