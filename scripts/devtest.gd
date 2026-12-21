class_name DevTest
extends Node
## Headless scenario tests (run with:  -- --test=grab|drive|swim|rope ).

var m: Node
var kind := ""


func run(main: Node, k: String) -> void:
	m = main
	kind = k
	if k == "bridgeshot" or k == "carclick" or k == "click" or k == "roadshot" or k == "overlap" or k == "overlap2" or k == "nethost" or k == "netjoin":
		await get_tree().create_timer(0.05).timeout
	elif k != "trace":
		await get_tree().create_timer(1.5).timeout
	call(k)


func _p(s: String) -> void:
	print("[TEST ", kind, "] ", s)


func grab() -> void:
	var c: Box = m.delivery.crate
	var p: Player = m.p1
	_p("crate at %s  p1 at %s" % [c.global_position, p.global_position])
	p.global_position = c.global_position + Vector3(-1.4, 0.3, 0.0)
	await get_tree().create_timer(0.6).timeout
	_p("prompt: %s   pickable=%s" % [p.prompt_text(), p._nearest_pickable()])
	Input.action_press("p1_interact")
	await get_tree().create_timer(0.1).timeout
	Input.action_release("p1_interact")
	for i in 8:
		await get_tree().create_timer(0.5).timeout
		_p("t=%.1f holders=%d p1.held=%s bot_pos_dist=%.1f" % [i * 0.5, c.holders.size(), p.held_box != null, m.bot.global_position.distance_to(c.global_position)])
	get_tree().quit()


func drive() -> void:
	var p: Player = m.p1
	var v: Vehicle = null
	for n in get_tree().get_nodes_in_group("vehicles"):
		if (n as Vehicle).kind == Vehicle.Kind.CAR and (v == null or n.global_position.distance_to(p.global_position) < v.global_position.distance_to(p.global_position)):
			v = n
	_p("car at %s" % v.global_position)
	p.global_position = v.global_position + Vector3(2.5, 0.5, 0)
	await get_tree().create_timer(0.3).timeout
	p._board(v)
	_p("riding=%s driver=%s" % [p.vehicle != null, v.driver == p])
	var last := -999.0
	var stuck := 0.0
	for i in 160:
		await get_tree().create_timer(0.5).timeout
		# steer toward lane z=5 (east) while facing +x
		var yaw_err := v.global_basis.z.dot(Vector3.RIGHT)
		Input.action_press("p1_move_up")
		var dz := 5.0 - v.global_position.z
		var fwd := -v.global_basis.z
		var want := clampf(dz * 0.15, -0.5, 0.5)
		var side := fwd.cross(Vector3.UP).x * 0.0
		Input.action_release("p1_move_left")
		Input.action_release("p1_move_right")
		var ang := atan2(-fwd.z, fwd.x)      # 0 = +x, positive = turning toward -z
		var err := ang - (-want)
		if err > 0.05:
			Input.action_press("p1_move_right", minf(err * 2.0, 1.0))
		elif err < -0.05:
			Input.action_press("p1_move_left", minf(-err * 2.0, 1.0))
		if i % 4 == 0:
			_p("t=%.0f pos=(%.1f,%.1f,%.1f) speed=%.1f wrecked=%s" % [i * 0.5, v.global_position.x, v.global_position.y, v.global_position.z, v.speed, v.wrecked])
		if absf(v.global_position.x - last) < 0.2:
			stuck += 0.5
		else:
			stuck = 0.0
		last = v.global_position.x
		if stuck >= 3.0:
			_p("STUCK at %s speed %.1f" % [v.global_position, v.speed])
			break
	get_tree().quit()


func swim() -> void:
	var p: Player = m.p1
	Player.cam_yaw = -PI * 0.5
	p.global_position = Vector3(650, -1.0, 0)
	await get_tree().create_timer(1.0).timeout
	Input.action_press("p1_move_up")
	for i in 10:
		await get_tree().create_timer(0.5).timeout
		_p("t=%.1f pos=%s swimming=%s vel=%s floor=%s" % [i * 0.5, p.global_position, p.swimming, p.velocity, p.is_on_floor()])
	Input.action_release("p1_move_up")
	get_tree().quit()


func trace() -> void:
	for i in 24:
		_p("t=%.2f crate=%s bot=%s p1=%s holders=%d" % [i * 0.25, m.delivery.crate.global_position, m.bot.global_position if m.bot else "none", m.p1.global_position, m.delivery.crate.holders.size()])
		await get_tree().create_timer(0.25).timeout
	get_tree().quit()


func overlap() -> void:
	var c: Box = m.delivery.crate
	for i in 8:
		_p("f%d pos=%s vel=%s mask=%d layer=%d freeze=%s" % [i, c.global_position, c.linear_velocity, c.collision_mask, c.collision_layer, c.freeze])
		await get_tree().physics_frame
	get_tree().quit()


func overlap2() -> void:
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.7, 0.8, 0.95)
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, Vector3(-24, 0.6, 7))
	q.collision_mask = 0xFFFF
	var res := space.intersect_shape(q, 16)
	_p("hits=%d" % res.size())
	for r in res:
		var c: Node = r["collider"]
		_p("overlap %s %s parent=%s pos=%s layer=%d" % [c.name, c.get_class(), c.get_parent().name, (c as Node3D).global_position, (c as CollisionObject3D).collision_layer])
	get_tree().quit()


func grab2() -> void:
	var c: Box = m.delivery.crate
	var p: Player = m.p1
	p.global_position = c.global_position + Vector3(0.0, 0.3, 2.2)
	for i in 12:
		await get_tree().create_timer(0.4).timeout
		if c.holders.size() == 1 and p.held_box == null:
			_p("bot holds alone; prompt=%s" % p.prompt_text())
			Input.action_press("p1_interact")
			await get_tree().create_timer(0.1).timeout
			Input.action_release("p1_interact")
			await get_tree().create_timer(0.5).timeout
			_p("after E: holders=%d p1.held=%s" % [c.holders.size(), p.held_box != null])
			break
		elif c.holders.size() == 0:
			_p("t=%d free; prompt=%s" % [i, p.prompt_text()])
			if i == 3:
				Input.action_press("p1_interact")
				await get_tree().create_timer(0.1).timeout
				Input.action_release("p1_interact")
				for k in 8:
					await get_tree().physics_frame
					_p("  f%d holders=%d held=%s solo=%.2f input_enabled=%s stun=%.2f" % [k, c.holders.size(), p.held_box != null, c._solo_time, p.input_enabled, p._stun_left])
	# walk forward while carrying together
	Player.cam_yaw = -PI * 0.5
	Input.action_press("p1_move_up")
	var x0 := c.global_position.x
	await get_tree().create_timer(5.0).timeout
	Input.action_release("p1_move_up")
	_p("carried: holders=%d moved=%.1f m crate=%s" % [c.holders.size(), c.global_position.x - x0, c.global_position])
	get_tree().quit()


var snap_path := ""
var snap_script := ""


func snap() -> void:
	# optional scripted setup:  teleport=x,y,z   vehicle   cam=yaw
	if snap_script != "":
		for cmd in snap_script.split(";"):
			var kv := cmd.split("=")
			match kv[0]:
				"tp":
					var c := kv[1].split(",")
					m.p1.global_position = Vector3(float(c[0]), float(c[1]), float(c[2]))
				"car":
					var v: Vehicle = null
					for n in get_tree().get_nodes_in_group("vehicles"):
						if v == null or n.global_position.distance_to(m.p1.global_position) < v.global_position.distance_to(m.p1.global_position):
							v = n
					m.p1.global_position = v.global_position + Vector3(2.5, 0.5, 0)
					await get_tree().create_timer(0.3).timeout
					m.p1._board(v)
				"map":
					m.hud.toggle_map()
				"enc":
					m.hud.show_encounter(kv[1])
				"invite":
					m.hud.open_invite()
				"wait":
					await get_tree().create_timer(float(kv[1])).timeout
	await get_tree().create_timer(2.5).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(snap_path)
	get_tree().quit()


func rope() -> void:
	var p: Player = m.p1
	m.bot.global_position = Vector3(0, 0, 0)
	Player.cam_yaw = -PI * 0.5
	p.global_position = Vector3(868, 18.0, -9.5)   # on leg 0's top edge? try the block face
	await get_tree().create_timer(1.0).timeout
	_p("start %s on_floor=%s" % [p.global_position, p.is_on_floor()])
	# face north (-z) toward leg-1 block
	p._visual.rotation.y = 0.0
	_p("facing=%s has_action=%s" % [p._facing(), InputMap.has_action("p1_rope")])
	p._try_rope()
	_p("bubble=%s rope_t=%.2f" % [p._bubble.text, p._rope_t])
	for i in 12:
		await get_tree().create_timer(0.5).timeout
		_p("t=%.1f pos=%s rope_t=%.2f" % [i * 0.5, p.global_position, p._rope_t])
	get_tree().quit()


func nethost() -> void:
	for i in 40:
		if Net.guest_connected:
			break
		await get_tree().create_timer(0.5).timeout
	_p("guest connected=%s p2=%s" % [Net.guest_connected, m.p2])
	for i in 16:
		await get_tree().create_timer(1.0).timeout
		_p("t=%d host p1=%s  guest(p2)=%s  crate=%s holders=%d" % [i, m.p1.global_position, m.p2.global_position if m.p2 else "none", m.delivery.crate.global_position, m.delivery.crate.holders.size()])
	get_tree().quit()


func netjoin() -> void:
	for i in 40:
		if Net.mode == "client" and m.session._client_ready:
			break
		if not is_inside_tree():
			return
		await get_tree().create_timer(0.5).timeout
	_p("client ready=%s mode=%s" % [m.session._client_ready, Net.mode])
	await get_tree().create_timer(2.0).timeout
	Player.cam_yaw = -PI * 0.5
	Input.action_press("p1_move_up")
	for i in 12:
		await get_tree().create_timer(1.0).timeout
		_p("t=%d me(p1 puppet)=%s host(bot puppet)=%s crate=%s state=%d" % [i, m.p1.global_position, m.bot.global_position if m.bot else "none", m.delivery.crate.global_position, m.delivery.state])
	Input.action_release("p1_move_up")
	get_tree().quit()


func roadshot() -> void:
	# park the camera near a bridged road gap and look at it
	m._dev_out = "x"
	m.hud.visible = false
	await get_tree().create_timer(1.0).timeout
	m.camera.global_position = Vector3(122, 3.2, 3.0)
	m.camera.look_at(Vector3(140, 0, 2.5), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	m.get_viewport().get_texture().get_image().save_png(snap_path)
	get_tree().quit()


func click() -> void:
	# simulate real mouse clicks on the on-screen RUN and GRAB buttons
	var p: Player = m.p1
	await get_tree().create_timer(0.5).timeout
	var tc: TouchControls = m.touch
	tc._layout()
	var rect_of := func(id: String) -> Rect2:
		for b in tc._btns:
			if b["id"] == id:
				return b["rect"]
		return Rect2()
	var click_at := func(pos: Vector2) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.pressed = true
		Input.parse_input_event(e)
		await get_tree().create_timer(0.08).timeout
		var u := InputEventMouseButton.new()
		u.button_index = MOUSE_BUTTON_LEFT
		u.position = pos
		u.pressed = false
		Input.parse_input_event(u)
		await get_tree().create_timer(0.3).timeout
	_p("touch visible=%s btns=%d run_rect=%s state=%d" % [tc.visible, tc._btns.size(), rect_of.call("run"), m.delivery.state])
	await click_at.call((rect_of.call("run") as Rect2).get_center())
	_p("after RUN click: sprint action=%s" % Input.is_action_pressed("p1_sprint"))
	await click_at.call((rect_of.call("auto") as Rect2).get_center())
	for k in 5:
		await get_tree().create_timer(0.4).timeout
		_p("  pos=%s vel=%s stun=%.2f fight=%.2f input_enabled=%s" % [p.global_position, p.velocity, p._stun_left, p._fight_left, p.input_enabled])
	_p("AUTO: moving=%s sprinting=%s speed=%.1f" % [Input.is_action_pressed("p1_move_up"), p.sprinting, Vector2(p.velocity.x, p.velocity.z).length()])
	await click_at.call((rect_of.call("auto") as Rect2).get_center())
	await click_at.call((rect_of.call("run") as Rect2).get_center())
	var c: Box = m.delivery.crate
	p.global_position = c.global_position + Vector3(0, 0.3, 2.0)
	await get_tree().create_timer(0.8).timeout
	_p("before GRAB: prompt=%s held=%s" % [p.prompt_text(), p.held_box != null])
	await click_at.call((rect_of.call("grab") as Rect2).get_center())
	_p("after GRAB click: held=%s holders=%d" % [p.held_box != null, c.holders.size()])
	get_tree().quit()


func carclick() -> void:
	# drive a car purely with simulated mouse clicks on the on-screen pad
	var p: Player = m.p1
	var v: Vehicle = null
	for n in get_tree().get_nodes_in_group("vehicles"):
		if (n as Vehicle).kind == Vehicle.Kind.CAR and (v == null or n.global_position.distance_to(p.global_position) < v.global_position.distance_to(p.global_position)):
			v = n
	p.global_position = v.global_position + Vector3(2.5, 0.5, 0)
	await get_tree().create_timer(0.8).timeout
	var tc: TouchControls = m.touch
	tc._layout()
	var clk := func(id: String, hold: float) -> void:
		tc._layout()
		var r := Rect2()
		for b in tc._btns:
			if b["id"] == id:
				r = b["rect"]
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = r.get_center()
		e.pressed = true
		Input.parse_input_event(e)
		await get_tree().create_timer(hold).timeout
		var u := InputEventMouseButton.new()
		u.button_index = MOUSE_BUTTON_LEFT
		u.position = r.get_center()
		u.pressed = false
		Input.parse_input_event(u)
		await get_tree().create_timer(0.2).timeout
	await clk.call("grab", 0.1)
	_p("boarded=%s driver=%s" % [p.vehicle != null, p.vehicle != null and p.vehicle.driver == p])
	await clk.call("up", 0.1)
	await get_tree().create_timer(1.2).timeout
	_p("GAS latched: speed=%.1f x=%.1f" % [v.speed, v.global_position.x])
	var yaw0 := v.rotation.y
	await clk.call("left", 0.15)
	_p("LEFT held 0.6s: yaw change=%.2f" % (v.rotation.y - yaw0))
	var yaw1 := v.rotation.y
	await clk.call("right", 0.15)
	_p("RIGHT held 0.6s: yaw change=%.2f" % (v.rotation.y - yaw1))
	await clk.call("auto", 0.1)
	await get_tree().create_timer(2.5).timeout
	_p("after STOP: speed=%.1f" % v.speed)
	await clk.call("down", 0.1)
	await get_tree().create_timer(2.0).timeout
	_p("REVERSE latched: speed=%.1f" % v.speed)
	await clk.call("auto", 0.1)
	await get_tree().create_timer(3.0).timeout
	_p("STOP: speed=%.1f" % v.speed)
	get_tree().quit()


func bridgeshot() -> void:
	await get_tree().create_timer(1.0).timeout
	m.hud.visible = false
	m._dev_out = "x"
	m.camera.global_position = Vector3(160, 5.5, -7.0)
	m.camera.look_at(Vector3(136, 3.0, 4.0), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	m.get_viewport().get_texture().get_image().save_png(snap_path)
	get_tree().quit()
