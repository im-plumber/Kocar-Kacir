class_name MapCanvas
extends Control

signal node_clicked(node_id: String)

const MAP_ASPECT := 1.38
const BOX_NORM_SIZE := Vector2(0.08, 0.11)

var _start_id: String = ""
var _destinations: Array[String] = []
var _mode: String = "ordered"
var _route_path: Array[String] = []
var _visit_order: Array[String] = []
var _hovered_id: String = ""
var _node_rects: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


func set_selection_state(start_id: String, destinations: Array, mode: String) -> void:
	_start_id = start_id
	_destinations.clear()
	for d in destinations:
		_destinations.append(String(d))
	_mode = mode
	queue_redraw()


func set_route_overlay(full_node_path: Array, visit_order: Array) -> void:
	_route_path.clear()
	for n in full_node_path:
		_route_path.append(String(n))
	_visit_order.clear()
	for v in visit_order:
		_visit_order.append(String(v))
	queue_redraw()


func clear_overlay() -> void:
	_route_path.clear()
	_visit_order.clear()
	queue_redraw()


func _get_map_rect() -> Rect2:
	var pad := 18.0
	var avail := Vector2(maxf(size.x - pad * 2.0, 100.0), maxf(size.y - pad * 2.0, 100.0))
	var target_w := avail.x
	var target_h := target_w / MAP_ASPECT
	if target_h > avail.y:
		target_h = avail.y
		target_w = target_h * MAP_ASPECT
	var origin := (size - Vector2(target_w, target_h)) * 0.5
	return Rect2(origin, Vector2(target_w, target_h))


func _to_screen(norm: Vector2, map_rect: Rect2) -> Vector2:
	return map_rect.position + Vector2(norm.x * map_rect.size.x, norm.y * map_rect.size.y)


func _build_rounded_polyline(pts: Array, radius: float) -> PackedVector2Array:
	if pts.size() < 2:
		return PackedVector2Array(pts)
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in range(1, pts.size() - 1):
		var p_prev: Vector2 = pts[i - 1]
		var p_curr: Vector2 = pts[i]
		var p_next: Vector2 = pts[i + 1]
		var v1 := p_prev - p_curr
		var v2 := p_next - p_curr
		var len1 := v1.length()
		var len2 := v2.length()
		var r := minf(radius, minf(len1, len2) * 0.45)
		if r < 1.0:
			out.append(p_curr)
			continue
		var a := p_curr + v1.normalized() * r
		var b := p_curr + v2.normalized() * r
		for step in range(7):
			var t := float(step) / 6.0
			var q := a.lerp(p_curr, t).lerp(p_curr.lerp(b, t), t)
			out.append(q)
	out.append(pts[pts.size() - 1])
	return out


func _draw_arrow_at(pos: Vector2, dir: Vector2, color: Color, arrow_size: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var f := dir.normalized()
	var n := Vector2(-f.y, f.x)
	var tip := pos + f * arrow_size
	var left := pos - f * (arrow_size * 0.65) + n * (arrow_size * 0.55)
	var right := pos - f * (arrow_size * 0.65) - n * (arrow_size * 0.55)
	draw_colored_polygon(PackedVector2Array([tip, left, right]), color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFFFF"))
	var map_rect := _get_map_rect()
	var corner_r := clampf(map_rect.size.x * 0.014, 6.0, 18.0)
	var font := ThemeDB.fallback_font
	var label_size := int(clampf(map_rect.size.x * 0.017, 11.0, 20.0))

	# 1. Draw base orthogonal edges and distance labels matching graph game kocar-kacir.png
	for edge in CampusGraph.EDGES:
		var screen_pts: Array = []
		for p in edge["waypoints_2d"]:
			screen_pts.append(_to_screen(p, map_rect))
		var poly := _build_rounded_polyline(screen_pts, corner_r)
		draw_polyline(poly, Color("#7A7A7A"), 2.4, true)

		var lbl_pos := _to_screen(edge["label_pos"], map_rect)
		var lbl_text: String = edge["label"]
		var text_sz := font.get_string_size(lbl_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size)
		draw_string(font, lbl_pos - Vector2(text_sz.x * 0.5, -text_sz.y * 0.3), lbl_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, Color("#111827"))

	# 2. Draw static route overlay if computed
	if _route_path.size() >= 2:
		var seen_edges := {}
		for i in range(_route_path.size() - 1):
			var u: String = _route_path[i]
			var v: String = _route_path[i + 1]
			var wps: Array = CampusGraph.find_edge_waypoints_2d(u, v)
			if wps.is_empty():
				continue
			var key := u + "|" + v if u < v else v + "|" + u
			var pass_count: int = seen_edges.get(key, 0)
			seen_edges[key] = pass_count + 1

			var screen_pts: Array = []
			for p in wps:
				var sp := _to_screen(p, map_rect)
				if pass_count > 0:
					sp += Vector2(4.0, 4.0) * float(pass_count)
				screen_pts.append(sp)
			var poly := _build_rounded_polyline(screen_pts, corner_r)
			var col := Color("#0284C7") if pass_count == 0 else Color("#EA580C")
			draw_polyline(poly, col, 5.0, true)

			if poly.size() >= 2:
				var mid_idx := poly.size() / 2
				var dir := poly[mini(mid_idx + 1, poly.size() - 1)] - poly[maxi(mid_idx - 1, 0)]
				_draw_arrow_at(poly[mid_idx], dir, col, clampf(map_rect.size.x * 0.011, 7.0, 12.0))

	# 3. Draw 8 location boxes
	_node_rects.clear()
	var box_px := Vector2(maxf(BOX_NORM_SIZE.x * map_rect.size.x, 82.0), maxf(BOX_NORM_SIZE.y * map_rect.size.y, 56.0))
	var node_font_size := int(clampf(map_rect.size.x * 0.013, 10.0, 14.0))
	var badge_font_size := int(clampf(map_rect.size.x * 0.012, 9.0, 13.0))

	for node_id in CampusGraph.NODES.keys():
		var info: Dictionary = CampusGraph.NODES[node_id]
		var center := _to_screen(info["pos_2d"], map_rect)
		var rect := Rect2(center - box_px * 0.5, box_px)
		_node_rects[node_id] = rect

		var is_start := node_id == _start_id
		var dest_idx := _destinations.find(node_id)
		var visit_idx := _visit_order.find(node_id)
		var is_hover := node_id == _hovered_id

		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(4)
		style.set_border_width_all(2)
		if is_start:
			style.bg_color = Color("#DCFCE7")
			style.border_color = Color("#16A34A")
			style.set_border_width_all(3)
		elif dest_idx != -1:
			style.bg_color = Color("#DBEAFE")
			style.border_color = Color("#2563EB")
			style.set_border_width_all(3)
		elif is_hover:
			style.bg_color = Color("#F3F4F6")
			style.border_color = Color("#374151")
		else:
			style.bg_color = Color("#FFFFFF")
			style.border_color = Color("#6B7280")
		draw_style_box(style, rect)

		# Centered wrapped node title
		var node_name: String = info["name"]
		var text_rect := Rect2(rect.position + Vector2(4.0, 4.0), rect.size - Vector2(8.0, 8.0))
		var single_sz := font.get_string_size(node_name, HORIZONTAL_ALIGNMENT_LEFT, -1, node_font_size)
		if single_sz.x <= text_rect.size.x:
			draw_string(font, Vector2(text_rect.position.x, center.y + single_sz.y * 0.3), node_name, HORIZONTAL_ALIGNMENT_CENTER, text_rect.size.x, node_font_size, Color("#111827"))
		else:
			var words := node_name.split(" ")
			var wrapped := node_name
			if words.size() >= 3:
				wrapped = "%s\n%s %s" % [words[0], words[1], " ".join(words.slice(2))]
			elif words.size() == 2:
				wrapped = "%s\n%s" % [words[0], words[1]]
			var line_count := wrapped.count("\n") + 1
			var line_h := font.get_height(node_font_size)
			var block_top := center.y - float(line_count) * line_h * 0.5 + float(node_font_size) * 0.75
			draw_multiline_string(font, Vector2(text_rect.position.x, block_top), wrapped, HORIZONTAL_ALIGNMENT_CENTER, text_rect.size.x, node_font_size, 3, Color("#111827"))

		# Status badge (AWAL / order number / star)
		var badge_text := ""
		var badge_color := Color("#16A34A")
		if is_start:
			badge_text = "AWAL"
			badge_color = Color("#16A34A")
		elif visit_idx != -1:
			badge_text = "#%d" % (visit_idx + 1)
			badge_color = Color("#0284C7")
		elif dest_idx != -1:
			badge_text = "#%d" % (dest_idx + 1) if _mode == "ordered" else "TUJUAN"
			badge_color = Color("#2563EB")

		if badge_text != "":
			var b_sz := font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_font_size)
			var b_rect := Rect2(rect.position + Vector2(rect.size.x - b_sz.x - 14.0, -10.0), Vector2(b_sz.x + 12.0, b_sz.y + 6.0))
			var b_style := StyleBoxFlat.new()
			b_style.bg_color = badge_color
			b_style.set_corner_radius_all(6)
			draw_style_box(b_style, b_rect)
			draw_string(font, b_rect.position + Vector2(6.0, b_sz.y + 1.0), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_font_size, Color("#FFFFFF"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var new_hover := ""
		for node_id in _node_rects.keys():
			if (_node_rects[node_id] as Rect2).has_point(event.position):
				new_hover = node_id
				break
		if new_hover != _hovered_id:
			_hovered_id = new_hover
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for node_id in _node_rects.keys():
			if (_node_rects[node_id] as Rect2).has_point(event.position):
				node_clicked.emit(node_id)
				accept_event()
				return
