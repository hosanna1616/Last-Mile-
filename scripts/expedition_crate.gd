class_name ExpeditionCrate
extends Box
## The Eco-House kit: a long, heavy crate with a handle at each end. It takes TWO
## carriers - one at each end - so the siblings really do carry it together.


static func make(pos: Vector3) -> ExpeditionCrate:
	var c := ExpeditionCrate.new()
	c.position = pos
	c.box_color = Color(0.2, 0.42, 0.34)
	return c


func _configure() -> void:
	box_name = "Eco-House Kit"
	box_size = Vector3(1.7, 0.8, 0.95)
	hint_text = "ECO-HOUSE KIT  (2 CARRIERS)"
	hint_height = 1.1
	required_holders = 2
	max_holders = 2
	solo_speed_mult = 0.4
	team_speed_mult = 0.9
	solo_limit = 20.0
	max_spread = 4.4
	throwable = false
	mass = 5.0
	base_tip = 5000
	damage_threshold = 12.0
	float_factor = 1.25
	water_damage = 1.6
	settle_time = 0.4
	follow_rate = 14.0


func _decorate() -> void:
	var steel := Mats.metal(Color(0.7, 0.72, 0.76), 0.35)
	var dark := Mats.matte(Color(0.06, 0.07, 0.08), 0.6)
	var accent := Mats.emissive(Color(0.15, 0.95, 0.85), 2.0)
	var orange := Mats.emissive(Color(1.0, 0.5, 0.1), 1.2)
	# corner guards
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Toon.add(self, Toon.box_mesh(Vector3(0.14, box_size.y * 1.04, 0.14)), Vector3(sx * box_size.x * 0.5, 0, sz * box_size.z * 0.5), Color(0.72, 0.74, 0.78))
	# carry handles at both ends
	for sx in [-1.0, 1.0]:
		var bar := Toon.add(self, Toon.box_mesh(Vector3(0.1, 0.1, 0.62)), Vector3(sx * (box_size.x * 0.5 + 0.17), 0.05, 0), Color(0.08, 0.08, 0.09))
		for sz in [-1.0, 1.0]:
			Toon.add(self, Toon.box_mesh(Vector3(0.2, 0.08, 0.08)), Vector3(sx * (box_size.x * 0.5 + 0.08), 0.05, sz * 0.31), Color(0.08, 0.08, 0.09))
		Toon.add(self, Toon.box_mesh(Vector3(0.05, 0.16, 0.6)), Vector3(sx * (box_size.x * 0.5 + 0.02), 0.05, 0), Color(1.0, 0.5, 0.1), 1.0)
	# status strip + label
	Toon.add(self, Toon.box_mesh(Vector3(box_size.x * 0.6, 0.04, 0.05)), Vector3(0, box_size.y * 0.5 + 0.005, box_size.z * 0.3), Color(0.15, 0.95, 0.85), 1.5)
	for sz in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "LAST MILE\nECO-HOUSE KIT"
		l.font_size = 60
		l.pixel_size = 0.0045
		l.outline_size = 8
		l.modulate = Color(0.95, 1.0, 0.98)
		l.position = Vector3(0, 0.02, sz * (box_size.z * 0.5 + 0.012))
		if sz > 0.0:
			l.rotation.y = 0.0
		else:
			l.rotation.y = PI
		add_child(l)
	var top := Label3D.new()
	top.text = "THIS WAY UP  \u2191"
	top.font_size = 44
	top.pixel_size = 0.004
	top.modulate = Color(1.0, 0.7, 0.2)
	top.rotation_degrees.x = -90
	top.position = Vector3(0, box_size.y * 0.5 + 0.012, -0.12)
	add_child(top)
