class_name Box
extends RigidBody3D
## A normal cardboard parcel: a bouncy, tumbly RigidBody3D that can be carried.
##
## While carried it is FROZEN (kinematic) and glides toward the average of its
## carriers' hold points - far more stable than dragging a physics body with
## forces. Special boxes extend this class and only override _configure() /
## _decorate() / _loose_process() (see heavy_safe.gd, balloon_box.gd).

# Collision layer bits (layers 1, 2, 3)
const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_BOX := 4
const LAYER_VEHICLE := 8
const LAYER_HOSTILE := 16

@export var box_size := Vector3(0.8, 0.8, 0.8)
@export var box_color := Color(0.85, 0.6, 0.3)

# --- Tunables (subclasses change these in _configure()) -----------------------
var box_name := "Parcel"
var hint_text := ""              # floating label above the box ("" = none)
var hint_height := 0.9
var required_holders := 1        # carriers needed to carry it properly
var max_holders := 1             # carriers that can grab it at once
var solo_speed_mult := 0.85      # carrier speed when under-staffed
var team_speed_mult := 0.85      # carrier speed when properly staffed
var holder_gravity_scale := 1.0  # <1 makes the carrier floaty
var throwable := true
var settle_time := 0.35          # seconds it must rest in the drop zone
var base_tip := 50
var follow_rate := 18.0          # how snappily it follows the hold point
var solo_limit := 2.5            # seconds an under-staffed carrier can cope
var max_spread := 3.4            # carriers further apart than this lose the box
var damage_threshold := 10.0     # impact speed change that starts to hurt it
var waterproof := false          # soaked parcels lose value
var float_factor := 1.5          # >1 floats, <1 sinks (the safe!)
var in_water := false

var integrity := 100.0           # 100 = perfect, 0 = ruined
var holders: Array = []          # carriers (Node3D) currently holding it
var is_held: bool:
	get:
		return not holders.is_empty() or carrier_vehicle != null
var carrier_vehicle: Vehicle = null   # loaded in a pickup / boat
var water_damage := 4.0               # integrity lost per second while soaking
var _carrier_local := Transform3D.IDENTITY

var _targets := {}               # holder -> hold point
var _facings := {}               # holder -> facing vector
var _yaw := 0.0
var _spawn_transform := Transform3D.IDENTITY
var _prev_vel := Vector3.ZERO
var _solo_time := 0.0
var _hurt_cooldown := 0.0
var _box_mesh: BoxMesh
var _hint: Label3D
var _hint_state := ""


## Convenience factory: Box.create(Vector3(0, 1, 0), Color.RED)
static func create(pos: Vector3, color: Color) -> Box:
	var b := Box.new()
	b.box_color = color
	b.position = pos
	return b


# Virtual hooks ---------------------------------------------------------------
func _configure() -> void:
	pass


func _decorate() -> void:
	pass


func _loose_process(_delta: float) -> void:
	if global_position.y < -45.0:
		respawn()


# -----------------------------------------------------------------------------
func _ready() -> void:
	add_to_group("boxes")
	collision_layer = LAYER_BOX
	collision_mask = LAYER_WORLD | LAYER_PLAYER | LAYER_BOX

	# "Cartoon" feel defaults: heavier gravity, bouncy, grippy, tumbles easily.
	mass = 1.0
	gravity_scale = 1.8
	linear_damp = 0.3
	angular_damp = 1.5
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	contact_monitor = true
	max_contacts_reported = 4
	_configure()

	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.35
	physics_material_override = pm
	body_entered.connect(_on_body_entered)

	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	shape.shape = bs
	add_child(shape)

	_box_mesh = Toon.box_mesh(box_size)
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh
	mi.material_override = Toon.mat(box_color, 0.0, true)
	add_child(mi)
	mi.name = "BoxMesh"
	# Darker "packing tape" strip so it reads as a parcel.
	Toon.add(self, Toon.box_mesh(Vector3(box_size.x * 0.22, box_size.y * 1.02, box_size.z * 1.02)),
		Vector3.ZERO, box_color.darkened(0.35))

	_decorate()

	if hint_text != "":
		_hint = Label3D.new()
		_hint.top_level = true
		_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hint.no_depth_test = true
		_hint.pixel_size = 0.008
		_hint.font_size = 34
		_hint.outline_size = 10
		_hint.text = hint_text
		add_child(_hint)

	_spawn_transform = global_transform


func _physics_process(delta: float) -> void:
	_hurt_cooldown = maxf(0.0, _hurt_cooldown - delta)
	if carrier_vehicle != null:
		if not is_instance_valid(carrier_vehicle) or carrier_vehicle.wrecked:
			unload(global_position + Vector3(0, 1.0, 0))
		else:
			global_transform = carrier_vehicle.global_transform * _carrier_local
			_update_hint()
			return
	_prune_holders()
	if holders.is_empty():
		_solo_time = 0.0
		_loose_process(delta)
	else:
		_follow(delta)
		_check_strain(delta)
	# River: buoyancy, current, and soaking.
	var wl := WorldBuilder.water_level(global_position)
	in_water = wl > WorldBuilder.NO_WATER and global_position.y < wl + 0.15 and not freeze
	if in_water:
		var depth := clampf(wl - global_position.y + 0.4, 0.0, 1.0)
		apply_central_force(Vector3.UP * mass * 9.8 * maxf(gravity_scale, 0.0) * float_factor * depth)
		apply_central_force(WorldBuilder.water_flow(global_position) * mass * 1.2)
		linear_velocity = linear_velocity * (1.0 - minf(2.5 * delta, 0.5))
		if not waterproof:
			integrity = maxf(0.0, integrity - water_damage * delta)
	# Low-gravity street events: cancel part of gravity on loose boxes.
	if Director.gravity_mult != 1.0 and not freeze and gravity_scale > 0.0:
		apply_central_force(Vector3.UP * mass * 9.8 * gravity_scale * (1.0 - Director.gravity_mult))
	_update_hint()
	_prev_vel = linear_velocity


# ------------------------------------------------------------------ carrying --
## Distance from a world point to this box's surface (0 when inside).
func surface_distance(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	var h := box_size * 0.5
	var c := Vector3(clampf(l.x, -h.x, h.x), clampf(l.y, -h.y, h.y), clampf(l.z, -h.z, h.z))
	return (l - c).length()


func can_join() -> bool:
	return holders.size() < max_holders and carrier_vehicle == null


## Strap the box into a vehicle's cargo bed.
func load_into(v: Vehicle, local: Transform3D) -> void:
	for h in holders.duplicate():
		_remove_holder(h)
	carrier_vehicle = v
	_carrier_local = local
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	Sfx.play("drop", 1.2, -4.0)


func unload(at: Vector3) -> void:
	carrier_vehicle = null
	global_position = at
	_unfreeze(Vector3.ZERO)


func needs_help() -> bool:
	return is_held and holders.size() < required_holders


## Should the helper bot come and lend a hand? (Panic Parcel overrides this.)
func help_wanted() -> bool:
	return needs_help()


func speed_multiplier_for(_by: Node3D) -> float:
	return solo_speed_mult if holders.size() < required_holders else team_speed_mult


## A carrier grabs the box. Returns false if there is no room.
func pick_up(by: Node3D, point: Vector3, facing: Vector3) -> bool:
	if holders.size() >= max_holders or holders.has(by):
		return false
	var first := holders.is_empty()
	holders.append(by)
	_targets[by] = point
	_facings[by] = facing
	if first:
		_yaw = atan2(-facing.x, -facing.z)
		_solo_time = 0.0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		freeze = true
		collision_layer = 0
		collision_mask = 0
	Sfx.play("pickup" if throwable else "grunt")
	return true


## Called by every carrier each physics frame.
func hold_update(by: Node3D, point: Vector3, facing: Vector3) -> void:
	if holders.has(by):
		_targets[by] = point
		_facings[by] = facing


## A carrier lets go. `velocity` is only used if nobody is left holding it.
func release_holder(by: Node3D, velocity: Vector3) -> void:
	if not holders.has(by):
		return
	_remove_holder(by)
	if holders.is_empty():
		_unfreeze(velocity)


func respawn() -> void:
	for h in holders.duplicate():
		_remove_holder(h)
	_unfreeze(Vector3.ZERO)
	global_transform = _spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _remove_holder(h) -> void:
	holders.erase(h)
	_targets.erase(h)
	_facings.erase(h)


func _prune_holders() -> void:
	var lost := false
	for h in holders.duplicate():
		if not is_instance_valid(h):
			_remove_holder(h)
			lost = true
	if lost and holders.is_empty():
		_unfreeze(Vector3.ZERO)


func _unfreeze(velocity: Vector3) -> void:
	collision_layer = LAYER_BOX
	collision_mask = LAYER_WORLD | LAYER_PLAYER | LAYER_BOX
	freeze = false
	sleeping = false
	linear_velocity = velocity
	var spin := clampf(velocity.length() * 0.3, 0.5, 4.0)
	angular_velocity = Vector3(
		randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * spin


func _follow(delta: float) -> void:
	var sum := Vector3.ZERO
	var face := Vector3.ZERO
	var count := 0
	for h in holders:
		if _targets.has(h):
			sum += _targets[h]
			face += _facings[h]
			count += 1
	if count == 0:
		return
	var t := 1.0 - exp(-follow_rate * delta)
	global_position = global_position.lerp(sum / count, t)
	if holders.size() >= 2 and _targets.has(holders[0]) and _targets.has(holders[1]):
		var d: Vector3 = _targets[holders[1]] - _targets[holders[0]]
		d.y = 0.0
		if d.length() > 0.3:          # two carriers: the box lies between them
			_yaw = atan2(-d.z, d.x)
	elif face.length() > 0.3:       # carriers facing each other cancel out: keep yaw
		_yaw = atan2(-face.x, -face.z)
	var current := global_basis.get_rotation_quaternion()
	global_basis = Basis(current.slerp(Quaternion(Vector3.UP, _yaw), t))


func _check_strain(delta: float) -> void:
	if holders.size() < required_holders:
		_solo_time += delta
		if _solo_time >= solo_limit:
			_force_drop()
			return
	else:
		_solo_time = maxf(0.0, _solo_time - delta * 2.0)
	if holders.size() >= 2:
		var a: Node3D = holders[0]
		var b: Node3D = holders[1]
		if a.global_position.distance_to(b.global_position) > max_spread:
			_force_drop()


## Everyone loses their grip (too heavy / pulled apart).
func _force_drop() -> void:
	Sfx.play("hit")
	for h in holders.duplicate():
		_remove_holder(h)
	_unfreeze(Vector3.ZERO)


# ------------------------------------------------------------------- damage --
func _on_body_entered(_body: Node) -> void:
	if is_held or _hurt_cooldown > 0.0:
		return
	var impact := (_prev_vel - linear_velocity).length()
	if impact > damage_threshold:
		_hurt_cooldown = 0.25
		integrity = maxf(0.0, integrity - (impact - damage_threshold) * 5.0)
		Sfx.play("hit", randf_range(0.9, 1.1))
		# The city notices big crashes (townsfolk remember them, the director counts them).
		get_tree().call_group("townsfolk", "on_crash", global_position, impact)
		get_tree().call_group("director", "on_crash", global_position, impact)
		get_node("BoxMesh").material_override = Toon.mat(box_color.darkened((100.0 - integrity) / 160.0), 0.0, true)
	elif impact > 4.0:
		_hurt_cooldown = 0.15
		Sfx.play("drop", randf_range(0.9, 1.15), -8.0)


# --------------------------------------------------------------------- hint --
func _update_hint() -> void:
	if _hint == null:
		return
	_hint.global_position = global_position + Vector3(0.0, hint_height, 0.0)
	var state := "heavy" if needs_help() else "ok"
	if state != _hint_state:
		_hint_state = state
		if state == "heavy":
			_hint.text = "TOO HEAVY! NEED 2!"
			_hint.modulate = Color(1.0, 0.3, 0.25)
		else:
			_hint.text = hint_text
			_hint.modulate = Color.WHITE
