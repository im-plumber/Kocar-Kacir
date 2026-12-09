class_name CampusGraph
extends RefCounted

const NODES := {
	"gerbang_its": {
		"name": "Gerbang depan ITS",
		"pos_2d": Vector2(0.13, 0.125),
	},
	"manarul": {
		"name": "Manarul",
		"pos_2d": Vector2(0.45, 0.205),
	},
	"kantin_pusat": {
		"name": "Kantin Pusat",
		"pos_2d": Vector2(0.85, 0.205),
	},
	"asrama_its": {
		"name": "Asrama ITS",
		"pos_2d": Vector2(0.13, 0.87),
	},
	"k1_mart": {
		"name": "K1 Mart",
		"pos_2d": Vector2(0.39, 0.66),
	},
	"tower_1": {
		"name": "Tower 1",
		"pos_2d": Vector2(0.61, 0.49),
	},
	"tower_2": {
		"name": "Tower 2",
		"pos_2d": Vector2(0.85, 0.49),
	},
	"kkp": {
		"name": "KKP",
		"pos_2d": Vector2(0.85, 0.81),
	},
}

const EDGES := [
	{
		"a": "gerbang_its",
		"b": "manarul",
		"weight": 0.95,
		"label": "0,95 km",
		"label_pos": Vector2(0.36, 0.095),
		"waypoints_2d": [Vector2(0.17, 0.125), Vector2(0.45, 0.125), Vector2(0.45, 0.15)],
	},
	{
		"a": "gerbang_its",
		"b": "asrama_its",
		"weight": 1.4,
		"label": "1,4 km",
		"label_pos": Vector2(0.08, 0.50),
		"waypoints_2d": [Vector2(0.13, 0.18), Vector2(0.13, 0.815)],
	},
	{
		"a": "gerbang_its",
		"b": "k1_mart",
		"weight": 1.0,
		"label": "1 km",
		"label_pos": Vector2(0.30, 0.365),
		"waypoints_2d": [Vector2(0.13, 0.18), Vector2(0.13, 0.395), Vector2(0.39, 0.395), Vector2(0.39, 0.605)],
	},
	{
		"a": "manarul",
		"b": "kantin_pusat",
		"weight": 0.6,
		"label": "0,6 km (dari manarul)",
		"label_pos": Vector2(0.68, 0.17),
		"waypoints_2d": [Vector2(0.49, 0.205), Vector2(0.81, 0.205)],
	},
	{
		"a": "manarul",
		"b": "tower_1",
		"weight": 0.5,
		"label": "0,5 km",
		"label_pos": Vector2(0.51, 0.455),
		"waypoints_2d": [Vector2(0.45, 0.26), Vector2(0.45, 0.49), Vector2(0.57, 0.49)],
	},
	{
		"a": "tower_1",
		"b": "kantin_pusat",
		"weight": 0.14,
		"label": "0,14 km (dari tw 1)",
		"label_pos": Vector2(0.71, 0.235),
		"waypoints_2d": [Vector2(0.61, 0.435), Vector2(0.61, 0.205), Vector2(0.81, 0.205)],
	},
	{
		"a": "kantin_pusat",
		"b": "tower_2",
		"weight": 0.55,
		"label": "0,55 km",
		"label_pos": Vector2(0.91, 0.34),
		"waypoints_2d": [Vector2(0.85, 0.26), Vector2(0.85, 0.435)],
	},
	{
		"a": "asrama_its",
		"b": "k1_mart",
		"weight": 0.65,
		"label": "0,65 km",
		"label_pos": Vector2(0.305, 0.625),
		"waypoints_2d": [Vector2(0.17, 0.87), Vector2(0.26, 0.87), Vector2(0.26, 0.66), Vector2(0.35, 0.66)],
	},
	{
		"a": "k1_mart",
		"b": "tower_1",
		"weight": 0.24,
		"label": "0,24 km",
		"label_pos": Vector2(0.52, 0.625),
		"waypoints_2d": [Vector2(0.43, 0.66), Vector2(0.61, 0.66), Vector2(0.61, 0.545)],
	},
	{
		"a": "k1_mart",
		"b": "kkp",
		"weight": 0.9,
		"label": "0,9 km",
		"label_pos": Vector2(0.62, 0.775),
		"waypoints_2d": [Vector2(0.39, 0.715), Vector2(0.39, 0.81), Vector2(0.81, 0.81)],
	},
	{
		"a": "tower_1",
		"b": "tower_2",
		"weight": 0.45,
		"label": "0,45 km",
		"label_pos": Vector2(0.73, 0.455),
		"waypoints_2d": [Vector2(0.65, 0.49), Vector2(0.81, 0.49)],
	},
	{
		"a": "tower_2",
		"b": "kkp",
		"weight": 0.65,
		"label": "0,65 km",
		"label_pos": Vector2(0.91, 0.65),
		"waypoints_2d": [Vector2(0.85, 0.545), Vector2(0.85, 0.755)],
	},
]


static func build_adjacency() -> Dictionary:
	var adj := {}
	for id in NODES.keys():
		adj[id] = []
	for edge in EDGES:
		var a: String = edge["a"]
		var b: String = edge["b"]
		var w: float = edge["weight"]
		adj[a].append({"to": b, "weight": w})
		adj[b].append({"to": a, "weight": w})
	return adj


static func get_node_name(node_id: String) -> String:
	if NODES.has(node_id):
		return NODES[node_id]["name"]
	return node_id


static func find_edge_waypoints_2d(from_id: String, to_id: String) -> Array:
	for edge in EDGES:
		if edge["a"] == from_id and edge["b"] == to_id:
			return edge["waypoints_2d"].duplicate()
		if edge["b"] == from_id and edge["a"] == to_id:
			var rev: Array = edge["waypoints_2d"].duplicate()
			rev.reverse()
			return rev
	return []


static func dijkstra(start_id: String, target_id: String, adjacency_override: Dictionary = {}) -> Dictionary:
	var adj: Dictionary = adjacency_override if not adjacency_override.is_empty() else build_adjacency()
	if not adj.has(start_id) or not adj.has(target_id):
		return {"ok": false, "path": [], "segments": [], "distance": 0.0}
	if start_id == target_id:
		return {"ok": true, "path": [start_id], "segments": [], "distance": 0.0}

	var dist := {}
	var prev := {}
	var unvisited := {}
	for node_id in adj.keys():
		dist[node_id] = INF
		prev[node_id] = ""
		unvisited[node_id] = true
	dist[start_id] = 0.0

	while not unvisited.is_empty():
		var current := ""
		var best_dist := INF
		for node_id in unvisited.keys():
			if dist[node_id] < best_dist:
				best_dist = dist[node_id]
				current = node_id
		if current == "" or current == target_id or best_dist == INF:
			break
		unvisited.erase(current)

		for neighbor in adj[current]:
			var next_id: String = neighbor["to"]
			if not unvisited.has(next_id):
				continue
			var alt: float = dist[current] + float(neighbor["weight"])
			if alt < dist[next_id]:
				dist[next_id] = alt
				prev[next_id] = current

	if dist[target_id] == INF:
		return {"ok": false, "path": [], "segments": [], "distance": 0.0}

	var path: Array[String] = []
	var step := target_id
	while step != "":
		path.push_front(step)
		step = prev[step]

	var segments: Array[Dictionary] = []
	for i in range(path.size() - 1):
		var u: String = path[i]
		var v: String = path[i + 1]
		var w := 0.0
		for neighbor in adj[u]:
			if neighbor["to"] == v:
				w = float(neighbor["weight"])
				break
		segments.append({"from": u, "to": v, "distance": w})

	return {
		"ok": true,
		"path": path,
		"segments": segments,
		"distance": float(dist[target_id]),
	}


static func _sanitize_destinations(start_id: String, destinations: Array, valid_nodes: Dictionary) -> Array[String]:
	var clean: Array[String] = []
	var seen := {}
	for item in destinations:
		var id := String(item)
		if id == start_id or not valid_nodes.has(id) or seen.has(id):
			continue
		seen[id] = true
		clean.append(id)
	return clean


static func solve_ordered(start_id: String, destinations: Array, adjacency_override: Dictionary = {}) -> Dictionary:
	var adj: Dictionary = adjacency_override if not adjacency_override.is_empty() else build_adjacency()
	if not adj.has(start_id):
		return _error_result("ordered", start_id, "Titik awal tidak valid.")
	var targets := _sanitize_destinations(start_id, destinations, adj)
	if targets.is_empty():
		return _error_result("ordered", start_id, "Pilih minimal satu titik tujuan selain titik awal.")

	var full_path: Array[String] = [start_id]
	var all_segments: Array[Dictionary] = []
	var total_dist := 0.0
	var current := start_id

	for dest in targets:
		var leg := dijkstra(current, dest, adj)
		if not leg["ok"]:
			return _error_result("ordered", start_id, "Jalur ke %s tidak ditemukan." % get_node_name(dest))
		var leg_path: Array = leg["path"]
		for i in range(1, leg_path.size()):
			full_path.append(leg_path[i])
		for seg in leg["segments"]:
			all_segments.append(seg)
		total_dist += float(leg["distance"])
		current = dest

	return {
		"ok": true,
		"mode": "ordered",
		"start_id": start_id,
		"visit_order": targets,
		"full_node_path": full_path,
		"segments": all_segments,
		"total_distance": total_dist,
		"error": "",
	}


static func solve_nearest(start_id: String, destinations: Array, adjacency_override: Dictionary = {}) -> Dictionary:
	var adj: Dictionary = adjacency_override if not adjacency_override.is_empty() else build_adjacency()
	if not adj.has(start_id):
		return _error_result("nearest", start_id, "Titik awal tidak valid.")
	var remaining := _sanitize_destinations(start_id, destinations, adj)
	if remaining.is_empty():
		return _error_result("nearest", start_id, "Pilih minimal satu titik tujuan selain titik awal.")

	var visit_order: Array[String] = []
	var full_path: Array[String] = [start_id]
	var all_segments: Array[Dictionary] = []
	var total_dist := 0.0
	var current := start_id

	while not remaining.is_empty():
		var best_dest := ""
		var best_leg := {}
		var best_dist := INF
		for candidate in remaining:
			var leg := dijkstra(current, candidate, adj)
			if not leg["ok"]:
				continue
			var d := float(leg["distance"])
			if d < best_dist - 0.00001 or (is_equal_approx(d, best_dist) and (best_dest == "" or candidate < best_dest)):
				best_dist = d
				best_dest = candidate
				best_leg = leg
		if best_dest == "":
			return _error_result("nearest", start_id, "Salah satu tujuan tidak dapat dijangkau.")
		visit_order.append(best_dest)
		var leg_path: Array = best_leg["path"]
		for i in range(1, leg_path.size()):
			full_path.append(leg_path[i])
		for seg in best_leg["segments"]:
			all_segments.append(seg)
		total_dist += best_dist
		remaining.erase(best_dest)
		current = best_dest

	return {
		"ok": true,
		"mode": "nearest",
		"start_id": start_id,
		"visit_order": visit_order,
		"full_node_path": full_path,
		"segments": all_segments,
		"total_distance": total_dist,
		"error": "",
	}


static func _error_result(mode: String, start_id: String, message: String) -> Dictionary:
	return {
		"ok": false,
		"mode": mode,
		"start_id": start_id,
		"visit_order": [],
		"full_node_path": [],
		"segments": [],
		"total_distance": 0.0,
		"error": message,
	}
