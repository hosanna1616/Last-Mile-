class_name Backdrop
extends RefCounted
## Far scenery: snow-capped mountain ranges, distant ground and the futuristic
## skyline on the far hill (visual only, no collision).


static func build(w: WorldBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1999
	var mat := Mats.mountain(135.0, 60.0)
	# range north and south of the route
	var x := -260.0
	while x < 1300.0:
		for s in [1.0, -1.0]:
			var r := rng.randf_range(190.0, 300.0)
			var z: float = s * rng.randf_range(300.0, 470.0)
			if s < 0.0 and x > 780.0 and x < 1150.0:
				z = -rng.randf_range(210.0, 260.0)       # the big peak behind the summit
			var h := rng.randf_range(130.0, 250.0)
			var mi := MeshInstance3D.new()
			mi.mesh = Loft.mountain(r, h, rng.randi(), 0.65, 56)
			mi.material_override = mat
			mi.position = Vector3(x + rng.randf_range(-40.0, 40.0), -4.0, z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(mi)
		x += 210.0
	# far ground sheets (avoid the canyon)
	var grass := Mats.grass(Color(0.18, 0.3, 0.12), Color(0.3, 0.4, 0.16))
	for rect in [Rect2(-1000, -1000, 1560, 2000), Rect2(830, -1000, 1000, 2000)]:
		var pm := PlaneMesh.new()
		pm.size = rect.size
		var mi2 := MeshInstance3D.new()
		mi2.mesh = pm
		mi2.material_override = grass
		mi2.position = Vector3(rect.position.x + rect.size.x * 0.5, -0.4, rect.position.y + rect.size.y * 0.5)
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(mi2)
	# far hill with a glass skyline (seen behind the eco house)
	var hill := MeshInstance3D.new()
	hill.mesh = Loft.mountain(260.0, 70.0, 77, 0.2, 40)
	hill.material_override = Mats.rock(Color(0.18, 0.3, 0.14), Color(0.3, 0.42, 0.2), 0.02, 0.2, 0.0)
	hill.position = Vector3(1330.0, -4.0, -40.0)
	hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(hill)
	var P := Loadout.get_env()
	for i in 14:
		var th := rng.randf_range(40.0, 150.0)
		var tw := rng.randf_range(8.0, 16.0)
		var tx := 1280.0 + rng.randf_range(-70.0, 70.0)
		var tz := -40.0 + rng.randf_range(-90.0, 90.0)
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(tw, th + 70.0, tw)
		tower.mesh = bm
		tower.material_override = Mats.facade(Color(0.55, 0.62, 0.7), P["lit"] + 0.2, float(i) * 2.3, P["glow"] + 0.6, 4.0)
		tower.position = Vector3(tx, -10.0 + (th + 70.0) * 0.5, tz)
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(tower)
