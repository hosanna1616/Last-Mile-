class_name Loadout
extends RefCounted
## What the player picked on the title screen. Static, so it survives the scene
## reload that happens on every death / restart.

const TITLE := "LAST MILE"
const TAGLINE := "Carry it together. Survive the route."

static var env := 0            # time-of-day preset
static var weather := 0
static var outfit := 0
static var partner := 1        # 0 = robot, 1 = Zuri (sibling), 2 = Kofi (sibling)
static var style := 0
static var start_chapter := 0
static var checkpoints := false   # false = every death restarts the whole route
static var autostart := false     # set on death so the reload jumps straight back in
static var attempts := 1
static var package := 0           # see Parcels (0 = two-carrier Eco-House kit)

const WEATHER_NAMES := ["Clear", "Rain", "Fog", "Thunderstorm"]
const PARTNER_NAMES := ["Robot Intern", "Zuri (your sister)", "Kofi (your brother)"]
const STYLE_NAMES := ["Cinematic", "Toon"]
const ENV_NAMES := ["Golden Hour", "Clear Noon", "Blue Dusk"]


static func envs() -> Array:
	return [
		{
			"name": "Golden Hour",
			"sky_top": Color(0.13, 0.3, 0.68), "sky_mid": Color(0.42, 0.6, 0.86), "sky_hor": Color(1.0, 0.72, 0.46),
			"sky_gnd": Color(0.3, 0.24, 0.2), "cover": 0.5,
			"sun_col": Color(1.0, 0.76, 0.5), "sun_energy": 2.6, "sun_rot": Vector3(-23.0, -150.0, 0.0),
			"amb_energy": 0.85, "exposure": 1.0,
			"fog_col": Color(0.95, 0.7, 0.52), "fog_density": 0.0009,
			"lit": 0.5, "glow": 2.0,
		},
		{
			"name": "Clear Noon",
			"sky_top": Color(0.1, 0.34, 0.82), "sky_mid": Color(0.4, 0.68, 0.96), "sky_hor": Color(0.82, 0.92, 1.0),
			"sky_gnd": Color(0.34, 0.34, 0.32), "cover": 0.42,
			"sun_col": Color(1.0, 0.95, 0.86), "sun_energy": 2.9, "sun_rot": Vector3(-52.0, -150.0, 0.0),
			"amb_energy": 1.0, "exposure": 0.95,
			"fog_col": Color(0.7, 0.82, 0.95), "fog_density": 0.0007,
			"lit": 0.12, "glow": 1.0,
		},
		{
			"name": "Blue Dusk",
			"sky_top": Color(0.04, 0.07, 0.22), "sky_mid": Color(0.17, 0.2, 0.46), "sky_hor": Color(0.95, 0.46, 0.38),
			"sky_gnd": Color(0.1, 0.09, 0.14), "cover": 0.45,
			"sun_col": Color(1.0, 0.5, 0.35), "sun_energy": 1.3, "sun_rot": Vector3(-9.0, -150.0, 0.0),
			"amb_energy": 0.6, "exposure": 1.1,
			"fog_col": Color(0.55, 0.38, 0.5), "fog_density": 0.0014,
			"lit": 0.85, "glow": 2.8,
		},
	]


static func outfits() -> Array:
	var teal := Color(0.1, 0.78, 0.82)
	return [
		{"name": "Tech Courier", "female": false, "jacket": Color(0.1, 0.1, 0.13), "trim": teal,
			"shirt": Color(0.14, 0.12, 0.12), "pants": Color(0.13, 0.12, 0.12), "boots": Color(0.08, 0.08, 0.09),
			"skin": Color(0.55, 0.36, 0.24), "hair": Color(0.05, 0.04, 0.04), "hair_style": "curly",
			"backpack": true, "crop": false, "gloves": false},
		{"name": "Urban Runner", "female": true, "jacket": Color(0.09, 0.09, 0.11), "trim": teal,
			"shirt": Color(0.07, 0.07, 0.08), "pants": Color(0.11, 0.11, 0.12), "boots": Color(0.07, 0.07, 0.08),
			"skin": Color(0.66, 0.44, 0.3), "hair": Color(0.07, 0.04, 0.03), "hair_style": "bun",
			"backpack": true, "crop": true, "gloves": true},
		{"name": "Trail Explorer", "female": false, "jacket": Color(0.32, 0.36, 0.2), "trim": Color(0.95, 0.55, 0.15),
			"shirt": Color(0.6, 0.52, 0.36), "pants": Color(0.5, 0.44, 0.3), "boots": Color(0.32, 0.2, 0.12),
			"skin": Color(0.78, 0.55, 0.4), "hair": Color(0.2, 0.12, 0.06), "hair_style": "ponytail",
			"backpack": true, "crop": false, "gloves": false},
		{"name": "Orange Rescue", "female": false, "jacket": Color(0.95, 0.5, 0.12), "trim": Color(0.95, 0.95, 0.9),
			"shirt": Color(0.12, 0.14, 0.2), "pants": Color(0.12, 0.18, 0.34), "boots": Color(0.1, 0.1, 0.12),
			"skin": Color(0.85, 0.62, 0.45), "hair": Color(0.8, 0.62, 0.2), "hair_style": "curly",
			"backpack": true, "crop": false, "gloves": true},
	]


static func get_env() -> Dictionary:
	return envs()[clampi(env, 0, 2)]


static func get_outfit(i: int) -> Dictionary:
	var all := outfits()
	return all[clampi(i, 0, all.size() - 1)]


## The human siblings wear their own outfit (index into outfits()).
static func partner_outfit() -> int:
	return 1 if partner == 1 else (3 if partner == 2 else 0)
