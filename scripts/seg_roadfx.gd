class_name SegRoadFx
extends RefCounted
## Damaged road: cracks, potholes, rubble and heave. Every wide gap is bridged by a
## steel plate with hazard stripes, so cars can always roll straight over it.
## All pieces are flat decals / low props with NO collision - the road stays connected.


static func build(w: WorldBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	# [x, z, width(z), kind]  kind: 0 cracks, 1 pothole cluster, 2 bridged gap, 3 heaved slab
	var spots := [
		[78.0, 5.0, 9.0, 0], [104.0, -4.0, 8.0, 1], [136.0, 0.0, 35.0, 2], [168.0, 6.0, 9.0, 3],
		[196.0, -3.0, 10.0, 0], [226.0, 4.0, 9.0, 1], [236.0, 0.0, 35.0, 2],
		[316.0, 5.0, 7.0, 0], [338.0, 5.0, 7.0, 1], [359.0, 4.5, 8.0, 0], [388.0, 5.0, 7.0, 3],
		[470.0, 0.0, 10.0, 0], [508.0, 0.0, 21.0, 2], [545.0, 0.0, 10.0, 1], [574.0, 0.0, 10.0, 3],
	]
	for s in spots:
		var pos := Vector3(s[0], 0.0, s[1])
		var y := WorldBuilder.road_y(pos.x)
		pos.y = y
		match int(s[3]):
			0:
				_cracks(w, rng, pos, s[2])
			1:
				_potholes(w, rng, pos, s[2])
			2:
				_gap(w, rng, pos, s[2])
			3:
				_heave(w, rng, pos, s[2])


static func _dark() -> Material:
	return Mats.matte(Color(0.025, 0.025, 0.03), 0.9)


static func _cracks(w: WorldBuilder, rng: RandomNumberGenerator, p: Vector3, width: float) -> void:
	var dark := _dark()
	for i in 4:
		var cur := Vector3(p.x + rng.randf_range(-3.0, 3.0), p.y + 0.052, p.z + rng.randf_range(-width * 0.5, width * 0.5))
		var ang := rng.randf_range(0.0, TAU)
		for k in 6:
			var len := rng.randf_range(0.8, 1.7)
			ang += rng.randf_range(-0.7, 0.7)
			var seg := w.solid(cur + Vector3(cos(ang), 0, sin(ang)) * len * 0.5, Vector3(len, 0.01, rng.randf_range(0.04, 0.11)), dark, false)
			seg.rotation.y = -ang
			cur += Vector3(cos(ang), 0, sin(ang)) * len
	_rubble(w, rng, p, width, 6)


static func _potholes(w: WorldBuilder, rng: RandomNumberGenerator, p: Vector3, width: float) -> void:
	var dark := _dark()
	for i in 4:
		var c := Vector3(p.x + rng.randf_range(-3.5, 3.5), p.y + 0.053, p.z + rng.randf_range(-width * 0.4, width * 0.4))
		var r := rng.randf_range(0.35, 0.8)
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 0.01
		cyl.radial_segments = 14
		w.add_mesh(w, cyl, c, dark, false)
		var rim := CylinderMesh.new()
		rim.top_radius = r * 1.35
		rim.bottom_radius = r * 1.35
		rim.height = 0.008
		rim.radial_segments = 14
		w.add_mesh(w, rim, c - Vector3(0, 0.004, 0), Mats.matte(Color(0.1, 0.1, 0.11), 0.95), false)
	_rubble(w, rng, p, width, 5)
	_cones(w, p, width)


static func _gap(w: WorldBuilder, rng: RandomNumberGenerator, p: Vector3, width: float) -> void:
	# The road has split open here, but traffic keeps rolling over the (drivable) crack.
	# Pedestrians use a FOOTBRIDGE that arches over it: ramps on the pavement climb to a
	# deck 4.2 m up, so people run across ABOVE the cars.
	var h := 4.2
	var half := width * 0.5
	var steel := Mats.metal(Color(0.36, 0.38, 0.42), 0.5)
	var dark := _dark()
	var paint := Mats.emissive(Color(1.0, 0.75, 0.0), 0.5)
	var road_half := minf(half, 12.0) if width > 25.0 else 9.0
	# the crack in the road under the bridge (flat decal; the road itself stays solid)
	w.solid(Vector3(p.x, p.y + 0.052, p.z), Vector3(3.0, 0.01, road_half * 2.0), dark, false)
	w.solid(Vector3(p.x + 0.9, p.y + 0.054, p.z), Vector3(0.5, 0.01, road_half * 2.0), dark, false)
	_rubble(w, rng, p, road_half * 2.0, 12)
	# deck across the whole street
	w.solid(Vector3(p.x, p.y + h - 0.2, p.z), Vector3(5.0, 0.4, width), steel)
	for j in int(width / 2.0):
		var zz := p.z - half + 1.0 + j * 2.0
		w.solid(Vector3(p.x - 2.45, p.y + h + 0.01, zz), Vector3(0.1, 0.02, 0.8), paint if j % 2 == 0 else dark, false)
		w.solid(Vector3(p.x + 2.45, p.y + h + 0.01, zz), Vector3(0.1, 0.02, 0.8), paint if j % 2 == 0 else dark, false)
	# hand rails on both long sides of the deck
	for sx in [-1.0, 1.0]:
		w.solid(Vector3(p.x + sx * 2.4, p.y + h + 1.0, p.z), Vector3(0.08, 0.08, width), steel, false)
		for k in int(width / 3.0) + 1:
			w.solid(Vector3(p.x + sx * 2.4, p.y + h + 0.5, p.z - half + 0.2 + k * 3.0), Vector3(0.07, 1.0, 0.07), steel, false)
	# support towers on the pavement + a cross girder above the lanes
	for sz in [-1.0, 1.0]:
		w.solid(Vector3(p.x + 1.6, p.y + h * 0.5 - 0.2, p.z + sz * (road_half + 1.5)), Vector3(0.7, h - 0.4, 0.7), Mats.concrete(Color(0.5, 0.5, 0.52)))
	# ramps: climb along the pavement (west of the deck), one on each side of the street
	var ramp_len := 12.0
	for sz in [-1.0, 1.0]:
		var rz: float = p.z + sz * (half - 1.6)
		w.wedge(Vector3(p.x - 2.5 - ramp_len * 0.5, p.y + h * 0.5 - 0.2, rz), Vector3(ramp_len, h - 0.4, 3.0), steel, false)
		for sd in [-1.0, 1.0]:
			w.solid(Vector3(p.x - 2.5 - ramp_len * 0.5, p.y + h * 0.5 + 0.6, rz + sd * 1.5), Vector3(ramp_len, 0.08, 0.08), steel, false).rotation.z = atan2(h - 0.4, ramp_len)
	var board := w.solid(Vector3(p.x - 2.5, p.y + h + 2.2, p.z), Vector3(0.1, 0.9, 6.0), Mats.emissive(Color(1.0, 0.65, 0.0), 0.8), false)
	w.label3d(board, "FOOTBRIDGE\nROAD DAMAGE BELOW", Vector3(-0.08, 0, 0), 28, Color.BLACK, 0.012).rotation.y = -PI * 0.5
	w.label3d(board, "FOOTBRIDGE\nROAD DAMAGE BELOW", Vector3(0.08, 0, 0), 28, Color.BLACK, 0.012).rotation.y = PI * 0.5


static func _heave(w: WorldBuilder, rng: RandomNumberGenerator, p: Vector3, width: float) -> void:
	# an upthrust slab angled like an earthquake lip - a driveable little ramp
	var slab := w.solid(Vector3(p.x, p.y + 0.12, p.z), Vector3(3.2, 0.1, width * 0.7), Mats.asphalt(Color(0.16, 0.16, 0.17)), false)
	slab.rotation.z = 0.06
	w.solid(Vector3(p.x + 1.55, p.y + 0.06, p.z), Vector3(0.12, 0.12, width * 0.7), _dark(), false)
	_cracks(w, rng, p + Vector3(1.0, 0, 0), width)


static func _rubble(w: WorldBuilder, rng: RandomNumberGenerator, p: Vector3, width: float, n: int) -> void:
	var mat := Mats.concrete(Color(0.34, 0.33, 0.32))
	for i in n:
		var s := rng.randf_range(0.12, 0.34)
		var r := w.solid(Vector3(p.x + rng.randf_range(-2.8, 2.8), p.y + s * 0.4, p.z + rng.randf_range(-width * 0.5, width * 0.5)), Vector3(s * 1.4, s * 0.8, s), mat, false)
		r.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4))


static func _cones(w: WorldBuilder, p: Vector3, width: float) -> void:
	var orange := Mats.paint(Color(1.0, 0.4, 0.05), 0.2, 0.5)
	for k in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.04
		cone.bottom_radius = 0.2
		cone.height = 0.6
		cone.radial_segments = 8
		w.add_mesh(w, cone, Vector3(p.x - 3.0, p.y + 0.3, p.z - width * 0.5 + 1.0 + k * 1.1), orange, true)
