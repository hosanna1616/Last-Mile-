class_name Boulder
extends Node3D
## Rockfall on the mountain trail. Every few seconds, while a courier is on this
## leg, a boulder rumbles loose from the top and rolls straight down. Dodge it.

const RADIUS := 1.6

var spec: Dictionary = {}
var _state := "wait"
var _timer := 2.0
var _x := 0.0
var _z := 0.0
var _dust: CPUParticles3D
var _rock: MeshInstance3D
var _warn: Label3D
var _speed := 9.5


func setup(s: Dictionary) -> void:
	spec = s


func _ready() -> void:
	add_to_group("boulders")
	_timer = float(spec["period"]) * randf_range(0.4, 1.0)
	_rock = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = RADIUS
	sm.height = RADIUS * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	_rock.mesh = sm
	_rock.material_override = Mats.rock(Color(0.3, 0.28, 0.28), Color(0.6, 0.52, 0.45), 0.35, 2.0, 0.0)
	_rock.visible = false
	add_child(_rock)
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.amount = 36
	_dust.lifetime = 1.1
	_dust.direction = Vector3.UP
	_dust.spread = 50.0
	_dust.initial_velocity_min = 1.0
	_dust.initial_velocity_max = 3.0
	_dust.gravity = Vector3(0, 0.8, 0)
	var dm := SphereMesh.new()
	dm.radius = 0.55
	dm.height = 1.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.7, 0.62, 0.52, 0.45)
	dm.material = mat
	_dust.mesh = dm
	add_child(_dust)
	_warn = Label3D.new()
	_warn.text = "!  ROCKFALL  !"
	_warn.font_size = 60
	_warn.pixel_size = 0.012
	_warn.outline_size = 14
	_warn.modulate = Color(1.0, 0.35, 0.2)
	_warn.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_warn.no_depth_test = true
	_warn.visible = false
	add_child(_warn)


func _surface_y(x: float) -> float:
	return float(spec["y_from"]) + float(spec["dy_dx"]) * (x - float(spec["x_from"]))


## Is some courier on this leg of the trail?
func _someone_on_leg() -> bool:
	var x0 := minf(float(spec["x_from"]), float(spec["x_to"]))
	var x1 := maxf(float(spec["x_from"]), float(spec["x_to"]))
	for n in get_tree().get_nodes_in_group("players"):
		var p := (n as Node3D).global_position
		if p.x > x0 - 6.0 and p.x < x1 + 6.0 and p.z > float(spec["z0"]) - 3.0 and p.z < float(spec["z1"]) + 3.0 and absf(p.y - _surface_y(clampf(p.x, x0, x1))) < 5.0:
			return true
	return false


func _physics_process(delta: float) -> void:
	match _state:
		"wait":
			_timer -= delta
			if _timer <= 0.0:
				if _someone_on_leg():
					_begin_warning()
				else:
					_timer = 1.5
		"warn":
			_timer -= delta
			_dust.global_position = Vector3(float(spec["x_from"]), _surface_y(float(spec["x_from"])) + 1.0, _z)
			_warn.global_position = Vector3(float(spec["x_from"]), _surface_y(float(spec["x_from"])) + 4.5, _z)
			if _timer <= 0.0:
				_state = "roll"
				_x = float(spec["x_from"])
				_rock.visible = true
				_warn.visible = false
		"roll":
			var dir := signf(float(spec["x_to"]) - float(spec["x_from"]))
			_speed = minf(_speed + delta * 1.5, 15.0)
			_x += dir * _speed * delta
			var y := _surface_y(_x) + RADIUS
			_rock.global_position = Vector3(_x, y, _z)
			_rock.rotate_z(-dir * _speed * delta / RADIUS)
			_dust.global_position = _rock.global_position - Vector3(0, RADIUS * 0.7, 0)
			_dust.emitting = true
			for n in get_tree().get_nodes_in_group("players"):
				var p := n as Player
				if p == null or p.dead:
					continue
				var d := Vector2(p.global_position.x - _x, p.global_position.z - _z).length()
				if d < RADIUS + 0.45 and absf(p.global_position.y - (y - RADIUS)) < 2.6:
					p.kill("Crushed by a boulder")
			if (dir > 0.0 and _x >= float(spec["x_to"])) or (dir < 0.0 and _x <= float(spec["x_to"])):
				_state = "wait"
				_rock.visible = false
				_dust.emitting = false
				_timer = float(spec["period"]) * randf_range(0.8, 1.3)
				Sfx.play("boom", 0.5, -4.0)


func _begin_warning() -> void:
	_state = "warn"
	_timer = 1.5
	_speed = 7.0
	# aim near a courier so it is always a threat, but still dodgeable
	var zc := (float(spec["z0"]) + float(spec["z1"])) * 0.5
	var pl := get_tree().get_nodes_in_group("players")
	if not pl.is_empty():
		zc = (pl[randi() % pl.size()] as Node3D).global_position.z + randf_range(-4.0, 4.0)
	_z = clampf(zc, float(spec["z0"]) + RADIUS, float(spec["z1"]) - RADIUS)
	_warn.visible = true
	_dust.emitting = true
	Sfx.play("boom", 0.4, -2.0)
	get_tree().call_group("main", "shake_cam", 0.12)
