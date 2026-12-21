class_name PanicParcel
extends Box
## Panic Parcel: a hazard-striped crate strapped with dynamite and a countdown
## dial. The fuse starts the first time somebody grabs it. If the dial runs out
## the crate explodes: the parcel is lost and everyone nearby is launched.
##  * rough handling shortens the fuse (don't throw it!)
##  * a SECOND carrier steadies it - the fuse burns at half speed
## Delivering it on the glowing mat stops the clock.

const FUSE_SECONDS := 40.0

var fuse := FUSE_SECONDS
var _armed := false
var _exploded := false
var _needle: Node3D
var _button: MeshInstance3D
var _beep := 0.0
var _blink := false


static func make(pos: Vector3) -> PanicParcel:
	var p := PanicParcel.new()
	p.position = pos
	return p


func _configure() -> void:
	box_name = "Panic Parcel"
	hint_text = "SEALED - HANDLE GENTLY"
	hint_height = 1.5
	box_size = Vector3(0.9, 0.9, 0.9)
	box_color = Color(0.98, 0.8, 0.1)
	mass = 2.0
	max_holders = 2
	required_holders = 1
	solo_speed_mult = 0.95
	team_speed_mult = 0.9
	base_tip = 200
	settle_time = 0.4
	damage_threshold = 9.0
	waterproof = true


func help_wanted() -> bool:
	return _armed and is_held and holders.size() < 2


func pick_up(by: Node3D, point: Vector3, facing: Vector3) -> bool:
	var ok := super.pick_up(by, point, facing)
	if ok and not _armed:
		_armed = true                 # seal broken: the clock is ticking
		Sfx.play("tick", 1.5)
	return ok


func _on_body_entered(body: Node) -> void:
	if _armed and not is_held:
		fuse -= clampf((_prev_vel - linear_velocity).length() * 0.15, 0.0, 2.0)   # jostling shortens the fuse
	super._on_body_entered(body)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _exploded:
		return
	if _armed and not in_water:          # a soaked fuse hisses out
		fuse -= delta * (0.5 if holders.size() >= 2 else 1.0)
		_beep -= delta
		if _beep <= 0.0:
			_beep = clampf(fuse / 10.0, 0.15, 1.0)
			_blink = not _blink
			Sfx.play("tick", 1.0 + (1.0 - fuse / FUSE_SECONDS) * 0.7, -4.0)
			_button.material_override = Toon.mat(Color(1.0, 0.1, 0.08), 1.6 if _blink else 0.1)
		if _hint != null:
			_hint.text = "%d" % ceili(maxf(fuse, 0.0))
			_hint.modulate = Color(1.0, 0.3, 0.25) if fuse < 12.0 else Color(1.0, 0.9, 0.3)
		if fuse <= 0.0:
			_explode()
	_needle.rotation.z = -TAU * 0.8 * (1.0 - clampf(fuse / FUSE_SECONDS, 0.0, 1.0))


func _explode() -> void:
	_exploded = true
	var pos := global_position
	for h in holders.duplicate():
		_remove_holder(h)
	Sfx.play("boom")
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		var d := p.global_position - pos
		d.y = 0.0
		var dist := d.length()
		if dist < 6.0:
			var dir := d.normalized() if dist > 0.1 else Vector3.BACK
			p.launch(dir * (12.0 * (1.0 - dist / 6.0) + 4.0) + Vector3.UP * 7.0)
	for n in get_tree().get_nodes_in_group("boxes"):
		var other := n as RigidBody3D
		if other == null or other == self or (other as Box).is_held:
			continue
		var od := other.global_position - pos
		var odist := od.length()
		if odist < 6.0 and odist > 0.01:
			other.apply_central_impulse((od.normalized() * 8.0 + Vector3.UP * 4.0) * (1.0 - odist / 6.0) * other.mass)
	_burst(pos)
	get_tree().call_group("shaker", "shake", 0.7)
	get_tree().call_group("delivery", "on_box_lost", box_name, pos)
	remove_from_group("boxes")
	queue_free()


func _burst(pos: Vector3) -> void:
	var parent := get_parent()
	for spec in [[Color(1.0, 0.55, 0.1), 26, 0.9], [Color(1.0, 0.9, 0.3), 18, 0.7], [Color(0.25, 0.25, 0.28), 14, 1.3]]:
		var p := CPUParticles3D.new()
		p.position = pos
		p.emitting = false
		p.one_shot = true
		p.amount = spec[1]
		p.lifetime = spec[2]
		p.explosiveness = 1.0
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 9.0
		p.gravity = Vector3(0, -6, 0)
		var mesh := SphereMesh.new()
		mesh.radius = 0.2
		mesh.height = 0.4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = spec[0]
		mesh.material = m
		p.mesh = mesh
		parent.add_child(p)
		p.emitting = true
		parent.get_tree().create_timer(2.0).timeout.connect(p.queue_free)


# ------------------------------------------------------------------- looks --
func _decorate() -> void:
	var red := Color(0.85, 0.12, 0.1)
	var steel := Color(0.72, 0.74, 0.78)
	var black := Color(0.08, 0.08, 0.1)
	var h := box_size.x * 0.5

	# riveted red corner caps
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var cp := Vector3(sx, sy, sz) * (h - 0.04)
				Toon.add(self, Toon.box_mesh(Vector3.ONE * 0.2), cp, red, 0.0, true)
				Toon.add(self, Toon.sphere_mesh(0.032), cp + Vector3(0, 0, sz * 0.1), steel)
				Toon.add(self, Toon.sphere_mesh(0.032), cp + Vector3(sx * 0.1, 0, 0), steel)
				Toon.add(self, Toon.sphere_mesh(0.032), cp + Vector3(0, sy * 0.1, 0), steel)

	# black/yellow hazard stripes: front-bottom, top, and left-bottom bands
	for i in 6:
		var x := -0.3 + i * 0.12
		var f := Toon.add(self, Toon.box_mesh(Vector3(0.06, 0.2, 0.02)), Vector3(x, -0.33, -h - 0.005), black)
		f.rotation_degrees.z = 35.0
		var t := Toon.add(self, Toon.box_mesh(Vector3(0.06, 0.02, 0.2)), Vector3(x, h + 0.005, 0.0), black)
		t.rotation_degrees.y = 35.0
		var s := Toon.add(self, Toon.box_mesh(Vector3(0.02, 0.2, 0.06)), Vector3(-h - 0.005, -0.33, x), black)
		s.rotation_degrees.z = 35.0
	Toon.add(self, Toon.box_mesh(Vector3(0.26, 0.03, 0.12)), Vector3(0, h + 0.015, 0), red)   # latch plate

	# skull-and-bomb emblem on the -X side
	var disc := Toon.add(self, Toon.cylinder_mesh(0.2, 0.2, 0.02), Vector3(-h - 0.01, 0.0, 0.0), black)
	disc.rotation_degrees.z = 90.0
	var skull := Toon.add(self, Toon.sphere_mesh(0.1), Vector3(-h - 0.04, 0.02, 0.0), Color(0.96, 0.93, 0.82))
	skull.scale = Vector3(0.5, 1.0, 1.0)
	Toon.add(self, Toon.box_mesh(Vector3(0.04, 0.06, 0.09)), Vector3(-h - 0.04, -0.08, 0.0), Color(0.96, 0.93, 0.82))
	for sz in [-1.0, 1.0]:
		Toon.add(self, Toon.sphere_mesh(0.03), Vector3(-h - 0.075, 0.03, sz * 0.04), black)
	Toon.add(self, Toon.sphere_mesh(0.03), Vector3(-h - 0.03, 0.27, -0.12), Color(1.0, 0.85, 0.2), 1.5)   # fuse spark

	# dynamite bundle strapped to the front (-Z)
	for i in 4:
		var stick := Toon.add(self, Toon.cylinder_mesh(0.065, 0.065, 0.5), Vector3(-0.07, 0.2 - i * 0.135, -h - 0.07), red, 0.0, true)
		stick.rotation_degrees.z = 90.0
	for x in [-0.2, 0.05]:
		Toon.add(self, Toon.box_mesh(Vector3(0.09, 0.6, 0.16)), Vector3(x, 0.0, -h - 0.07), Color(0.62, 0.64, 0.68))

	# countdown dial
	var housing := Toon.add(self, Toon.cylinder_mesh(0.2, 0.2, 0.1), Vector3(0.14, -0.02, -h - 0.1), Color(0.2, 0.21, 0.24), 0.0, true)
	housing.rotation_degrees.x = 90.0
	var face := Toon.add(self, Toon.cylinder_mesh(0.165, 0.165, 0.02), Vector3(0.14, -0.02, -h - 0.155), Color(0.96, 0.92, 0.78))
	face.rotation_degrees.x = 90.0
	for k in 10:
		var a := TAU * k / 10.0
		var tick := Toon.add(self, Toon.box_mesh(Vector3(0.012, 0.035, 0.01)),
			Vector3(0.14 + sin(a) * 0.13, -0.02 + cos(a) * 0.13, -h - 0.17), black)
		tick.rotation.z = -a
	_needle = Node3D.new()
	_needle.position = Vector3(0.14, -0.02, -h - 0.18)
	add_child(_needle)
	Toon.add(_needle, Toon.box_mesh(Vector3(0.022, 0.14, 0.01)), Vector3(0, 0.06, 0), Color(0.85, 0.12, 0.1))
	Toon.add(_needle, Toon.sphere_mesh(0.03), Vector3.ZERO, black)

	# red button on a hazard plate
	Toon.add(self, Toon.box_mesh(Vector3(0.13, 0.17, 0.05)), Vector3(0.36, 0.0, -h - 0.04), Color(0.95, 0.8, 0.15), 0.0, true)
	_button = Toon.add(self, Toon.sphere_mesh(0.05), Vector3(0.36, 0.0, -h - 0.09), Color(1.0, 0.1, 0.08), 0.1)
