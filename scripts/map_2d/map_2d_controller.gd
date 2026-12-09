extends Control

@onready var map_canvas: MapCanvas = $Margin/RootHBox/MapPanel/MapCanvas
@onready var start_value_lbl: Label = $Margin/RootHBox/Sidebar/SidebarVBox/SelectionCard/SelectionVBox/StartValue
@onready var dest_value_lbl: Label = $Margin/RootHBox/Sidebar/SidebarVBox/SelectionCard/SelectionVBox/DestValue
@onready var mode_option: OptionButton = $Margin/RootHBox/Sidebar/SidebarVBox/ModeOption
@onready var find_route_btn: Button = $Margin/RootHBox/Sidebar/SidebarVBox/ActionRow/FindRouteBtn
@onready var reset_btn: Button = $Margin/RootHBox/Sidebar/SidebarVBox/ActionRow/ResetBtn
@onready var feedback_lbl: Label = $Margin/RootHBox/Sidebar/SidebarVBox/FeedbackLabel
@onready var summary_text: RichTextLabel = $Margin/RootHBox/Sidebar/SidebarVBox/ResultCard/ResultVBox/SummaryScroll/SummaryText
@onready var total_distance_lbl: Label = $Margin/RootHBox/Sidebar/SidebarVBox/ResultCard/ResultVBox/TotalDistanceLabel
@onready var start_3d_btn: Button = $Margin/RootHBox/Sidebar/SidebarVBox/Start3DBtn

var _start_id: String = ""
var _destinations: Array[String] = []
var _mode: String = "ordered"


func _ready() -> void:
	mode_option.clear()
	mode_option.add_item("1. Sesuai Urutan Pilihan", 0)
	mode_option.add_item("2. Otomatis (Terdekat / Greedy)", 1)

	map_canvas.node_clicked.connect(_on_node_clicked)
	mode_option.item_selected.connect(_on_mode_selected)
	find_route_btn.pressed.connect(_on_find_route_pressed)
	reset_btn.pressed.connect(_on_reset_pressed)
	start_3d_btn.pressed.connect(_on_start_3d_pressed)

	if RouteState.has_route:
		var r := RouteState.route_result
		_start_id = String(r.get("start_id", ""))
		_mode = String(r.get("mode", "ordered"))
		mode_option.select(0 if _mode == "ordered" else 1)
		_destinations.clear()
		for d in r.get("visit_order", []):
			_destinations.append(String(d))
		_refresh_selection_ui()
		_display_route_result(r)
	else:
		_refresh_selection_ui()
		_clear_route_display()


func _on_node_clicked(node_id: String) -> void:
	feedback_lbl.text = ""
	if _start_id == "":
		_start_id = node_id
		_destinations.erase(node_id)
	elif node_id == _start_id:
		_start_id = ""
	else:
		var idx := _destinations.find(node_id)
		if idx != -1:
			_destinations.remove_at(idx)
		else:
			_destinations.append(node_id)
	_clear_route_display()
	RouteState.clear_route()
	_refresh_selection_ui()


func _on_mode_selected(index: int) -> void:
	_mode = "ordered" if index == 0 else "nearest"
	_refresh_selection_ui()
	if _start_id != "" and not _destinations.is_empty():
		_on_find_route_pressed()
	else:
		_clear_route_display()
		RouteState.clear_route()


func _on_find_route_pressed() -> void:
	if _start_id == "":
		feedback_lbl.text = "Pilih 1 titik awal terlebih dahulu di peta."
		return
	if _destinations.is_empty():
		feedback_lbl.text = "Pilih minimal 1 titik tujuan di peta."
		return

	var result: Dictionary
	if _mode == "ordered":
		result = CampusGraph.solve_ordered(_start_id, _destinations)
	else:
		result = CampusGraph.solve_nearest(_start_id, _destinations)

	if not result.get("ok", false):
		feedback_lbl.text = String(result.get("error", "Gagal menghitung rute."))
		_clear_route_display()
		RouteState.clear_route()
		return

	feedback_lbl.text = ""
	RouteState.set_route(result)
	_display_route_result(result)


func _on_reset_pressed() -> void:
	_start_id = ""
	_destinations.clear()
	feedback_lbl.text = ""
	RouteState.clear_route()
	_clear_route_display()
	_refresh_selection_ui()


func _on_start_3d_pressed() -> void:
	if not RouteState.has_route:
		return
	RouteState.go_to_3d()


func _refresh_selection_ui() -> void:
	map_canvas.set_selection_state(_start_id, _destinations, _mode)
	start_value_lbl.text = CampusGraph.get_node_name(_start_id) if _start_id != "" else "- (Klik titik awal di peta)"
	if _destinations.is_empty():
		dest_value_lbl.text = "- (Klik titik tujuan di peta)"
	else:
		var names: Array[String] = []
		for i in range(_destinations.size()):
			var label := CampusGraph.get_node_name(_destinations[i])
			if _mode == "ordered":
				names.append("%d. %s" % [i + 1, label])
			else:
				names.append(label)
		dest_value_lbl.text = ", ".join(names)


func _clear_route_display() -> void:
	map_canvas.clear_overlay()
	summary_text.text = "[color=#6B7280]Pilih titik awal, tujuan, lalu klik [b]Cari Rute[/b] untuk melihat jalur dan jarak.[/color]"
	total_distance_lbl.text = "Total Jarak: -"
	start_3d_btn.disabled = true


func _display_route_result(result: Dictionary) -> void:
	var full_path: Array = result.get("full_node_path", [])
	var visit_order: Array = result.get("visit_order", [])
	var segments: Array = result.get("segments", [])
	var total_dist: float = float(result.get("total_distance", 0.0))

	map_canvas.set_route_overlay(full_path, visit_order)

	var lines: Array[String] = []
	lines.append("[b]Urutan Kunjungan Tujuan:[/b]")
	lines.append("• Awal: %s" % CampusGraph.get_node_name(String(result.get("start_id", ""))))
	for i in range(visit_order.size()):
		lines.append("• Tujuan %d: %s" % [i + 1, CampusGraph.get_node_name(String(visit_order[i]))])

	lines.append("")
	lines.append("[b]Jarak Tiap Ruas (%d ruas):[/b]" % segments.size())
	for i in range(segments.size()):
		var seg: Dictionary = segments[i]
		var from_name := CampusGraph.get_node_name(String(seg["from"]))
		var to_name := CampusGraph.get_node_name(String(seg["to"]))
		var dist_str := ("%.2f km" % float(seg["distance"])).replace(".", ",")
		lines.append("%d. %s → %s : [b]%s[/b]" % [i + 1, from_name, to_name, dist_str])

	summary_text.text = "\n".join(lines)
	total_distance_lbl.text = "Total Jarak: %s km" % ("%.2f" % total_dist).replace(".", ",")
	start_3d_btn.disabled = false
