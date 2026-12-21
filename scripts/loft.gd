class_name Loft
extends RefCounted
## Procedural mesh helpers: lofted hulls (car bodies, boat hulls) and noise mountains.


## sections: Array of {z, y0, y1, hb (bottom half width), ht (top half width)}.
## Sections are lofted front-to-back (z increasing). Flat shaded, double sided.
static func hull(sections: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for s in sections:
		var z: float = s["z"]
		var y0: float = s["y0"]
		var y1: float = s["y1"]
		var hb: float = s["hb"]
		var ht: float = s.get("ht", hb)
		# 0 bottom-left, 1 bottom-right, 2 top-right, 3 top-left
		rings.append([Vector3(-hb, y0, z), Vector3(hb, y0, z), Vector3(ht, y1, z), Vector3(-ht, y1, z)])
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in 4:
			var k2 := (k + 1) % 4
			_quad(st, a[k], a[k2], b[k2], b[k])
	var f: Array = rings[0]
	var l: Array = rings[rings.size() - 1]
	_quad(st, f[3], f[2], f[1], f[0])
	_quad(st, l[0], l[1], l[2], l[3])
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


## Heightmap mountain (visual only). Centered on `center`, base at center.y.
static func mountain(radius: float, height: float, seed_v: int, ridged: float = 0.6, res: int = 56) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.011
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	var n2 := FastNoiseLite.new()
	n2.seed = seed_v + 11
	n2.frequency = 0.02
	var hs := PackedFloat32Array()
	hs.resize((res + 1) * (res + 1))
	for iz in res + 1:
		for ix in res + 1:
			var u := (float(ix) / res) * 2.0 - 1.0
			var v := (float(iz) / res) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var fall := clampf(1.0 - r, 0.0, 1.0)
			fall = pow(fall, 1.35)
			var px := u * radius
			var pz := v * radius
			var rid := (n.get_noise_2d(px, pz) * 0.5 + 0.5)
			var soft := n2.get_noise_2d(px, pz) * 0.5 + 0.5
			var hgt := height * fall * lerpf(soft, rid, ridged) * 1.45
			hs[iz * (res + 1) + ix] = hgt - 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in res:
		for ix in res:
			var p00 := _pt(hs, res, ix, iz, radius)
			var p10 := _pt(hs, res, ix + 1, iz, radius)
			var p01 := _pt(hs, res, ix, iz + 1, radius)
			var p11 := _pt(hs, res, ix + 1, iz + 1, radius)
			for v in [p00, p01, p10, p10, p01, p11]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _pt(hs: PackedFloat32Array, res: int, ix: int, iz: int, radius: float) -> Vector3:
	return Vector3((float(ix) / res * 2.0 - 1.0) * radius, hs[iz * (res + 1) + ix], (float(iz) / res * 2.0 - 1.0) * radius)
