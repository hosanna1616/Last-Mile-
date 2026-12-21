class_name Toon
extends RefCounted
## Premium cartoon look: cel-shaded materials with ink outlines + mesh helpers.
## Shaders are embedded as strings so there are no extra files to import.

const CODE := """
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float glow = 0.0;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// soft rim light so silhouettes pop
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = albedo.rgb * glow + vec3(rim * 0.10);
}

void light() {
	// two-tone cel shading: a hard edge between lit and shadow
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.06, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * 0.3;
}
"""

## Inverted-hull ink outline (second pass). Expands radially from the mesh centre.
const OUTLINE_CODE := """
shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 line_color : source_color = vec4(0.07, 0.05, 0.12, 1.0);
uniform float width = 0.03;

void vertex() {
	VERTEX += normalize(VERTEX) * width;
}

void fragment() {
	ALBEDO = line_color.rgb;
}
"""

## Mowed-lawn ground: diagonal light/dark bands + tiny per-cell variation.
const GROUND_CODE := """
shader_type spatial;

uniform vec4 base : source_color = vec4(0.4, 0.7, 0.3, 1.0);
uniform vec4 alt : source_color = vec4(0.46, 0.78, 0.34, 1.0);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float band = step(0.5, fract((wp.x + wp.z) * 0.06));
	float n = fract(sin(dot(floor(wp.xz * 1.6), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = mix(base.rgb, alt.rgb, band);
	ALBEDO = c * (0.93 + 0.07 * n);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.06, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * 0.3;
}
"""

static var _shader: Shader = null
static var _outline_shader: Shader = null
static var _ground_shader: Shader = null
static var _outline_mat: ShaderMaterial = null
static var _cache: Dictionary = {}
static var realistic := true          # true = cinematic PBR, false = cel-shaded toon
static var _noise_tex: NoiseTexture2D = null


static func clear_cache() -> void:
	_cache.clear()
	_noise_tex = null


## Shared cel-shaded material for a colour (never modify the result).
static func mat(color: Color, glow: float = 0.0, outline: bool = false) -> Material:
	var key := "%s_%s_%s_%s" % [color.to_html(true), glow, outline, realistic]
	if _cache.has(key):
		return _cache[key]
	if realistic:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = color
		sm.roughness = 0.72
		sm.metallic_specular = 0.45
		if glow > 0.0:
			sm.emission_enabled = true
			sm.emission = color
			sm.emission_energy_multiplier = glow
		_cache[key] = sm
		return sm
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("glow", glow)
	if outline:
		m.next_pass = _get_outline()
	_cache[key] = m
	return m


static func _get_outline() -> ShaderMaterial:
	if _outline_mat == null:
		_outline_shader = Shader.new()
		_outline_shader.code = OUTLINE_CODE
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = _outline_shader
	return _outline_mat


## Detail noise used for realistic ground / water (generated, no files).
static func noise_texture(freq: float = 0.05, normal_map: bool = false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = 512
	t.height = 512
	t.seamless = true
	t.as_normal_map = normal_map
	if normal_map:
		t.bump_strength = 6.0
	return t


## Ground: realistic = noisy PBR grass/concrete, toon = mowed stripes.
static func ground(base: Color, alt: Color) -> Material:
	if realistic:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = base.lerp(alt, 0.5) * 1.5
		if _noise_tex == null:
			_noise_tex = noise_texture(0.04)
		sm.albedo_texture = _noise_tex
		sm.uv1_triplanar = true
		sm.uv1_world_triplanar = true
		sm.uv1_scale = Vector3(0.07, 0.07, 0.07)
		sm.roughness = 0.95
		return sm
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = GROUND_CODE
	var m := ShaderMaterial.new()
	m.shader = _ground_shader
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("alt", alt)
	return m


## A new (unshared) see-through glowing material, e.g. for the drop zone.
static func glass(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


## Adds a coloured mesh as a child and returns it.
static func add(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, glow: float = 0.0, outline: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, glow, outline)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func sphere_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return m


static func capsule_mesh(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.0)
	return m


static func cylinder_mesh(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	return m


## Animated-by-script river water (call sites scroll uv1_offset).
static func water(deep: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(deep.r, deep.g, deep.b, 0.78)
	m.roughness = 0.06
	m.metallic = 0.25
	m.metallic_specular = 0.9
	m.normal_enabled = true
	m.normal_texture = noise_texture(0.03, true)
	m.normal_scale = 0.8
	m.uv1_scale = Vector3(1.2, 6.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
