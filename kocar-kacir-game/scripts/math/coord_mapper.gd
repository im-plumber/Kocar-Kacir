class_name CoordMapper
extends RefCounted


static func build_3d_waypoints(
	full_node_path: PackedStringArray,
	location_positions: Dictionary,
	road_anchors: Dictionary = {}
) -> PackedVector3Array:
	var waypoints := PackedVector3Array()
	if full_node_path.is_empty():
		return waypoints

	var mapper := fit_3d_to_2d_transform(location_positions)

	for i in range(full_node_path.size() - 1):
		var a := String(full_node_path[i])
		var b := String(full_node_path[i + 1])
		if not location_positions.has(a) or not location_positions.has(b):
			continue
		var pos_a: Vector3 = location_positions[a]
		var pos_b: Vector3 = location_positions[b]
		_append_unique_point(waypoints, pos_a)

		var fwd_key := "%s__%s" % [a, b]
		var rev_key := "%s__%s" % [b, a]
		if road_anchors.has(fwd_key):
			var custom_pts := PackedVector3Array(road_anchors[fwd_key])
			for pt in custom_pts:
				_append_unique_point(waypoints, pt)
		elif road_anchors.has(rev_key):
			var custom_rev := PackedVector3Array(road_anchors[rev_key])
			custom_rev.reverse()
			for pt in custom_rev:
				_append_unique_point(waypoints, pt)
		else:
			var poly_uv := GraphData.get_edge_polyline_uv(a, b)
			if poly_uv.size() >= 3 and bool(mapper.get("has_inverse", false)):
				var corner_count := poly_uv.size() - 2
				for c_idx in range(1, poly_uv.size() - 1):
					var t := float(c_idx) / float(corner_count + 1)
					var xz := _apply_affine(poly_uv[c_idx], mapper["uv_to_x"], mapper["uv_to_z"])
					_append_unique_point(waypoints, Vector3(xz.x, lerpf(pos_a.y, pos_b.y, t), xz.y))

		_append_unique_point(waypoints, pos_b)

	if full_node_path.size() == 1 and location_positions.has(full_node_path[0]):
		_append_unique_point(waypoints, location_positions[full_node_path[0]])

	return waypoints


static func fit_3d_to_2d_transform(
	location_positions: Dictionary,
	nodes_2d: Dictionary = GraphData.NODES
) -> Dictionary:
	var src_xz: Array[Vector2] = []
	var dst_uv: Array[Vector2] = []

	for key in nodes_2d.keys():
		var nid := String(key)
		if location_positions.has(nid) and nodes_2d[nid].has("uv"):
			var p3: Vector3 = location_positions[nid]
			src_xz.append(Vector2(p3.x, p3.z))
			dst_uv.append(nodes_2d[nid]["uv"])

	var fwd := _fit_2d_affine(src_xz, dst_uv)
	var inv := _fit_2d_affine(dst_uv, src_xz)

	if fwd.is_empty():
		fwd = _fit_bbox_fallback(src_xz, dst_uv)

	return {
		"xz_to_u": fwd["c0"],
		"xz_to_v": fwd["c1"],
		"has_inverse": not inv.is_empty(),
		"uv_to_x": inv.get("c0", Vector3.ZERO),
		"uv_to_z": inv.get("c1", Vector3.ZERO),
	}


static func world_to_minimap_uv(world_pos: Vector3, mapper_data: Dictionary) -> Vector2:
	var uv := _apply_affine(
		Vector2(world_pos.x, world_pos.z),
		mapper_data.get("xz_to_u", Vector3(0.0, 0.0, 0.5)),
		mapper_data.get("xz_to_v", Vector3(0.0, 0.0, 0.5))
	)
	if is_nan(uv.x) or is_nan(uv.y):
		return Vector2(0.5, 0.5)
	return Vector2(clampf(uv.x, 0.0, 1.0), clampf(uv.y, 0.0, 1.0))


static func world_yaw_to_minimap_angle(forward_xz: Vector2, mapper_data: Dictionary) -> float:
	var cu: Vector3 = mapper_data.get("xz_to_u", Vector3(1.0, 0.0, 0.0))
	var cv: Vector3 = mapper_data.get("xz_to_v", Vector3(0.0, 1.0, 0.0))
	var duv := Vector2(cu.x * forward_xz.x + cu.y * forward_xz.y, cv.x * forward_xz.x + cv.y * forward_xz.y)
	if duv.length_squared() < 1e-8:
		return 0.0
	return atan2(duv.y, duv.x)


static func _append_unique_point(arr: PackedVector3Array, pt: Vector3) -> void:
	if arr.is_empty() or arr[arr.size() - 1].distance_to(pt) > 0.05:
		arr.append(pt)


static func _apply_affine(p: Vector2, c0: Vector3, c1: Vector3) -> Vector2:
	return Vector2(c0.x * p.x + c0.y * p.y + c0.z, c1.x * p.x + c1.y * p.y + c1.z)


static func _fit_2d_affine(src: Array[Vector2], dst: Array[Vector2]) -> Dictionary:
	if src.size() < 3 or src.size() != dst.size():
		return {}

	var m := [
		[0.0, 0.0, 0.0],
		[0.0, 0.0, 0.0],
		[0.0, 0.0, 0.0],
	]
	var rhs_u := [0.0, 0.0, 0.0]
	var rhs_v := [0.0, 0.0, 0.0]

	for i in range(src.size()):
		var row := [src[i].x, src[i].y, 1.0]
		for r in range(3):
			rhs_u[r] += row[r] * dst[i].x
			rhs_v[r] += row[r] * dst[i].y
			for c in range(3):
				m[r][c] += row[r] * row[c]

	var c0 := _solve_3x3(m, rhs_u)
	var c1 := _solve_3x3(m, rhs_v)
	if c0.is_empty() or c1.is_empty():
		return {}

	return {
		"c0": Vector3(c0[0], c0[1], c0[2]),
		"c1": Vector3(c1[0], c1[1], c1[2]),
	}


static func _solve_3x3(mat_in: Array, rhs_in: Array) -> Array[float]:
	var a := [mat_in[0].duplicate(), mat_in[1].duplicate(), mat_in[2].duplicate()]
	var b: Array[float] = [float(rhs_in[0]), float(rhs_in[1]), float(rhs_in[2])]

	for col in range(3):
		var pivot_row := col
		var best_abs := absf(a[col][col])
		for row in range(col + 1, 3):
			if absf(a[row][col]) > best_abs:
				best_abs = absf(a[row][col])
				pivot_row = row
		if best_abs < 1e-6:
			return []
		if pivot_row != col:
			var tmp_row: Array = a[col]
			a[col] = a[pivot_row]
			a[pivot_row] = tmp_row
			var tmp_b: float = b[col]
			b[col] = b[pivot_row]
			b[pivot_row] = tmp_b

		var pivot := float(a[col][col])
		for row in range(col + 1, 3):
			var factor := float(a[row][col]) / pivot
			for c in range(col, 3):
				a[row][c] = float(a[row][c]) - factor * float(a[col][c])
			b[row] -= factor * b[col]

	var x: Array[float] = [0.0, 0.0, 0.0]
	for row in range(2, -1, -1):
		var sum: float = b[row]
		for c in range(row + 1, 3):
			sum -= float(a[row][c]) * x[c]
		x[row] = sum / float(a[row][row])
	return x


static func _fit_bbox_fallback(src: Array[Vector2], dst: Array[Vector2]) -> Dictionary:
	if src.is_empty():
		return {"c0": Vector3(0.0, 0.0, 0.5), "c1": Vector3(0.0, 0.0, 0.5)}
	var min_s := src[0]
	var max_s := src[0]
	var min_d := dst[0]
	var max_d := dst[0]
	for i in range(1, src.size()):
		min_s = min_s.min(src[i])
		max_s = max_s.max(src[i])
		min_d = min_d.min(dst[i])
		max_d = max_d.max(dst[i])

	var sx := max_s.x - min_s.x
	var sy := max_s.y - min_s.y
	var dx := max_d.x - min_d.x
	var dy := max_d.y - min_d.y

	var c0 := Vector3(0.0, 0.0, (min_d.x + max_d.x) * 0.5)
	if sx > 1e-5:
		var scale_x := dx / sx
		c0 = Vector3(scale_x, 0.0, min_d.x - min_s.x * scale_x)

	var c1 := Vector3(0.0, 0.0, (min_d.y + max_d.y) * 0.5)
	if sy > 1e-5:
		var scale_y := dy / sy
		c1 = Vector3(0.0, scale_y, min_d.y - min_s.y * scale_y)

	return {"c0": c0, "c1": c1}
