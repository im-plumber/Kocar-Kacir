extends Control

@onready var minimap_viewport: SubViewport = $MinimapFrame/MinimapVBox/MinimapViewportContainer/MinimapViewport
@onready var minimap_camera: Camera3D = $MinimapFrame/MinimapVBox/MinimapViewportContainer/MinimapViewport/MinimapCamera
@onready var objective_label: Label = $TopCenterPanel/ObjectiveVBox/ObjectiveLabel
@onready var route_info_label: Label = $TopCenterPanel/ObjectiveVBox/RouteInfoLabel
@onready var back_btn: Button = $BackTo2DBtn
@onready var completion_overlay: PanelContainer = $CompletionOverlay
@onready var completion_summary: Label = $CompletionOverlay/CompletionVBox/CompletionSummary
@onready var retry_btn: Button = $CompletionOverlay/CompletionVBox/CompletionButtons/RetryBtn
@onready var finish_back_btn: Button = $CompletionOverlay/CompletionVBox/CompletionButtons/FinishBackBtn

var _coordinator: RouteCoordinator3D


func _ready() -> void:
	completion_overlay.visible = false
	back_btn.pressed.connect(func() -> void: RouteState.go_to_2d())
	finish_back_btn.pressed.connect(func() -> void: RouteState.go_to_2d())
	retry_btn.pressed.connect(func() -> void: get_tree().reload_current_scene())

	if get_viewport() != null:
		minimap_viewport.world_3d = get_viewport().find_world_3d()
	minimap_camera.make_current()

	_coordinator = get_node_or_null("../RouteCoordinator3D") as RouteCoordinator3D
	if _coordinator != null:
		_coordinator.checkpoint_advanced.connect(_on_checkpoint_advanced)
		_coordinator.route_completed.connect(_on_route_completed)
		call_deferred("_sync_initial_state")


func _sync_initial_state() -> void:
	if _coordinator == null:
		return
	_fit_minimap_camera(_coordinator.get_markers_bounds())
	var status := _coordinator.get_current_status()
	if not status.get("has_route", false):
		objective_label.text = "Mode Bebas (Belum ada rute dari Peta 2D)"
		route_info_label.text = "Gunakan WASD untuk mencoba berkendara."
		return
	if status.get("completed", false):
		_on_route_completed(status["total_distance"], status["visit_order"])
	else:
		_on_checkpoint_advanced(
			status["step_index"],
			status["total_steps"],
			status["next_node_id"],
			status["next_node_name"]
		)
		var dist_str := ("%.2f km" % float(status["total_distance"])).replace(".", ",")
		route_info_label.text = "Total Jarak Rute: %s" % dist_str


func _fit_minimap_camera(bounds: AABB) -> void:
	var center := bounds.get_center()
	minimap_camera.global_position = Vector3(center.x, 120.0, center.z)
	minimap_camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	minimap_camera.size = maxf(bounds.size.x, bounds.size.z) + 32.0


func _on_checkpoint_advanced(step_index: int, total_steps: int, _next_node_id: String, next_node_name: String) -> void:
	objective_label.text = "Menuju: %s (Titik %d/%d)" % [next_node_name, step_index + 1, total_steps]


func _on_route_completed(total_distance: float, visit_order: Array) -> void:
	objective_label.text = "Seluruh Jalur Selesai!"
	var names: Array[String] = []
	for id in visit_order:
		names.append(CampusGraph.get_node_name(String(id)))
	var dist_str := ("%.2f km" % total_distance).replace(".", ",")
	completion_summary.text = "Tujuan tercapai: %s\nTotal Jarak: %s" % [" → ".join(names), dist_str]
	completion_overlay.visible = true
