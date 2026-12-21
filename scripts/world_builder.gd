class_name WorldBuilder
extends Node3D
## The route: one long, hand-authored expedition from the depot to the summit.
##
##   DEPOT -> CITY (traffic, drones) -> METRO (underground, wild animals)
##   -> SUBURBS (angry neighbours) -> CANYON (jet boat) -> MOUNTAIN (climb) -> HOME
##
## The route runs along +X. Each region is built by its own Seg* class; this class
## owns the environment (sky, sun, fog, post-processing), shared helpers, the
## water registry used by Player/Box/Vehicle and the spawn lists Main reads.

const NO_WATER := -1.0e9

const CHAPTERS := [
	{"name": "THE DEPOT", "sub": "Load the crate. Two carriers needed."},
	{"name": "DOWNTOWN", "sub": "Traffic and security drones. Don't get hit."},
	{"name": "THE METRO", "sub": "Underground. Something is hunting in the dark."},
	{"name": "THE SUBURBS", "sub": "The neighbours are NOT happy."},
	{"name": "RED CANYON", "sub": "Take the jet boat down the river."},
	{"name": "THE ASCENT", "sub": "Climb the mountain. Watch for rockfall."},
	{"name": "THE SUMMIT", "sub": "Deliver the crate to the build site."},
]

static var water_zones: Array = []     # {x0, x1, z0, z1, y, flow}
static var docks: Array = []           # Vector3 landing spots
static var boost_rings: Array = []     # Vector3

var zone_center := Vector3.ZERO
var crate_spawn := Vector3.ZERO
var player_spawns: Array[Vector3] = []
var chapter_starts: Array = []         # {pos: Vector3, crate: Vector3}
var drone_homes: Array = []
var vehicle_specs: Array = []          # {kind, pos, yaw}
var hostile_specs: Array = []          # {type, pos, ...}
var boulder_specs: Array = []          # {from, to, width, period}
var traffic_specs: Array = []          # {axis, lane, dir, speed, a, b, count}
var house_root: Node3D
var scaffold_root: Node3D
var env: Environment
var sun: DirectionalLight3D

var _P: Dictionary
var _base_sun := 1.0
var _base_amb := 1.0
var _base_fog := 0.001
var _fog_col := Color.WHITE
var _tunnel_k := 0.0
var _focus: Node3D


# ------------------------------------------------------------------ statics --
static func water_level(p: Vector3) -> float:
	for z in water_zones:
		if p.x > z["x0"] and p.x < z["x1"] and p.z > z["z0"] and p.z < z["z1"]:
			return z["y"]
	return NO_WATER


static func in_river(p: Vector3) -> bool:
	return water_level(p) > NO_WATER


static func in_water(p: Vector3) -> bool:
	var y := water_level(p)
	return y > NO_WATER and p.y < y - 0.1


static func water_flow(p: Vector3) -> Vector3:
	for z in water_zones:
		if p.x > z["x0"] and p.x < z["x1"] and p.z > z["z0"] and p.z < z["z1"]:
			return z["flow"]
	return Vector3.ZERO


static func chapter_of(p: Vector3) -> int:
	if p.x < 30.0:
		return 0
	if p.x < 250.0:
		return 1
	if p.x < 450.0:
		return 2
	if p.x < 600.0:
		return 3
	if p.x < 822.0:
		return 4
	if p.y > 50.0 and p.x > 895.0:
		return 6
	return 5


## 0..1 progress along the whole route (the mountain is measured by height).
static func road_y(x: float) -> float:
	if x < 250.0 or x > 450.0:
		return 0.0
	if x < 300.0:
		return -(x - 250.0) * 0.2
	if x < 400.0:
		return -10.0
	return -(450.0 - x) * 0.2


static func route_progress(p: Vector3) -> float:
	if p.x < 822.0:
		return clampf((p.x + 60.0) / 882.0, 0.0, 1.0) * 0.88
	return clampf(0.88 + (p.y / 54.0) * 0.12, 0.88, 1.0)


func _ready() -> void:
	set_process(true)


func _process(_delta: float) -> void:
	if env == null:
		return
	if _focus == null or not is_instance_valid(_focus):
		var ps := get_tree().get_nodes_in_group("players")
		if ps.is_empty():
			return
		_focus = ps[0]
	var p := _focus.global_position
	var target := 0.0
	if p.x > 270.0 and p.x < 435.0 and p.y < -2.0:
		target = clampf((-p.y - 2.0) / 5.0, 0.0, 1.0)
	_tunnel_k = move_toward(_tunnel_k, target, _delta * 1.5)
	if sun != null:
		sun.light_energy = lerpf(_base_sun, 0.0, _tunnel_k)
	env.ambient_light_energy = lerpf(_base_amb, 0.2, _tunnel_k)
	env.fog_light_color = _fog_col.lerp(Color(0.03, 0.035, 0.05), _tunnel_k)
	env.fog_density = lerpf(_base_fog, 0.018, _tunnel_k)


# -------------------------------------------------------------------- build --
func build() -> void:
	water_zones = []
	docks = []
	boost_rings = []
	Mats.clear()
	_P = Loadout.get_env()
	_environment()
	SegCity.build(self)
	SegMetro.build(self)
	SegSuburb.build(self)
	SegCanyon.build(self)
	SegMountain.build(self)
	SegHome.build(self)
	SegRoadFx.build(self)
	Backdrop.build(self)


func _environment() -> void:
	var sky := Sky.new()
	sky.sky_material = Mats.sky_material(_P["sky_top"], _P["sky_mid"], _P["sky_hor"], _P["sky_gnd"], _P["cover"])
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = _P["amb_energy"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = _P["exposure"]
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	_fog_col = _P["fog_col"]
	env.fog_light_color = _fog_col
	env.fog_density = _P["fog_density"]
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.5
	env.fog_sun_scatter = 0.25
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		env.ssao_enabled = true
		env.ssao_radius = 2.2
		env.ssao_intensity = 2.0
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 2.0
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0035
		env.volumetric_fog_albedo = Color(1.0, 0.92, 0.82)
		env.volumetric_fog_length = 140.0
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_ambient_inject = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = _P["sun_rot"]
	sun.light_color = _P["sun_col"]
	sun.light_energy = _P["sun_energy"]
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.5
	sun.light_volumetric_fog_energy = 1.0
	add_child(sun)
	_base_sun = _P["sun_energy"]
	_base_amb = _P["amb_energy"]
	_base_fog = _P["fog_density"]


## The eco house rises out of the plateau (called when the player presses BUILD).
func build_house() -> void:
	if house_root == null:
		return
	house_root.visible = true
	if scaffold_root != null:
		var tw0 := create_tween()
		tw0.tween_interval(2.5)
		tw0.tween_callback(scaffold_root.queue_free)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(house_root, "position:y", 0.0, 5.0)
	var dust := CPUParticles3D.new()
	dust.position = Vector3(956.0, 55.2, -57.0)
	dust.amount = 160
	dust.lifetime = 3.0
	dust.one_shot = true
	dust.explosiveness = 0.15
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(9.0, 0.3, 6.5)
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 1.5
	dust.initial_velocity_max = 5.0
	dust.gravity = Vector3(0, -0.3, 0)
	var dm := SphereMesh.new()
	dm.radius = 0.8
	dm.height = 1.6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.68, 0.58, 0.4)
	dm.material = mat
	dust.mesh = dm
	add_child(dust)
	dust.emitting = true
	Sfx.play("boom", 0.6)
	get_tree().call_group("main", "shake_cam", 0.35)
	get_tree().create_timer(5.0).timeout.connect(func(): Sfx.play("deliver"))


# ------------------------------------------------------------------ helpers --
## Solid, visible box. `pos` is the CENTRE. Returns a StaticBody3D (or MeshInstance3D when not collidable).
func solid(pos: Vector3, size: Vector3, mat: Material, collide: bool = true) -> Node3D:
	if not collide:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = Box.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mi2 := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = size
	mi2.mesh = bm2
	mi2.material_override = mat
	body.add_child(mi2)
	add_child(body)
	return body


## Right-triangle wedge ramp. `pos` = centre of its bounding box. Rises toward +X unless flip.
func wedge(pos: Vector3, size: Vector3, mat: Material, flip: bool = false) -> StaticBody3D:
	var pm := PrismMesh.new()
	pm.size = size
	pm.left_to_right = 1.0
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = Box.LAYER_WORLD
	body.collision_mask = 0
	if flip:
		body.rotation.y = PI
	var shape := CollisionShape3D.new()
	shape.shape = pm.create_convex_shape()
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


func cylinder(pos: Vector3, radius: float, height: float, mat: Material, collide: bool = true) -> Node3D:
	var body: Node3D
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = Box.LAYER_WORLD
		sb.collision_mask = 0
		var shape := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = radius
		cs.height = height
		shape.shape = cs
		sb.add_child(shape)
		body = sb
	else:
		body = Node3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


func add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func add_water(x0: float, x1: float, z0: float, z1: float, y: float, flow: Vector3, shallow: Color, deep: Color) -> void:
	water_zones.append({"x0": x0, "x1": x1, "z0": z0, "z1": z1, "y": y, "flow": flow})
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, z1 - z0)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	mi.mesh = pm
	mi.material_override = Mats.water(shallow, deep, Vector2(flow.x, flow.z) * 0.03)
	mi.position = Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func omni(pos: Vector3, color: Color, energy: float, range_m: float, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.6
	l.shadow_enabled = shadow
	add_child(l)
	return l


## Palm / broadleaf tree: trunk + layered canopy blobs.
func tree(pos: Vector3, h: float, leaf: Color, palm: bool = false) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = Box.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.35
	cs.height = h
	shape.shape = cs
	shape.position = Vector3(0, h * 0.5, 0)
	body.add_child(shape)
	add_child(body)
	var bark := Mats.wood(Color(0.32, 0.22, 0.14))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16 if palm else 0.2
	trunk.bottom_radius = 0.3
	trunk.height = h
	add_mesh(body, trunk, Vector3(0, h * 0.5, 0), bark)
	var fm := Mats.foliage(leaf)
	if palm:
		for i in 9:
			var fr := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.7, 0.05, 3.4)
			fr.mesh = bm
			fr.material_override = fm
			fr.position = Vector3(0, h, 0)
			fr.rotation_degrees = Vector3(-24.0 - randf() * 10.0, i * 40.0 + randf() * 10.0, 0)
			fr.translate_object_local(Vector3(0, 0, -1.6))
			body.add_child(fr)
	else:
		var r := h * 0.34
		for off in [Vector3(0, h * 0.95, 0), Vector3(r * 0.7, h * 0.78, r * 0.2), Vector3(-r * 0.6, h * 0.82, -r * 0.3), Vector3(0.1, h * 1.18, 0.1)]:
			var sm := SphereMesh.new()
			sm.radius = r * randf_range(0.8, 1.05)
			sm.height = sm.radius * 1.7
			sm.radial_segments = 16
			sm.rings = 8
			add_mesh(body, sm, off, fm)


func pine(pos: Vector3, h: float, leaf: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = Box.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.4
	cs.height = h
	shape.shape = cs
	shape.position = Vector3(0, h * 0.5, 0)
	body.add_child(shape)
	add_child(body)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.28
	trunk.height = h * 0.4
	add_mesh(body, trunk, Vector3(0, h * 0.2, 0), Mats.wood(Color(0.3, 0.2, 0.12)))
	var fm := Mats.foliage(leaf)
	for i in 4:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = h * (0.3 - i * 0.05)
		cone.height = h * 0.4
		cone.radial_segments = 10
		add_mesh(body, cone, Vector3(0, h * (0.35 + i * 0.2), 0), fm)


func lamp_post(pos: Vector3, h: float, glow: Color, dir: float = 1.0, with_light: bool = false) -> void:
	var metal := Mats.metal(Color(0.12, 0.13, 0.15), 0.4)
	var pole := cylinder(pos + Vector3(0, h * 0.5, 0), 0.07, h, metal, false)
	var arm := MeshInstance3D.new()
	arm.mesh = box_mesh(Vector3(0.1, 0.08, 1.8))
	arm.material_override = metal
	arm.position = Vector3(0, h * 0.5 - 0.05, 0.9 * dir)
	pole.add_child(arm)
	var head := MeshInstance3D.new()
	head.mesh = box_mesh(Vector3(0.3, 0.1, 0.7))
	head.material_override = Mats.emissive(glow, 4.0)
	head.position = Vector3(0, h * 0.5 - 0.12, 1.6 * dir)
	pole.add_child(head)
	if with_light:
		omni(pos + Vector3(0, h - 0.5, 1.6 * dir), glow, 2.0, 18.0)


func label3d(parent: Node3D, text: String, pos: Vector3, size: int = 48, color: Color = Color.WHITE, px: float = 0.01) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.outline_size = 10
	l.modulate = color
	l.position = pos
	parent.add_child(l)
	return l
