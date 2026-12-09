extends SceneTree

var _failures: Array[String] = []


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


func _initialize() -> void:
	var tests := [
		["test_graph_data", Callable(self, "test_graph_data")],
		["test_pathfinder_modes", Callable(self, "test_pathfinder_modes")],
	]
	for entry in tests:
		var before := _failures.size()
		entry[1].call()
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
