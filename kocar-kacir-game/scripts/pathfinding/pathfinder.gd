class_name Pathfinder
extends RefCounted

enum RouteMode {
	SEQUENTIAL,
	NEAREST_NEIGHBOR,
}


static func shortest_path(
	start_id: String,
	goal_id: String,
	nodes: Dictionary = GraphData.NODES,
	edges: Array = GraphData.EDGES
) -> Dictionary:
	if not nodes.has(start_id) or not nodes.has(goal_id):
		return {"reachable": false, "nodes": PackedStringArray(), "distance_km": 0.0}

	if start_id == goal_id:
		return {"reachable": true, "nodes": PackedStringArray([start_id]), "distance_km": 0.0}

	var adj := _build_adjacency(nodes, edges)
	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var unvisited: Array[String] = []

	for node_id in nodes.keys():
		var nid := String(node_id)
		dist[nid] = INF
		unvisited.append(nid)
	dist[start_id] = 0.0

	while not unvisited.is_empty():
		var current := ""
		var best_dist := INF
		for nid in unvisited:
			if dist[nid] < best_dist:
				best_dist = dist[nid]
				current = nid
		if current.is_empty() or best_dist == INF:
			break
		unvisited.erase(current)
		if current == goal_id:
			break

		var neighbors: Array = adj.get(current, [])
		for nb in neighbors:
			var nb_id := String(nb["node_id"])
			if not unvisited.has(nb_id):
				continue
			var alt := float(dist[current]) + float(nb["weight_km"])
			if alt < float(dist[nb_id]):
				dist[nb_id] = alt
				prev[nb_id] = current

	if float(dist.get(goal_id, INF)) == INF:
		return {"reachable": false, "nodes": PackedStringArray(), "distance_km": 0.0}

	var path: Array[String] = []
	var step := goal_id
	while not step.is_empty():
		path.append(step)
		if step == start_id:
			break
		step = String(prev.get(step, ""))
	path.reverse()

	return {
		"reachable": true,
		"nodes": PackedStringArray(path),
		"distance_km": float(dist[goal_id]),
	}


static func compute_route(
	start_id: String,
	dest_ids: PackedStringArray,
	mode: int,
	nodes: Dictionary = GraphData.NODES,
	edges: Array = GraphData.EDGES
) -> Dictionary:
	var targets := _filter_targets(start_id, dest_ids, nodes)
	if not nodes.has(start_id) or targets.is_empty():
		return _unreachable_route(start_id, mode)

	var legs: Array[Dictionary] = []
	var visit_order := PackedStringArray()
	var full_node_path := PackedStringArray([start_id])
	var total_distance_km := 0.0
	var current := start_id

	if mode == RouteMode.SEQUENTIAL:
		for target in targets:
			var leg_res := shortest_path(current, target, nodes, edges)
			if not leg_res["reachable"]:
				return _unreachable_route(start_id, mode)
			legs.append({
				"from": current,
				"to": target,
				"nodes": leg_res["nodes"],
				"distance_km": leg_res["distance_km"],
			})
			visit_order.append(target)
			_append_leg_nodes(full_node_path, leg_res["nodes"])
			total_distance_km += float(leg_res["distance_km"])
			current = target
	else:
		var remaining: Array[String] = targets.duplicate()
		while not remaining.is_empty():
			var best_target := ""
			var best_leg: Dictionary = {}
			var best_dist := INF
			for candidate in remaining:
				var leg_res := shortest_path(current, candidate, nodes, edges)
				if leg_res["reachable"] and float(leg_res["distance_km"]) < best_dist:
					best_dist = float(leg_res["distance_km"])
					best_target = candidate
					best_leg = leg_res
			if best_target.is_empty():
				return _unreachable_route(start_id, mode)
			legs.append({
				"from": current,
				"to": best_target,
				"nodes": best_leg["nodes"],
				"distance_km": best_leg["distance_km"],
			})
			visit_order.append(best_target)
			_append_leg_nodes(full_node_path, best_leg["nodes"])
			total_distance_km += float(best_leg["distance_km"])
			remaining.erase(best_target)
			current = best_target

	return {
		"reachable": true,
		"mode": mode,
		"start_id": start_id,
		"visit_order": visit_order,
		"legs": legs,
		"full_node_path": full_node_path,
		"total_distance_km": total_distance_km,
	}


static func _build_adjacency(nodes: Dictionary, edges: Array) -> Dictionary:
	var adj: Dictionary = {}
	for node_id in nodes.keys():
		adj[String(node_id)] = []
	for edge in edges:
		var a := String(edge.get("a", ""))
		var b := String(edge.get("b", ""))
		var w := float(edge.get("weight_km", 0.0))
		if adj.has(a) and adj.has(b):
			adj[a].append({"node_id": b, "weight_km": w})
			adj[b].append({"node_id": a, "weight_km": w})
	return adj


static func _filter_targets(start_id: String, dest_ids: PackedStringArray, nodes: Dictionary) -> Array[String]:
	var seen: Dictionary = {}
	var filtered: Array[String] = []
	for raw_id in dest_ids:
		var did := String(raw_id)
		if did == start_id or not nodes.has(did) or seen.has(did):
			continue
		seen[did] = true
		filtered.append(did)
	return filtered


static func _append_leg_nodes(full_path: PackedStringArray, leg_nodes: PackedStringArray) -> void:
	for i in range(1, leg_nodes.size()):
		full_path.append(leg_nodes[i])


static func _unreachable_route(start_id: String, mode: int) -> Dictionary:
	return {
		"reachable": false,
		"mode": mode,
		"start_id": start_id,
		"visit_order": PackedStringArray(),
		"legs": [],
		"full_node_path": PackedStringArray(),
		"total_distance_km": 0.0,
	}
