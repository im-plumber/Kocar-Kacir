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


func _initialize() -> void:
	var tests := [
		["test_graph_data", Callable(self, "test_graph_data")],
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
