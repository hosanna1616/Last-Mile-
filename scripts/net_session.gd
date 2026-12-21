class_name NetSession
extends Node
## Lives under Main as "NetSession" on BOTH machines (same node path => RPCs line up).
##  host  : spawns a NetPlayer for the guest, streams snapshots, forwards events
##  guest : sends inputs, applies snapshots to puppets (no local simulation)

const SEND_HZ := 15.0

var main: Node
var _acc := 0.0
var _in_acc := 0.0
var _vehicles: Array = []
var _targets: Array = []
var _boulders: Array = []
var _client_ready := false


func setup(m: Node) -> void:
	main = m
	name = "NetSession"
	var mp := get_tree().get_multiplayer()
	if not mp.peer_connected.is_connected(_on_peer_connected):
		mp.peer_connected.connect(_on_peer_connected)
		mp.peer_disconnected.connect(_on_peer_disconnected)
		mp.connected_to_server.connect(_on_connected)
		mp.connection_failed.connect(_on_failed)
		mp.server_disconnected.connect(_on_server_lost)
	if Net.mode == "host" and Net.guest_connected:
		_spawn_guest_avatar()
	elif Net.mode == "client":
		call_deferred("_become_client")


# ------------------------------------------------------------- connection ----
func _on_peer_connected(id: int) -> void:
	print("[NET] peer connected ", id, " mode=", Net.mode)
	if Net.mode == "host":
		Net.peer_id = id
		Net.guest_connected = true
		Net.status = "Friend connected!  Zuri is now controlled by them.  Have fun!"
		_spawn_guest_avatar()
		main.notify("Your friend joined - they carry the other end!")


func _on_peer_disconnected(id: int) -> void:
	if Net.mode == "host" and id == Net.peer_id:
		Net.guest_connected = false
		Net.status = "Friend left. HOSTING - waiting for someone to join..."
		_remove_guest_avatar()
		main.notify("Your friend left - Zuri is back on autopilot.")


func _on_connected() -> void:
	print("[NET] connected to server")
	Net.mode = "client"
	Net.status = "Connected to the host.  You control Zuri (your sibling)."
	Loadout.autostart = true
	get_tree().reload_current_scene()


func _on_failed() -> void:
	print("[NET] connection failed")
	Net.mode = "off"
	Net.status = "Could not reach the host. Check the address and that they pressed INVITE."


func _on_server_lost() -> void:
	Net.status = "The host disconnected."
	Net.mode = "off"
	Net.guest_connected = false
	get_tree().get_multiplayer().multiplayer_peer = null
	Loadout.autostart = false
	get_tree().reload_current_scene()


# ------------------------------------------------------------------- host ----
func _spawn_guest_avatar() -> void:
	if is_instance_valid(main.p2):
		return
	var p := NetPlayer.new()
	p.player_id = 2
	p.body_color = main.PLAYER_COLORS[2]
	p.position = main.p1.global_position + Vector3(1.5, 0.2, 1.5)
	p.display_name = "Friend"
	p.set_outfit(Loadout.get_outfit(Loadout.partner_outfit()))
	main.add_child(p)
	main.p2 = p
	main._refresh_helper()


func _remove_guest_avatar() -> void:
	if is_instance_valid(main.p2):
		main.p2.remove_from_group("players")
		main.p2.queue_free()
	main.p2 = null
	main._refresh_helper()


@rpc("any_peer", "unreliable_ordered")
func rpc_input(raw_x: float, raw_y: float, world_x: float, world_y: float, flags: int) -> void:
	if Net.mode != "host" or not (main.p2 is NetPlayer):
		return
	var np: NetPlayer = main.p2
	np.raw = Vector2(raw_x, raw_y)
	np.world = Vector2(world_x, world_y)
	np.cur = flags


@rpc("any_peer", "reliable")
func rpc_build() -> void:
	if Net.mode == "host":
		main._on_build_requested()


func _pack_player(p: Player) -> Array:
	if p == null or not is_instance_valid(p):
		return []
	var f := 0
	f |= 1 if p.dead else 0
	f |= 2 if p.downed else 0
	f |= 4 if p.sprinting else 0
	f |= 8 if p.swimming else 0
	f |= 16 if p._fight_left > 0.0 else 0
	f |= 32 if p._stun_left > 0.0 else 0
	f |= 64 if p._has_box() else 0
	var vi := -1
	var role := 0
	if p.vehicle != null and is_instance_valid(p.vehicle):
		vi = _vehicles.find(p.vehicle)
		role = 1 if p.vehicle.driver == p else 2
	var bub := p._bubble.text if p._bubble != null and p._bubble.visible else ""
	return [p.global_position, p._visual.rotation.y, p.velocity, p.stamina, f, vi, role, bub]


func _snapshot() -> Array:
	var players := [_pack_player(main.p1), _pack_player(main.p2)]
	var veh := []
	for v in _vehicles:
		var vv: Vehicle = v
		veh.append([vv.global_position, vv.rotation.y, vv.speed, vv.wrecked,
			get_players().find(vv.driver) if vv.driver != null else -1,
			get_players().find(vv.passenger) if vv.passenger != null else -1])
	var crate := []
	var c: Box = main.delivery.crate
	if is_instance_valid(c):
		var holders := []
		for h in c.holders:
			holders.append(get_players().find(h))
		crate = [c.global_position, c.global_basis.get_rotation_quaternion(), holders, _vehicles.find(c.carrier_vehicle) if c.carrier_vehicle != null else -1, c.integrity]
	var tg := []
	for t in _targets:
		var n: Node3D = t
		tg.append([n.global_position, n.rotation.y, float(n.get("_move_speed")) if n is Hostile else 0.0, n.visible])
	var cars := []
	for cd in main.traffic._cars:
		cars.append(float(cd["along"]))
	var bl := []
	for b in _boulders:
		var bn: Node3D = b
		bl.append([bn.global_position, (bn.get_child(0) as Node3D).visible if bn.get_child_count() > 0 else false])
	return [players, veh, crate, tg, cars, bl, int(main.delivery.state), main.delivery.elapsed]


func get_players() -> Array:
	return [main.p1, main.p2]


@rpc("authority", "unreliable_ordered")
func rpc_snapshot(data: Array) -> void:
	if Net.mode != "client" or not _client_ready:
		return
	_apply(data)


@rpc("authority", "reliable")
func rpc_notify(text: String) -> void:
	main.notify(text)


@rpc("authority", "reliable")
func rpc_died(cause: String, attempts: int) -> void:
	Loadout.attempts = attempts
	main.on_player_died_remote(cause)


@rpc("authority", "reliable")
func rpc_build_house() -> void:
	main.world.build_house()
	main._build_t = 6.0


@rpc("authority", "reliable")
func rpc_finished(title: String, text: String) -> void:
	main.delivery.result_title = title
	main.delivery.result_text = text


func notify_guest(text: String) -> void:
	if Net.mode == "host" and Net.guest_connected:
		rpc_notify.rpc_id(Net.peer_id, text)


func tell_death(cause: String) -> void:
	if Net.mode == "host" and Net.guest_connected:
		rpc_died.rpc_id(Net.peer_id, cause, Loadout.attempts)


func tell_build_house() -> void:
	if Net.mode == "host" and Net.guest_connected:
		rpc_build_house.rpc_id(Net.peer_id)


func tell_finished() -> void:
	if Net.mode == "host" and Net.guest_connected:
		rpc_finished.rpc_id(Net.peer_id, main.delivery.result_title, main.delivery.result_text)


# ------------------------------------------------------------------ client ----
func _become_client() -> void:
	if not is_inside_tree():
		print("[NET] _become_client skipped (not in tree)")
		return
	print("[NET] becoming client")
	# freeze local simulation: everything is driven by the host's snapshots
	_vehicles = get_tree().get_nodes_in_group("vehicles")
	_targets = get_tree().get_nodes_in_group("targets")
	_boulders = get_tree().get_nodes_in_group("boulders")
	for v in _vehicles:
		v.process_mode = Node.PROCESS_MODE_DISABLED
	for t in _targets:
		if t is Hostile:
			t.puppet = true
		else:
			t.process_mode = Node.PROCESS_MODE_DISABLED
	for b in _boulders:
		b.process_mode = Node.PROCESS_MODE_DISABLED
	main.traffic.process_mode = Node.PROCESS_MODE_DISABLED
	main.delivery.process_mode = Node.PROCESS_MODE_DISABLED
	var crate: Box = main.delivery.crate
	if is_instance_valid(crate):
		crate.process_mode = Node.PROCESS_MODE_DISABLED
		crate.freeze = true
		crate.collision_layer = 0
		crate.collision_mask = 0
	for bp in get_tree().get_nodes_in_group("bonus"):
		bp.process_mode = Node.PROCESS_MODE_DISABLED
	main.p1.puppet = true
	main.p1.display_name = "You"
	if is_instance_valid(main.bot):
		main.bot.puppet = true
		main.bot.display_name = "Host"
	_client_ready = true
	main.hud.set_invite_status(Net.status_text())
	main.notify("Online: you control the sister. Grab the other end of the crate together!")


func _physics_process(delta: float) -> void:
	if main == null:
		return
	if Net.mode == "host" and Net.guest_connected:
		if _vehicles.is_empty() or _vehicles.size() != get_tree().get_nodes_in_group("vehicles").size():
			_vehicles = get_tree().get_nodes_in_group("vehicles")
			_targets = get_tree().get_nodes_in_group("targets")
			_boulders = get_tree().get_nodes_in_group("boulders")
		_acc += delta
		if _acc >= 1.0 / SEND_HZ:
			_acc = 0.0
			rpc_snapshot.rpc_id(Net.peer_id, _snapshot())
	elif Net.mode == "client" and _client_ready:
		_in_acc += delta
		if _in_acc >= 1.0 / 30.0:
			_in_acc = 0.0
			var v := Input.get_vector("p1_move_left", "p1_move_right", "p1_move_up", "p1_move_down")
			var w := Vector3(v.x, 0, v.y).rotated(Vector3.UP, Player.cam_yaw)
			var f := 0
			f |= NetPlayer.F_JUMP if Input.is_action_pressed("p1_jump") else 0
			f |= NetPlayer.F_INTERACT if Input.is_action_pressed("p1_interact") else 0
			f |= NetPlayer.F_THROW if Input.is_action_pressed("p1_throw") else 0
			f |= NetPlayer.F_FIRE if Input.is_action_pressed("p1_fire") else 0
			f |= NetPlayer.F_SPRINT if Input.is_action_pressed("p1_sprint") else 0
			f |= NetPlayer.F_ROPE if Input.is_action_pressed("p1_rope") else 0
			for i in 4:
				if Input.is_action_pressed("p1_chat%d" % i):
					f |= NetPlayer.F_CHAT << i
			rpc_input.rpc_id(1, v.x, v.y, w.x, w.z, f)


func _apply(d: Array) -> void:
	var players: Array = d[0]
	var targets_me := [main.bot, main.p1]            # host avatar -> bot puppet, sister -> p1 puppet
	for i in 2:
		var pd: Array = players[i]
		var pl: Player = targets_me[i]
		if pd.is_empty() or not is_instance_valid(pl):
			continue
		pl.net_pos = pd[0]
		pl.net_yaw = pd[1]
		pl.net_vel = pd[2]
		pl.stamina = pd[3]
		var f: int = pd[4]
		pl.dead = (f & 1) != 0
		pl.downed = (f & 2) != 0
		pl.sprinting = (f & 4) != 0
		pl.swimming = (f & 8) != 0
		pl._fight_left = 1.0 if (f & 16) != 0 else 0.0
		pl._stun_left = 1.0 if (f & 32) != 0 else 0.0
		var vi: int = pd[5]
		pl.vehicle = _vehicles[vi] if vi >= 0 and vi < _vehicles.size() else null
		if pd[7] != "":
			pl.say(pd[7])
	var veh: Array = d[1]
	for i in mini(veh.size(), _vehicles.size()):
		var v: Vehicle = _vehicles[i]
		var vd: Array = veh[i]
		v.global_position = vd[0]
		v.rotation.y = vd[1]
		v.speed = vd[2]
		if vd[3] and not v.wrecked:
			v.wrecked = true
			v._smoke.emitting = true
		v.driver = targets_me_idx(vd[4], targets_me)
		v.passenger = targets_me_idx(vd[5], targets_me)
	var c: Box = main.delivery.crate
	var cd: Array = d[2]
	if is_instance_valid(c) and not cd.is_empty():
		c.global_position = cd[0]
		c.global_basis = Basis(cd[1])
		c.holders = []
		for h in cd[2]:
			var hp := targets_me_idx(h, targets_me)
			if hp != null:
				c.holders.append(hp)
		c.carrier_vehicle = _vehicles[cd[3]] if cd[3] >= 0 and cd[3] < _vehicles.size() else null
		c.integrity = cd[4]
		for i in 2:
			var pl: Player = targets_me[i]
			var pf: int = players[i][4] if not (players[i] as Array).is_empty() else 0
			pl.held_box = c if (pf & 64) != 0 else null
	var tg: Array = d[3]
	for i in mini(tg.size(), _targets.size()):
		var t: Node3D = _targets[i]
		var td: Array = tg[i]
		if t is Hostile:
			t.net_pos = td[0]
			t.net_yaw = td[1]
			t.net_speed = td[2]
		else:
			t.global_position = td[0]
			t.rotation.y = td[1]
	var cars: Array = d[4]
	for i in mini(cars.size(), main.traffic._cars.size()):
		var cdict: Dictionary = main.traffic._cars[i]
		cdict["along"] = cars[i]
		var car: Node3D = cdict["node"]
		if cdict["axis"] == 0:
			car.position.x = cars[i]
		else:
			car.position.z = cars[i]
	var bl: Array = d[5]
	for i in mini(bl.size(), _boulders.size()):
		var b: Node3D = _boulders[i]
		b.global_position = bl[i][0]
		if b.get_child_count() > 0:
			(b.get_child(0) as Node3D).visible = bl[i][1]
	main.delivery.state = d[6]
	main.delivery.elapsed = d[7]


func targets_me_idx(i: int, list: Array) -> Player:
	# snapshot index 0 = host avatar (bot puppet), 1 = sister (p1 puppet)
	if i < 0 or i > 1:
		return null
	var p: Player = list[i]
	return p if is_instance_valid(p) else null
