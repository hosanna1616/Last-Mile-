class_name CityMemory
extends RefCounted
## What the city remembers about the crew between shifts and between play
## sessions (saved to user://city_memory.cfg - a tiny local file, no server).

const PATH := "user://city_memory.cfg"

static var _crashes: Dictionary = {}     # npc name -> crashes witnessed near them
static var explosions := 0
static var deliveries := 0
static var shifts := 0
static var _loaded := false


static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	explosions = int(cfg.get_value("city", "explosions", 0))
	deliveries = int(cfg.get_value("city", "deliveries", 0))
	shifts = int(cfg.get_value("city", "shifts", 0))
	if cfg.has_section("crashes"):
		for key in cfg.get_section_keys("crashes"):
			_crashes[key] = int(cfg.get_value("crashes", key, 0))


static func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("city", "explosions", explosions)
	cfg.set_value("city", "deliveries", deliveries)
	cfg.set_value("city", "shifts", shifts)
	for key in _crashes:
		cfg.set_value("crashes", key, _crashes[key])
	cfg.save(PATH)


static func add_crash(npc: String) -> void:
	_crashes[npc] = get_crashes(npc) + 1


static func get_crashes(npc: String) -> int:
	return int(_crashes.get(npc, 0))
