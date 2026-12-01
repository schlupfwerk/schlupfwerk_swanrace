class_name ModelKit
extends RefCounted
## Scenery models made with Meshy (assets/models/, see docs/adr/0025), turned
## into vertex-colored meshes like the ones MeshKit builds, so they take the
## same toon material, MultiMesh tint and settings as the rest of the scenery.
##
## The models come without colors, split into parts (a trunk and its leaves, a
## rock and its moss). Parts that touch the ground, and thin upright ones
## (branches), get the `base` color and the others the `top` color, each part a
## little lighter or darker, so a canopy reads as many leaves. The colors stay
## in code, next to the other scenery.

static var _cache := {}
static var _lock := Mutex.new()


## The model at `path` as one mesh, standing on y = 0 at the origin and scaled
## so it is `height` tall. `size` (x and z) stretches its footprint to that
## size instead (rocks that must match their collision circles). `bend` leans
## the top that many meters towards +X, more the higher (palms over the beach).
## `snow` covers the surfaces facing up and `tip` the top 15% (ice on a pine);
## leave them transparent for none. Thread-safe and cached: the scenery is
## built on a worker thread.
static func mesh(path: String, height: float, base: Color, top: Color, size := Vector2.ZERO,
		bend := 0.0, snow := Color.TRANSPARENT, tip := Color.TRANSPARENT, shade := 0.12) -> ArrayMesh:
	var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [path, height, base, top, size, bend, snow, tip, shade]
	_lock.lock()
	var cached: ArrayMesh = _cache.get(key)
	_lock.unlock()
	if cached:
		return cached
	var built := _build(path, height, base, top, size, bend, snow, tip, shade)
	_lock.lock()
	_cache[key] = built
	_lock.unlock()
	return built


## A textured model (animals: their eyes, noses and spots need more than two
## colors) as one mesh `height` tall, standing on y = 0, centered, turned by
## `turn` radians around Y. Its surface carries a soft toon material with the
## model's texture (compressed and size-limited in the texture's .import).
## `drop_below` (0 to 1 of the height) leaves out the small parts that reach
## below it: loose bits hanging near the ground (the cow's second cowbell).
static func textured(path: String, height: float, turn := 0.0, drop_below := 0.0) -> ArrayMesh:
	var key := "textured|%s|%s|%s|%s" % [path, height, turn, drop_below]
	_lock.lock()
	var cached: ArrayMesh = _cache.get(key)
	_lock.unlock()
	if cached:
		return cached
	var scene: Node = (load(path) as PackedScene).instantiate()
	var source: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var source_material := source.get_active_material(0) as BaseMaterial3D
	var st := SurfaceTool.new()
	st.create_from(source.mesh, 0)
	var has_normals: bool = source.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL] != null
	scene.free()
	if not has_normals:
		# Smooth normals: merge the duplicated vertices first.
		st.index()
		st.generate_normals()
	var arrays := st.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var box := AABB(vertices[0], Vector3.ZERO)
	for v in vertices:
		box = box.expand(v)
	var scale := height / box.size.y
	var center := box.get_center()
	var rotation := Basis(Vector3.UP, turn)
	for i in vertices.size():
		var v := vertices[i]
		vertices[i] = rotation * (Vector3(v.x - center.x, v.y - box.position.y, v.z - center.z) * scale)
		if normals:
			normals[i] = rotation * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	if normals:
		arrays[Mesh.ARRAY_NORMAL] = normals
	if drop_below > 0.0:
		arrays[Mesh.ARRAY_INDEX] = _drop_low_parts(vertices, arrays[Mesh.ARRAY_INDEX], height * drop_below)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_texture = source_material.albedo_texture if source_material else null
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.roughness = 1.0
	result.surface_set_material(0, material)
	_lock.lock()
	_cache[key] = result
	_lock.unlock()
	return result


## The model's merged vertices, triangles, part of each vertex, which parts
## take the base color, and its bounds. Loaded once per model and cached.
static func _source(path: String) -> Dictionary:
	_lock.lock()
	var cached: Dictionary = _cache.get(path, {})
	_lock.unlock()
	if not cached.is_empty():
		return cached
	var scene: Node = (load(path) as PackedScene).instantiate()
	var source: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var st := SurfaceTool.new()
	st.create_from(source.mesh, 0)
	scene.free()
	# Merge the duplicated vertices, so parts can be found and normals are smooth.
	st.index()
	var arrays := st.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var box := AABB(vertices[0], Vector3.ZERO)
	for v in vertices:
		box = box.expand(v)
	var part := _parts(vertices.size(), indices)
	var boxes := {}
	for i in vertices.size():
		var p: int = part[i]
		boxes[p] = (boxes[p] as AABB).expand(vertices[i]) if boxes.has(p) else AABB(vertices[i], Vector3.ZERO)
	# Base parts: the ones touching the ground (trunk, rock), and thin upright
	# ones (branches growing out of the trunk).
	var is_base := {}
	for p: int in boxes:
		var b: AABB = boxes[p]
		var thin := minf(b.size.x, b.size.z) < box.size.y * 0.03 and b.size.y > maxf(b.size.x, b.size.z)
		is_base[p] = b.position.y <= box.position.y + box.size.y * 0.03 or thin
	var result := {"vertices": vertices, "indices": indices, "part": part, "is_base": is_base, "box": box}
	_lock.lock()
	_cache[path] = result
	_lock.unlock()
	return result


static func _build(path: String, height: float, base: Color, top: Color, size: Vector2,
		bend: float, snow: Color, tip: Color, shade: float) -> ArrayMesh:
	var source := _source(path)
	var vertices: PackedVector3Array = source.vertices
	var indices: PackedInt32Array = source.indices
	var part: PackedInt32Array = source.part
	var is_base: Dictionary = source.is_base
	var box: AABB = source.box

	var scale := height / box.size.y
	var stretch := Vector3(scale, scale, scale)
	if size != Vector2.ZERO:
		stretch.x = size.x / box.size.x
		stretch.z = size.y / box.size.z
	var center := box.get_center()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in vertices.size():
		var v := vertices[i]
		var up := (v.y - box.position.y) / box.size.y
		var color := base if is_base[part[i]] else top
		# The same shade for every vertex of a part, picked from its id.
		var tone := 1.0 + shade * (fposmod(float(part[i]) * 0.618034, 1.0) * 2.0 - 1.0)
		st.set_color(Color(color.r * tone, color.g * tone, color.b * tone))
		var p := Vector3(v.x - center.x, v.y - box.position.y, v.z - center.z) * stretch
		p.x += bend * up * up
		st.add_vertex(p)
	for index in indices:
		st.add_index(index)
	# This may split vertices: snow and ice go on the final ones below.
	st.generate_normals()
	var arrays := st.commit_to_arrays()
	if snow.a > 0.0 or tip.a > 0.0:
		var placed: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var tall := box.size.y * stretch.y
		for i in placed.size():
			var up := placed[i].y / tall
			if tip.a > 0.0 and up > 0.85:
				colors[i] = tip
			elif snow.a > 0.0 and normals[i].y > 0.55 and up > 0.12:
				colors[i] = snow
		arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## The triangles without the parts that reach below `floor` (except the biggest
## part, the body). Parts are found by position: texture seams split vertices.
static func _drop_low_parts(vertices: PackedVector3Array, indices: PackedInt32Array,
		floor: float) -> PackedInt32Array:
	if indices.is_empty():
		for i in vertices.size():
			indices.append(i)
	var first_at := {}
	var same := PackedInt32Array()
	for i in vertices.size():
		var spot := vertices[i].snapped(Vector3.ONE * 0.0005)
		if not first_at.has(spot):
			first_at[spot] = i
		same.append(first_at[spot])
	var merged := PackedInt32Array()
	for index in indices:
		merged.append(same[index])
	var part := _parts(vertices.size(), merged)
	var lowest := {}
	var size := {}
	for index in merged:
		lowest[part[index]] = minf(lowest.get(part[index], INF), vertices[index].y)
		size[part[index]] = size.get(part[index], 0) + 1
	var body: int = size.keys()[0]
	for p: int in size:
		if size[p] > size[body]:
			body = p
	var kept := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var p: int = part[merged[t]]
		if p == body or lowest[p] >= floor:
			kept.append_array(indices.slice(t, t + 3))
	return kept


## The connected part of every vertex (union-find over the triangles).
static func _parts(count: int, indices: PackedInt32Array) -> PackedInt32Array:
	var parent := PackedInt32Array()
	parent.resize(count)
	for i in count:
		parent[i] = i
	for t in range(0, indices.size(), 3):
		var a := _root(parent, indices[t])
		for k in [1, 2]:
			var b := _root(parent, indices[t + k])
			if b != a:
				parent[b] = a
	for i in count:
		parent[i] = _root(parent, i)
	return parent


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i
