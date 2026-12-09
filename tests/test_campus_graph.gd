extends SceneTree

func _initialize() -> void:
	var g := preload("res://scripts/graph/campus_graph.gd")
	assert(g.NODES.size() == 8, "Expected 8 campus nodes")
	assert(g.EDGES.size() == 12, "Expected 12 bidirectional edges")

	# Direct edge vs greedy trap check: Asrama ITS -> Gerbang depan ITS must be 1.4 km directly
	var d1: Dictionary = g.dijkstra("asrama_its", "gerbang_its")
	assert(d1["ok"] == true, "Expected ok for asrama_its -> gerbang_its")
	assert(d1["path"] == ["asrama_its", "gerbang_its"], "Expected direct path")
	assert(is_equal_approx(d1["distance"], 1.4), "Expected 1.4 km")

	# Multi-hop shortest path: Asrama ITS -> Tower 2 = 0.65 + 0.24 + 0.45 = 1.34 km
	var d2: Dictionary = g.dijkstra("asrama_its", "tower_2")
	assert(d2["ok"] == true, "Expected ok for asrama_its -> tower_2")
	assert(d2["path"] == ["asrama_its", "k1_mart", "tower_1", "tower_2"], "Expected 3-hop path")
	assert(is_equal_approx(d2["distance"], 1.34), "Expected 1.34 km")

	# Kantin Pusat <-> Tower 1 = 0.14 km
	var d3: Dictionary = g.dijkstra("kantin_pusat", "tower_1")
	assert(d3["ok"] == true)
	assert(d3["path"] == ["kantin_pusat", "tower_1"])
	assert(is_equal_approx(d3["distance"], 0.14))

	# Mode 1: Ordered (Manarul -> KKP -> Gerbang depan ITS)
	# Manarul -> KKP = Manarul->Tower1(0.5) + Tower1->Tower2(0.45) + Tower2->KKP(0.65) = 1.60
	# KKP -> Gerbang = KKP->K1Mart(0.9) + K1Mart->Gerbang(1.0) = 1.90
	var ordered: Dictionary = g.solve_ordered("manarul", ["kkp", "gerbang_its"])
	assert(ordered["ok"] == true)
	assert(ordered["visit_order"] == ["kkp", "gerbang_its"])
	assert(ordered["full_node_path"] == ["manarul", "tower_1", "tower_2", "kkp", "k1_mart", "gerbang_its"])
	assert(ordered["segments"].size() == 5)
	assert(is_equal_approx(ordered["total_distance"], 3.50))

	# Mode 2: Greedy Nearest-Neighbor from Manarul visiting [kkp, gerbang_its]
	# From Manarul: gerbang_its = 0.95, kkp = 1.60 -> picks gerbang_its first!
	# From gerbang_its: kkp = 1.0 + 0.9 = 1.90
	var nearest: Dictionary = g.solve_nearest("manarul", ["kkp", "gerbang_its"])
	assert(nearest["ok"] == true)
	assert(nearest["visit_order"] == ["gerbang_its", "kkp"])
	assert(nearest["full_node_path"] == ["manarul", "gerbang_its", "k1_mart", "kkp"])
	assert(is_equal_approx(nearest["total_distance"], 2.85))

	# Review Focus: Deterministic alphabetical ID tie-break in Mode 2
	var tie_adj := {
		"a": [{"to": "z", "weight": 1.0}, {"to": "b", "weight": 1.0}],
		"b": [{"to": "a", "weight": 1.0}],
		"z": [{"to": "a", "weight": 1.0}],
	}
	var tie_res: Dictionary = g.solve_nearest("a", ["z", "b"], tie_adj)
	assert(tie_res["ok"] == true)
	assert(tie_res["visit_order"] == ["b", "z"], "Expected alphabetical tie-break b before z")

	# Real-graph equal-distance tie-break: Manarul -> gerbang_its (0.95) vs tower_2 (0.5 + 0.45 = 0.95)
	var real_tie: Dictionary = g.solve_nearest("manarul", ["tower_2", "gerbang_its"])
	assert(real_tie["ok"] == true)
	assert(real_tie["visit_order"] == ["gerbang_its", "tower_2"], "Expected alphabetical tie-break gerbang_its before tower_2")

	# Invalid inputs: empty destinations & start filtered/rejected safely
	var empty_res: Dictionary = g.solve_ordered("manarul", [])
	assert(empty_res["ok"] == false)

	var only_start: Dictionary = g.solve_nearest("manarul", ["manarul"])
	assert(only_start["ok"] == false)

	var dedup_res: Dictionary = g.solve_ordered("manarul", ["tower_1", "tower_1"])
	assert(dedup_res["ok"] == true)
	assert(dedup_res["visit_order"] == ["tower_1"])

	print("ALL CAMPUS GRAPH TESTS PASSED")
	quit(0)
