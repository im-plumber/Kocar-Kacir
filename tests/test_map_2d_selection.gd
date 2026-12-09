extends SceneTree

func _initialize() -> void:
	var map_scene: PackedScene = load("res://scenes/map_2d/map_2d.tscn")
	assert(map_scene != null, "Expected map_2d.tscn to load")
	var map_ctrl := map_scene.instantiate()
	root.add_child(map_ctrl)

	# Select Start = gerbang_its, Destinations = [manarul, k1_mart]
	map_ctrl._on_node_clicked("gerbang_its")
	map_ctrl._on_node_clicked("manarul")
	map_ctrl._on_node_clicked("k1_mart")
	assert(map_ctrl._start_id == "gerbang_its")
	assert(map_ctrl._destinations == ["manarul", "k1_mart"])

	# Clear Start, then re-pick former destination 'manarul' as new Start -> must erase from _destinations
	map_ctrl._on_node_clicked("gerbang_its")
	assert(map_ctrl._start_id == "")
	map_ctrl._on_node_clicked("manarul")
	assert(map_ctrl._start_id == "manarul")
	assert(map_ctrl._destinations == ["k1_mart"], "Expected manarul removed from _destinations when promoted to Start")

	# Calculate route and verify RouteState populated
	map_ctrl._on_find_route_pressed()
	var route_state: Node = root.get_node("/root/RouteState")
	assert(route_state.has_route == true)
	assert(map_ctrl.start_3d_btn.disabled == false)

	map_ctrl.queue_free()
	print("ALL MAP 2D SELECTION TESTS PASSED")
	quit(0)
