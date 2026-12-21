class_name Mats
extends RefCounted
## Premium material library: procedural PBR shaders (no external textures).
## Facades with lit windows, layered rock, grass, flowing water, a painted sky,
## waterfalls and snow-capped mountains.

const FACADE := """
shader_type spatial;
uniform vec4 wall : source_color = vec4(0.5, 0.5, 0.52, 1.0);
uniform vec4 glass_col : source_color = vec4(0.04, 0.08, 0.13, 1.0);
uniform vec4 lit_col : source_color = vec4(1.0, 0.76, 0.42, 1.0);
uniform float floor_h = 3.8;
uniform float win_w = 2.6;
uniform float lit_amount = 0.4;
uniform float glow = 1.8;
uniform float seed = 0.0;
varying vec3 wp;
varying vec3 wn;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float side = step(abs(wn.y), 0.5);
	float u = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	vec2 cell = vec2(u / win_w, wp.y / floor_h);
	vec2 f = fract(cell);
	vec2 id = floor(cell);
	float win = step(0.10, f.x) * step(f.x, 0.90) * step(0.16, f.y) * step(f.y, 0.84) * side;
	float lit = step(1.0 - lit_amount, h21(id));
	float tint = h21(id + 7.3);
	vec3 lc = mix(lit_col.rgb, vec3(0.62, 0.82, 1.0), step(0.72, tint));
	float band = smoothstep(0.0, 0.08, f.y) * 0.0 + 0.9 + 0.1 * h21(floor(vec2(u, wp.y) * 0.25));
	vec3 base = mix(wall.rgb * band, glass_col.rgb, win);
	ALBEDO = base;
	METALLIC = win * 0.85;
	ROUGHNESS = mix(0.82, 0.08, win);
	SPECULAR = 0.55;
	EMISSION = win * lit * lc * glow;
}
"""

const ROCK := """
shader_type spatial;
uniform vec4 col_a : source_color = vec4(0.62, 0.28, 0.17, 1.0);
uniform vec4 col_b : source_color = vec4(0.82, 0.46, 0.26, 1.0);
uniform vec4 moss_col : source_color = vec4(0.18, 0.34, 0.12, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float scale = 0.05;
uniform float strata = 1.3;
uniform float strata_amp = 0.9;
uniform float moss = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float tri(vec3 p, vec3 bw, float s) {
	return texture(noise, p.zy * s).r * bw.x + texture(noise, p.xz * s).r * bw.y + texture(noise, p.xy * s).r * bw.z;
}
void fragment() {
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z + 0.0001);
	float n = tri(wp, bw, scale);
	float n2 = tri(wp, bw, scale * 4.7);
	float s = sin(wp.y * strata + n * 5.0) * 0.5 + 0.5;
	vec3 c = mix(col_a.rgb, col_b.rgb, clamp(s * strata_amp + n * 0.45, 0.0, 1.0));
	c *= 0.78 + 0.5 * n2;
	float m = moss * smoothstep(0.55, 0.9, wn.y) * smoothstep(0.35, 0.65, n);
	c = mix(c, moss_col.rgb * (0.7 + 0.6 * n2), m);
	ALBEDO = c;
	ROUGHNESS = 0.93;
	SPECULAR = 0.15;
}
"""

const GRASS := """
shader_type spatial;
uniform vec4 base : source_color = vec4(0.22, 0.36, 0.12, 1.0);
uniform vec4 alt : source_color = vec4(0.38, 0.5, 0.18, 1.0);
uniform vec4 dry : source_color = vec4(0.55, 0.48, 0.25, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float big = texture(noise, wp.xz * 0.012).r;
	float mid = texture(noise, wp.xz * 0.07).r;
	float fine = texture(noise, wp.xz * 0.9).r;
	vec3 c = mix(base.rgb, alt.rgb, mid);
	c = mix(c, dry.rgb, smoothstep(0.55, 0.85, big) * 0.6);
	c *= 0.82 + 0.36 * fine;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""

const WATER := """
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
uniform vec4 shallow : source_color = vec4(0.12, 0.78, 0.74, 1.0);
uniform vec4 deep : source_color = vec4(0.02, 0.28, 0.36, 1.0);
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec2 flow = vec2(0.04, 0.0);
uniform float tile = 0.09;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz * tile;
	vec3 n1 = texture(nrm, uv + TIME * flow).rgb;
	vec3 n2 = texture(nrm, uv * 1.9 - TIME * flow * 1.4 + vec2(0.37, 0.11)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 1.1;
	float d = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	v.xyz /= v.w;
	float thick = max(-v.z + VERTEX.z, 0.0);
	float k = smoothstep(0.0, 3.6, thick);
	vec3 col = mix(shallow.rgb, deep.rgb, k);
	float fn = texture(noise, wp.xz * 0.35 + TIME * flow * 2.0).r;
	float foam = smoothstep(0.55, 0.0, thick) * smoothstep(0.25, 0.7, fn);
	float crest = smoothstep(0.78, 0.95, texture(noise, wp.xz * 0.22 - TIME * flow * 3.0).r) * 0.35;
	col = mix(col, vec3(0.95, 1.0, 1.0), clamp(foam + crest * 0.0, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = mix(0.62, 0.96, k) + foam * 0.3;
	ALPHA = clamp(ALPHA, 0.0, 1.0);
	ROUGHNESS = mix(0.04, 0.5, foam);
	SPECULAR = 0.85;
	METALLIC = 0.0;
	EMISSION = shallow.rgb * 0.06 * (1.0 - k);
}
"""

const WATERFALL := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float speed = 0.9;
uniform vec4 tint : source_color = vec4(0.82, 0.95, 1.0, 1.0);
void fragment() {
	vec2 uv = UV;
	float s1 = texture(noise, vec2(uv.x * 3.0, uv.y * 0.35 + TIME * speed)).r;
	float s2 = texture(noise, vec2(uv.x * 7.0 + 0.4, uv.y * 0.6 + TIME * speed * 1.4)).r;
	float a = clamp(s1 * 0.8 + s2 * 0.6, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
	float foot = smoothstep(0.0, 0.1, 1.0 - uv.y) * 0.5 + 0.5;
	ALBEDO = tint.rgb * (0.85 + 0.3 * s2);
	ALPHA = clamp(a * edge * 0.85 * foot + 0.12 * edge, 0.0, 0.9);
}
"""

const SKY := """
shader_type sky;
uniform vec3 top : source_color = vec3(0.16, 0.38, 0.78);
uniform vec3 mid : source_color = vec3(0.45, 0.66, 0.92);
uniform vec3 horizon : source_color = vec3(1.0, 0.78, 0.55);
uniform vec3 ground_col : source_color = vec3(0.32, 0.26, 0.22);
uniform float cover = 0.52;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon, mid, smoothstep(0.0, 0.22, h));
		col = mix(col, top, smoothstep(0.18, 0.85, h));
	} else {
		col = mix(horizon, ground_col, smoothstep(0.0, 0.25, -h));
	}
	if (LIGHT0_ENABLED) {
		float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (pow(sd, 380.0) * 6.0 + pow(sd, 14.0) * 0.45 + pow(sd, 3.0) * 0.12);
	}
	if (h > 0.015) {
		vec2 uv = d.xz / (h + 0.18) * 0.55;
		float n = texture(noise, uv * 0.6).r * 0.55 + texture(noise, uv * 1.7 + 0.31).r * 0.3 + texture(noise, uv * 4.1 + 0.7).r * 0.15;
		float c = smoothstep(1.0 - cover, 1.0 - cover + 0.22, n);
		c *= smoothstep(0.015, 0.2, h);
		vec3 cc = mix(vec3(0.92, 0.9, 0.95), horizon * 1.25, 0.55 * (1.0 - smoothstep(0.0, 0.5, h)));
		if (LIGHT0_ENABLED) {
			cc += LIGHT0_COLOR * pow(max(dot(d, LIGHT0_DIRECTION), 0.0), 6.0) * 0.5;
		}
		cc = mix(cc * 0.62, cc, smoothstep(0.35, 0.8, n));
		col = mix(col, cc, c * 0.92);
	}
	COLOR = col;
}
"""

const ROAD := """
shader_type spatial;
uniform vec4 asphalt : source_color = vec4(0.12, 0.125, 0.135, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float swap_axes = 0.0;
uniform float center = 0.0;
uniform float half_w = 10.0;
uniform float lane_off = 5.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float ln(float c, float pos, float w) { return step(abs(c - pos), w); }
void fragment() {
	float across = mix(wp.z, wp.x, swap_axes) - center;
	float along = mix(wp.x, wp.z, swap_axes);
	float n = texture(noise, wp.xz * 0.08).r;
	float n2 = texture(noise, wp.xz * 0.9).r;
	vec3 c = asphalt.rgb * (0.8 + 0.5 * n) * (0.9 + 0.2 * n2);
	float yel = max(ln(across, -0.2, 0.07), ln(across, 0.2, 0.07));
	float dash = step(0.5, fract(along / 7.0));
	float wht = max(ln(across, -lane_off, 0.07), ln(across, lane_off, 0.07)) * dash;
	float edge = max(ln(across, -(half_w - 0.4), 0.1), ln(across, half_w - 0.4, 0.1));
	float mark = max(max(yel, wht), edge) * (0.7 + 0.3 * n2);
	vec3 mcol = mix(vec3(0.9, 0.9, 0.86), vec3(0.95, 0.72, 0.12), yel);
	c = mix(c, mcol, mark);
	ALBEDO = c;
	ROUGHNESS = mix(0.42, 0.78, n);
	SPECULAR = 0.65;
}
"""

const MOUNTAIN := """
shader_type spatial;
uniform vec4 rock_a : source_color = vec4(0.36, 0.34, 0.36, 1.0);
uniform vec4 rock_b : source_color = vec4(0.55, 0.47, 0.42, 1.0);
uniform vec4 forest : source_color = vec4(0.1, 0.24, 0.12, 1.0);
uniform vec4 snow : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform float snow_line = 120.0;
uniform float tree_line = 55.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n = texture(noise, wp.xz * 0.004).r;
	float n2 = texture(noise, wp.xz * 0.03).r;
	vec3 c = mix(rock_a.rgb, rock_b.rgb, n);
	c *= 0.8 + 0.4 * n2;
	float fl = smoothstep(tree_line + 25.0 * n, tree_line - 15.0, wp.y) * smoothstep(0.55, 0.85, wn.y);
	c = mix(c, forest.rgb * (0.8 + 0.5 * n2), fl);
	float sn = smoothstep(snow_line + 18.0 * (n - 0.5), snow_line + 38.0, wp.y) * smoothstep(0.35, 0.7, wn.y + n * 0.25);
	c = mix(c, snow.rgb, sn);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.55, sn);
	SPECULAR = 0.2;
}
"""

static var _cache := {}
static var _noise: NoiseTexture2D
static var _noise_n: NoiseTexture2D
static var _shaders := {}


static func clear() -> void:
	_cache.clear()
	_noise = null
	_noise_n = null
	_shaders.clear()


static func noise() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 5
		_noise = NoiseTexture2D.new()
		_noise.noise = n
		_noise.width = 512
		_noise.height = 512
		_noise.seamless = true
		_noise.normalize = true
	return _noise


static func noise_normal(freq: float = 0.02, bump: float = 5.0) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = 512
	t.height = 512
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = bump
	return t


static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]


static func facade(wall: Color, lit_amount: float = 0.4, seed_v: float = 0.0, glow: float = 1.8, floor_h: float = 3.8) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("facade", FACADE)
	m.set_shader_parameter("wall", wall)
	m.set_shader_parameter("lit_amount", lit_amount)
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("floor_h", floor_h)
	return m


static func rock(a: Color, b: Color, scale: float = 0.05, strata: float = 1.3, moss: float = 0.0) -> ShaderMaterial:
	var key := "rock_%s_%s_%s_%s_%s" % [a.to_html(), b.to_html(), scale, strata, moss]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = _shader("rock", ROCK)
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("noise", noise())
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("strata", strata)
	m.set_shader_parameter("moss", moss)
	_cache[key] = m
	return m


static func grass(base: Color, alt: Color, dry: Color = Color(0.55, 0.48, 0.25)) -> ShaderMaterial:
	var key := "grass_%s_%s" % [base.to_html(), alt.to_html()]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = _shader("grass", GRASS)
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("alt", alt)
	m.set_shader_parameter("dry", dry)
	m.set_shader_parameter("noise", noise())
	_cache[key] = m
	return m


static func water(shallow: Color, deep: Color, flow: Vector2 = Vector2(0.04, 0.0)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("water", WATER)
	m.set_shader_parameter("shallow", shallow)
	m.set_shader_parameter("deep", deep)
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("nrm", noise_normal(0.03, 7.0))
	m.set_shader_parameter("noise", noise())
	return m


static func road(swap_axes: bool = false, center: float = 0.0, half_w: float = 10.0, lane_off: float = 5.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("road", ROAD)
	m.set_shader_parameter("noise", noise())
	m.set_shader_parameter("swap_axes", 1.0 if swap_axes else 0.0)
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("half_w", half_w)
	m.set_shader_parameter("lane_off", lane_off)
	return m


static func waterfall() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("waterfall", WATERFALL)
	m.set_shader_parameter("noise", noise())
	return m


static func mountain(snow_line: float = 120.0, tree_line: float = 55.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("mountain", MOUNTAIN)
	m.set_shader_parameter("noise", noise())
	m.set_shader_parameter("snow_line", snow_line)
	m.set_shader_parameter("tree_line", tree_line)
	return m


static func sky_material(top: Color, mid: Color, horizon: Color, ground: Color, cover: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("sky", SKY)
	m.set_shader_parameter("top", Vector3(top.r, top.g, top.b))
	m.set_shader_parameter("mid", Vector3(mid.r, mid.g, mid.b))
	m.set_shader_parameter("horizon", Vector3(horizon.r, horizon.g, horizon.b))
	m.set_shader_parameter("ground_col", Vector3(ground.r, ground.g, ground.b))
	m.set_shader_parameter("cover", cover)
	m.set_shader_parameter("noise", noise())
	return m


# ------------------------------------------------------------ standard (PBR) --
static func paint(c: Color, metallic: float = 0.7, rough: float = 0.26) -> StandardMaterial3D:
	var key := "paint_%s_%s_%s" % [c.to_html(), metallic, rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.clearcoat_roughness = 0.08
	_cache[key] = m
	return m


static func matte(c: Color, rough: float = 0.85) -> StandardMaterial3D:
	var key := "matte_%s_%s" % [c.to_html(), rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_cache[key] = m
	return m


static func metal(c: Color, rough: float = 0.35) -> StandardMaterial3D:
	var key := "metal_%s_%s" % [c.to_html(), rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.9
	m.roughness = rough
	_cache[key] = m
	return m


static func glass(tint: Color = Color(0.1, 0.16, 0.22), alpha: float = 0.55) -> StandardMaterial3D:
	var key := "glass_%s_%s" % [tint.to_html(), alpha]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	m.roughness = 0.04
	m.metallic_specular = 1.0
	_cache[key] = m
	return m


static func emissive(c: Color, energy: float = 3.0) -> StandardMaterial3D:
	var key := "emis_%s_%s" % [c.to_html(), energy]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	_cache[key] = m
	return m


static func asphalt(tint: Color = Color(0.11, 0.115, 0.125)) -> StandardMaterial3D:
	var key := "asphalt_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint * 1.6
	m.albedo_texture = noise()
	m.normal_enabled = true
	m.normal_texture = noise_normal(0.35, 4.0)
	m.normal_scale = 0.6
	m.roughness = 0.5
	m.metallic_specular = 0.7
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.18, 0.18, 0.18)
	_cache[key] = m
	return m


static func concrete(c: Color = Color(0.55, 0.55, 0.56)) -> StandardMaterial3D:
	var key := "concrete_%s" % c.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 1.5
	m.albedo_texture = noise()
	m.roughness = 0.88
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.12, 0.12, 0.12)
	_cache[key] = m
	return m


static func wood(c: Color = Color(0.5, 0.33, 0.18)) -> StandardMaterial3D:
	var key := "wood_%s" % c.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 1.4
	m.albedo_texture = noise()
	m.roughness = 0.7
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 1.6, 0.35)
	_cache[key] = m
	return m


static func foliage(c: Color) -> StandardMaterial3D:
	var key := "fol_%s" % c.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = noise()
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	_cache[key] = m
	return m
