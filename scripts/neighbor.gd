class_name Neighbor
extends Hostile
## An angry suburban neighbour. Stands on the lawn muttering; when a courier gets
## close it chases, winds up and lunges. Contact = lights out.
## Shoot (G) to stun one for a few seconds.

const LINES := ["GET OFF MY LAWN!", "THAT'S MY HEDGE!", "I'M CALLING THE HOA!", "NOBODY CARRIES CRATES ON MY STREET!",
	"I SAW YOU ON THE DOORBELL CAM!", "SIX YEARS I GREW THOSE ROSES!", "COME HERE!!", "TRESPASSERS!"]
const IDLE_LINES := ["Hmph.", "Kids these days...", "Where's my newspaper?", "*glares*", "Lovely weather. For SHOUTING."]

var style := 0
var weapon: Node3D
var _timer := 0.0
var _lunge_dir := Vector3.ZERO
var _cool := 0.0
var _mutter := randf_range(2.0, 6.0)
var _wander := Vector3.ZERO


func _init() -> void:
	hp = 2
	max_hp = 2
	walk_speed = 1.4
	run_speed = 5.6
	aggro_range = 17.0
	give_up_range = 38.0


func _build() -> void:
	var shirts := [Color(0.85, 0.5, 0.65), Color(0.2, 0.55, 0.6), Color(0.75, 0.2, 0.2), Color(0.35, 0.4, 0.7), Color(0.9, 0.78, 0.3)]
	var pants := [Color(0.3, 0.3, 0.4), Color(0.75, 0.7, 0.55), Color(0.15, 0.15, 0.18), Color(0.45, 0.35, 0.28), Color(0.25, 0.3, 0.4)]
	var skins := [Color(0.85, 0.65, 0.5), Color(0.6, 0.4, 0.28), Color(0.95, 0.78, 0.65), Color(0.45, 0.3, 0.2), Color(0.8, 0.58, 0.42)]
	var shirt: Color = shirts[style % 5]
	var pant: Color = pants[(style + 2) % 5]
	var skin: Color = skins[(style * 2 + 1) % 5]
	var big := 1.12 if style % 2 == 0 else 0.98
	_body.scale = Vector3.ONE * big
	Toon.add(_body, Toon.capsule_mesh(0.3, 0.85), Vector3(0, 1.1, 0), shirt)
	var belly := Toon.add(_body, Toon.sphere_mesh(0.32), Vector3(0, 0.98, -0.1), shirt)
	belly.scale = Vector3(1.0, 0.9, 0.8)
	# head
	Toon.add(_body, Toon.sphere_mesh(0.2), Vector3(0, 1.78, 0), skin)
	var hair_cols := [Color(0.35, 0.35, 0.37), Color(0.1, 0.07, 0.05), Color(0.7, 0.7, 0.72), Color(0.4, 0.2, 0.1), Color(0.8, 0.5, 0.2)]
	var hair := Toon.add(_body, Toon.sphere_mesh(0.205), Vector3(0, 1.85, 0.04), hair_cols[style % 5])
	hair.scale = Vector3(1.0, 0.7, 1.0)
	for sx in [-1.0, 1.0]:
		Toon.add(_body, Toon.sphere_mesh(0.035), Vector3(sx * 0.075, 1.8, -0.17), Color.WHITE)
		Toon.add(_body, Toon.sphere_mesh(0.018), Vector3(sx * 0.075, 1.8, -0.2), Color(0.04, 0.04, 0.04))
		var brow := Toon.add(_body, Toon.box_mesh(Vector3(0.1, 0.025, 0.03)), Vector3(sx * 0.075, 1.87, -0.18), hair_cols[style % 5].darkened(0.4))
		brow.rotation_degrees.z = sx * -22.0       # angry brows
	Toon.add(_body, Toon.box_mesh(Vector3(0.1, 0.03, 0.03)), Vector3(0, 1.68, -0.19), Color(0.35, 0.08, 0.08))
	Toon.add(_body, Toon.sphere_mesh(0.03), Vector3(0, 1.75, -0.2), skin.darkened(0.1))
	# legs
	for sx in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(sx * 0.14, 0.8, 0)
		_body.add_child(leg)
		Toon.add(leg, Toon.capsule_mesh(0.12, 0.8), Vector3(0, -0.4, 0), pant)
		Toon.add(leg, Toon.box_mesh(Vector3(0.2, 0.12, 0.32)), Vector3(0, -0.78, -0.05), Color(0.12, 0.1, 0.1))
		_legs.append(leg)
	# arms (right hand holds the weapon)
	for sx in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.38, 1.45, 0)
		_body.add_child(arm)
		Toon.add(arm, Toon.capsule_mesh(0.085, 0.55), Vector3(0, -0.25, 0), shirt.darkened(0.1))
		Toon.add(arm, Toon.sphere_mesh(0.08), Vector3(0, -0.55, 0), skin)
		_arms.append(arm)
	weapon = Node3D.new()
	weapon.position = Vector3(0, -0.55, -0.05)
	_arms[1].add_child(weapon)
	match style % 5:
		0:   # rolling pin
			Toon.add(weapon, Toon.cylinder_mesh(0.05, 0.05, 0.5), Vector3(0, 0, -0.2), Color(0.75, 0.55, 0.3)).rotation_degrees.x = 90
		1:   # garden shears
			Toon.add(weapon, Toon.box_mesh(Vector3(0.04, 0.04, 0.6)), Vector3(0, 0, -0.3), Color(0.7, 0.72, 0.75))
		2:   # baseball bat
			var bat := Toon.add(weapon, Toon.cylinder_mesh(0.07, 0.03, 0.85), Vector3(0, 0, -0.3), Color(0.8, 0.65, 0.4))
			bat.rotation_degrees.x = 90
		3:   # shovel
			Toon.add(weapon, Toon.box_mesh(Vector3(0.04, 0.04, 1.0)), Vector3(0, 0, -0.35), Color(0.45, 0.3, 0.18))
			Toon.add(weapon, Toon.box_mesh(Vector3(0.25, 0.04, 0.3)), Vector3(0, 0, -0.9), Color(0.6, 0.62, 0.66))
		4:   # leaf blower
			Toon.add(weapon, Toon.cylinder_mesh(0.07, 0.07, 0.7), Vector3(0, 0, -0.3), Color(0.9, 0.5, 0.1)).rotation_degrees.x = 90
	_arms[1].rotation.x = 0.0


func _ai(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	_mutter -= delta
	if state == "idle" or state == "return":
		var t := find_target(aggro_range)
		if t != null and can_reach(t):
			target = t
			state = "chase"
			say(LINES[randi() % LINES.size()], 2.6)
			Sfx.play("shout", randf_range(0.7, 0.9), -3.0)
	match state:
		"idle":
			if _mutter <= 0.0:
				_mutter = randf_range(4.0, 9.0)
				if find_target(30.0) != null:
					say(IDLE_LINES[randi() % IDLE_LINES.size()])
				_wander = home + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.0, 2.0))
			var to := flat_to(_wander)
			if to.length() > 0.4 and _wander != Vector3.ZERO:
				move_flat(to, walk_speed, delta)
				face(to, delta, 6.0)
			else:
				move_flat(Vector3.ZERO, 0.0, delta)
		"chase":
			if target == null or not is_instance_valid(target) or target.dead or target.downed or flat_to(target.global_position).length() > give_up_range or not can_reach(target):
				state = "return"
				target = null
				return
			var to2 := flat_to(target.global_position)
			var dist := to2.length()
			move_flat(to2, run_speed, delta)
			face(to2, delta)
			if dist < 3.6 and _cool <= 0.0:
				state = "windup"
				_timer = 0.38
				_lunge_dir = to2.normalized()
				say("RAAAH!", 0.8)
			elif dist < 0.95:
				_strike()
		"windup":
			move_flat(Vector3.ZERO, 0.0, delta)
			_timer -= delta
			if target != null and is_instance_valid(target):
				_lunge_dir = flat_to(target.global_position).normalized()
			face(_lunge_dir, delta, 20.0)
			_arms[1].rotation.x = lerpf(_arms[1].rotation.x, -2.4, 1.0 - exp(-20.0 * delta))
			if _timer <= 0.0:
				state = "lunge"
				_timer = 0.42
		"lunge":
			move_flat(_lunge_dir, 11.5, delta)
			_timer -= delta
			_arms[1].rotation.x = lerpf(_arms[1].rotation.x, 0.8, 1.0 - exp(-25.0 * delta))
			for n in get_tree().get_nodes_in_group("players"):
				var p := n as Player
				if p != null and not p.dead and not p.downed and flat_to(p.global_position).length() < 1.15 and absf(p.global_position.y - global_position.y) < 1.8 and can_reach(p):
					_strike(p)
					return
			if _timer <= 0.0:
				state = "chase"
				_cool = 1.0
		"return":
			var back := flat_to(home)
			if back.length() < 0.6:
				state = "idle"
				return
			move_flat(back, 3.2, delta)
			face(back, delta)
		"stunned":
			pass
	# contact check in every state except stunned
	if state == "chase":
		for n in get_tree().get_nodes_in_group("players"):
			var p2 := n as Player
			if p2 != null and not p2.dead and not p2.downed and flat_to(p2.global_position).length() < 0.9 and absf(p2.global_position.y - global_position.y) < 1.6 and can_reach(p2):
				_strike(p2)
				return


func _strike(p: Player = null) -> void:
	var v: Player = p if p != null else target
	if v == null:
		return
	Sfx.play("hit", 0.7)
	v.kill("Caught by an angry neighbour")
	say("HA!", 1.2)
	state = "return"
	target = null
