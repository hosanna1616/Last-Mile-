extends Node3D
## Game root: builds the route, spawns the crate, vehicles, traffic, drones,
## neighbours, wildlife and rockfall, wires up the players, camera, HUD and the
## death -> instant restart loop.

const PLAYER_COLORS := {1: Color(0.2, 0.55, 0.95), 2: Color(0.95, 0.4, 0.6)}

var world: WorldBuilder
var delivery: DeliveryManager
var hud: Hud
var touch: TouchControls
var weather: Weather
var traffic: Traffic
var camera: Camera3D
var p1: Player
var p2: Player
var bot: Player
var touch_on := false

var _shake := 0.0
var _yaw := -PI * 0.5
var _title_t := 0.0
var _dying := false
var _death_focus: Player
var _death_t := 0.0
var _last_chapter := -1
var _chapter_poll := 0.0
var _manual_cam := 0.0
var _fov := 66.0
var _build_t := 0.0
var _dev_out := ""
var _dev_test := ""
var _snap_path := ""
var _snap_script := ""
var session: NetSession


func _ready() -> void:
	add_to_group("main")
	InputSetup.register()
	Toon.realistic = true
	Toon.clear_cache()
	add_child(Sfx.new())

	world = WorldBuilder.new()
	add_child(world)
	world.build()

	var start: Dictionary = world.chapter_starts[clampi(Loadout.start_chapter, 0, world.chapter_starts.size() - 1)]
	delivery = DeliveryManager.new()
	add_child(delivery)
	delivery.setup(world.zone_center, start["crate"])
	delivery.crate_delivered.connect(_on_crate_delivered)
	delivery.run_finished.connect(_on_run_finished)

	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(world.traffic_specs)
	_spawn_route_entities()

	p1 = _spawn_player(1, start["pos"])
	p1.display_name = "You"
	p1.set_outfit(Loadout.get_outfit(Loadout.outfit))
	_refresh_helper()

	weather = Weather.new()
	add_child(weather)
	weather.setup(world.env, world.sun, p1)
	weather.set_kind(Loadout.weather)

	camera = Camera3D.new()
	camera.fov = _fov
	camera.near = 0.08
	camera.far = 4000.0
	add_child(camera)
	camera.current = true
	_update_camera(1.0)

	hud = Hud.new()
	add_child(hud)
	hud.p1 = p1
	hud.world = world
	hud.setup(delivery)
	hud.start_requested.connect(_on_start_requested)
	hud.loadout_changed.connect(_on_loadout_changed)
	hud.build_requested.connect(_on_build_requested)

	touch = TouchControls.new()
	add_child(touch)
	touch_on = true
	hud.set_help_visible(false)
	touch.map_pressed.connect(hud.toggle_map)
	touch.invite_pressed.connect(hud.open_invite)

	session = NetSession.new()
	add_child(session)
	session.setup(self)
	hud.host_requested.connect(func():
		Net.host()
		hud.set_invite_status(Net.status_text()))
	hud.join_requested.connect(func(addr: String):
		Net.join(addr)
		hud.set_invite_status(Net.status_text()))
	hud.leave_requested.connect(func():
		Net.leave()
		hud.set_invite_status(Net.status_text()))

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_dev_out = a.substr(8)
		if a == "--play":
			Loadout.autostart = true
		if a.begins_with("--test="):
			if not a.substr(7).begins_with("net"):
				Loadout.autostart = true
			_dev_test = a.substr(7)
		if a == "--host" and not Net.cli_done:
			Loadout.autostart = true
			Net.host()
		if a.begins_with("--join=") and not Net.cli_done:
			Net.join(a.substr(7))
		if a.begins_with("--road="):
			Loadout.autostart = true
			_dev_test = "bridgeshot"
			_snap_path = a.substr(7)
		if a.begins_with("--snap="):
			Loadout.autostart = true
			_dev_test = "snap"
			_snap_path = a.substr(7)
		if a.begins_with("--do="):
			_snap_script = a.substr(5)
		if a.begins_with("--chapter="):
			Loadout.start_chapter = int(a.substr(10))
	Net.cli_done = true
	if _dev_out != "":
		_dev_shots.call_deferred()
		return
	if Loadout.autostart:
		Loadout.autostart = false
		_on_start_requested.call_deferred(true)
	if _dev_test != "":
		var dt := DevTest.new()
		add_child(dt)
		dt.snap_path = _snap_path
		dt.snap_script = _snap_script
		dt.run(self, _dev_test)


func _spawn_route_entities() -> void:
	for s in world.vehicle_specs:
		add_child(Vehicle.make(s["kind"], s["pos"], s["yaw"], s["color"]))
	for s in world.hostile_specs:
		var t: String = s["type"]
		if t == "neighbor":
			var n := Neighbor.new()
			n.style = s["style"]
			n.position = s["pos"]
			add_child(n)
		else:
			var a := WildAnimal.new()
			a.setup(t)
			a.position = s["pos"]
			add_child(a)
	for home in world.drone_homes:
		var d := SecurityDrone.new()
		d.position = home
		add_child(d)
	for s in world.boulder_specs:
		var b := Boulder.new()
		b.setup(s)
		add_child(b)


func _physics_process(_delta: float) -> void:
	var playing := delivery.state == DeliveryManager.State.PLAYING
	for n in get_tree().get_nodes_in_group("players"):
		(n as Player).input_enabled = playing and not _dying
	touch.visible = playing and touch_on
	if Input.is_action_just_pressed("ui_mute"):
		Sfx.toggle_mute()
	if Input.is_action_just_pressed("ui_map"):
		hud.toggle_map()
	if playing and is_instance_valid(bot) and Input.is_action_just_pressed("p1_whistle"):
		(bot as HelperBot).whistle()
	_chapter_poll -= _delta
	if _chapter_poll <= 0.0 and playing and is_instance_valid(p1):
		_chapter_poll = 0.4
		var c := WorldBuilder.chapter_of(p1.global_position)
		if c != _last_chapter:
			_last_chapter = c
			hud.show_chapter(c)
	if delivery.state == DeliveryManager.State.BUILD:
		for n in get_tree().get_nodes_in_group("players"):
			(n as Player).input_enabled = false


func _process(delta: float) -> void:
	_update_camera(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				_toggle_player_two()
			KEY_BACKSPACE:
				Loadout.autostart = false
				Engine.time_scale = 1.0
				get_tree().reload_current_scene()
			KEY_F2:
				touch.shown = not touch.shown
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		_yaw -= event.relative.x * 0.006
		_manual_cam = 2.0


# ------------------------------------------------------------------ gameplay --
func notify(text: String) -> void:
	if hud != null:
		hud.show_toast(text)
	if session != null and Net.mode == "host":
		session.notify_guest(text)


var _enc_seen := {}


## A wild animal noticed us: pop up its encounter card (once in a while per species).
func encounter(kind: String) -> void:
	var now := Time.get_ticks_msec()
	if now < int(_enc_seen.get(kind, 0)):
		return
	_enc_seen[kind] = now + 15000
	if hud != null:
		hud.show_encounter(kind)


func shake_cam(amount: float) -> void:
	_shake = maxf(_shake, amount)


func shake(amount: float) -> void:
	shake_cam(amount)


func _on_start_requested(auto: bool = false) -> void:
	if not auto:
		Loadout.attempts = 1
	delivery.start_run()
	_last_chapter = -1


func _on_crate_delivered() -> void:
	_build_t = 0.0
	hud.show_toast("Crate delivered!  Time to build.")
	shake_cam(0.25)


func _on_build_requested() -> void:
	if Net.mode == "client":
		session.rpc_build.rpc_id(1)
		return
	if session != null:
		session.tell_build_house()
	world.build_house()
	_build_t = 6.0
	await get_tree().create_timer(6.0).timeout
	delivery.finish_build()
	if session != null:
		session.tell_finished()


func _on_run_finished() -> void:
	Loadout.start_chapter = 0
	Loadout.attempts = 1


func on_player_died(p: Player, cause: String) -> void:
	if _dying:
		return
	_dying = true
	_death_focus = p
	_death_t = 0.0
	hud.show_death(cause, Loadout.attempts)
	if session != null:
		session.tell_death(cause)
	Engine.time_scale = 0.35
	Sfx.play("fail", 0.8)
	await get_tree().create_timer(2.6, true, false, true).timeout
	Engine.time_scale = 1.0
	Loadout.attempts += 1
	Loadout.autostart = true
	if Loadout.checkpoints:
		Loadout.start_chapter = maxi(Loadout.start_chapter, mini(WorldBuilder.chapter_of(p.global_position), 5))
	get_tree().reload_current_scene()


## Guest side: the host's run ended in a death -> same screen, then restart together.
func on_player_died_remote(cause: String) -> void:
	if _dying:
		return
	_dying = true
	hud.show_death(cause, Loadout.attempts)
	Sfx.play("fail", 0.8)
	await get_tree().create_timer(2.6).timeout
	Loadout.autostart = true
	get_tree().reload_current_scene()


## Comic dust-cloud when siblings scrap.
func fight_fx(pos: Vector3) -> void:
	var cloud := CPUParticles3D.new()
	cloud.position = pos + Vector3(0, 0.9, 0)
	cloud.one_shot = true
	cloud.amount = 46
	cloud.lifetime = 2.2
	cloud.explosiveness = 0.35
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.7
	cloud.direction = Vector3.UP
	cloud.spread = 180.0
	cloud.initial_velocity_min = 0.6
	cloud.initial_velocity_max = 2.0
	cloud.gravity = Vector3(0, 0.3, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.9, 0.85, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	cloud.mesh = sm
	add_child(cloud)
	cloud.emitting = true
	var l := Label3D.new()
	l.text = ["POW!", "BAM!", "OOF!", "THWACK!"][randi() % 4]
	l.font_size = 120
	l.pixel_size = 0.012
	l.outline_size = 22
	l.modulate = Color(1.0, 0.85, 0.15)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(0, 2.4, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.0, 1.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6)
	tw.tween_callback(l.queue_free)
	get_tree().create_timer(3.0).timeout.connect(cloud.queue_free)
	shake_cam(0.2)


## Environment / chapter need a rebuilt world; outfit, partner and weather apply live.
func _on_loadout_changed(what: String) -> void:
	match what:
		"env", "chapter", "package":
			Loadout.autostart = false
			get_tree().reload_current_scene()
		"weather":
			weather.set_kind(Loadout.weather)
		"outfit":
			p1.set_outfit(Loadout.get_outfit(Loadout.outfit))
		"partner":
			if is_instance_valid(bot):
				bot.remove_from_group("players")
				bot.queue_free()
				bot = null
			_refresh_helper()


func _spawn_player(id: int, pos: Vector3) -> Player:
	var p := Player.new()
	p.player_id = id
	p.body_color = PLAYER_COLORS.get(id, Color.WHITE)
	p.position = pos
	add_child(p)
	return p


func _toggle_player_two() -> void:
	if is_instance_valid(p2):
		p2.remove_from_group("players")
		p2.queue_free()
		p2 = null
	else:
		p2 = _spawn_player(2, p1.global_position + Vector3(1.5, 0.0, 1.5))
		p2.display_name = "Player 2"
		p2.set_outfit(Loadout.get_outfit(1 if Loadout.outfit != 1 else 0))
	_refresh_helper()


## The partner is only there when playing solo.
func _refresh_helper() -> void:
	if is_instance_valid(p2):
		if is_instance_valid(bot):
			bot.remove_from_group("players")
			bot.queue_free()
		bot = null
	elif not is_instance_valid(bot):
		var b := HelperBot.new()
		b.position = p1.global_position + Vector3(-1.5, 0.0, 1.8)
		b.leader = p1
		bot = b
		add_child(b)


# -------------------------------------------------------------------- camera --
func _route_yaw(p: Vector3) -> float:
	# mountain leg 1 runs west; everything else runs east
	if p.x > 815.0 and p.x < 920.0 and p.z < -11.0 and p.z > -33.0 and p.y > 15.0 and p.y < 40.0:
		return PI * 0.5
	return -PI * 0.5


func _update_camera(delta: float) -> void:
	if camera == null:
		return
	if _dev_out != "":
		return
	var state := delivery.state
	if state == DeliveryManager.State.MENU:
		_title_t += delta * 0.16
		var c := p1.global_position + Vector3(0.5, 1.2, 0)
		var a := _title_t + 0.9
		var tp := c + Vector3(sin(a) * 6.5, 1.2, cos(a) * 6.5)
		camera.global_position = camera.global_position.lerp(tp, 1.0 - exp(-3.0 * delta))
		camera.look_at(c + Vector3(1.4, 0.2, 0).rotated(Vector3.UP, a), Vector3.UP)
		Player.cam_yaw = a
		return
	if _dev_out != "":
		return
	if state == DeliveryManager.State.BUILD or (state == DeliveryManager.State.DONE and delivery.crate == null and world.house_root != null and world.house_root.visible):
		# showcase the house while it rises
		var ctr := world.zone_center + Vector3(24.0, 4.0, -7.0)
		var ang := 0.0 + _title_t
		_title_t += delta * 0.1
		var tp2 := Vector3(world.zone_center.x + 6.0, world.zone_center.y + 6.0, world.zone_center.z + 14.0 + sin(_title_t) * 5.0)
		camera.global_position = camera.global_position.lerp(tp2, 1.0 - exp(-1.5 * delta))
		camera.look_at(ctr + Vector3(0, ang * 0.0, 0), Vector3.UP)
		return

	_manual_cam = maxf(0.0, _manual_cam - delta)
	var cam_in := Input.get_axis("cam_left", "cam_right")
	if absf(cam_in) > 0.05:
		_manual_cam = 2.0
	_yaw -= cam_in * 1.8 * delta

	var focus: Array = []
	var sum := Vector3.ZERO
	for n in get_tree().get_nodes_in_group("players"):
		if not n.is_queued_for_deletion():
			focus.append(n)
			sum += (n as Node3D).global_position
	if focus.is_empty():
		return
	var center := sum / float(focus.size()) + Vector3(0, 1.4, 0)
	var spread := 0.0
	for n in focus:
		spread = maxf(spread, ((n as Node3D).global_position - center).length())
	var dist := 8.6
	var height := 4.4
	var lead := p1
	var riding: Vehicle = null
	if is_instance_valid(p1) and p1.vehicle != null:
		riding = p1.vehicle
	if riding != null:
		_yaw = lerp_angle(_yaw, riding.rotation.y, 1.0 - exp(-2.2 * delta))
		dist = 11.5
		height = 4.2
		center = riding.global_position + Vector3(0, 1.3, 0)
	elif _dying and is_instance_valid(_death_focus):
		_death_t += delta
		center = _death_focus.global_position + Vector3(0, 1.0, 0)
		dist = 8.6 - minf(_death_t * 1.4, 3.0)
		height = 4.4 - minf(_death_t * 0.8, 2.0)
		_yaw += delta * 0.35
	elif _manual_cam <= 0.0 and is_instance_valid(lead):
		var spd := Vector2(lead.velocity.x, lead.velocity.z).length()
		if spd > 1.5:
			_yaw = lerp_angle(_yaw, _route_yaw(lead.global_position), 1.0 - exp(-0.9 * delta))
	var zoom := clampf(1.0 + maxf(spread - 3.0, 0.0) * 0.08, 1.0, 1.8)
	Player.cam_yaw = _yaw
	var back := Vector3(0, 0, 1).rotated(Vector3.UP, _yaw)
	var want := center + back * dist * zoom + Vector3(0, height * zoom, 0)
	camera.global_position = camera.global_position.lerp(want, 1.0 - exp(-6.5 * delta))
	camera.look_at(center + Vector3(0, 0.2, 0), Vector3.UP)
	# FOV kick with speed
	var fov_target := 66.0
	if riding != null:
		fov_target = 66.0 + clampf(absf(riding.speed) / 26.0, 0.0, 1.0) * 12.0 + (6.0 if riding.boost_t > 0.0 else 0.0)
	elif is_instance_valid(p1) and p1.sprinting:
		fov_target = 71.0
	_fov = lerpf(_fov, fov_target, 1.0 - exp(-4.0 * delta))
	camera.fov = _fov
	_shake = move_toward(_shake, 0.0, delta * 0.9)
	camera.h_offset = randf_range(-_shake, _shake)
	camera.v_offset = randf_range(-_shake, _shake)


# --------------------------------------------------------- dev screenshots ----
func _dev_shots() -> void:
	await get_tree().create_timer(2.5).timeout
	hud.visible = false
	world.house_root.visible = true
	world.house_root.position.y = 0.0
	world.scaffold_root.visible = false
	var shots := [
		["depot", Vector3(-46, 7, 26), Vector3(-22, 2, 4)],
		["depot_car", Vector3(-8, 3.2, 12), Vector3(-14, 1.2, 5)],
		["city", Vector3(40, 7, 6), Vector3(110, 8, 0)],
		["city_street", Vector3(120, 4, 3), Vector3(170, 6, 0)],
		["metro_entry", Vector3(236, 8, 14), Vector3(290, -6, 0)],
		["metro_inside", Vector3(318, -6, 2), Vector3(360, -8, 0)],
		["suburb", Vector3(462, 5, 3), Vector3(540, 3, 14)],
		["canyon_dock", Vector3(598, 5, 10), Vector3(660, -1, 0)],
		["canyon_mid", Vector3(690, 3, 6), Vector3(760, 6, 0)],
		["mountain", Vector3(826, 5, 28), Vector3(880, 22, -14)],
		["summit_house", Vector3(906, 58, -38), Vector3(955, 58, -56)],
		["summit_wide", Vector3(922, 62, -30), Vector3(960, 58, -62)],
	]
	for s in shots:
		camera.global_position = s[1]
		camera.look_at(s[2], Vector3.UP)
		await get_tree().create_timer(1.0).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [_dev_out, s[0]])
	get_tree().quit()
