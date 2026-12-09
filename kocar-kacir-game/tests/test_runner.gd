extends SceneTree

var _failures: Array[String] = []
var _test_completed := false
var _ran := false


func assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("ASSERT_TRUE FAILED: ", msg)


func assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual != expected:
		var detail := "%s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)]
		_failures.append(detail)
		printerr("ASSERT_EQ FAILED: ", detail)


func test_graph_data() -> void:
	assert_eq(GraphData.NODES.size(), 8, "Expected 8 campus nodes")
	assert_eq(GraphData.EDGES.size(), 12, "Expected 12 road edges")
	var edge := GraphData.get_edge("tower_1", "kantin_pusat")
	assert_true(is_equal_approx(edge["weight_km"], 0.14), "Tower 1 -> Kantin Pusat must be 0.14 km")
	var rev_poly := GraphData.get_edge_polyline_uv("kantin_pusat", "tower_1")
	assert_true(rev_poly[0].distance_to(GraphData.NODES["kantin_pusat"]["uv"]) < 0.08, "Reversed polyline must start near Kantin Pusat")
	assert_eq(GraphData.get_neighbors("unknown_node").size(), 0, "Unknown node returns empty neighbors")
	_test_completed = true


func test_pathfinder_modes() -> void:
	# Mode 1: Gerbang -> Asrama -> KKP
	var seq := Pathfinder.compute_route("gerbang_depan_its", PackedStringArray(["asrama_its", "kkp"]), Pathfinder.RouteMode.SEQUENTIAL)
	assert_true(seq["reachable"], "Sequential route must be reachable")
	assert_eq(Array(seq["visit_order"]), ["asrama_its", "kkp"], "Sequential preserves user order")
	assert_true(is_equal_approx(seq["total_distance_km"], 2.95), "Sequential total should be 2.95 km")
	assert_eq(seq["legs"].size(), 2, "Should have 2 legs")

	# Mode 2: From Gerbang with targets [asrama_its, tower_1, k1_mart] -> nearest is k1_mart (1.0), then tower_1 (0.24), then asrama_its (0.89)
	var auto := Pathfinder.compute_route("gerbang_depan_its", PackedStringArray(["asrama_its", "tower_1", "k1_mart"]), Pathfinder.RouteMode.NEAREST_NEIGHBOR)
	assert_eq(Array(auto["visit_order"]), ["k1_mart", "tower_1", "asrama_its"], "Nearest-neighbor order mismatch")
	assert_true(is_equal_approx(auto["total_distance_km"], 2.13), "Nearest-neighbor total should be 2.13 km")

	# Review Focus: invalid / disconnected / start-duplicate inputs
	var bad := Pathfinder.shortest_path("gerbang_depan_its", "nonexistent", GraphData.NODES, GraphData.EDGES)
	assert_true(not bad["reachable"], "Unknown target must return reachable=false")
	var disconnected := Pathfinder.shortest_path("a", "b", {"a": {}, "b": {}}, [])
	assert_true(not disconnected["reachable"], "Disconnected graph must return reachable=false")
	var filtered := Pathfinder.compute_route("manarul", PackedStringArray(["manarul", "kantin_pusat", "kantin_pusat"]), Pathfinder.RouteMode.SEQUENTIAL)
	assert_eq(Array(filtered["visit_order"]), ["kantin_pusat"], "Start and duplicate destinations must be deduplicated")
	_test_completed = true


func test_coord_mapper() -> void:
	# 1. Rotated 90 deg + non-uniform scale 3D layout
	var anchors_3d: Dictionary = {}
	for nid in GraphData.NODES.keys():
		var uv: Vector2 = GraphData.NODES[nid]["uv"]
		anchors_3d[nid] = Vector3(-uv.y * 180.0 + 40.0, 0.0, uv.x * 300.0 - 20.0)

	var mapper := CoordMapper.fit_3d_to_2d_transform(anchors_3d)
	for nid in GraphData.NODES.keys():
		var expected_uv: Vector2 = GraphData.NODES[nid]["uv"]
		var mapped_uv := CoordMapper.world_to_minimap_uv(anchors_3d[nid], mapper)
		assert_true(mapped_uv.distance_to(expected_uv) < 0.005, "Mapped UV mismatch for " + String(nid))

	# Forward direction from manarul -> kantin_pusat in rotated 3D must map to +U (angle ~ 0)
	var dir_3d: Vector3 = (anchors_3d["kantin_pusat"] - anchors_3d["manarul"]).normalized()
	var angle := CoordMapper.world_yaw_to_minimap_angle(Vector2(dir_3d.x, dir_3d.z), mapper)
	assert_true(absf(angle) < 0.05, "Direction manarul -> kantin_pusat should map to angle ~ 0 rad")

	# 2. Waypoints with custom road_anchors and automatic L-bend projection
	var custom_bend := PackedVector3Array([Vector3(10.0, 0.0, 15.0), Vector3(12.0, 0.0, 25.0)])
	var road_anchors := {"gerbang_depan_its__manarul": custom_bend}
	var wps := CoordMapper.build_3d_waypoints(
		PackedStringArray(["gerbang_depan_its", "manarul", "tower_1"]),
		anchors_3d,
		road_anchors
	)
	assert_true(wps.size() >= 5, "Waypoints must include custom bends and projected L-bend")
	assert_true(wps[0].distance_to(anchors_3d["gerbang_depan_its"]) < 0.01, "Starts at Gerbang anchor")
	assert_true(Array(wps).has(Vector3(10.0, 0.0, 15.0)), "Preserves custom road_anchor")

	# 3. Review Focus: degenerate collinear anchors must not produce NaN
	var collinear: Dictionary = {}
	var idx := 0
	for nid in GraphData.NODES.keys():
		collinear[nid] = Vector3(float(idx) * 10.0, 0.0, 0.0)
		idx += 1
	var deg_mapper := CoordMapper.fit_3d_to_2d_transform(collinear)
	var deg_uv := CoordMapper.world_to_minimap_uv(Vector3(999.0, 0.0, -50.0), deg_mapper)
	assert_true(not is_nan(deg_uv.x) and not is_nan(deg_uv.y), "Collinear mapper must not return NaN")
	assert_true(deg_uv.x >= 0.0 and deg_uv.x <= 1.0 and deg_uv.y >= 0.0 and deg_uv.y <= 1.0, "Minimap UV must clamp to [0,1]")

	# 4. RouteSession sanity
	var session: Node = root.get_node_or_null("RouteSession")
	assert_true(session != null, "RouteSession autoload must be registered")
	if session != null:
		var res: Dictionary = session.set_route("gerbang_depan_its", PackedStringArray(["k1_mart"]), Pathfinder.RouteMode.SEQUENTIAL)
		assert_true(res["reachable"] and session.has_valid_route(), "RouteSession must store valid route")
		session.clear()
		assert_true(not session.has_valid_route(), "RouteSession.clear resets valid state")
	_test_completed = true


func test_map_selection_state() -> void:
	var canvas := Map2DCanvas.new()
	var rounded := canvas.build_rounded_polyline(
		PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 100)]),
		16.0
	)
	assert_true(rounded.size() > 3, "Rounded polyline should subdivide L-bend corner")
	canvas.size = Vector2(280, 208)
	assert_true(not canvas.should_draw_node_titles(), "Compact minimap must suppress full node titles")
	canvas.size = Vector2(900, 650)
	assert_true(canvas.should_draw_node_titles(), "Full 2D map must draw node titles")
	canvas.free()

	var scene_res: PackedScene = load("res://scenes/map_selection_2d.tscn")
	assert_true(scene_res != null, "map_selection_2d.tscn must load")
	var ui := scene_res.instantiate()
	root.add_child(ui)

	var session: Node = root.get_node("RouteSession")
	ui.set_pick_mode_start()
	ui._on_map_node_clicked("gerbang_depan_its")
	ui.set_pick_mode_destination()
	ui._on_map_node_clicked("gerbang_depan_its")
	assert_eq(ui.get_selected_destinations().size(), 0, "Start node cannot be added as destination")

	ui._on_map_node_clicked("k1_mart")
	assert_eq(ui.get_selected_destinations().size(), 1, "Clicking destination adds it")
	ui._on_map_node_clicked("k1_mart")
	assert_eq(ui.get_selected_destinations().size(), 0, "Clicking selected destination toggles it off")
	assert_true(ui.is_start_3d_disabled(), "Start 3D must be disabled with zero destinations")

	ui._on_map_node_clicked("k1_mart")
	ui._on_map_node_clicked("tower_2")
	ui.set_route_mode(Pathfinder.RouteMode.SEQUENTIAL)
	assert_true(not ui.is_start_3d_disabled(), "Start 3D must be enabled with valid route")
	assert_true(session.has_valid_route(), "Session must hold valid route")
	assert_true(ui.get_route_summary_text().contains("km") and ui.get_route_summary_text().contains("Total"), "Summary must show km and Total")

	ui.set_route_mode(Pathfinder.RouteMode.NEAREST_NEIGHBOR)
	assert_eq(int(session.active_route["mode"]), int(Pathfinder.RouteMode.NEAREST_NEIGHBOR), "Mode switch updates RouteSession")

	ui.queue_free()
	session.clear()
	_test_completed = true


func test_motorbike_physics() -> void:
	var scene_res: PackedScene = load("res://scenes/motorbike.tscn")
	assert_true(scene_res != null, "motorbike.tscn must load")
	var bike := scene_res.instantiate()
	root.add_child(bike)

	bike.apply_drive_input(1.0, 0.0, false, 0.5)
	var speed_after_accel: float = Vector2(bike.velocity.x, bike.velocity.z).length()
	assert_true(speed_after_accel > 1.0, "Throttle must accelerate motorbike")

	var yaw_before: float = bike.rotation.y
	bike.apply_drive_input(0.0, 1.0, false, 0.25)
	assert_true(absf(bike.rotation.y - yaw_before) > 0.05, "Steering while moving must rotate yaw")
	assert_true(bike.visual_pivot.rotation.z > 0.0, "Left turn must lean visual pivot left (+Z)")

	var speed_before_brake: float = Vector2(bike.velocity.x, bike.velocity.z).length()
	bike.apply_drive_input(0.0, 0.0, true, 0.2)
	var speed_after_brake: float = Vector2(bike.velocity.x, bike.velocity.z).length()
	assert_true(speed_after_brake < speed_before_brake, "Braking must reduce speed")

	var fwd: Vector2 = bike.get_forward_xz()
	assert_true(is_equal_approx(fwd.length(), 1.0), "get_forward_xz must return unit Vector2")

	bike.queue_free()
	_test_completed = true


func test_world_3d_coordination() -> void:
	var session: Node = root.get_node("RouteSession")
	session.set_route("gerbang_depan_its", PackedStringArray(["k1_mart", "tower_2"]), Pathfinder.RouteMode.SEQUENTIAL)

	var scene_res: PackedScene = load("res://scenes/world_3d.tscn")
	assert_true(scene_res != null, "world_3d.tscn must load")
	var world := scene_res.instantiate()
	root.add_child(world)

	var anchors := world.get_node("LocationAnchors")
	for nid in GraphData.NODES.keys():
		assert_true(anchors.get_node_or_null(String(nid)) is Marker3D, "Missing Marker3D anchor: " + String(nid))

	var start_anchor: Marker3D = anchors.get_node("gerbang_depan_its")
	var bike: Node3D = world.get_node("Motorbike")
	assert_true(bike.global_position.distance_to(start_anchor.global_position) < 1.5, "Motorbike must spawn at start anchor")

	var minimap_panel: Control = world.get_node("HUD/MinimapPanel")
	var minimap: Map2DCanvas = world.get_node("HUD/MinimapPanel/MinimapCanvas")
	assert_true(minimap_panel.position.x <= 32.0 and minimap_panel.position.y <= 32.0, "Minimap must be in top-left corner")
	assert_true(not minimap.interactive and minimap.show_player, "Minimap must be non-interactive with player marker")
	assert_true(bool(minimap.active_route.get("reachable", false)), "Minimap must receive active route")

	assert_eq(world.get_current_target_id(), "k1_mart", "First stop must be k1_mart")
	assert_true(not world.try_reach_checkpoint("tower_2"), "Out-of-order checkpoint must be ignored")
	assert_true(world.try_reach_checkpoint("k1_mart"), "Current checkpoint must succeed")
	assert_eq(world.get_current_target_id(), "tower_2", "Next stop must advance to tower_2")
	assert_true(world.try_reach_checkpoint("tower_2"), "Final checkpoint must succeed")
	assert_true(world.get_node("HUD/CompletionPanel").visible, "CompletionPanel must show on route finish")
	assert_true(world.get_node("HUD/ObjectivePanel/Margin/VBox/ObjectiveLabel").text.contains("tercapai"), "ObjectiveLabel must update on completion")

	world.queue_free()
	session.clear()
	_test_completed = true


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var tests := [
		["test_graph_data", Callable(self, "test_graph_data")],
		["test_pathfinder_modes", Callable(self, "test_pathfinder_modes")],
		["test_coord_mapper", Callable(self, "test_coord_mapper")],
		["test_map_selection_state", Callable(self, "test_map_selection_state")],
		["test_motorbike_physics", Callable(self, "test_motorbike_physics")],
		["test_world_3d_coordination", Callable(self, "test_world_3d_coordination")],
	]
	for entry in tests:
		var before := _failures.size()
		_test_completed = false
		entry[1].call()
		if not _test_completed:
			_failures.append(String(entry[0]) + " aborted before completion")
		if _failures.size() == before:
			print("PASS: ", entry[0])
		else:
			print("FAIL: ", entry[0])

	if _failures.is_empty():
		print("ALL TESTS PASSED (", tests.size(), "/", tests.size(), ")")
		quit(0)
	else:
		printerr("TESTS FAILED: ", _failures.size(), " assertion(s) failed")
		quit(1)
	return true
