extends Node3D

@onready var location_anchors: Node3D = $LocationAnchors
@onready var road_anchors_root: Node3D = $RoadAnchors
@onready var route_visuals: Node3D = $RouteVisuals3D
@onready var checkpoints_root: Node3D = $Checkpoints
@onready var motorbike: MotorbikeController = $Motorbike
@onready var minimap_canvas: Map2DCanvas = $HUD/MinimapPanel/MinimapCanvas
@onready var objective_label: Label = $HUD/ObjectivePanel/Margin/VBox/ObjectiveLabel
@onready var back_to_map_btn: Button = $HUD/ObjectivePanel/Margin/VBox/BackToMapButton
@onready var completion_panel: PanelContainer = $HUD/CompletionPanel
@onready var completion_label: Label = $HUD/CompletionPanel/Margin/VBox/CompletionLabel
@onready var new_route_btn: Button = $HUD/CompletionPanel/Margin/VBox/NewRouteButton

var _location_positions: Dictionary = {}
var _road_anchors: Dictionary = {}
var _mapper_data: Dictionary = {}
var _active_route: Dictionary = {}
var _visit_order: PackedStringArray = PackedStringArray()
var _current_stop_idx: int = 0
var _target_beacon: MeshInstance3D = null
var _route_completed: bool = false
var _last_safe_pos: Vector3 = Vector3.ZERO
var _last_safe_yaw: float = 0.0


func _ready() -> void:
	back_to_map_btn.pressed.connect(_return_to_2d_map)
	new_route_btn.pressed.connect(_return_to_2d_map)
	completion_panel.visible = false

	_scan_anchors()
	if RouteSession.has_valid_route():
		setup_from_session()


func _process(_delta: float) -> void:
	if _mapper_data.is_empty() or motorbike == null:
		return
	if motorbike.global_position.y < -15.0:
		motorbike.reset_pose(_last_safe_pos, _last_safe_yaw)
	var uv := CoordMapper.world_to_minimap_uv(motorbike.global_position, _mapper_data)
	var angle := CoordMapper.world_yaw_to_minimap_angle(motorbike.get_forward_xz(), _mapper_data)
	minimap_canvas.set_player_pose(uv, angle)


func setup_from_session(route_override: Dictionary = {}) -> void:
	_scan_anchors()
	_active_route = route_override if not route_override.is_empty() else RouteSession.active_route
	if not bool(_active_route.get("reachable", false)):
		return

	_visit_order = PackedStringArray(_active_route.get("visit_order", PackedStringArray()))
	_current_stop_idx = 0
	_route_completed = false
	completion_panel.visible = false

	var start_id := String(_active_route["start_id"])
	var full_path := PackedStringArray(_active_route["full_node_path"])
	var waypoints := CoordMapper.build_3d_waypoints(full_path, _location_positions, _road_anchors)

	# Spawn motorbike at start anchor facing first waypoint
	if _location_positions.has(start_id):
		var spawn_pos: Vector3 = _location_positions[start_id] + Vector3(0.0, 0.25, 0.0)
		var spawn_yaw := 0.0
		if waypoints.size() >= 2:
			var dir: Vector3 = waypoints[1] - waypoints[0]
			dir.y = 0.0
			if dir.length_squared() > 1e-4:
				spawn_yaw = atan2(-dir.x, -dir.z)
		_last_safe_pos = spawn_pos
		_last_safe_yaw = spawn_yaw
		motorbike.reset_pose(spawn_pos, spawn_yaw)

	_rebuild_route_visuals(waypoints)
	_rebuild_checkpoints()

	minimap_canvas.interactive = false
	minimap_canvas.show_player = true
	minimap_canvas.set_map_state(
		start_id,
		RouteSession.selected_dest_ids,
		_active_route,
		_current_stop_idx
	)
	_refresh_objective_hud()


func get_current_target_id() -> String:
	if _route_completed or _current_stop_idx >= _visit_order.size():
		return ""
	return String(_visit_order[_current_stop_idx])


func try_reach_checkpoint(node_id: String) -> bool:
	if _route_completed or _current_stop_idx >= _visit_order.size():
		return false
	if node_id != String(_visit_order[_current_stop_idx]):
		return false

	_current_stop_idx += 1
	if _location_positions.has(node_id):
		_last_safe_pos = _location_positions[node_id] + Vector3(0.0, 0.25, 0.0)
		_last_safe_yaw = motorbike.rotation.y

	minimap_canvas.set_map_state(
		String(_active_route["start_id"]),
		RouteSession.selected_dest_ids,
		_active_route,
		_current_stop_idx
	)

	if _current_stop_idx >= _visit_order.size():
		_route_completed = true
		if _target_beacon != null:
			_target_beacon.visible = false
		_show_completion()
	else:
		_update_active_beacon()
		_refresh_objective_hud()
	return true


func _scan_anchors() -> void:
	_location_positions.clear()
	for child in location_anchors.get_children():
		if child is Marker3D:
			_location_positions[child.name] = child.global_position

	_road_anchors.clear()
	for group in road_anchors_root.get_children():
		var pts := PackedVector3Array()
		for m in group.get_children():
			if m is Marker3D:
				pts.append(m.global_position)
		if not pts.is_empty():
			_road_anchors[group.name] = pts

	_mapper_data = CoordMapper.fit_3d_to_2d_transform(_location_positions)


func _rebuild_route_visuals(waypoints: PackedVector3Array) -> void:
	for c in route_visuals.get_children():
		c.queue_free()

	var ribbon_mat := StandardMaterial3D.new()
	ribbon_mat.albedo_color = Color("#1A73E8") if int(_active_route.get("mode", 0)) == Pathfinder.RouteMode.SEQUENTIAL else Color("#F97316")
	ribbon_mat.emission_enabled = true
	ribbon_mat.emission = ribbon_mat.albedo_color
	ribbon_mat.emission_energy_multiplier = 1.4

	for i in range(waypoints.size() - 1):
		var a := waypoints[i]
		var b := waypoints[i + 1]
		var seg := b - a
		var dist := Vector2(seg.x, seg.z).length()
		if dist < 0.1:
			continue
		var box := BoxMesh.new()
		box.size = Vector3(1.1, 0.12, dist)
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = box
		mesh_inst.material_override = ribbon_mat
		var mid := (a + b) * 0.5 + Vector3(0.0, 0.12, 0.0)
		mesh_inst.position = mid
		mesh_inst.rotation.y = atan2(-seg.x, -seg.z)
		route_visuals.add_child(mesh_inst)

	# Active target glowing beacon pillar
	var beacon_mesh := CylinderMesh.new()
	beacon_mesh.top_radius = 1.1
	beacon_mesh.bottom_radius = 1.4
	beacon_mesh.height = 14.0
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.1, 0.85, 0.35, 0.45)
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(0.15, 0.95, 0.4)
	beacon_mat.emission_energy_multiplier = 1.6
	_target_beacon = MeshInstance3D.new()
	_target_beacon.mesh = beacon_mesh
	_target_beacon.material_override = beacon_mat
	route_visuals.add_child(_target_beacon)
	_update_active_beacon()


func _update_active_beacon() -> void:
	if _target_beacon == null:
		return
	var target_id := get_current_target_id()
	if target_id.is_empty() or not _location_positions.has(target_id):
		_target_beacon.visible = false
		return
	_target_beacon.visible = true
	_target_beacon.global_position = _location_positions[target_id] + Vector3(0.0, 7.0, 0.0)


func _rebuild_checkpoints() -> void:
	for c in checkpoints_root.get_children():
		c.queue_free()

	var seen: Dictionary = {}
	for raw_id in _visit_order:
		var nid := String(raw_id)
		if seen.has(nid) or not _location_positions.has(nid):
			continue
		seen[nid] = true

		var area := Area3D.new()
		area.name = "Checkpoint_" + nid
		area.position = _location_positions[nid] + Vector3(0.0, 1.5, 0.0)
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 5.5
		cyl.height = 4.0
		col.shape = cyl
		area.add_child(col)
		area.body_entered.connect(func(body: Node3D) -> void:
			if body == motorbike:
				try_reach_checkpoint(nid)
		)
		checkpoints_root.add_child(area)


func _refresh_objective_hud() -> void:
	var target_id := get_current_target_id()
	if target_id.is_empty():
		objective_label.text = "Semua tujuan tercapai!"
		return
	var target_label := GraphData.get_node_label(target_id)
	objective_label.text = "Tujuan %d/%d:\n%s\n(Kontrol: WASD, Spasi = Rem)" % [
		_current_stop_idx + 1,
		_visit_order.size(),
		target_label,
	]


func _show_completion() -> void:
	var order_names: PackedStringArray = [GraphData.get_node_label(String(_active_route["start_id"]))]
	for nid in _visit_order:
		order_names.append(GraphData.get_node_label(String(nid)))
	completion_label.text = "Perjalanan Selesai!\nUrutan: %s\nTotal Jarak: %.2f km" % [
		" -> ".join(order_names),
		float(_active_route.get("total_distance_km", 0.0)),
	]
	completion_panel.visible = true


func _return_to_2d_map() -> void:
	get_tree().change_scene_to_file("res://scenes/map_selection_2d.tscn")
