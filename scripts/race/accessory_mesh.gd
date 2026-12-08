class_name AccessoryMesh
## Hats, wigs, glasses, lashes, packs and shoes made with Meshy (smart topology, untextured;
## assets/models/swan/accessories/<id>.glb), as meshes painted in code by
## SwanModel with the color the player picks.
##
## The models face +Z (turned here to face -Z, like the swan). Each is scaled
## to a size and moved so a point of its box (`anchor`: 0 to 1 on each axis,
## (0.5, 0, 0.5) is the middle of its bottom) sits on the origin. Glasses come
## in two meshes: the frame and the lenses (the flat pieces inside the rims, or
## the visor's big shield), so each takes its own color.

const DIR := "res://assets/models/swan/accessories/"

static var _cache := {}
static var _lock := Mutex.new()


## {"main": ArrayMesh, "lens": ArrayMesh (glasses only)}. `size` is the box's
## size in meters: a 0 axis scales like x.
static func get_mesh(id: String, size: Vector3, anchor := Vector3(0.5, 0.0, 0.5)) -> Dictionary:
	var key := "%s %s %s" % [id, size, anchor]
	_lock.lock()
	if not _cache.has(key):
		_cache[key] = _build(id, size, anchor)
	var result: Dictionary = _cache[key]
	_lock.unlock()
	return result


static func _build(id: String, size: Vector3, anchor: Vector3) -> Dictionary:
	var model := SwanMesh.load_model(DIR + id + ".glb", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	var points: PackedVector3Array = model[0]
	var indices: PackedInt32Array = model[1]
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var k := size.x / box.size.x
	var scale := Vector3(k, k if size.y == 0.0 else size.y / box.size.y,
			k if size.z == 0.0 else size.z / box.size.z)
	var origin := box.position + box.size * anchor
	for i in points.size():
		points[i] = (points[i] - origin) * scale
	var lens := PackedInt32Array()
	var main := PackedInt32Array()
	if id.begins_with("glasses_"):
		var is_lens := _lens_pieces(points, indices, id == "glasses_visor")
		var piece := SwanMesh._pieces(points.size(), indices)
		for t in range(0, indices.size(), 3):
			(lens if is_lens.has(piece[indices[t]]) else main).append_array(
					[indices[t], indices[t + 1], indices[t + 2]])
	else:
		main = indices
	var out := {"main": _mesh(points, main)}
	if not lens.is_empty():
		out["lens"] = _mesh(points, lens)
	return out


## The pieces that are lenses: flat, about one eye wide and tall, and solid in
## the middle (a rim is a ring, empty there). On the visor, the biggest piece.
static func _lens_pieces(points: PackedVector3Array, indices: PackedInt32Array,
		visor: bool) -> Dictionary:
	var piece := SwanMesh._pieces(points.size(), indices)
	var boxes := {}
	var counts := {}
	for i in points.size():
		var r := piece[i]
		boxes[r] = (boxes[r] as AABB).expand(points[i]) if boxes.has(r) else AABB(points[i], Vector3.ZERO)
		counts[r] = counts.get(r, 0) + 1
	var whole := AABB(points[0], Vector3.ZERO)
	for p in points:
		whole = whole.expand(p)
	var lenses := {}
	if visor:
		var biggest: int = counts.keys()[0]
		for r: int in counts:
			if counts[r] > counts[biggest]:
				biggest = r
		lenses[biggest] = true
		return lenses
	for r: int in boxes:
		var b: AABB = boxes[r]
		var wide := b.size.x / whole.size.x
		if wide < 0.2 or wide > 0.55 or b.size.y < 0.5 * whole.size.y or b.size.z > 0.08 * whole.size.z:
			continue
		var middle := b.get_center()
		var reach := 0.15 * minf(b.size.x, b.size.y)
		for i in points.size():
			if piece[i] == r and Vector2(points[i].x - middle.x, points[i].y - middle.y).length() < reach:
				lenses[r] = true
				break
	return lenses


static func _mesh(points: PackedVector3Array, tris: PackedInt32Array) -> ArrayMesh:
	var normals := SwanMesh._normals(points, tris)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tris:
		st.set_normal(normals[i])
		st.add_vertex(points[i])
	st.index()
	return st.commit()
