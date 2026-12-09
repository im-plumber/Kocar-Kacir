extends Node

const SCENE_2D := "res://scenes/map_2d/map_2d.tscn"
const SCENE_3D := "res://scenes/world_3d/campus_world.tscn"

var has_route: bool = false
var route_result: Dictionary = {}


func set_route(result: Dictionary) -> void:
	if result.get("ok", false):
		route_result = result.duplicate(true)
		has_route = true
	else:
		clear_route()


func clear_route() -> void:
	has_route = false
	route_result = {}


func go_to_2d() -> void:
	get_tree().change_scene_to_file(SCENE_2D)


func go_to_3d() -> void:
	get_tree().change_scene_to_file(SCENE_3D)
