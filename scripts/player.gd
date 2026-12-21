class_name Player
extends CharacterBody3D
## The courier. Moves (camera-relative), sprints, swims, jumps, carries (together
## with a partner), drives vehicles, fires the pulse blaster, revives a downed
## partner - and scraps with its sibling when they run into each other.
## Built entirely in code. The partner (helper_bot.gd) extends this class and
## only replaces the input hooks (_read_move, _jump_pressed, ...).

const CALLS := ["GO GO GO!", "HELP ME!", "WAIT UP!", "NICE ONE!"]
const SHOUTS := ["AAAH!", "MY PARCEL!", "OW!!", "NOT AGAIN!", "WHOA!!"]
const FIGHT_A := ["GIVE IT BACK!", "YOU ALWAYS DO THIS!", "I'M TELLING MUM!", "THAT WAS MY SIDE!", "GET OFF ME!"]
const FIGHT_B := ["YOU STARTED IT!", "WATCH WHERE YOU'RE GOING!", "NO, YOU!", "OW! MY HAIR!", "I'M OLDER, I WIN!"]

static var cam_yaw := 0.0          # set by the camera each frame (movement is relative to it)

@export var player_id: int = 1
@export var body_color := Color(0.2, 0.55, 0.95)
var outfit: Dictionary = {}

@export_group("Movement")
@export var max_speed := 6.0
@export var sprint_mult := 1.45
@export var acceleration := 28.0
@export var friction := 22.0
@export var jump_velocity := 7.0
@export var gravity := 22.0
@export var turn_speed := 12.0

@export_group("Carrying")
@export var reach := 1.9
@export var hold_distance := 0.95
@export var hold_height := 1.0
@export var throw_force := 9.0
@export var push_strength := 18.0

var input_enabled := true
var puppet := false                # online guest view: state comes from the host
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_vel := Vector3.ZERO
var world_input := false           # true = _read_move() is already in world space (the bot)
var held_box: Box = null
var swimming := false
var vehicle: Vehicle = null
var dead := false
var downed := false
var immortal := false              # bots get knocked out instead of dying
var stamina := 1.0
var sprinting := false
var display_name := "You"

var _act := {}
var _input_dir := Vector3.ZERO
var _visual: Node3D
var _body: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _lamp: SpotLight3D
var _time := 0.0
var _stride := 0.0
var _was_on_floor := true
var _was_swimming := false
var _spawn_pos := Vector3.ZERO
var _pending_launch := Vector3.ZERO
var _cartoon := false
var _stun_left := 0.0
var _fire_cool := 0.0
var _bubble: Label3D
var _bubble_left := 0.0
var _stamina_delay := 0.0
var _fall_peak := 0.0
var _last_pos := Vector3.ZERO
var _fight_left := 0.0
var _fight_cd := 0.0
var _fight_with: Player = null
var _fight_talk := 0.0
var _downed_left := 0.0
var _revive_prog := 0.0
var _partner_side := 0.0


func _ready() -> void:
	add_to_group("players")
	collision_layer = Box.LAYER_PLAYER
	collision_mask = Box.LAYER_WORLD | Box.LAYER_BOX
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	if outfit.is_empty():
		outfit = Loadout.get_outfit(Loadout.outfit)
	for n in ["move_left", "move_right", "move_up", "move_down", "jump", "interact", "throw", "fire", "sprint", "rope"]:
		_act[n] = "p%d_%s" % [player_id, n]
	_build_body()
	_bubble = Label3D.new()
	_bubble.top_level = true
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.font_size = 42
	_bubble.pixel_size = 0.008
	_bubble.outline_size = 12
	_bubble.modulate = Color(1.0, 0.95, 0.6)
	_bubble.visible = false
	add_child(_bubble)
	_fight_cd = 5.0            # no sibling scrap while everyone is still getting into position
	_spawn_pos = global_position
	_fall_peak = global_position.y
	_last_pos = global_position


func _exit_tree() -> void:
	if _has_box():
		held_box.release_holder(self, Vector3.ZERO)
	held_box = null


## Swap the clothes (called from the title-screen loadout).
func set_outfit(o: Dictionary) -> void:
	outfit = o
	if _visual != null:
		var yaw := _visual.rotation.y
		_visual.queue_free()
		_make_visual_root()
		_visual.rotation.y = yaw
		_build_visuals()


## Fling the character (explosions, bears, bumpers...).
func launch(v: Vector3) -> void:
	_pending_launch += v
	if _has_box() and v.length() > 8.0:
		_let_go(false)


## Knocked silly: can't act for `seconds`, shouts and drops the parcel.
func stun(seconds: float, text: String) -> void:
	_stun_left = maxf(_stun_left, seconds)
	if _has_box():
		_let_go(false)
	say(text if text != "" else SHOUTS[randi() % SHOUTS.size()])
	Sfx.play("shout", randf_range(0.9, 1.25))


func hit_by_vehicle(_dir: Vector3) -> void:
	kill("Hit by a car")


var _shout_cd := 0.0
const PANIC := {
	"snake": ["SNAAAKE!! NOPE NOPE NOPE!", "MOMMYYYY!! A NOODLE!", "I HATE SNAKES!!", "NOT TODAY, SPAGHETTI!", "WHY IS IT LOOKING AT ME?!"],
	"lion": ["BIG KITTY?! BAD KITTY!", "NICE KITTY... NICE... AAAAH!", "LION KING?! NOT MY KING!", "RUUUN!! I'M TOO TASTY!", "MEOW?? WRONG MEOW!"],
}


## Panic scream when a snake / lion shows up.
func shout_funny(kind: String) -> void:
	if _shout_cd > 0.0 or dead or downed or not PANIC.has(kind):
		return
	_shout_cd = 6.0
	say((PANIC[kind] as Array).pick_random())
	Sfx.play("scream", randf_range(0.8, 1.45) if player_id == 1 else randf_range(1.1, 1.6), -2.0)
	if vehicle == null and is_on_floor():
		velocity.y = 4.0
		_body.scale = _squash(0.8, 1.25)


func say(text: String) -> void:
	if _bubble == null:
		return
	_bubble.text = text
	_bubble.visible = true
	_bubble_left = 2.4


func callout(i: int) -> void:
	say(CALLS[i % CALLS.size()])
	Sfx.play("chat", 1.0 + i * 0.12, -4.0)
	get_tree().call_group("players", "on_callout", self, i)


func on_callout(_from: Node3D, _i: int) -> void:
	pass


func reset_to(pos: Vector3) -> void:
	if _has_box():
		held_box.release_holder(self, Vector3.ZERO)
	held_box = null
	global_position = pos
	_spawn_pos = pos
	velocity = Vector3.ZERO
	_stun_left = 0.0
	dead = false
	downed = false
	_fight_left = 0.0
	_fall_peak = pos.y
	_last_pos = pos
	stamina = 1.0


# ------------------------------------------------------------ life and death --
## Lethal hit. Humans die (and the run restarts); bots get knocked out instead.
func kill(cause: String) -> void:
	if dead:
		return
	if immortal:
		down(cause, 14.0)
		return
	die(cause)


func die(cause: String) -> void:
	if dead:
		return
	dead = true
	downed = false
	if _has_box():
		_let_go(false)
	if vehicle != null:
		vehicle.leave(self)
		_set_riding(false)
	velocity = Vector3.ZERO
	say("")
	_bubble.visible = false
	Sfx.play("shout", 0.55)
	get_tree().call_group("main", "on_player_died", self, cause)


## Mauled / zapped but alive: a partner can revive you by holding E next to you.
func down(cause: String, seconds: float = 10.0) -> void:
	if dead or downed:
		return
	downed = true
	_downed_left = seconds
	_revive_prog = 0.0
	if _has_box():
		_let_go(false)
	if vehicle != null:
		vehicle.leave(self)
		_set_riding(false)
	velocity = Vector3.ZERO
	say("HELP!")
	Sfx.play("shout", 0.7)
	get_tree().call_group("main", "notify", "%s is DOWN (%s)! Hold E next to them to revive." % [display_name, cause])


func revive() -> void:
	downed = false
	_downed_left = 0.0
	_revive_prog = 0.0
	_stun_left = 0.4
	say("Thanks!")
	Sfx.play("start", 1.3, -6.0)


func _downed_partner_near() -> Player:
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p != null and p != self and p.downed and not p.dead and global_position.distance_to(p.global_position) < 2.6:
			return p
	return null


# --------------------------------------------------------------- the frame ----
func _puppet_tick(delta: float) -> void:
	_time += 0.0
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			_bubble.visible = false
	_bubble.global_position = global_position + Vector3(0, 2.5, 0)
	if net_pos == Vector3.ZERO:
		return
	if global_position.distance_to(net_pos) > 6.0:
		global_position = net_pos
	else:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-16.0 * delta))
	velocity = net_vel
	_input_dir = Vector3.ZERO
	_visual.rotation.y = lerp_angle(_visual.rotation.y, net_yaw, 1.0 - exp(-14.0 * delta))
	_lamp.visible = global_position.x > 270.0 and global_position.x < 440.0 and global_position.y < -3.0 and not dead
	_update_visuals(delta)


func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_tick(delta)
		return
	_validate_carry()
	_stun_left = maxf(0.0, _stun_left - delta)
	_fire_cool = maxf(0.0, _fire_cool - delta)
	_shout_cd = maxf(0.0, _shout_cd - delta)
	_fight_cd = maxf(0.0, _fight_cd - delta)
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			_bubble.visible = false
	_bubble.global_position = global_position + Vector3(0, 2.5, 0)
	_lamp.visible = global_position.x > 270.0 and global_position.x < 440.0 and global_position.y < -3.0 and not dead

	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		velocity.y -= gravity * delta
		move_and_slide()
		_update_visuals(delta)
		return
	if downed:
		_tick_downed(delta)
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		velocity.y -= gravity * delta
		move_and_slide()
		_update_visuals(delta)
		return
	if _rope_t >= 0.0:
		_tick_rope(delta)
		_update_visuals(delta)
		return
	if vehicle != null:
		_think(delta)
		_handle_ride_actions()
		_update_visuals(delta)
		return

	_think(delta)
	_tick_fight(delta)
	_handle_movement(delta)
	_handle_actions()
	_update_carry()
	_check_sibling_bump()
	_update_visuals(delta)


func _tick_downed(delta: float) -> void:
	_downed_left -= delta
	var rescuer := _downed_partner_near()
	var holding := false
	if rescuer != null and rescuer.input_enabled and not rescuer.downed and not rescuer.dead:
		holding = rescuer._interact_held()
	if holding:
		_revive_prog += delta
		say("REVIVING %d%%" % int(clampf(_revive_prog / 1.3, 0.0, 1.0) * 100.0))
		if _revive_prog >= 1.3:
			revive()
			return
	else:
		_revive_prog = maxf(0.0, _revive_prog - delta * 0.5)
		if _bubble_left <= 0.2:
			say("HELP!  %ds" % ceili(maxf(_downed_left, 0.0)))
	if _downed_left <= 0.0:
		if immortal:
			revive()
		else:
			die("Bled out - nobody came to help")


# ------------------------------------------------- input hooks (bot overrides) --
func _think(_delta: float) -> void:
	pass


func _read_move() -> Vector2:
	return Input.get_vector(_act["move_left"], _act["move_right"], _act["move_up"], _act["move_down"])


func _jump_pressed() -> bool:
	return Input.is_action_just_pressed(_act["jump"])


func _interact_pressed() -> bool:
	return Input.is_action_just_pressed(_act["interact"])


func _interact_held() -> bool:
	return Input.is_action_pressed(_act["interact"])


func _throw_pressed() -> bool:
	return Input.is_action_just_pressed(_act["throw"])


func _fire_pressed() -> bool:
	return Input.is_action_pressed(_act["fire"])


func _sprint_pressed() -> bool:
	return Input.is_action_pressed(_act["sprint"])


func _chat_pressed() -> int:
	for i in 4:
		if Input.is_action_just_pressed("p%d_chat%d" % [player_id, i]):
			return i
	return -1


# ----------------------------------------------------------------- movement --
func _handle_movement(delta: float) -> void:
	var can_act := input_enabled and _stun_left <= 0.0 and _fight_left <= 0.0
	var v := _read_move() if can_act else Vector2.ZERO
	_input_dir = Vector3(v.x, 0.0, v.y)
	if _input_dir.length() > 1.0:
		_input_dir = _input_dir.normalized()
	if not world_input:
		_input_dir = _input_dir.rotated(Vector3.UP, cam_yaw)      # relative to the camera

	swimming = WorldBuilder.in_water(global_position)
	if swimming and not _was_swimming:
		Sfx.play("splash")
	_was_swimming = swimming

	# sprint + stamina
	sprinting = can_act and _input_dir.length_squared() > 0.1 and _sprint_pressed() and stamina > 0.05 and not swimming
	_stamina_delay = maxf(0.0, _stamina_delay - delta)
	if sprinting:
		stamina = maxf(0.0, stamina - delta * 0.3)
		_stamina_delay = 1.0
	elif _stamina_delay <= 0.0:
		stamina = minf(1.0, stamina + delta * 0.3)

	var speed_mult := held_box.speed_multiplier_for(self) if _has_box() else 1.0
	if swimming:
		speed_mult *= 0.5
	if sprinting:
		speed_mult *= sprint_mult
	var gravity_mult := (held_box.holder_gravity_scale if _has_box() else 1.0) * Director.gravity_mult
	var slip := Director.slip_factor * Weather.grip          # <1 on slippery / wet streets

	var target := _input_dir * max_speed * speed_mult
	if swimming:
		target += WorldBuilder.water_flow(global_position) * 0.6
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := (acceleration if _input_dir.length_squared() > 0.0001 else friction) * slip
	horizontal = horizontal.move_toward(target, rate * delta)
	horizontal += _carry_spacing(delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if swimming:
		var wl := WorldBuilder.water_level(global_position)
		velocity.y = move_toward(velocity.y, (wl - 1.0 - global_position.y) * 3.0, 25.0 * delta)
		if can_act and _jump_pressed():
			if _try_jump_into_boat():
				return
			velocity.y = 6.0
	elif is_on_floor():
		velocity.y = 0.0
		if can_act and _jump_pressed():
			if _try_jump_into_boat():
				return
			velocity.y = jump_velocity
			Sfx.play("jump", randf_range(0.95, 1.1), -6.0)
	else:
		velocity.y = maxf(velocity.y - gravity * gravity_mult * delta, -34.0)

	if _pending_launch != Vector3.ZERO:
		velocity += _pending_launch
		_pending_launch = Vector3.ZERO

	move_and_slide()
	_push_loose_boxes(delta)

	# fall damage: a long drop kills
	if (global_position - _last_pos).length() > 4.0 + velocity.length() * delta * 2.0 and absf(global_position.y - _last_pos.y) > 3.0 and velocity.y > -20.0:
		_fall_peak = global_position.y
	_last_pos = global_position
	if swimming or vehicle != null:
		_fall_peak = global_position.y
	elif is_on_floor():
		if _fall_peak - global_position.y > 11.0:
			kill("Fell from a great height")
		_fall_peak = global_position.y
	else:
		_fall_peak = maxf(_fall_peak, global_position.y)
	if global_position.y < -30.0:
		kill("Fell into the void")


## Keeps two carriers a crate-length apart so the box never collides with them.
## SPACE near a boat = leap straight into it (no need to walk to the seat).
func _try_jump_into_boat() -> bool:
	if _has_box() or vehicle != null:
		return false
	var v := Vehicle.nearest(get_tree(), global_position)
	if v == null or v.kind != Vehicle.Kind.BOAT:
		return false
	_board(v)
	if vehicle == null:
		return false
	Sfx.play("jump", 0.8)
	Sfx.play("splash", 1.2, -8.0)
	say("WHEEE!")
	return true


func _carry_spacing(delta: float) -> Vector3:
	if not _has_box() or held_box.holders.size() < 2:
		return Vector3.ZERO
	for h in held_box.holders:
		if h != self and is_instance_valid(h):
			var d: Vector3 = (h as Node3D).global_position - global_position
			d.y = 0.0
			var dist := d.length()
			if dist < 0.01:
				return Vector3.ZERO
			if dist < 1.7:
				return -d / dist * (1.7 - dist) * 7.0 * delta * 8.0
			if dist > 2.9:
				return d / dist * (dist - 2.9) * 3.0 * delta * 8.0
	return Vector3.ZERO


func _push_loose_boxes(delta: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as RigidBody3D
		if body == null:
			continue
		var n := c.get_normal()
		n.y = 0.0
		if n.length_squared() < 0.001:
			continue
		body.apply_central_impulse(-n.normalized() * push_strength * delta)


# -------------------------------------------------------- sibling scuffles ----
## Two siblings running into each other start a scrap (and drop the crate!).
func _check_sibling_bump() -> void:
	if _fight_cd > 0.0 or _fight_left > 0.0 or vehicle != null:
		return
	for n in get_tree().get_nodes_in_group("players"):
		var o := n as Player
		if o == null or o == self or o.player_id < player_id or o.dead or o.downed or o.vehicle != null:
			continue
		if o._fight_cd > 0.0 or o._fight_left > 0.0:
			continue
		if _has_box() and held_box == o.held_box:
			continue                       # carrying together is not a fight
		var d := o.global_position - global_position
		d.y = 0.0
		var dist := d.length()
		if dist > 1.0 or dist < 0.01:
			return
		var closing := (velocity - o.velocity).dot(d / dist)
		if closing > 3.2:
			start_fight(o)
			o.start_fight(self)
			get_tree().call_group("main", "fight_fx", (global_position + o.global_position) * 0.5)
			return


func start_fight(other: Player) -> void:
	_fight_left = 2.6
	_fight_cd = 9.0
	_fight_with = other
	_fight_talk = 0.0
	if _has_box():
		_let_go(false)
	Sfx.play("hit", randf_range(0.9, 1.2))


func _tick_fight(delta: float) -> void:
	if _fight_left <= 0.0:
		return
	_fight_left -= delta
	_fight_talk -= delta
	if _fight_talk <= 0.0:
		_fight_talk = 0.9
		var pool: Array = FIGHT_A if player_id % 2 == 1 else FIGHT_B
		say(pool[randi() % pool.size()])
	if _fight_with != null and is_instance_valid(_fight_with):
		var to := _fight_with.global_position - global_position
		to.y = 0.0
		if to.length() > 0.05:
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-14.0 * delta))
	if _fight_left <= 0.0:
		if _fight_with != null and is_instance_valid(_fight_with):
			var away := global_position - _fight_with.global_position
			away.y = 0.0
			launch(away.normalized() * 5.0 + Vector3.UP * 2.5)
		stun(0.6, "HMPH!")
		_fight_with = null


# ------------------------------------------------------------------ actions --
func _has_box() -> bool:
	return held_box != null and is_instance_valid(held_box)


func _validate_carry() -> void:
	if held_box != null and (not is_instance_valid(held_box) or not held_box.holders.has(self)):
		held_box = null


func _handle_actions() -> void:
	if not input_enabled or _stun_left > 0.0 or _fight_left > 0.0:
		return
	var chat := _chat_pressed()
	if chat >= 0:
		callout(chat)
	# reviving a downed partner (hold E next to them)
	if _downed_partner_near() != null and _interact_held():
		return
	if _interact_pressed():
		var v := Vehicle.nearest(get_tree(), global_position)
		if _has_box():
			if v != null and v.cargo == null:
				_board(v)
			else:
				_let_go(false)
		else:
			var b := _nearest_pickable()
			if b != null:
				_try_pick_up()
			elif v != null:
				_board(v)
	elif _has_box() and _throw_pressed():
		_let_go(true)
	if _fire_pressed():
		_try_fire()
	if _rope_pressed():
		_try_rope()


# ------------------------------------------------------------------- rope ----
var _rope_t := -1.0
var _rope_dur := 1.0
var _rope_from := Vector3.ZERO
var _rope_to := Vector3.ZERO
var _rope_mesh: MeshInstance3D
const ROPE_MAX := 22.0


func _rope_pressed() -> bool:
	return Input.is_action_just_pressed(_act["rope"])


## Climbing rope: hooks the nearest ledge above the wall in front of you and hauls you up.
func _try_rope() -> void:
	if _has_box():
		say("Need both hands!")
		return
	var space := get_world_3d().direct_space_state
	var dir := _facing()
	var chest := global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(chest, chest + dir * 3.6, Box.LAYER_WORLD)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		say("Nothing to hook onto")
		Sfx.play("tick")
		return
	var wall_dist: float = chest.distance_to(hit["position"])
	var top := -1.0
	var h := 1.0
	while h <= ROPE_MAX:
		var o := global_position + Vector3(0, h, 0)
		var r := PhysicsRayQueryParameters3D.create(o, o + dir * (wall_dist + 1.2), Box.LAYER_WORLD)
		if space.intersect_ray(r).is_empty():
			top = h
			break
		h += 0.5
	if top < 0.0:
		say("Too high for the rope!")
		return
	var above := global_position + Vector3(0, top + 0.6, 0) + dir * (wall_dist + 0.9)
	var rd := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * (top + 3.0), Box.LAYER_WORLD)
	var land := space.intersect_ray(rd)
	if land.is_empty():
		say("No ledge up there")
		return
	_rope_from = global_position
	_rope_to = (land["position"] as Vector3) + Vector3(0, 0.05, 0)
	_rope_dur = clampf(_rope_from.distance_to(_rope_to) / 4.8, 0.7, 5.0)
	_rope_t = 0.0
	velocity = Vector3.ZERO
	Sfx.play("whistle", 1.8, -6.0)
	say("ROPE!")
	if _rope_mesh == null:
		_rope_mesh = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = 1.0
		_rope_mesh.mesh = cm
		_rope_mesh.material_override = Mats.matte(Color(0.75, 0.6, 0.3), 0.9)
		_rope_mesh.top_level = true
		add_child(_rope_mesh)
	_rope_mesh.visible = true
	_set_rope_line(_rope_to + Vector3(0, 0.4, 0), global_position + Vector3(0, 1.4, 0))


func _set_rope_line(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	_rope_mesh.global_position = (a + b) * 0.5
	_rope_mesh.global_basis = Basis.looking_at((b - a).normalized(), Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)
	_rope_mesh.scale = Vector3(1, len, 1)


func _tick_rope(delta: float) -> void:
	_rope_t += delta
	var k := clampf(_rope_t / _rope_dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var vert := Vector3(_rope_from.x, lerpf(_rope_from.y, _rope_to.y, e), _rope_from.z)
	var horiz := _rope_from.lerp(_rope_to, clampf((k - 0.8) / 0.2, 0.0, 1.0))
	global_position = Vector3(horiz.x, vert.y, horiz.z)
	velocity = Vector3.ZERO
	_fall_peak = global_position.y
	_last_pos = global_position
	_set_rope_line(_rope_to + Vector3(0, 0.4, 0), global_position + Vector3(0, 1.4, 0))
	if k >= 1.0:
		_rope_t = -1.0
		global_position = _rope_to
		_set_rope_line(_rope_to + Vector3(0, 0.4, 0), global_position + Vector3(0, 1.4, 0))
		get_tree().create_timer(1.2).timeout.connect(func():
			if _rope_mesh != null and _rope_t < 0.0:
				_rope_mesh.visible = false)
		say("MADE IT!")


func _handle_ride_actions() -> void:
	if not input_enabled or dead:
		return
	var chat := _chat_pressed()
	if chat >= 0:
		callout(chat)
	if _interact_pressed():
		_exit_vehicle()
		return
	if vehicle != null and vehicle.passenger == self and _fire_pressed():
		_try_fire()


func _board(v: Vehicle) -> void:
	var box: Box = held_box if _has_box() else null
	if not v.board(self):
		return
	if box != null:
		held_box = null
		if not v.load_cargo(box):
			box.release_holder(self, Vector3.ZERO)
	_set_riding(true)


func _exit_vehicle() -> void:
	var v := vehicle
	if v == null:
		return
	v.leave(self)
	_set_riding(false)
	_fall_peak = global_position.y
	_last_pos = global_position


func _set_riding(on: bool) -> void:
	if on:
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = Box.LAYER_PLAYER
		collision_mask = Box.LAYER_WORLD | Box.LAYER_BOX


func _nearest_pickable() -> Box:
	var probe := global_position + Vector3.UP * 0.7
	var best: Box = null
	var best_dist := reach + 0.6
	for node in get_tree().get_nodes_in_group("boxes"):
		var b := node as Box
		if b == null or b.is_queued_for_deletion() or not b.can_join() or b.holders.has(self):
			continue
		var d := b.surface_distance(probe)
		if d < best_dist:
			best_dist = d
			best = b
	return best


func _try_pick_up() -> void:
	var best := _nearest_pickable()
	if best != null and best.pick_up(self, _hold_point(), _facing()):
		held_box = best
		_body.scale = _squash(1.15, 0.88)


func _let_go(throw_it: bool) -> void:
	var box := held_box
	held_box = null
	if box == null or not is_instance_valid(box):
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if throw_it and box.throwable:
		box.release_holder(self, flat + _facing() * throw_force + Vector3.UP * 3.5)
		Sfx.play("throw")
	else:
		box.release_holder(self, flat)
		Sfx.play("drop", 1.0, -6.0)


## Pulse blaster: a non-lethal energy bolt that stuns drones, neighbours and animals.
## Needs both hands, so you cannot fire while carrying a parcel. Auto-aims.
func _try_fire() -> void:
	if _fire_cool > 0.0 or _has_box():
		return
	_fire_cool = 0.32
	var dir := _facing()
	var origin := global_position + Vector3(0, 1.35, 0) + dir * 0.6
	var target: Node3D = null
	var best := 0.84
	for d in get_tree().get_nodes_in_group("targets"):
		var to := (d as Node3D).global_position + Vector3(0, 0.8, 0) - origin
		if to.length() < 28.0 and to.normalized().dot(dir) > best:
			best = to.normalized().dot(dir)
			target = d
	if target != null:
		dir = (target.global_position + Vector3(0, 0.8, 0) - origin).normalized()
		_visual.rotation.y = atan2(-dir.x, -dir.z)
	var end := origin + dir * 26.0
	if target != null:
		end = target.global_position + Vector3(0, 0.8, 0)
		target.hit()
	_tracer(origin, end)
	Sfx.play("zap", randf_range(0.95, 1.1))
	_body.scale = _squash(1.06, 0.96)


func _tracer(from: Vector3, to: Vector3) -> void:
	var len := from.distance_to(to)
	if len < 0.05:
		return
	var m := MeshInstance3D.new()
	m.mesh = Toon.box_mesh(Vector3(0.07, 0.07, len))
	m.material_override = Toon.glass(Color(0.3, 0.95, 1.0, 0.9))
	m.top_level = true
	get_parent().add_child(m)
	m.global_position = (from + to) * 0.5
	m.look_at(to, Vector3.UP)
	get_tree().create_timer(0.07).timeout.connect(m.queue_free)


func _update_carry() -> void:
	if _has_box():
		held_box.hold_update(self, _hold_point(), _facing())
		_partner_side = 0.0
		for h in held_box.holders:
			if h != self and is_instance_valid(h):
				var d: Vector3 = (h as Node3D).global_position - global_position
				_partner_side = signf(d.dot(_facing().cross(Vector3.UP)))
	else:
		_partner_side = 0.0


func _hold_point() -> Vector3:
	var speed_f := clampf(Vector3(velocity.x, 0.0, velocity.z).length() / max_speed, 0.0, 1.0)
	var bob := sin(_time * 10.0) * 0.05 * speed_f
	if _has_box() and held_box.required_holders > 1:
		# two-person crate: it hangs between the carriers at hip height
		return global_position + _facing() * 0.15 + Vector3(0.0, hold_height + bob, 0.0)
	return global_position + _facing() * hold_distance + Vector3(0.0, hold_height + bob, 0.0)


func _facing() -> Vector3:
	var f := -_visual.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0, 0, -1)


## Context line for the HUD.
func prompt_text() -> String:
	if dead:
		return ""
	if downed:
		return "You're down!  Your partner must hold E next to you."
	if vehicle != null:
		if vehicle.driver == self:
			return "F/W gas   B/S reverse   A/D steer   R boost   E get out"
		return "G cover fire   E get out"
	var dp := _downed_partner_near()
	if dp != null:
		return "HOLD  E  to revive %s" % dp.display_name
	var v := Vehicle.nearest(get_tree(), global_position)
	if v != null and v.kind == Vehicle.Kind.BOAT and not _has_box():
		return "SPACE  Jump into the boat      (or E)"
	if _has_box():
		if held_box.needs_help():
			return "Waiting for your partner to grab the other end..."
		if v != null and v.cargo == null:
			return "E / G  RIDE + load the crate into the %s" % v.vname
		return "E / G  Put the crate down"
	var b := _nearest_pickable()
	if b != null:
		if b.required_holders > 1 and b.holders.is_empty():
			return "E / G  Lift the crate  (your partner takes the other end)"
		return "E / G  Grab the other end together"
	if v != null:
		return ("E / G  RIDE the %s" if v.kind == Vehicle.Kind.CAR else "E / G  Get in the %s") % v.vname
	return ""


# ------------------------------------------------------------------- visuals --
## Cartoon characters squash a lot, realistic ones only a little.
func _squash(x: float, y: float) -> Vector3:
	return Vector3.ONE.lerp(Vector3(x, y, x), 1.0 if _cartoon else 0.3)


func _update_visuals(delta: float) -> void:
	_time += delta
	var t := 1.0 - exp(-10.0 * delta)
	var horizontal_speed := Vector3(velocity.x, 0.0, velocity.z).length()
	var speed_f := clampf(horizontal_speed / (max_speed * (sprint_mult if sprinting else 1.0)), 0.0, 1.0)

	if dead:
		_body.rotation.x = lerpf(_body.rotation.x, -1.5, 1.0 - exp(-7.0 * delta))
		_body.rotation.z = lerpf(_body.rotation.z, 0.2, t)
		_body.position.y = lerpf(_body.position.y, 0.15, t)
		for a in [_arm_l, _arm_r]:
			a.rotation.x = lerpf(a.rotation.x, 2.6, t)
		_foot_l.rotation.x = lerpf(_foot_l.rotation.x, 0.1, t)
		_foot_r.rotation.x = lerpf(_foot_r.rotation.x, -0.1, t)
		return
	if downed:
		_body.rotation.x = lerpf(_body.rotation.x, -0.7, t)
		_body.position.y = lerpf(_body.position.y, -0.4, t)
		_body.rotation.z = sin(_time * 3.0) * 0.05
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.3, t)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 2.7 + sin(_time * 4.0) * 0.3, t)
		_foot_l.rotation.x = lerpf(_foot_l.rotation.x, 1.3, t)
		_foot_r.rotation.x = lerpf(_foot_r.rotation.x, -0.4, t)
		return
	if vehicle != null:
		_body.position.y = lerpf(_body.position.y, -0.55, t)
		_body.scale = _body.scale.lerp(Vector3.ONE * 0.88, t)
		_body.rotation.x = lerpf(_body.rotation.x, 0.0, t)
		_body.rotation.z = lerpf(_body.rotation.z, 0.0, t)
		var driving := vehicle.driver == self
		var steer := _read_move().x if driving and not dead else 0.0
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 1.15 if driving else 0.5, t)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 1.15 if driving else 0.4, t)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, steer * 0.25, t)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, steer * 0.25, t)
		_foot_l.rotation.x = lerpf(_foot_l.rotation.x, 1.45, t)
		_foot_r.rotation.x = lerpf(_foot_r.rotation.x, 1.45, t)
		return
	_body.position.y = lerpf(_body.position.y, 0.0, t)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.0, t)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.0, t)

	if _fight_left > 0.0:
		_body.rotation.x = lerpf(_body.rotation.x, -0.35, t)
		_body.rotation.z = sin(_time * 26.0) * 0.28
		_body.position.y = absf(sin(_time * 14.0)) * 0.12
		_arm_l.rotation.x = sin(_time * 22.0) * 1.7 + 1.0
		_arm_r.rotation.x = -sin(_time * 22.0) * 1.7 + 1.0
		_foot_l.rotation.x = sin(_time * 18.0) * 0.8
		_foot_r.rotation.x = -sin(_time * 18.0) * 0.8
		return

	if _input_dir.length_squared() > 0.01:
		var yaw := atan2(-_input_dir.x, -_input_dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))

	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_body.scale = _squash(1.25, 0.75)
	_was_on_floor = on_floor

	var stretch := clampf(velocity.y * 0.02, -0.15, 0.15) * (1.0 if _cartoon else 0.3)
	var target_scale := Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)
	_body.scale = _body.scale.lerp(target_scale, 1.0 - exp(-12.0 * delta))

	var wobble := 1.0 if _cartoon else 0.25
	if swimming:
		_body.rotation.x = lerpf(_body.rotation.x, -1.25, t)           # lie flat, front crawl
		_body.rotation.z = sin(_time * 5.0) * 0.12
		var stroke := sin(_time * 7.0) * 1.6 * maxf(speed_f, 0.3)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 2.4 + stroke, t)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 2.4 - stroke, t)
		_foot_l.rotation.x = sin(_time * 14.0) * 0.4
		_foot_r.rotation.x = -sin(_time * 14.0) * 0.4
		return
	var lean := ((0.25 if _cartoon else 0.17) + (0.28 if sprinting else 0.0)) * speed_f
	_body.rotation.x = lerpf(_body.rotation.x, -lean, t)
	var stunned := 0.5 if _stun_left > 0.0 else 0.0
	_body.rotation.z = sin(_time * 12.0) * 0.09 * wobble * speed_f + sin(_time * 30.0) * stunned * 0.25

	# stride phase advances with distance travelled, so feet never "skate"
	_stride += horizontal_speed * delta * (1.55 if sprinting else 1.85)
	var ph := _stride
	var a := sin(ph)
	var amp := (0.95 if sprinting else 0.7) * speed_f
	var swing := a * amp
	var carrying := _has_box()
	if carrying and held_box.required_holders > 1:
		# both hands reach out toward the crate / partner
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 1.0, t)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 1.0, t)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.45 * _partner_side if _partner_side < 0.0 else 0.15, t)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.45 * _partner_side if _partner_side > 0.0 else -0.15, t)
	else:
		# arms pump opposite to the legs; sprinting arms stay bent forward
		var bend := 0.55 if sprinting else 0.0
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 1.3 if carrying else (-swing * 1.15 + bend * speed_f), t)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 1.3 if carrying else (swing * 1.15 + bend * speed_f), t)
		if not carrying:
			_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.08 * speed_f, t)
			_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.08 * speed_f, t)
	# legs: the forward leg lifts higher than the trailing one (knee drive)
	var la := a * (amp * 1.1 if a > 0.0 else amp * 0.75)
	var ra := -a * (amp * 1.1 if -a > 0.0 else amp * 0.75)
	_foot_l.rotation.x = la
	_foot_r.rotation.x = ra
	# body motion: bounce on every footfall, counter-twist of the torso
	if speed_f > 0.05:
		_body.position.y = lerpf(_body.position.y, absf(sin(ph)) * (0.13 if sprinting else 0.07) * speed_f, t)
		_body.rotation.y = lerpf(_body.rotation.y, a * (0.2 if sprinting else 0.12) * speed_f, t)
	else:
		_body.rotation.y = lerpf(_body.rotation.y, 0.0, t)


func _build_body() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	add_child(col)
	_make_visual_root()
	_build_visuals()


func _make_visual_root() -> void:
	_cartoon = outfit.get("classic", false)
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * (0.9 if _cartoon else 1.0)
	add_child(_visual)
	_lamp = SpotLight3D.new()                      # head torch for the metro
	_lamp.position = Vector3(0, 1.75, -0.2)
	_lamp.rotation_degrees.x = -6.0
	_lamp.spot_range = 26.0
	_lamp.spot_angle = 36.0
	_lamp.light_energy = 5.0
	_lamp.light_color = Color(1.0, 0.96, 0.88)
	_lamp.visible = false
	_visual.add_child(_lamp)
	_body = Node3D.new()
	_visual.add_child(_body)


func _build_visuals() -> void:
	if _cartoon:
		_build_classic()
	else:
		_build_realistic()


# --- realistic courier (from the concept art): jacket with teal trim, cargo pants, boots ---
func _build_realistic() -> void:
	var o := outfit
	var skin: Color = o["skin"]
	var jacket: Color = o["jacket"]
	var trim: Color = o["trim"]
	var shirt: Color = o["shirt"]
	var pants: Color = o["pants"]
	var boots: Color = o["boots"]
	var hair: Color = o["hair"]
	var crop: bool = o["crop"]
	var female: bool = o["female"]
	var b := _body
	var sh := 0.24 if female else 0.27
	var dark := Color(0.06, 0.06, 0.07)

	# torso: shirt, open jacket (short "crop" jacket shows a midriff), teal zip trim
	Toon.add(b, Toon.capsule_mesh(0.19, 0.72), Vector3(0, 1.2, 0), shirt)
	if crop:
		Toon.add(b, Toon.capsule_mesh(0.16, 0.34), Vector3(0, 1.0, 0), skin)
	var jh := 0.42 if crop else 0.66
	var jy := 1.36 if crop else 1.22
	Toon.add(b, Toon.capsule_mesh(0.225, jh), Vector3(0, jy, 0), jacket)
	Toon.add(b, Toon.box_mesh(Vector3(0.2, jh - 0.1, 0.04)), Vector3(0, jy + 0.02, -0.215), shirt)
	for sx in [-1.0, 1.0]:
		Toon.add(b, Toon.box_mesh(Vector3(0.016, jh - 0.1, 0.02)), Vector3(sx * 0.11, jy + 0.02, -0.225), trim, 1.0)
		Toon.add(b, Toon.sphere_mesh(0.105), Vector3(sx * sh, 1.5, 0), jacket)
	Toon.add(b, Toon.box_mesh(Vector3(0.3, 0.12, 0.16)), Vector3(0, jy + jh * 0.5 - 0.02, 0.12), jacket)   # hood
	Toon.add(b, Toon.cylinder_mesh(0.205, 0.205, 0.07), Vector3(0, 0.95, 0), dark)                          # belt
	Toon.add(b, Toon.box_mesh(Vector3(0.08, 0.06, 0.03)), Vector3(0, 0.95, -0.21), Color(0.7, 0.72, 0.75))
	Toon.add(b, Toon.cylinder_mesh(0.2, 0.2, 0.2), Vector3(0, 0.84, 0), pants)

	# backpack with chest straps and buckles
	if o["backpack"]:
		Toon.add(b, Toon.box_mesh(Vector3(0.34, 0.46, 0.15)), Vector3(0, 1.28, 0.25), Color(0.1, 0.1, 0.12))
		Toon.add(b, Toon.box_mesh(Vector3(0.1, 0.3, 0.06)), Vector3(0.2, 1.2, 0.25), Color(0.12, 0.12, 0.14))
		for sx in [-1.0, 1.0]:
			Toon.add(b, Toon.box_mesh(Vector3(0.04, 0.4, 0.015)), Vector3(sx * 0.14, 1.34, -0.235), dark)
			Toon.add(b, Toon.box_mesh(Vector3(0.06, 0.04, 0.02)), Vector3(sx * 0.14, 1.42, -0.245), Color(0.7, 0.72, 0.75))

	# neck + head + face
	Toon.add(b, Toon.cylinder_mesh(0.065, 0.07, 0.12), Vector3(0, 1.62, 0), skin)
	var head := Toon.add(b, Toon.sphere_mesh(0.12), Vector3(0, 1.78, 0), skin)
	head.scale = Vector3(0.92, 1.15, 1.0)
	for sx in [-1.0, 1.0]:
		Toon.add(b, Toon.sphere_mesh(0.02), Vector3(sx * 0.042, 1.79, -0.108), Color.WHITE)
		Toon.add(b, Toon.sphere_mesh(0.011), Vector3(sx * 0.042, 1.79, -0.124), dark)
		var brow := Toon.add(b, Toon.box_mesh(Vector3(0.05, 0.011, 0.01)), Vector3(sx * 0.042, 1.825, -0.112), hair)
		brow.rotation_degrees.z = sx * 6.0
		Toon.add(b, Toon.sphere_mesh(0.03), Vector3(sx * 0.12, 1.77, 0.0), skin)    # ears
	Toon.add(b, Toon.sphere_mesh(0.02), Vector3(0, 1.755, -0.122), skin.darkened(0.1))
	Toon.add(b, Toon.box_mesh(Vector3(0.05, 0.008, 0.008)), Vector3(0, 1.715, -0.114), Color(0.35, 0.12, 0.1))

	# hair
	Toon.add(b, Toon.sphere_mesh(0.124), Vector3(0, 1.84, 0.012), hair).scale = Vector3(1.0, 0.7, 1.02)
	match o["hair_style"]:
		"curly":
			for i in 10:
				var a := TAU * i / 10.0
				Toon.add(b, Toon.sphere_mesh(0.04), Vector3(sin(a) * 0.095, 1.9, cos(a) * 0.095), hair)
			for p in [Vector3(0, 1.96, 0), Vector3(0.05, 1.94, -0.03), Vector3(-0.05, 1.94, -0.03), Vector3(0, 1.93, 0.05)]:
				Toon.add(b, Toon.sphere_mesh(0.05), p, hair)
		"bun":
			Toon.add(b, Toon.sphere_mesh(0.075), Vector3(0, 1.96, 0.07), hair)
			for p in [Vector3(0.1, 1.78, 0.07), Vector3(-0.1, 1.78, 0.07), Vector3(0, 1.74, 0.12), Vector3(0.1, 1.86, 0.0), Vector3(-0.1, 1.86, 0.0)]:
				Toon.add(b, Toon.sphere_mesh(0.045), p, hair)
		"ponytail":
			var tail := Toon.add(b, Toon.capsule_mesh(0.035, 0.3), Vector3(0, 1.68, 0.15), hair)
			tail.rotation_degrees.x = 20.0

	# arms (rolled sleeves, forearms, hands / fingerless gloves, watch) and legs (cargo pants, boots)
	_arm_l = _make_arm_real(-sh - 0.01, jacket, skin, trim, o["gloves"], false)
	_arm_r = _make_arm_real(sh + 0.01, jacket, skin, trim, o["gloves"], true)
	_foot_l = _make_leg_real(-0.1, pants, boots, trim, -1.0)
	_foot_r = _make_leg_real(0.1, pants, boots, trim, 1.0)


func _make_arm_real(x: float, jacket: Color, skin: Color, trim: Color, gloves: bool, right: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 1.48, 0.0)
	_body.add_child(pivot)
	Toon.add(pivot, Toon.capsule_mesh(0.075, 0.32), Vector3(0, -0.14, 0), jacket)
	Toon.add(pivot, Toon.cylinder_mesh(0.082, 0.082, 0.06), Vector3(0, -0.27, 0), jacket.darkened(0.2))   # rolled cuff
	Toon.add(pivot, Toon.capsule_mesh(0.062, 0.3), Vector3(0, -0.42, 0), skin)
	Toon.add(pivot, Toon.sphere_mesh(0.058), Vector3(0, -0.6, 0), Color(0.07, 0.07, 0.08) if gloves else skin)
	if right:
		Toon.add(pivot, Toon.box_mesh(Vector3(0.05, 0.07, 0.03)), Vector3(0.0, -0.1, -0.075), trim, 1.0)    # sleeve patch
		Toon.add(pivot, Toon.cylinder_mesh(0.066, 0.066, 0.04), Vector3(0, -0.5, 0), Color(0.08, 0.08, 0.1))  # watch
	return pivot


func _make_leg_real(x: float, pants: Color, boots: Color, trim: Color, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 0.93, 0.0)
	_body.add_child(pivot)
	Toon.add(pivot, Toon.capsule_mesh(0.095, 0.88), Vector3(0, -0.42, 0), pants)
	Toon.add(pivot, Toon.box_mesh(Vector3(0.06, 0.22, 0.14)), Vector3(side * 0.095, -0.28, -0.02), pants.lightened(0.12))   # cargo pocket
	Toon.add(pivot, Toon.box_mesh(Vector3(0.012, 0.03, 0.04)), Vector3(side * 0.13, -0.2, -0.02), trim, 1.0)
	Toon.add(pivot, Toon.box_mesh(Vector3(0.15, 0.15, 0.32)), Vector3(0, -0.84, -0.05), boots)
	Toon.add(pivot, Toon.box_mesh(Vector3(0.16, 0.04, 0.33)), Vector3(0, -0.915, -0.05), Color(0.78, 0.72, 0.6))
	Toon.add(pivot, Toon.box_mesh(Vector3(0.14, 0.03, 0.05)), Vector3(0, -0.78, -0.17), trim, 0.8)
	return pivot


# --- classic cartoon courier (blue cap, polo, backpack) ---
func _build_classic() -> void:
	var skin: Color = outfit["skin"]
	var polo: Color = outfit["jacket"]
	var cap_c := polo.darkened(0.12)
	var jeans: Color = outfit["pants"]
	var leather := Color(0.62, 0.34, 0.2)
	var ink: Color = outfit["hair"]
	var b := _body
	Toon.add(b, Toon.capsule_mesh(0.3, 0.85), Vector3(0, 1.0, 0), polo, 0.0, true)
	Toon.add(b, Toon.cylinder_mesh(0.29, 0.29, 0.22), Vector3(0, 0.62, 0), jeans, 0.0, true)
	Toon.add(b, Toon.cylinder_mesh(0.305, 0.305, 0.07), Vector3(0, 0.74, 0), leather)
	Toon.add(b, Toon.sphere_mesh(0.34), Vector3(0, 1.65, 0), skin, 0.0, true)
	for sx in [-1.0, 1.0]:
		Toon.add(b, Toon.sphere_mesh(0.06), Vector3(sx * 0.335, 1.62, 0.0), skin)
		Toon.add(b, Toon.sphere_mesh(0.12), Vector3(sx * 0.29, 1.62, 0.1), ink)
		var eye := Toon.add(b, Toon.sphere_mesh(0.1), Vector3(sx * 0.13, 1.66, -0.27), Color.WHITE)
		eye.scale = Vector3(1.0, 1.15, 0.9)
		Toon.add(b, Toon.sphere_mesh(0.065), Vector3(sx * 0.13, 1.66, -0.335), Color(0.35, 0.2, 0.12))
		Toon.add(b, Toon.sphere_mesh(0.035), Vector3(sx * 0.13, 1.66, -0.385), Color(0.04, 0.03, 0.03))
	Toon.add(b, Toon.sphere_mesh(0.17), Vector3(0, 1.62, 0.2), ink)
	Toon.add(b, Toon.sphere_mesh(0.065), Vector3(0, 1.58, -0.355), skin.darkened(0.08))
	Toon.add(b, Toon.box_mesh(Vector3(0.15, 0.02, 0.02)), Vector3(0, 1.46, -0.31), Color(0.45, 0.15, 0.12))
	var dome := Toon.add(b, Toon.sphere_mesh(0.37), Vector3(0, 1.8, 0.0), cap_c, 0.0, true)
	dome.scale = Vector3(1.0, 0.72, 1.05)
	var brim := Toon.add(b, Toon.box_mesh(Vector3(0.5, 0.04, 0.34)), Vector3(0, 1.74, -0.34), cap_c.darkened(0.1), 0.0, true)
	brim.rotation_degrees.x = 8.0
	Toon.add(b, Toon.box_mesh(Vector3(0.5, 0.55, 0.22)), Vector3(0, 1.0, 0.3), leather, 0.0, true)
	_arm_l = _make_arm_classic(-0.38, polo, skin)
	_arm_r = _make_arm_classic(0.38, polo, skin)
	_foot_l = _make_leg_classic(-0.14, jeans)
	_foot_r = _make_leg_classic(0.14, jeans)


func _make_arm_classic(x: float, sleeve: Color, skin: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 1.28, 0.0)
	_body.add_child(pivot)
	Toon.add(pivot, Toon.capsule_mesh(0.1, 0.32), Vector3(0, -0.12, 0), sleeve, 0.0, true)
	Toon.add(pivot, Toon.capsule_mesh(0.075, 0.3), Vector3(0, -0.36, 0), skin, 0.0, true)
	Toon.add(pivot, Toon.sphere_mesh(0.085), Vector3(0, -0.53, 0), skin)
	return pivot


func _make_leg_classic(x: float, jeans: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 0.64, 0.0)
	_body.add_child(pivot)
	Toon.add(pivot, Toon.capsule_mesh(0.13, 0.62), Vector3(0, -0.27, 0), jeans, 0.0, true)
	Toon.add(pivot, Toon.box_mesh(Vector3(0.22, 0.13, 0.34)), Vector3(0, -0.56, -0.05), Color(0.78, 0.26, 0.2), 0.0, true)
	Toon.add(pivot, Toon.box_mesh(Vector3(0.23, 0.04, 0.35)), Vector3(0, -0.62, -0.05), Color(0.95, 0.95, 0.95))
	return pivot
