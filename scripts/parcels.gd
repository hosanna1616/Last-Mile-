class_name Parcels
extends RefCounted
## Package catalogue. Not everything needs two carriers:
##   0 Eco-House kit   - long and heavy, TWO carriers (the default mission)
##   1 Tool chest      - one carrier, but very slow and heavy-footed
##   2 Glass panels    - one carrier, light but SMASHES on any hard knock
##   3 Courier parcel  - one carrier, light, can be thrown (bonus parcel)
##   4 Medical cooler  - one carrier, light, must not get wet (bonus parcel)

const NAMES := ["Eco-House kit  (2 carriers)", "Tool chest  (solo, heavy)", "Glass panels  (solo, fragile)"]


static func make(kind: int, pos: Vector3) -> Box:
	var b: Box
	match kind:
		1:
			b = ToolChest.new()
		2:
			b = GlassPanels.new()
		3:
			b = CourierParcel.new()
		4:
			b = MedCooler.new()
		_:
			b = ExpeditionCrate.new()
			b.box_color = Color(0.2, 0.42, 0.34)
	b.position = pos
	return b


class ToolChest extends Box:
	func _configure() -> void:
		box_name = "Tool chest"
		box_size = Vector3(0.95, 0.55, 0.55)
		box_color = Color(0.75, 0.2, 0.12)
		hint_text = "TOOL CHEST  (HEAVY)"
		mass = 6.0
		solo_speed_mult = 0.62
		team_speed_mult = 0.62
		throwable = false
		damage_threshold = 14.0
		base_tip = 3000
		hint_height = 0.8

	func _decorate() -> void:
		Toon.add(self, Toon.box_mesh(Vector3(0.5, 0.08, 0.12)), Vector3(0, box_size.y * 0.5 + 0.05, 0), Color(0.1, 0.1, 0.1))
		Toon.add(self, Toon.box_mesh(Vector3(box_size.x * 1.02, 0.06, box_size.z * 1.02)), Vector3(0, 0.05, 0), Color(0.9, 0.8, 0.2))


class GlassPanels extends Box:
	func _configure() -> void:
		box_name = "Glass panels"
		box_size = Vector3(1.0, 1.0, 0.28)
		box_color = Color(0.55, 0.8, 0.9)
		hint_text = "GLASS PANELS  (FRAGILE!)"
		mass = 2.0
		solo_speed_mult = 0.75
		team_speed_mult = 0.75
		throwable = false
		damage_threshold = 3.0
		base_tip = 4000
		hint_height = 1.0

	func _decorate() -> void:
		Toon.add(self, Toon.box_mesh(Vector3(box_size.x * 1.04, box_size.y * 1.04, 0.05)), Vector3(0, 0, 0.0), Color(0.15, 0.15, 0.18))


class CourierParcel extends Box:
	func _configure() -> void:
		box_name = "Courier parcel"
		box_size = Vector3(0.6, 0.5, 0.5)
		box_color = Color(0.82, 0.62, 0.35)
		hint_text = "PARCEL +bonus"
		mass = 1.0
		solo_speed_mult = 0.95
		team_speed_mult = 0.95
		base_tip = 800


class MedCooler extends Box:
	func _configure() -> void:
		box_name = "Medical cooler"
		box_size = Vector3(0.7, 0.5, 0.45)
		box_color = Color(0.9, 0.9, 0.95)
		hint_text = "MEDICAL COOLER +bonus"
		mass = 1.5
		solo_speed_mult = 0.9
		team_speed_mult = 0.9
		water_damage = 9.0
		base_tip = 1200

	func _decorate() -> void:
		Toon.add(self, Toon.box_mesh(Vector3(0.22, 0.06, 0.46)), Vector3(0, box_size.y * 0.5 + 0.02, 0), Color(0.85, 0.1, 0.1))
		Toon.add(self, Toon.box_mesh(Vector3(0.06, 0.22, 0.46)), Vector3(0, box_size.y * 0.5 + 0.02, 0), Color(0.85, 0.1, 0.1))
