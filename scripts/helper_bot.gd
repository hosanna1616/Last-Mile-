class_name HelperBot
extends Player
## Your sibling (or the robot intern) when you play solo. Uses exactly the same
## movement / carrying code as a human player - it only fakes the input.
##
## Behaviour (all automatic):
##  * walks with you; grabs the OTHER end of the crate so you really carry it together
##  * when you walk up to a loose crate it takes one end first and waits for you
##  * gets into the vehicle you board, covers you with the blaster from the passenger seat
##  * revives you if you are downed (and you can revive it)
##  * if the two of you collide at speed - a sibling fight breaks out
##  * if it gets wedged somewhere it will find its way back to you

var leader: Player = null
var fetch_mode := false

var _ai_move := Vector2.ZERO
var _want_interact := false
var _hold_interact := false
var _want_jump := false
var _ai_fire := false
var _ai_sprint := false
var _whistle_drop := false
var _stuck_time := 0.0
var _lost_time := 0.0
var _cooldown := 0.0
var _talk_cd := 0.0
var _assist_until := 0.0
var _said_threat := false
var _wait_say := 0.0


func _ready() -> void:
	player_id = 3                      # no input actions exist for id 3 - never read
	world_input = true
	immortal = true
	body_color = Color(0.95, 0.75, 0.2)
	outfit = Loadout.get_outfit(Loadout.partner_outfit())
	display_name = ["Robo", "Zuri", "Kofi"][clampi(Loadout.partner, 0, 2)]
	for n in ["move_left", "move_right", "move_up", "move_down", "jump", "interact", "throw", "fire", "sprint"]:
		_act[n] = "p3_%s" % n
	super._ready()


## Robot partner draws the robot; Zuri / Kofi wear a human outfit.
func _build_visuals() -> void:
	if Loadout.partner == 0:
		_build_robot()
	else:
		super._build_visuals()


## Robot intern: yellow tin body, cyan visor, antenna.
func _build_robot() -> void:
	var yellow := body_color
	var steel := Color(0.72, 0.76, 0.84)
	var dark := Color(0.22, 0.24, 0.3)
	var b := _body
	Toon.add(b, Toon.box_mesh(Vector3(0.56, 0.66, 0.4)), Vector3(0, 1.0, 0), yellow, 0.0, true)
	Toon.add(b, Toon.box_mesh(Vector3(0.3, 0.2, 0.04)), Vector3(0, 1.05, -0.21), dark)
	Toon.add(b, Toon.sphere_mesh(0.04), Vector3(-0.08, 1.05, -0.24), Color(0.3, 1.0, 0.5), 1.0)
	Toon.add(b, Toon.sphere_mesh(0.04), Vector3(0.08, 1.05, -0.24), Color(1.0, 0.35, 0.3), 1.0)
	Toon.add(b, Toon.box_mesh(Vector3(0.52, 0.42, 0.44)), Vector3(0, 1.6, 0), steel, 0.0, true)
	Toon.add(b, Toon.box_mesh(Vector3(0.4, 0.15, 0.04)), Vector3(0, 1.62, -0.23), Color(0.3, 0.95, 1.0), 1.2)
	Toon.add(b, Toon.cylinder_mesh(0.02, 0.02, 0.28), Vector3(0, 1.95, 0), dark)
	Toon.add(b, Toon.sphere_mesh(0.07), Vector3(0, 2.12, 0), Color(1.0, 0.3, 0.3), 0.8)
	Toon.add(b, Toon.cylinder_mesh(0.07, 0.07, 0.08), Vector3(0, 1.32, 0), dark)
	Toon.add(b, Toon.box_mesh(Vector3(0.4, 0.5, 0.1)), Vector3(0, 1.05, 0.25), dark)   # battery pack
	for sx in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.4, 1.25, 0.0)
		b.add_child(arm)
		Toon.add(arm, Toon.capsule_mesh(0.08, 0.5), Vector3(0, -0.22, 0), steel, 0.0, true)
		Toon.add(arm, Toon.sphere_mesh(0.1), Vector3(0, -0.5, 0), yellow)
		var leg := Node3D.new()
		leg.position = Vector3(sx * 0.14, 0.64, 0.0)
		b.add_child(leg)
		Toon.add(leg, Toon.box_mesh(Vector3(0.16, 0.5, 0.16)), Vector3(0, -0.27, 0), dark, 0.0, true)
		Toon.add(leg, Toon.box_mesh(Vector3(0.24, 0.12, 0.34)), Vector3(0, -0.57, -0.05), yellow, 0.0, true)
		if sx < 0.0:
			_arm_l = arm
			_foot_l = leg
		else:
			_arm_r = arm
			_foot_r = leg


func whistle() -> void:
	Sfx.play("whistle")
	if _has_box():
		_whistle_drop = true


# --- input hooks ---------------------------------------------------------------
func _read_move() -> Vector2:
	return _ai_move


func _jump_pressed() -> bool:
	var j := _want_jump
	_want_jump = false
	return j


func _interact_pressed() -> bool:
	var i := _want_interact
	_want_interact = false
	return i


func _rope_pressed() -> bool:
	return false


func _interact_held() -> bool:
	return _hold_interact


func _throw_pressed() -> bool:
	return false


func _fire_pressed() -> bool:
	return _ai_fire


func _sprint_pressed() -> bool:
	return _ai_sprint


func _chat_pressed() -> int:
	return -1


## The leader called out - reply like a real sibling.
func on_callout(from: Node3D, i: int) -> void:
	if from != leader:
		return
	var replies := ["Right behind you!", "On my way!", "Holding on!", "Teamwork!"]
	say(replies[i % 4])
	if i == 1:
		_assist_until = Time.get_ticks_msec() / 1000.0 + 8.0


# --- brain ---------------------------------------------------------------------
func _think(delta: float) -> void:
	_cooldown -= delta
	_talk_cd -= delta
	_wait_say -= delta
	_want_interact = false
	_hold_interact = false
	_ai_move = Vector2.ZERO
	_ai_fire = false
	_ai_sprint = false
	if leader == null or not is_instance_valid(leader) or dead:
		return

	# --- riding along: copy the leader's vehicle state, cover with the blaster ---
	if vehicle != null:
		if leader.vehicle == null and _cooldown <= 0.0:
			_want_interact = true
			_cooldown = 0.8
		if _nearest_target(24.0) != null and vehicle.passenger == self:
			_ai_fire = true
			var look := _nearest_target(24.0).global_position - global_position
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-look.x, -look.z), 0.3)
		return
	if leader.vehicle != null and not leader.downed:
		var v := leader.vehicle
		if v.has_free_seat():
			var to_v := v.global_position - global_position
			to_v.y = 0.0
			if to_v.length() < v.enter_radius - 0.6:
				if _cooldown <= 0.0:
					if _has_box():
						_whistle_drop = true
					_want_interact = true
					_cooldown = 0.8
			else:
				_ai_move = Vector2(to_v.x, to_v.z).normalized()
				_ai_sprint = true
			return

	# lost? (stuck behind a cliff or far away) -> rejoin the leader
	var far := global_position.distance_to(leader.global_position)
	if far > 60.0 or (_lost_time > 3.2 and far > 7.0):
		_rejoin()
		return

	if _whistle_drop and _has_box():
		_want_interact = true
		_whistle_drop = false
		return

	# revive the leader
	if leader.downed:
		var d_l := _flat_dist(leader.global_position)
		if d_l > 1.6:
			var to_l := leader.global_position - global_position
			_ai_move = Vector2(to_l.x, to_l.z).normalized()
			_ai_sprint = true
		else:
			_hold_interact = true
		return

	# combat: shoot whatever hunts us (needs free hands)
	var hostile := _nearest_target(18.0)
	if hostile != null:
		if _talk_cd <= 0.0 and not _said_threat:
			_said_threat = true
			_talk_cd = 4.0
			say(["WATCH OUT!", "Behind you!", "Run!!", "Not again..."][randi() % 4])
		if not _has_box():
			_ai_fire = true
			var look2 := hostile.global_position - global_position
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-look2.x, -look2.z), 0.3)
		_ai_sprint = true
	else:
		_said_threat = false

	var goal := leader.global_position
	var stop := 2.8
	if Time.get_ticks_msec() / 1000.0 < _assist_until:
		stop = 1.2
	var leader_box: Box = leader.held_box if leader._has_box() else null

	if _has_box():
		if held_box == leader_box and held_box.holders.size() >= 2:
			# Team-carrying: walk beside the leader, one crate-length away.
			goal = leader.global_position + leader._facing().cross(Vector3.UP) * 1.9
			stop = 0.12
			if leader.sprinting:
				_ai_sprint = true
		elif held_box.holders.size() < 2:
			# holding the crate alone: wait for the leader to grab the other end
			goal = global_position
			stop = 99.0
			if _wait_say <= 0.0:
				_wait_say = 5.0
				say("Grab the other end!")
		else:
			stop = 2.0
	else:
		var target: Box = null
		if leader_box != null and leader_box.help_wanted() and leader_box.can_join():
			target = leader_box
		else:
			var loose := _nearest_crate()
			if loose != null and leader.global_position.distance_to(loose.global_position) < 7.0:
				target = loose
		if target != null:
			goal = target.global_position
			stop = 0.9
			if _flat_dist(goal) < 1.6 and _cooldown <= 0.0:
				_want_interact = true
				_cooldown = 0.6
				if _talk_cd <= 0.0:
					say("Got my end!")
					_talk_cd = 4.0

	var to := goal - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > stop + 0.05:
		var strength := clampf((dist - stop) / 1.5, 0.3, 1.0)
		_ai_move = Vector2(to.x, to.z).normalized() * strength
		if dist > 9.0:
			_ai_sprint = true

	# Jump over whatever we are stuck on; give up and rejoin if it persists.
	if _ai_move.length() > 0.1 and get_real_velocity().length() < 0.5 and not _has_box():
		_stuck_time += delta
		_lost_time += delta
		if _stuck_time > 0.6:
			_want_jump = true
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0
		_lost_time = maxf(0.0, _lost_time - delta * 2.0)


func _rejoin() -> void:
	_lost_time = 0.0
	if _has_box() and held_box != null and held_box.holders.size() >= 2:
		return
	var off := leader._facing().cross(Vector3.UP) * 2.0
	global_position = leader.global_position + off + Vector3(0, 0.4, 0)
	velocity = Vector3.ZERO
	_fall_peak = global_position.y
	_last_pos = global_position


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _nearest_crate() -> Box:
	var best: Box = null
	var best_d := 999.0
	for node in get_tree().get_nodes_in_group("boxes"):
		var b := node as Box
		if b == null or b.is_queued_for_deletion() or b.is_held or not b.can_join() or b.required_holders < 2:
			continue
		var d := global_position.distance_to(b.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


func _nearest_target(max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_d
	for d in get_tree().get_nodes_in_group("targets"):
		var dist := global_position.distance_to((d as Node3D).global_position)
		if dist < best_d:
			best_d = dist
			best = d
	return best
