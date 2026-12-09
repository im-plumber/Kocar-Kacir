extends Node

var start_id: String = ""
var selected_dest_ids: PackedStringArray = PackedStringArray()
var route_mode: int = Pathfinder.RouteMode.SEQUENTIAL
var active_route: Dictionary = {}


func has_valid_route() -> bool:
	return bool(active_route.get("reachable", false)) and not PackedStringArray(active_route.get("visit_order", PackedStringArray())).is_empty()


func set_route(new_start_id: String, new_dest_ids: PackedStringArray, new_mode: int) -> Dictionary:
	start_id = new_start_id
	selected_dest_ids = new_dest_ids.duplicate()
	route_mode = new_mode
	active_route = Pathfinder.compute_route(start_id, selected_dest_ids, route_mode)
	return active_route


func clear() -> void:
	start_id = ""
	selected_dest_ids = PackedStringArray()
	route_mode = Pathfinder.RouteMode.SEQUENTIAL
	active_route = {}
