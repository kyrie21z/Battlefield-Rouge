extends RefCounted
## Adds distances to the ORIGINAL non-coplanar facet edges in CUSTOM0. Imported
## GLBs stay untouched. Expanding the index buffer only supplies per-triangle
## attributes: positions, normals, UVs, skin weights and triangles are preserved.
static var _cache: Dictionary = {}


static func with_seam_attributes(source: ArrayMesh) -> ArrayMesh:
	var key := source.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var derived := ArrayMesh.new()
	derived.resource_name = source.resource_name + "_FacetSeams"
	derived.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count():
		derived.add_blend_shape(source.get_blend_shape_name(shape))
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array()
			indices.resize(vertices.size())
			for i in vertices.size():
				indices[i] = i
		var vert_count := vertices.size()
		var qverts: Array[Vector3i] = []
		qverts.resize(vert_count)
		for i in vert_count:
			var v := vertices[i]
			qverts[i] = Vector3i(roundi(v.x * 100000.0), roundi(v.y * 100000.0), roundi(v.z * 100000.0))
		var idx_count := indices.size()
		var tri_count := idx_count / 3
		var edges: Dictionary = {}
		var normals: PackedVector3Array = PackedVector3Array()
		normals.resize(tri_count)
		for t in tri_count:
			var base := t * 3
			var i0 := indices[base]
			var i1 := indices[base + 1]
			var i2 := indices[base + 2]
			var a := vertices[i0]
			var b := vertices[i1]
			var c := vertices[i2]
			var normal := (b - a).cross(c - a).normalized()
			normals[t] = normal
			var qa := qverts[i0]
			var qb := qverts[i1]
			var qc := qverts[i2]
			_record_edge(edges, qa, qb, normal)
			_record_edge(edges, qb, qc, normal)
			_record_edge(edges, qc, qa, normal)
		var custom := PackedFloat32Array()
		custom.resize(idx_count * 4)
		var active_edges := 0
		var hidden_edges := 0
		for t in tri_count:
			var base := t * 3
			var i0 := indices[base]
			var i1 := indices[base + 1]
			var i2 := indices[base + 2]
			var p0 := vertices[i0]
			var p1 := vertices[i1]
			var p2 := vertices[i2]
			var q0 := qverts[i0]
			var q1 := qverts[i1]
			var q2 := qverts[i2]
			var twice_area: float = (p1 - p0).cross(p2 - p0).length()
			var tri_normal := normals[t]
			var mask := 0
			var h0 := twice_area / maxf(p1.distance_to(p2), 0.000001)
			var h1 := twice_area / maxf(p2.distance_to(p0), 0.000001)
			var h2 := twice_area / maxf(p0.distance_to(p1), 0.000001)
			if _is_seam_edge(edges, q1, q2, tri_normal):
				mask |= 1
				active_edges += 1
			else:
				hidden_edges += 1
			if _is_seam_edge(edges, q2, q0, tri_normal):
				mask |= 2
				active_edges += 1
			else:
				hidden_edges += 1
			if _is_seam_edge(edges, q0, q1, tri_normal):
				mask |= 4
				active_edges += 1
			else:
				hidden_edges += 1
			var fmask := float(mask)
			var out_base := base * 4
			custom[out_base] = h0
			custom[out_base + 1] = 0.0
			custom[out_base + 2] = 0.0
			custom[out_base + 3] = fmask
			custom[out_base + 4] = 0.0
			custom[out_base + 5] = h1
			custom[out_base + 6] = 0.0
			custom[out_base + 7] = fmask
			custom[out_base + 8] = 0.0
			custom[out_base + 9] = 0.0
			custom[out_base + 10] = h2
			custom[out_base + 11] = fmask
		var result := arrays.duplicate()
		var eight_weights := (source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0
		for attribute in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT,
				Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			var stride := 4 if attribute == Mesh.ARRAY_TANGENT else 1
			if attribute == Mesh.ARRAY_BONES or attribute == Mesh.ARRAY_WEIGHTS:
				stride = 8 if eight_weights else 4
			result[attribute] = _expand_attribute(arrays[attribute], indices, stride)
		result[Mesh.ARRAY_INDEX] = null
		result[Mesh.ARRAY_CUSTOM0] = custom
		var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if eight_weights:
			flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var shapes: Array[Array] = []
		for shape in source.surface_get_blend_shape_arrays(surface):
			for attribute in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
				shape[attribute] = _expand_attribute(shape[attribute], indices, 4 if attribute == Mesh.ARRAY_TANGENT else 1)
			shapes.append(shape)
		derived.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result, shapes, {}, flags)
		derived.surface_set_material(surface, source.surface_get_material(surface))
		derived.set_meta("surface_%d_visible_edges" % surface, active_edges)
		derived.set_meta("surface_%d_hidden_diagonals" % surface, hidden_edges)
	_cache[key] = derived
	return derived


static func _record_edge(edges: Dictionary, a: Vector3i, b: Vector3i, normal: Vector3) -> void:
	var first := a
	var second := b
	if _vec3i_less(b, a):
		first = b
		second = a
	var bucket: Dictionary
	if edges.has(first):
		bucket = edges[first]
	else:
		bucket = {}
		edges[first] = bucket
	if bucket.has(second):
		(bucket[second] as Array).append(normal)
	else:
		bucket[second] = [normal]


static func _is_seam_edge(edges: Dictionary, a: Vector3i, b: Vector3i, tri_normal: Vector3) -> bool:
	var first := a
	var second := b
	if _vec3i_less(b, a):
		first = b
		second = a
	var adjacent: Array = (edges[first] as Dictionary)[second]
	if adjacent.size() == 1:
		return true
	for normal: Vector3 in adjacent:
		# Coplanar diagonals and shallow (<10 degree) tessellation
		# edges are not emphasized as structural crystal joints.
		if normal.dot(tri_normal) < 0.985:
			return true
	return false


static func _vec3i_less(a: Vector3i, b: Vector3i) -> bool:
	if a.x != b.x:
		return a.x < b.x
	if a.y != b.y:
		return a.y < b.y
	return a.z < b.z


static func _expand_attribute(original: Variant, indices: PackedInt32Array, stride: int) -> Variant:
	if original == null or original.is_empty():
		return original
	var expanded = original.duplicate()
	var count := indices.size()
	expanded.resize(count * stride)
	if stride == 1:
		for i in count:
			expanded[i] = original[indices[i]]
	else:
		for i in count:
			var src := indices[i] * stride
			var dst := i * stride
			for component in stride:
				expanded[dst + component] = original[src + component]
	return expanded
