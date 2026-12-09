class_name GraphData
extends RefCounted

const REFERENCE_ASPECT := 4447.0 / 3288.0

const NODES := {
	"gerbang_depan_its": {
		"id": "gerbang_depan_its",
		"label": "Gerbang depan ITS",
		"uv": Vector2(0.132, 0.133),
	},
	"manarul": {
		"id": "manarul",
		"label": "Manarul",
		"uv": Vector2(0.448, 0.200),
	},
	"kantin_pusat": {
		"id": "kantin_pusat",
		"label": "Kantin Pusat",
		"uv": Vector2(0.852, 0.200),
	},
	"asrama_its": {
		"id": "asrama_its",
		"label": "Asrama ITS",
		"uv": Vector2(0.132, 0.866),
	},
	"k1_mart": {
		"id": "k1_mart",
		"label": "K1 Mart",
		"uv": Vector2(0.391, 0.658),
	},
	"tower_1": {
		"id": "tower_1",
		"label": "Tower 1",
		"uv": Vector2(0.614, 0.491),
	},
	"tower_2": {
		"id": "tower_2",
		"label": "Tower 2",
		"uv": Vector2(0.852, 0.491),
	},
	"kkp": {
		"id": "kkp",
		"label": "KKP",
		"uv": Vector2(0.852, 0.813),
	},
}

const EDGES := [
	{
		"id": "gerbang_depan_its__manarul",
		"a": "gerbang_depan_its",
		"b": "manarul",
		"weight_km": 0.95,
		"label": "0,95 km",
		"label_uv": Vector2(0.355, 0.088),
		"uv_points": [Vector2(0.172, 0.107), Vector2(0.448, 0.107), Vector2(0.448, 0.146)],
	},
	{
		"id": "gerbang_depan_its__asrama_its",
		"a": "gerbang_depan_its",
		"b": "asrama_its",
		"weight_km": 1.4,
		"label": "1,4 km",
		"label_uv": Vector2(0.082, 0.560),
		"uv_points": [Vector2(0.132, 0.187), Vector2(0.132, 0.812)],
	},
	{
		"id": "gerbang_depan_its__k1_mart",
		"a": "gerbang_depan_its",
		"b": "k1_mart",
		"weight_km": 1.0,
		"label": "1 km",
		"label_uv": Vector2(0.303, 0.373),
		"uv_points": [Vector2(0.132, 0.187), Vector2(0.132, 0.397), Vector2(0.391, 0.397), Vector2(0.391, 0.604)],
	},
	{
		"id": "asrama_its__k1_mart",
		"a": "asrama_its",
		"b": "k1_mart",
		"weight_km": 0.65,
		"label": "0,65 km",
		"label_uv": Vector2(0.303, 0.625),
		"uv_points": [Vector2(0.172, 0.866), Vector2(0.261, 0.866), Vector2(0.261, 0.658), Vector2(0.351, 0.658)],
	},
	{
		"id": "manarul__kantin_pusat",
		"a": "manarul",
		"b": "kantin_pusat",
		"weight_km": 0.6,
		"label": "0,6 km (dari manarul)",
		"label_uv": Vector2(0.675, 0.175),
		"uv_points": [Vector2(0.488, 0.200), Vector2(0.812, 0.200)],
	},
	{
		"id": "tower_1__kantin_pusat",
		"a": "tower_1",
		"b": "kantin_pusat",
		"weight_km": 0.14,
		"label": "0,14 km (dari tw 1)",
		"label_uv": Vector2(0.706, 0.228),
		"uv_points": [Vector2(0.614, 0.437), Vector2(0.614, 0.200), Vector2(0.812, 0.200)],
	},
	{
		"id": "manarul__tower_1",
		"a": "manarul",
		"b": "tower_1",
		"weight_km": 0.5,
		"label": "0,5 km",
		"label_uv": Vector2(0.511, 0.463),
		"uv_points": [Vector2(0.448, 0.254), Vector2(0.448, 0.491), Vector2(0.574, 0.491)],
	},
	{
		"id": "k1_mart__tower_1",
		"a": "k1_mart",
		"b": "tower_1",
		"weight_km": 0.24,
		"label": "0,24 km",
		"label_uv": Vector2(0.522, 0.630),
		"uv_points": [Vector2(0.431, 0.658), Vector2(0.614, 0.658), Vector2(0.614, 0.545)],
	},
	{
		"id": "tower_1__tower_2",
		"a": "tower_1",
		"b": "tower_2",
		"weight_km": 0.45,
		"label": "0,45 km",
		"label_uv": Vector2(0.733, 0.463),
		"uv_points": [Vector2(0.654, 0.491), Vector2(0.812, 0.491)],
	},
	{
		"id": "kantin_pusat__tower_2",
		"a": "kantin_pusat",
		"b": "tower_2",
		"weight_km": 0.55,
		"label": "0,55 km",
		"label_uv": Vector2(0.910, 0.345),
		"uv_points": [Vector2(0.852, 0.254), Vector2(0.852, 0.437)],
	},
	{
		"id": "tower_2__kkp",
		"a": "tower_2",
		"b": "kkp",
		"weight_km": 0.65,
		"label": "0,65 km",
		"label_uv": Vector2(0.910, 0.652),
		"uv_points": [Vector2(0.852, 0.545), Vector2(0.852, 0.759)],
	},
	{
		"id": "k1_mart__kkp",
		"a": "k1_mart",
		"b": "kkp",
		"weight_km": 0.9,
		"label": "0,9 km",
		"label_uv": Vector2(0.622, 0.785),
		"uv_points": [Vector2(0.391, 0.712), Vector2(0.391, 0.813), Vector2(0.812, 0.813)],
	},
]


static func get_neighbors(node_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not NODES.has(node_id):
		return result
	for edge in EDGES:
		if edge["a"] == node_id:
			result.append({"node_id": edge["b"], "weight_km": edge["weight_km"], "edge": edge})
		elif edge["b"] == node_id:
			result.append({"node_id": edge["a"], "weight_km": edge["weight_km"], "edge": edge})
	return result


static func get_edge(a: String, b: String) -> Dictionary:
	for edge in EDGES:
		if (edge["a"] == a and edge["b"] == b) or (edge["a"] == b and edge["b"] == a):
			return edge
	return {}


static func get_edge_polyline_uv(a: String, b: String) -> PackedVector2Array:
	var edge := get_edge(a, b)
	if edge.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array(edge["uv_points"])
	if edge["a"] == b and edge["b"] == a:
		pts.reverse()
	return pts


static func get_node_label(node_id: String) -> String:
	if NODES.has(node_id):
		return String(NODES[node_id]["label"])
	return node_id
