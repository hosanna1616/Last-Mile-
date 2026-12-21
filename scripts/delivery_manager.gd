class_name DeliveryManager
extends Node3D
## Runs one expedition: tracks time, watches the build-site pad for the crate,
## then hands over to the "Build House" screen and the final results.

enum State { MENU, PLAYING, BUILD, DONE }

signal crate_delivered
signal run_finished

var state: State = State.MENU
var elapsed := 0.0
var score := 0
var crate: Box
var zone_center := Vector3.ZERO
var zone_radius := 3.6
var result_title := ""
var result_text := ""
var par_time := 840.0            # 14 minutes is a good run

var _column_mat: StandardMaterial3D
var _disc_mat: StandardMaterial3D
var _pulse := 0.0
var _inside := 0.0


func setup(center: Vector3, crate_pos: Vector3) -> void:
	zone_center = center
	add_to_group("delivery")
	_build_zone()
	spawn_crate(crate_pos)


func spawn_crate(pos: Vector3) -> void:
	if is_instance_valid(crate):
		crate.queue_free()
	crate = Parcels.make(Loadout.package, pos)
	add_child(crate)
	# bonus parcels lie next to the main package: any that reach the pad score extra
	for i in 2:
		var bp := Parcels.make(3 + i, pos + Vector3(-1.6 - i * 1.1, 0.4, 2.2 - i * 0.8))
		bp.add_to_group("bonus")
		add_child(bp)


func start_run() -> void:
	elapsed = 0.0
	score = 0
	_inside = 0.0
	state = State.PLAYING
	Sfx.play("start")


func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return
	elapsed += delta
	if not is_instance_valid(crate):
		return
	if crate.is_held:
		_inside = 0.0
		return
	var flat := Vector2(crate.global_position.x - zone_center.x, crate.global_position.z - zone_center.z)
	var calm := crate.linear_velocity.length() < 3.0
	if flat.length() < zone_radius and absf(crate.global_position.y - zone_center.y) < 3.0 and calm:
		_inside += delta
		if _inside >= crate.settle_time:
			_deliver()
	else:
		_inside = 0.0


func _process(delta: float) -> void:
	_pulse += delta
	var a := 0.5 + 0.5 * sin(_pulse * 3.0)
	if _column_mat != null:
		_column_mat.albedo_color = Color(0.3, 1.0, 0.55, 0.08 + 0.07 * a)
		_disc_mat.albedo_color = Color(0.3, 1.0, 0.55, 0.35 + 0.25 * a)


func _deliver() -> void:
	state = State.BUILD
	Sfx.play("deliver")
	_confetti(crate.global_position)
	var integrity := crate.integrity
	bonus_count = 0
	for n in get_tree().get_nodes_in_group("bonus"):
		var bp := n as Box
		if is_instance_valid(bp) and not bp.is_held and Vector2(bp.global_position.x - zone_center.x, bp.global_position.z - zone_center.z).length() < zone_radius + 12.0:
			bonus_count += 1
			_bonus_value += int(900.0 * bp.integrity / 100.0)
	crate.remove_from_group("boxes")
	crate.queue_free()
	_integrity = integrity
	crate_delivered.emit()


var _integrity := 100.0
var bonus_count := 0
var _bonus_value := 0


## Called when the player presses BUILD on the Build House screen.
func finish_build() -> void:
	var time_bonus := int(maxf(par_time - elapsed, 0.0) * 6.0)
	var cond := int(5000.0 * _integrity / 100.0)
	var penalty := (Loadout.attempts - 1) * 350
	score = maxi(cond + time_bonus + 3000 + _bonus_value - penalty, 500)
	var grade := "D"
	result_title = "HOUSE BUILT"
	if score >= 11500:
		grade = "S"
		result_title = "LEGENDARY DELIVERY"
	elif score >= 9000:
		grade = "A"
		result_title = "SOLID DELIVERY"
	elif score >= 6500:
		grade = "B"
		result_title = "MADE IT"
	elif score >= 4000:
		grade = "C"
		result_title = "BARELY MADE IT"
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	result_text = "Time on the route: %d:%02d\nCrate condition: %d%%\nAttempts: %d\nPayout: %d coins\nGrade: %s" % [mins, secs, int(_integrity), Loadout.attempts, score, grade]
	state = State.DONE
	run_finished.emit()


# ------------------------------------------------------------------- visuals --
func _build_zone() -> void:
	_column_mat = Toon.glass(Color(0.3, 1.0, 0.55, 0.15))
	_disc_mat = Toon.glass(Color(0.3, 1.0, 0.55, 0.5))
	var column := MeshInstance3D.new()
	column.mesh = Toon.cylinder_mesh(zone_radius, zone_radius, 12.0)
	column.material_override = _column_mat
	column.position = zone_center + Vector3(0, 6.0, 0)
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(column)
	var disc := MeshInstance3D.new()
	disc.mesh = Toon.cylinder_mesh(zone_radius, zone_radius, 0.06)
	disc.material_override = _disc_mat
	disc.position = zone_center + Vector3(0, 0.1, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	var label := Label3D.new()
	label.text = "BUILD SITE\nSET THE CRATE DOWN HERE"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 56
	label.pixel_size = 0.01
	label.outline_size = 14
	label.modulate = Color(0.7, 1.0, 0.8)
	label.position = zone_center + Vector3(0, 5.2, 0)
	add_child(label)


func _confetti(pos: Vector3) -> void:
	for c in [Color(1.0, 0.85, 0.2), Color(1.0, 0.4, 0.6), Color(0.3, 0.85, 1.0), Color(0.5, 1.0, 0.5)]:
		var p := CPUParticles3D.new()
		p.position = pos
		p.emitting = false
		p.one_shot = true
		p.amount = 24
		p.lifetime = 1.4
		p.explosiveness = 1.0
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 9.0
		p.gravity = Vector3(0, -12, 0)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.14, 0.14, 0.14)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		mesh.material = m
		p.mesh = mesh
		add_child(p)
		p.emitting = true
		get_tree().create_timer(2.5).timeout.connect(p.queue_free)
