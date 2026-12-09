extends SceneTree

func _initialize() -> void:
	var g := preload("res://scripts/graph/campus_graph.gd")
	var route_state: Node = root.get_node("/root/RouteState")

	# Case 1: Empty RouteState fallback (F6 direct launch safety)
	route_state.clear_route()
	var world_scene: PackedScene = load("res://scenes/world_3d/campus_world.tscn")
	assert(world_scene != null, "Expected campus_world.tscn to load")
	var world1: Node3D = world_scene.instantiate()
	root.add_child(world1)
	var markers: Node = world1.get_node("LocationMarkers")
	for id in g.NODES.keys():
		assert(markers.has_node(id), "Missing LocationMarker: " + id)
	var coord1: Node = world1.get_node("RouteCoordinator3D")
	assert(coord1.get_current_status()["has_route"] == false)
	world1.queue_free()

	# Case 2: Active route + bidirectional RoadWaypoints reversal
	var res: Dictionary = g.solve_ordered("gerbang_its", ["k1_mart"])
	route_state.set_route(res)
	var world2: Node3D = world_scene.instantiate()
	root.add_child(world2)
	var coord2: Node = world2.get_node("RouteCoordinator3D")

	var waypoints_root: Node3D = world2.get_node("RoadWaypoints")
	var rev_pair := Node3D.new()
	rev_pair.name = "k1_mart__gerbang_its"
	var bend1 := Marker3D.new()
	bend1.name = "Bend1"
	bend1.position = Vector3(-40.0, 0.0, 10.0)
	var bend2 := Marker3D.new()
	bend2.name = "Bend2"
	bend2.position = Vector3(-55.0, 0.0, -10.0)
	rev_pair.add_child(bend1)
	rev_pair.add_child(bend2)
	waypoints_root.add_child(rev_pair)
	var pts: PackedVector3Array = coord2.resolve_polyline_points(["gerbang_its", "k1_mart"])
	assert(pts.size() == 4, "Expected start + 2 reversed bends + end")
	assert(pts[1].is_equal_approx(Vector3(-55.0, 0.0, -10.0)))
	assert(pts[2].is_equal_approx(Vector3(-40.0, 0.0, 10.0)))

	# Case 3: Sequential checkpoint enforcement (out-of-order rejected)
	var multi_res: Dictionary = g.solve_ordered("asrama_its", ["tower_2"])
	coord2.setup_route(multi_res) # full_node_path: asrama_its -> k1_mart(0) -> tower_1(1) -> tower_2(2)
	var completed := [false]
	coord2.route_completed.connect(func(_d, _o): completed[0] = true)
	assert(coord2.try_trigger_checkpoint(2) == false, "Shortcut to final must be rejected")
	assert(completed[0] == false)
	assert(coord2.try_trigger_checkpoint(0) == true)
	assert(coord2.try_trigger_checkpoint(1) == true)
	assert(coord2.try_trigger_checkpoint(2) == true)
	assert(completed[0] == true)

	print("ALL 3D COORDINATION TESTS PASSED")
	quit(0)
