class_name Weather
extends Node3D
## Weather: clear / rain / fog / thunderstorm. Changes the fog, light, rain
## particles (which follow the camera), road grip and - in storms - lightning.

enum Kind { CLEAR, RAIN, FOG, STORM }

static var grip := 1.0           # multiplies player acceleration/friction (wet = lower)

var kind := Kind.CLEAR
var _env: Environment
var _sun: DirectionalLight3D
var _base_fog := 0.0
var _base_sun := 1.0
var _base_amb := 0.5
var _rain: CPUParticles3D
var _follow: Node3D
var _flash := 0.0
var _next_flash := 6.0


func setup(env: Environment, sun: DirectionalLight3D, follow: Node3D) -> void:
	_env = env
	_sun = sun
	_follow = follow
	_base_fog = env.fog_density
	_base_sun = sun.light_energy
	_base_amb = env.ambient_light_energy
	_rain = CPUParticles3D.new()
	_rain.amount = 700
	_rain.lifetime = 0.9
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(18, 0.5, 18)
	_rain.direction = Vector3(0.15, -1, 0.05)
	_rain.spread = 3.0
	_rain.initial_velocity_min = 24.0
	_rain.initial_velocity_max = 30.0
	_rain.gravity = Vector3(0, -10, 0)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.012, 0.7, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.75, 0.85, 1.0, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = m
	_rain.mesh = streak
	_rain.emitting = false
	_rain.top_level = true
	add_child(_rain)
	set_kind(Loadout.weather)


func set_kind(k: int) -> void:
	kind = k as Kind
	_rain.emitting = kind == Kind.RAIN or kind == Kind.STORM
	match kind:
		Kind.CLEAR:
			_env.fog_density = _base_fog
			_sun.light_energy = _base_sun
			_env.ambient_light_energy = _base_amb
			grip = 1.0
		Kind.RAIN:
			_env.fog_density = _base_fog * 1.5 + 0.002
			_sun.light_energy = _base_sun * 0.45
			_env.ambient_light_energy = _base_amb * 0.8
			grip = 0.75
		Kind.FOG:
			_env.fog_density = _base_fog * 3.0 + 0.03
			_sun.light_energy = _base_sun * 0.5
			_env.ambient_light_energy = _base_amb * 1.1
			grip = 1.0
		Kind.STORM:
			_env.fog_density = _base_fog * 1.8 + 0.004
			_sun.light_energy = _base_sun * 0.25
			_env.ambient_light_energy = _base_amb * 0.6
			grip = 0.6
	_rain.amount = 1400 if kind == Kind.STORM else 700


func _exit_tree() -> void:
	grip = 1.0


func _process(delta: float) -> void:
	if _follow != null and is_instance_valid(_follow):
		_rain.global_position = _follow.global_position + Vector3(0, 14, 0)
	if kind != Kind.STORM:
		return
	_next_flash -= delta
	if _next_flash <= 0.0:
		_flash = 0.35
		_next_flash = randf_range(5.0, 11.0)
		get_tree().create_timer(randf_range(0.4, 1.2)).timeout.connect(func(): Sfx.play("boom", 0.6, -4.0))
	if _flash > 0.0:
		_flash -= delta
		var k := clampf(_flash / 0.35, 0.0, 1.0)
		_env.ambient_light_energy = _base_amb * 0.6 + 2.5 * k * (0.6 + 0.4 * sin(_flash * 80.0))
	else:
		_env.ambient_light_energy = _base_amb * 0.6
