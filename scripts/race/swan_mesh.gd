class_name SwanMesh
extends RefCounted
## The swan's body, neck, head, beak and wings, cut out of one Meshy model
## (assets/models/swan/swan.glb, ADR 0025), for SwanModel's pivots.
##
## The model is a whole cartoon swan facing +Z, 1 unit tall, feet at y = -0.5.
## Each triangle goes to a part by where its center is (below the body: legs,
## dropped, SwanModel keeps its own; sides of the body: wings; above the body:
## neck, then head). Small loose pieces (the model's eyes) are dropped: the eyes
## come from code.
##
## The whole model moves by one transform, so standing still the parts meet
## exactly; each pivot sits where its part joins the rest. Before the cut the
## model is posed a little (thicker neck, bigger head with the beak up, wings
## folded), blending into the neighbors so nothing steps. When a part turns,
## the low domes that close the cuts keep it from showing a hole.
##
## Every part gets UVs for the feather shader: around the vertical axis (body,
## neck, head) or flat from the side (wings).

const SOURCE := "res://assets/models/swan/swan.glb"
## Meters per model unit (the model is 1 unit tall with its legs).
const SCALE := 2.7
## The body's middle sits this far below the body pivot (SwanModel's thighs go
## inside the body).
const DROP := 0.12
## Necklaces go around the neck this high above the neck pivot.
const COLLAR_Y := 0.5
## Height step of the neck front table (neck_front).
const FRONT_STEP := 0.02

## Where the parts are cut, in the model's space (turned to face -Z).
const LEG_Y := -0.3
## The neck: above NECK_Y and within NECK_X of the middle.
const NECK_Y := 0.0
const NECK_X := 0.075
## The head: above HEAD_Y, and the chin (above CHIN_Y, in front of CHIN_Z).
const HEAD_Y := 0.3
const CHIN_Y := 0.22
const CHIN_Z := -0.1
## The wings: out of WING_X above WING_LOW, and the shoulders (out of
## SHOULDER_X above SHOULDER_Y).
const WING_X := 0.17
const WING_LOW := -0.2
const SHOULDER_X := 0.09
const SHOULDER_Y := -0.04
## Head triangles in front of BEAK_Z and below BEAK_TOP are the beak.
const BEAK_Z := -0.185
const BEAK_TOP := 0.335
## Loose pieces with fewer vertices than this are dropped.
const SMALL_PIECE := 150

## The pose. The model's neck is thin for the game's: NECK_THICK times thicker
## (everything within NECK_REACH of its middle line).
const NECK_THICK := 1.6
const NECK_REACH := 0.09
## The head grows by HEAD_GROW and turns up by HEAD_PITCH (the model's beak
## droops) around where it joins the neck. SKULL_CENTER is the head pivot.
const HEAD_GROW := Vector3(1.15, 1.2, 1.0)
const HEAD_PITCH := 0.35
const SKULL_CENTER := Vector3(0, 0.375, -0.09)
## The neck is this much shorter (the head comes down with it), so the head is
## as high as on the old swan (the name tag and the cameras expect it there).
const NECK_LENGTH := 0.74
## The model holds its wings up and out: they fold down this much.
const WING_FOLD := 0.75
## The body (and the wings on it) is round: this much longer, front to back,
## so it does not look like an egg. The neck's bottom bends along.
const BODY_LENGTH := 1.35
## The tail (the body behind TAIL_Z, above TAIL_LOW: not the rump under it)
## grows by TAIL_GROW and tips up by TAIL_LIFT around its root.
const TAIL_Z := 0.16
const TAIL_LOW := -0.2
const TAIL_GROW := Vector3(1.2, 1.2, 1.5)
const TAIL_LIFT := 0.0
## How far the domes over the cuts bulge, for the size of the hole.
const CAP_BULGE := 0.3

enum Uv { AROUND, SIDE }

static var _parts := {}
static var _lock := Mutex.new()


## The meshes, by name: body, neck, head, beak, wing_l, wing_r, each in its
## pivot's space; and where the pivots go: neck_at (body pivot space),
## head_joint_at (where the head turns, neck space), head_at (the skull's
## middle, head joint space), wing_at (the right wing, body pivot space; the left one is
## mirrored). The head mesh is divided by `head_scale`, the head pivot's scale.
static func parts(head_scale: float) -> Dictionary:
	_lock.lock()
	if _parts.is_empty():
		_parts = _build(head_scale)
	var result := _parts
	_lock.unlock()
	return result


## How far forward the neck reaches (z, neck space) at height `y` on it.
static func neck_front(y: float) -> float:
	var front: Dictionary = parts(SwanModel.HEAD_SCALE).neck_front
	var bin := roundi(y / FRONT_STEP)
	for step in 20:
		for b in [bin - step, bin + step]:
			if front.has(b):
				return front[b]
	return 0.0


## A model's welded vertices (moved by `fit`) and triangles: [vertices, indices].
static func load_model(path: String, fit: Transform3D) -> Array:
	var scene: Node = (load(path) as PackedScene).instantiate()
	var source: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var st := SurfaceTool.new()
	st.create_from(source.mesh, 0)
	var xform := Transform3D()
	var node: Node = source
	while node is Node3D:
		xform = (node as Node3D).transform * xform
		node = node.get_parent()
	scene.free()
	st.index()
	var arrays := st.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i] = fit * xform * vertices[i]
	return [vertices, arrays[Mesh.ARRAY_INDEX] as PackedInt32Array]


static func _build(head_scale: float) -> Dictionary:
	# Turned around to face -Z.
	var model := load_model(SOURCE, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	var vertices: PackedVector3Array = model[0]
	var indices: PackedInt32Array = model[1]
	var piece := _pieces(vertices.size(), indices)
	var piece_size := {}
	for i in vertices.size():
		piece_size[piece[i]] = piece_size.get(piece[i], 0) + 1

	var groups := {}
	for name in ["body", "neck", "head", "beak", "wing_l", "wing_r"]:
		groups[name] = PackedInt32Array()
	for t in range(0, indices.size(), 3):
		if piece_size[piece[indices[t]]] < SMALL_PIECE:
			continue
		var c := (vertices[indices[t]] + vertices[indices[t + 1]] + vertices[indices[t + 2]]) / 3.0
		var name := _group(c)
		if name != "":
			var list: PackedInt32Array = groups[name]
			list.append_array([indices[t], indices[t + 1], indices[t + 2]])
			groups[name] = list

	vertices = _lengthen_body(vertices, groups)

	# Where the parts join, before posing.
	var neck_joint := _shared_center(vertices, groups.neck, groups.body)
	var head_joint := _shared_center(vertices, groups.neck, groups.head)
	var wing_joint := _shared_center(vertices, groups.wing_r, groups.body)
	var wing_joint_l := _shared_center(vertices, groups.wing_l, groups.body)

	var body_box := _box(vertices, groups.body)
	var middle := Vector3(0, body_box.get_center().y, body_box.get_center().z)

	# Pose: thicker neck, then the head (blending into the top of the neck), then
	# the wings.
	vertices = _thicken_neck(vertices, groups, neck_joint.y, head_joint.y)
	vertices = _shorten_neck(vertices, groups, neck_joint, head_joint)
	var shortened := neck_joint + (head_joint - neck_joint) * Vector3(1, NECK_LENGTH, 1)
	var skull := SKULL_CENTER + (shortened - head_joint)
	head_joint = shortened
	var head_pose := _around(head_joint,
			Basis.from_scale(HEAD_GROW) * Basis(Vector3.RIGHT, HEAD_PITCH))
	var head_weights := _weights(groups.head + groups.beak)
	for i in groups.neck:
		head_weights[i] = maxf(head_weights.get(i, 0.0),
				smoothstep(head_joint.y - 0.08, head_joint.y, vertices[i].y))
	vertices = _pose(vertices, head_pose, head_weights)
	vertices = _grow_tail(vertices, groups.body)
	vertices = _pose(vertices, _around(wing_joint, Basis(Vector3.BACK, -WING_FOLD)),
			_weights(groups.wing_r))
	vertices = _pose(vertices, _around(wing_joint_l, Basis(Vector3.BACK, WING_FOLD)),
			_weights(groups.wing_l))

	# One transform for all: the body's middle (before posing) on the body
	# pivot, in meters.
	var whole := Transform3D(Basis.from_scale(Vector3.ONE * SCALE),
			-middle * SCALE + Vector3(0, -DROP, 0))
	var neck_at := whole * neck_joint
	var head_center := whole * (head_pose * skull)
	var wing_at := whole * wing_joint
	var wing_at_l := whole * wing_joint_l
	var head_space := Transform3D(Basis.from_scale(Vector3.ONE / head_scale),
			-head_center / head_scale) * whole
	var neck_space := whole.translated(-neck_at)
	var tip := Vector3(0, 0, INF)
	for i in groups.beak:
		var p := head_space * vertices[i]
		if p.z < tip.z:
			tip = p
	var collar := _collar(vertices, groups.neck, neck_space)
	# The front of the neck by height (neck space), every FRONT_STEP.
	var front := {}
	for i in groups.neck:
		var p := neck_space * vertices[i]
		var bin := roundi(p.y / FRONT_STEP)
		front[bin] = minf(front.get(bin, INF), p.z)
	return {
		"body": _mesh(vertices, groups.body, whole, Uv.AROUND),
		"neck": _mesh(vertices, groups.neck, whole.translated(-neck_at), Uv.AROUND),
		"head": _mesh(vertices, groups.head, head_space, Uv.AROUND),
		"beak": _mesh(vertices, groups.beak, head_space, Uv.AROUND),
		"wing_r": _mesh(vertices, groups.wing_r, whole.translated(-wing_at), Uv.SIDE),
		"wing_l": _mesh(vertices, groups.wing_l, whole.translated(-wing_at_l), Uv.SIDE),
		"neck_at": neck_at,
		"head_joint_at": whole * head_joint - neck_at,
		"head_at": head_center - whole * head_joint,
		"wing_at": Vector3(absf(wing_at.x), wing_at.y, wing_at.z),
		"beak_tip": tip,
		"collar_center": collar[0],
		"collar_radius": collar[1],
		"collar_tilt": collar[2],
		"neck_front": front,
	}


## Where a necklace goes, COLLAR_Y up the neck (neck space): the neck's middle
## there, a radius that clears it and the tilt (around X) of the neck there.
static func _collar(vertices: PackedVector3Array, neck: PackedInt32Array,
		xform: Transform3D) -> Array:
	var centers: Array[Vector3] = []
	var radius := 0.0
	for offset in [-0.08, 0.0, 0.08]:
		var sum := Vector3.ZERO
		var count := 0
		for i in neck:
			var p := xform * vertices[i]
			if absf(p.y - COLLAR_Y - offset) < 0.03:
				sum += p
				count += 1
				if offset == 0.0:
					radius = maxf(radius, absf(p.x))
		centers.append(sum / maxf(count, 1))
	var along := centers[2] - centers[0]
	return [Vector3(0, centers[1].y, centers[1].z), radius + 0.03, atan2(along.z, along.y)]


static func _group(c: Vector3) -> String:
	if c.y < LEG_Y:
		return ""
	if c.y > NECK_Y and (c.y > HEAD_Y or (c.y > CHIN_Y and c.z < CHIN_Z)):
		return "beak" if c.z < BEAK_Z and c.y < BEAK_TOP else "head"
	if c.y > NECK_Y and absf(c.x) < NECK_X:
		return "neck"
	if (absf(c.x) > WING_X and c.y > WING_LOW) or (absf(c.x) > SHOULDER_X and c.y > SHOULDER_Y):
		return "wing_r" if c.x > 0.0 else "wing_l"
	return "body"


## Moves every vertex near the neck's middle line out from it, NECK_THICK times
## as far along the neck, fading out below its bottom and above its top.
static func _thicken_neck(vertices: PackedVector3Array, groups: Dictionary, bottom: float,
		top: float) -> PackedVector3Array:
	const STEP := 0.02
	# The middle line: the neck's vertices averaged by height, then smoothed.
	var sums := {}
	var counts := {}
	for i in groups.neck:
		var bin := floori(vertices[i].y / STEP)
		sums[bin] = sums.get(bin, Vector3.ZERO) + vertices[i]
		counts[bin] = counts.get(bin, 0) + 1
	var bins := sums.keys()
	bins.sort()
	var line := {}
	for k in bins.size():
		var sum := Vector3.ZERO
		var n := 0
		for j in range(maxi(k - 1, 0), mini(k + 2, bins.size())):
			sum += sums[bins[j]] / counts[bins[j]]
			n += 1
		line[bins[k]] = sum / n
	var beak := _weights(groups.beak)
	var moved := vertices.duplicate()
	for i in vertices.size():
		var v := vertices[i]
		if beak.has(i) or v.y < bottom - 0.04 or v.y > top + 0.06:
			continue
		var bin := clampi(floori(v.y / STEP), bins[0], bins[-1])
		while not line.has(bin):
			bin -= 1
		var middle: Vector3 = line[bin]
		var off := Vector2(v.x - middle.x, v.z - middle.z)
		if off.length() > NECK_REACH:
			continue
		var weight := smoothstep(bottom - 0.04, bottom + 0.02, v.y) \
				* (1.0 - smoothstep(top, top + 0.06, v.y))
		off *= 1.0 + (NECK_THICK - 1.0) * weight
		moved[i] = Vector3(middle.x + off.x, v.y, middle.z + off.y)
	return moved


## Squeezes the neck down towards its bottom by NECK_LENGTH; the head moves
## down with its top.
static func _shorten_neck(vertices: PackedVector3Array, groups: Dictionary, bottom: Vector3,
		top: Vector3) -> PackedVector3Array:
	var drop := (top.y - bottom.y) * (1.0 - NECK_LENGTH)
	var moved := {}
	for i in groups.neck + groups.head + groups.beak:
		if moved.has(i):
			continue
		moved[i] = true
		var v := vertices[i]
		if v.y <= top.y:
			v.y = bottom.y + maxf(v.y - bottom.y, 0.0) * NECK_LENGTH
		else:
			v.y -= drop
		vertices[i] = v
	return vertices


## The body and wings BODY_LENGTH times longer around the body's middle; the
## neck follows at its bottom and not at all higher up.
static func _lengthen_body(vertices: PackedVector3Array, groups: Dictionary) -> PackedVector3Array:
	var box := _box(vertices, groups.body)
	var middle_z := box.get_center().z
	var bottom := _shared_center(vertices, groups.neck, groups.body).y
	var weights := {}
	for name in ["body", "wing_l", "wing_r"]:
		for i in groups[name]:
			weights[i] = 1.0
	for i in groups.neck:
		if not weights.has(i):
			weights[i] = 1.0 - smoothstep(bottom, bottom + 0.08, vertices[i].y)
	var stretch := _around(Vector3(0, 0, middle_z),
			Basis.from_scale(Vector3(1, 1, BODY_LENGTH)))
	return _pose(vertices, stretch, weights)


## The body's tail longer and pointing up more, fading in from TAIL_Z.
static func _grow_tail(vertices: PackedVector3Array, body: PackedInt32Array) -> PackedVector3Array:
	var root := Vector3.ZERO
	var count := 0
	for i in body:
		if absf(vertices[i].z - TAIL_Z) < 0.02:
			root += vertices[i]
			count += 1
	root /= maxf(count, 1)
	root.x = 0.0
	var tail := _around(root, Basis(Vector3.RIGHT, TAIL_LIFT) * Basis.from_scale(TAIL_GROW))
	var weights := {}
	for i in body:
		var w := smoothstep(TAIL_Z, TAIL_Z + 0.1, vertices[i].z) \
				* smoothstep(TAIL_LOW, TAIL_LOW + 0.06, vertices[i].y)
		if w > 0.0:
			weights[i] = w
	return _pose(vertices, tail, weights)


## A transform that does `basis` around `point`.
static func _around(point: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, point - basis * point)


## Each vertex of the triangles, with weight 1.
static func _weights(triangles: PackedInt32Array) -> Dictionary:
	var weights := {}
	for i in triangles:
		weights[i] = 1.0
	return weights


## Moves each weighted vertex that much of the way through `xform`.
static func _pose(vertices: PackedVector3Array, xform: Transform3D,
		weights: Dictionary) -> PackedVector3Array:
	for i: int in weights:
		vertices[i] = vertices[i].lerp(xform * vertices[i], weights[i])
	return vertices


static func _box(vertices: PackedVector3Array, triangles: PackedInt32Array) -> AABB:
	var box := AABB(vertices[triangles[0]], Vector3.ZERO)
	for i in triangles:
		box = box.expand(vertices[i])
	return box


## The middle of the vertices two parts share (where they were cut apart).
static func _shared_center(vertices: PackedVector3Array, a: PackedInt32Array,
		b: PackedInt32Array) -> Vector3:
	var in_a := {}
	for i in a:
		in_a[i] = true
	var sum := Vector3.ZERO
	var seen := {}
	for i in b:
		if in_a.has(i) and not seen.has(i):
			seen[i] = true
			sum += vertices[i]
	return sum / maxf(seen.size(), 1)


## One part as a mesh: its triangles, the cut holes closed, moved by `xform`,
## smooth normals and feather UVs.
static func _mesh(vertices: PackedVector3Array, triangles: PackedInt32Array, xform: Transform3D,
		uv: Uv) -> ArrayMesh:
	# The part's own vertices.
	var local := {}
	var points := PackedVector3Array()
	var tris := PackedInt32Array()
	for i in triangles:
		if not local.has(i):
			local[i] = points.size()
			points.append(xform * vertices[i])
		tris.append(local[i])
	var closed := _close_holes(points, tris)
	points = closed[0]
	tris = closed[1]

	var normals := _normals(points, tris)

	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var center := box.get_center()
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, tris.size(), 3):
		var uvs: Array[Vector2] = []
		for k in 3:
			var p := points[tris[t + k]] - box.position
			if uv == Uv.AROUND:
				var q := points[tris[t + k]] - center
				uvs.append(Vector2(atan2(q.x, q.z) / TAU + 0.5, 1.0 - p.y / box.size.y))
			else:
				uvs.append(Vector2(p.z / box.size.z, 1.0 - p.y / box.size.y))
		# Around the seam (u jumps from 1 to 0) keep the triangle on one side.
		if uv == Uv.AROUND:
			var high := maxf(uvs[0].x, maxf(uvs[1].x, uvs[2].x))
			for k in 3:
				if high - uvs[k].x > 0.5:
					uvs[k].x += 1.0
		for k in 3:
			out.set_normal(normals[tris[t + k]])
			out.set_uv(uvs[k])
			out.add_vertex(points[tris[t + k]])
	out.index()
	return out.commit()


## Smooth vertex normals (area-weighted), the way Godot faces triangles.
static func _normals(points: PackedVector3Array, tris: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for t in range(0, tris.size(), 3):
		var a := points[tris[t]]
		var face := (a - points[tris[t + 2]]).cross(a - points[tris[t + 1]])
		for k in 3:
			normals[tris[t + k]] += face
	for i in normals.size():
		normals[i] = normals[i].normalized()
	return normals


## Closes each hole (a loop of edges used by one triangle) with a fan of
## triangles around a point that bulges a little outwards. Returns the points
## and the triangles (packed arrays are copied when passed).
static func _close_holes(points: PackedVector3Array, tris: PackedInt32Array) -> Array:
	var uses := {}
	for t in range(0, tris.size(), 3):
		for k in 3:
			var a := tris[t + k]
			var b := tris[t + (k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			uses[key] = uses.get(key, 0) + 1
	# Edges of the holes, as the triangles run them: a -> b.
	var next := {}
	for t in range(0, tris.size(), 3):
		for k in 3:
			var a := tris[t + k]
			var b := tris[t + (k + 1) % 3]
			if uses[Vector2i(mini(a, b), maxi(a, b))] == 1:
				if not next.has(a):
					next[a] = []
				(next[a] as Array).append(b)
	while not next.is_empty():
		var start: int = next.keys()[0]
		var loop: Array[int] = []
		var at := start
		# Walk until back at the start or stuck (an open chain still gets a fan).
		while next.has(at):
			loop.append(at)
			var outs: Array = next[at]
			var step: int = outs.pop_back()
			if outs.is_empty():
				next.erase(at)
			at = step
			if at == start:
				break
		if loop.size() < 3:
			continue
		var middle := Vector3.ZERO
		for i in loop:
			middle += points[i]
		middle /= loop.size()
		# The fan runs the edges backwards (b -> a), so it faces out.
		var facing := Vector3.ZERO
		var radius := 0.0
		for k in loop.size():
			var a := points[loop[k]]
			var b := points[loop[(k + 1) % loop.size()]]
			facing += (b - middle).cross(b - a)
			radius += a.distance_to(middle) / loop.size()
		var tip := points.size()
		points.append(middle + facing.normalized() * radius * CAP_BULGE)
		for k in loop.size():
			tris.append_array([loop[(k + 1) % loop.size()], loop[k], tip])
	return [points, tris]


## Which loose piece each vertex belongs to.
static func _pieces(count: int, indices: PackedInt32Array) -> PackedInt32Array:
	var parent := PackedInt32Array()
	parent.resize(count)
	for i in count:
		parent[i] = i
	for t in range(0, indices.size(), 3):
		var a := _root(parent, indices[t])
		for k in [1, 2]:
			var b := _root(parent, indices[t + k])
			if a != b:
				parent[b] = a
	for i in count:
		parent[i] = _root(parent, i)
	return parent


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i
