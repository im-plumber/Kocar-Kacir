extends Control

enum PickMode {
	START,
	DESTINATION,
}

@onready var map_canvas: Map2DCanvas = $MainLayout/MapPanel/Map2DCanvas
@onready var pick_start_btn: Button = $MainLayout/Sidebar/Margin/VBox/PickModeRow/PickStartButton
@onready var pick_dest_btn: Button = $MainLayout/Sidebar/Margin/VBox/PickModeRow/PickDestButton
@onready var mode_seq_btn: Button = $MainLayout/Sidebar/Margin/VBox/ModeSequentialButton
@onready var mode_auto_btn: Button = $MainLayout/Sidebar/Margin/VBox/ModeAutoButton
@onready var selection_label: Label = $MainLayout/Sidebar/Margin/VBox/SelectionLabel
@onready var route_summary_label: RichTextLabel = $MainLayout/Sidebar/Margin/VBox/RouteScroll/RouteSummaryLabel
@onready var start_3d_btn: Button = $MainLayout/Sidebar/Margin/VBox/ActionRow/Start3DButton
@onready var reset_btn: Button = $MainLayout/Sidebar/Margin/VBox/ActionRow/ResetButton

var _pick_mode: int = PickMode.START
var _start_id: String = ""
var _dest_ids: Array[String] = []
var _route_mode: int = Pathfinder.RouteMode.SEQUENTIAL


func _ready() -> void:
	map_canvas.node_clicked.connect(_on_map_node_clicked)
	pick_start_btn.pressed.connect(set_pick_mode_start)
	pick_dest_btn.pressed.connect(set_pick_mode_destination)
	mode_seq_btn.pressed.connect(func() -> void: set_route_mode(Pathfinder.RouteMode.SEQUENTIAL))
	mode_auto_btn.pressed.connect(func() -> void: set_route_mode(Pathfinder.RouteMode.NEAREST_NEIGHBOR))
	reset_btn.pressed.connect(_on_reset_pressed)
	start_3d_btn.pressed.connect(_on_start_3d_pressed)

	if RouteSession.has_valid_route():
		_start_id = RouteSession.start_id
		_dest_ids.clear()
		for did in RouteSession.selected_dest_ids:
			_dest_ids.append(String(did))
		_route_mode = RouteSession.route_mode

	_refresh_ui()


func set_pick_mode_start() -> void:
	_pick_mode = PickMode.START
	_refresh_pick_buttons()


func set_pick_mode_destination() -> void:
	_pick_mode = PickMode.DESTINATION
	_refresh_pick_buttons()


func set_route_mode(mode: int) -> void:
	_route_mode = mode
	_recompute_and_refresh()


func get_selected_destinations() -> PackedStringArray:
	return PackedStringArray(_dest_ids)


func is_start_3d_disabled() -> bool:
	return start_3d_btn.disabled


func get_route_summary_text() -> String:
	return route_summary_label.text


func _on_map_node_clicked(node_id: String) -> void:
	if _pick_mode == PickMode.START:
		_start_id = node_id
		_dest_ids.erase(node_id)
		_pick_mode = PickMode.DESTINATION
	else:
		if node_id == _start_id:
			return
		if _dest_ids.has(node_id):
			_dest_ids.erase(node_id)
		else:
			_dest_ids.append(node_id)

	_recompute_and_refresh()


func _on_reset_pressed() -> void:
	_start_id = ""
	_dest_ids.clear()
	_pick_mode = PickMode.START
	RouteSession.clear()
	_refresh_ui()


func _on_start_3d_pressed() -> void:
	if not RouteSession.has_valid_route():
		return
	get_tree().change_scene_to_file("res://scenes/world_3d.tscn")


func _recompute_and_refresh() -> void:
	if not _start_id.is_empty() and not _dest_ids.is_empty():
		RouteSession.set_route(_start_id, PackedStringArray(_dest_ids), _route_mode)
	else:
		RouteSession.active_route = {}
	_refresh_ui()


func _refresh_ui() -> void:
	_refresh_pick_buttons()
	mode_seq_btn.button_pressed = (_route_mode == Pathfinder.RouteMode.SEQUENTIAL)
	mode_auto_btn.button_pressed = (_route_mode == Pathfinder.RouteMode.NEAREST_NEIGHBOR)

	var start_txt := GraphData.get_node_label(_start_id) if not _start_id.is_empty() else "(belum dipilih)"
	var dest_labels: PackedStringArray = []
	for did in _dest_ids:
		dest_labels.append(GraphData.get_node_label(did))
	var dest_txt := ", ".join(dest_labels) if not dest_labels.is_empty() else "(belum dipilih)"
	selection_label.text = "Awal: %s\nTujuan (%d): %s" % [start_txt, _dest_ids.size(), dest_txt]

	var route := RouteSession.active_route
	map_canvas.set_map_state(_start_id, PackedStringArray(_dest_ids), route, 0)
	start_3d_btn.disabled = not RouteSession.has_valid_route()
	route_summary_label.text = _format_route_summary(route)


func _refresh_pick_buttons() -> void:
	pick_start_btn.button_pressed = (_pick_mode == PickMode.START)
	pick_dest_btn.button_pressed = (_pick_mode == PickMode.DESTINATION)


func _format_route_summary(route: Dictionary) -> String:
	if not bool(route.get("reachable", false)):
		return "Pilih 1 titik awal dan minimal 1 titik tujuan pada peta untuk membentuk rute."

	var lines: Array[String] = []
	var order_labels := PackedStringArray([GraphData.get_node_label(String(route["start_id"]))])
	for nid in PackedStringArray(route["visit_order"]):
		order_labels.append(GraphData.get_node_label(String(nid)))
	lines.append("[b]Urutan Kunjungan:[/b]\n" + " -> ".join(order_labels))
	lines.append("")
	lines.append("[b]Jarak Tiap Ruas:[/b]")

	var leg_idx := 1
	for leg in route["legs"]:
		var seg_names: PackedStringArray = []
		for nid in PackedStringArray(leg["nodes"]):
			seg_names.append(GraphData.get_node_label(String(nid)))
		var leg_dist := float(leg["distance_km"])
		lines.append("%d. %s ([b]%.2f km[/b])" % [leg_idx, " -> ".join(seg_names), leg_dist])
		leg_idx += 1

	lines.append("")
	lines.append("[b]Total Jarak: %.2f km[/b]" % float(route["total_distance_km"]))
	return "\n".join(lines)
