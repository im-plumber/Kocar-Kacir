class_name RouteCoordinator3D
extends Node3D

signal checkpoint_advanced(step_index: int, total_steps: int, next_node_id: String, next_node_name: String)
signal route_completed(total_distance: float, visit_order: Array)

@export var ribbon_width: float = 1.8
@export var ribbon_y_offset: float = 0.08
@export var checkpoint_radius: float = 5.5

var _markers: Dictionary = {}
var _full_node_path: Array[String] = []
var _visit_order: Array[String] = []
var _total_distance: float = 0.0
var _checkpoints: Array[Dictionary] = []
var _current_step: int = 0
var _is_completed: bool = false

var _route_mesh_instance: MeshInstance3D
var _checkpoints_root: Node3D


func _ready() -> void:
	_route_mesh_instance = MeshInstance3D.new()
	_route_mesh_instance.name = "StaticRouteRibbon"
	_route_mesh_instance.layers = 3
	add_child(_route_mesh_instance)

	_checkpoints_root = Node3D.new()
	_checkpoints_root.name = "RouteCheckpoints"
	add_child(_checkpoints_root)

	collect_markers()
	if RouteState.has_route:
		setup_route(RouteState.route_result)
	else:
		_place_motorbike_default()


func collect_markers() -> void:
	_markers.clear()
	var markers_node := get_node_or_null("../LocationMarkers")
	if markers_node == null:
		push_warning("LocationMarkers node not found in scene.")
		return
	for node_id in CampusGraph.NODES.keys():
		var marker := markers_node.get_node_or_null(node_id)
		if marker is Marker3D:
			_markers[node_id] = marker
		else:
			push_warning("Missing Marker3D '%s' under LocationMarkers." % node_id)


func get_markers_bounds() -> AABB:
	if _markers.is_empty():
		return AABB(Vector3(-80, 0, -60), Vector3(160, 1, 120))
	var first := true
	var bounds := AABB()
	for marker in _markers.values():
		var pos: Vector3 = (marker as Marker3D).global_position
		if first:
			bounds = AABB(pos, Vector3.ZERO)
			first = false
		else:
			bounds = bounds.expand(pos)
	return bounds


func get_current_status() -> Dictionary:
	if _full_node_path.size() < 2:
		return {"has_route": false, "completed": false}
	var next_id := ""
	if not _is_completed and _current_step < _checkpoints.size():
		next_id = _checkpoints[_current_step]["node_id"]
	return {
		"has_route": true,
		"completed": _is_completed,
		"step_index": _current_step,
		"total_steps": _checkpoints.size(),
		"next_node_id": next_id,
		"next_node_name": CampusGraph.get_node_name(next_id),
		"total_distance": _total_distance,
		"visit_order": _visit_order.duplicate(),
	}


func resolve_polyline_points(node_path: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	if node_path.is_empty():
		return pts

	var waypoints_root := get_node_or_null("../RoadWaypoints")
	for i in range(node_path.size()):
		var id := String(node_path[i])
		if _markers.has(id):
			pts.append((_markers[id] as Marker3D).global_position)
		if i < node_path.size() - 1 and waypoints_root != null:
			var next_id := String(node_path[i + 1])
			var forward_pair := waypoints_root.get_node_or_null("%s__%s" % [id, next_id])
			var reverse_pair := waypoints_root.get_node_or_null("%s__%s" % [next_id, id])
			if forward_pair != null:
				for child in forward_pair.get_children():
					if child is Marker3D:
						pts.append((child as Marker3D).global_position)
			elif reverse_pair != null:
				var children := reverse_pair.get_children()
				for j in range(children.size() - 1, -1, -1):
					if children[j] is Marker3D:
						pts.append((children[j] as Marker3D).global_position)
	return pts


func setup_route(route_data: Dictionary) -> void:
	_clear_route_objects()
	_full_node_path.clear()
	_visit_order.clear()
	_current_step = 0
	_is_completed = false

	for n in route_data.get("full_node_path", []):
		_full_node_path.append(String(n))
	for v in route_data.get("visit_order", []):
		_visit_order.append(String(v))
	_total_distance = float(route_data.get("total_distance", 0.0))

	if _full_node_path.size() < 2:
		_place_motorbike_default()
		return

	var polyline := resolve_polyline_points(_full_node_path)
	_build_static_ribbon(polyline)
	_build_checkpoints()

	var bike := get_node_or_null("../Motorbike")
	if bike != null and bike.has_method("place_at") and polyline.size() >= 2:
		bike.place_at(polyline[0], polyline[1])

	var first_id := _full_node_path[1]
	checkpoint_advanced.emit(0, _checkpoints.size(), first_id, CampusGraph.get_node_name(first_id))


func try_trigger_checkpoint(step_idx: int) -> bool:
	if _is_completed or step_idx != _current_step:
		return false
	if step_idx < 0 or step_idx >= _checkpoints.size():
		return false

	_current_step += 1
	_refresh_checkpoint_visuals()

	if _current_step >= _checkpoints.size():
		_is_completed = true
		route_completed.emit(_total_distance, _visit_order.duplicate())
	else:
		var next_id: String = _checkpoints[_current_step]["node_id"]
		checkpoint_advanced.emit(_current_step, _checkpoints.size(), next_id, CampusGraph.get_node_name(next_id))
	return true


func _place_motorbike_default() -> void:
	var bike := get_node_or_null("../Motorbike")
	if bike == null or not bike.has_method("place_at"):
		return
	var start_pos := Vector3.ZERO
	var look_pos := Vector3(0, 0, -10)
	if _markers.has("gerbang_its"):
		start_pos = (_markers["gerbang_its"] as Marker3D).global_position
	if _markers.has("manarul"):
		look_pos = (_markers["manarul"] as Marker3D).global_position
	bike.place_at(start_pos, look_pos)


func _clear_route_objects() -> void:
	if _route_mesh_instance:
		_route_mesh_instance.mesh = null
	_checkpoints.clear()
	if _checkpoints_root:
		for child in _checkpoints_root.get_children():
			child.queue_free()


func _build_static_ribbon(points: PackedVector3Array) -> void:
	if points.size() < 2:
		return
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var half_w := ribbon_width * 0.5
	var v_offset := 0

	for i in range(points.size() - 1):
		var a := points[i] + Vector3(0.0, ribbon_y_offset, 0.0)
		var b := points[i + 1] + Vector3(0.0, ribbon_y_offset, 0.0)
		var seg := b - a
		seg.y = 0.0
		if seg.length_squared() < 0.0001:
			continue
		var dir := seg.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x) * half_w
		vertices.append(a - side)
		vertices.append(a + side)
		vertices.append(b - side)
		vertices.append(b + side)
		indices.append_array([v_offset, v_offset + 1, v_offset + 2, v_offset + 1, v_offset + 3, v_offset + 2])
		v_offset += 4

	if vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.02, 0.72, 0.92, 1.0)
	mesh.surface_set_material(0, mat)
	_route_mesh_instance.mesh = mesh


func _build_checkpoints() -> void:
	for i in range(1, _full_node_path.size()):
		var node_id := _full_node_path[i]
		if not _markers.has(node_id):
			continue
		var step_idx := i - 1
		var marker := _markers[node_id] as Marker3D

		var area := Area3D.new()
		area.name = "Checkpoint_%d_%s" % [step_idx, node_id]
		area.position = marker.global_position
		area.collision_layer = 0
		area.collision_mask = 2

		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = checkpoint_radius
		cyl.height = 6.0
		shape.shape = cyl
		shape.position = Vector3(0.0, 2.5, 0.0)
		area.add_child(shape)

		var visual := MeshInstance3D.new()
		visual.layers = 3
		var ring := CylinderMesh.new()
		ring.top_radius = checkpoint_radius * 0.65
		ring.bottom_radius = checkpoint_radius * 0.65
		ring.height = 3.5
		visual.mesh = ring
		visual.position = Vector3(0.0, 1.75, 0.0)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		visual.set_surface_override_material(0, mat)
		area.add_child(visual)

		area.body_entered.connect(func(body: Node3D) -> void:
			if body is MotorbikeController:
				try_trigger_checkpoint(step_idx)
		)

		_checkpoints_root.add_child(area)
		_checkpoints.append({
			"step_idx": step_idx,
			"node_id": node_id,
			"area": area,
			"visual": visual,
			"material": mat,
		})
	_refresh_checkpoint_visuals()


func _refresh_checkpoint_visuals() -> void:
	for cp in _checkpoints:
		var idx: int = cp["step_idx"]
		var node_id: String = cp["node_id"]
		var visual: MeshInstance3D = cp["visual"]
		var mat: StandardMaterial3D = cp["material"]
		if idx < _current_step:
			visual.visible = false
		elif idx == _current_step:
			visual.visible = true
			mat.albedo_color = Color(0.13, 0.85, 0.35, 0.45)
		elif _visit_order.has(node_id):
			visual.visible = true
			mat.albedo_color = Color(0.96, 0.65, 0.12, 0.24)
		else:
			visual.visible = false
