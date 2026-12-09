class_name Map2DCanvas
extends Control

signal node_clicked(node_id: String)

@export var interactive: bool = true
@export var show_player: bool = false

var start_id: String = ""
var selected_dest_ids: PackedStringArray = PackedStringArray()
var active_route: Dictionary = {}
var completed_stops: int = 0
var player_uv: Vector2 = Vector2(0.5, 0.5)
var player_angle: float = 0.0

var _hovered_node_id: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE


func set_map_state(
	new_start_id: String,
	new_dests: PackedStringArray,
	new_route: Dictionary,
	new_completed_stops: int = 0
) -> void:
	start_id = new_start_id
	selected_dest_ids = new_dests.duplicate()
	active_route = new_route
	completed_stops = new_completed_stops
	queue_redraw()


func set_player_pose(uv: Vector2, angle_rad: float) -> void:
	player_uv = uv
	player_angle = angle_rad
	queue_redraw()


func should_draw_node_titles() -> bool:
	return size.x >= 450.0


func build_rounded_polyline(pts: PackedVector2Array, corner_radius: float) -> PackedVector2Array:
	if pts.size() <= 2 or corner_radius <= 0.5:
		return pts

	var out := PackedVector2Array([pts[0]])
	const ARC_STEPS := 6

	for i in range(1, pts.size() - 1):
		var p_prev := pts[i - 1]
		var p_curr := pts[i]
		var p_next := pts[i + 1]
		var v_in := p_prev - p_curr
		var v_out := p_next - p_curr
		var len_in := v_in.length()
		var len_out := v_out.length()
		if len_in < 1.0 or len_out < 1.0:
			out.append(p_curr)
			continue

		var r := minf(corner_radius, minf(len_in, len_out) * 0.45)
		var start_pt := p_curr + v_in.normalized() * r
		var end_pt := p_curr + v_out.normalized() * r

		for s in range(ARC_STEPS + 1):
			var t := float(s) / float(ARC_STEPS)
			var omt := 1.0 - t
			var q := omt * omt * start_pt + 2.0 * omt * t * p_curr + t * t * end_pt
			out.append(q)

	out.append(pts[pts.size() - 1])
	return out


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseMotion:
		var hovered := _find_node_at(event.position)
		if hovered != _hovered_node_id:
			_hovered_node_id = hovered
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var clicked := _find_node_at(event.position)
		if not clicked.is_empty():
			node_clicked.emit(clicked)
			accept_event()


func _draw() -> void:
	var map_rect := _get_map_rect()
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE, true)

	var line_w := clampf(map_rect.size.x * 0.0032, 1.8, 4.0)
	var corner_r := clampf(map_rect.size.x * 0.022, 6.0, 26.0)
	var show_labels := should_draw_node_titles()

	# 1. Draw base road graph matching reference PNG
	for edge in GraphData.EDGES:
		var pts := _uv_array_to_screen(PackedVector2Array(edge["uv_points"]), map_rect)
		var rounded := build_rounded_polyline(pts, corner_r)
		draw_polyline(rounded, Color("#5E5E5E"), line_w, true)

	# 2. Draw highlighted active route
	if bool(active_route.get("reachable", false)):
		var route_color := Color("#1A73E8") if int(active_route.get("mode", 0)) == Pathfinder.RouteMode.SEQUENTIAL else Color("#F97316")
		var path_nodes := PackedStringArray(active_route.get("full_node_path", PackedStringArray()))
		var route_w := clampf(line_w * 2.2, 3.5, 8.0)
		for i in range(path_nodes.size() - 1):
			var seg_uv := GraphData.get_edge_polyline_uv(path_nodes[i], path_nodes[i + 1])
			if seg_uv.size() >= 2:
				var seg_pts := _uv_array_to_screen(seg_uv, map_rect)
				var seg_rounded := build_rounded_polyline(seg_pts, corner_r)
				draw_polyline(seg_rounded, route_color, route_w, true)
				_draw_direction_arrow(seg_rounded, route_color, route_w * 1.6)

	# 3. Draw edge distance labels (full 2D mode)
	var font := ThemeDB.fallback_font
	if show_labels and font != null:
		var label_size := clampi(int(map_rect.size.x * 0.017), 11, 20)
		for edge in GraphData.EDGES:
			var lpos := _uv_to_screen(edge["label_uv"], map_rect)
			var txt := String(edge["label"])
			var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, label_size)
			draw_string(font, lpos - Vector2(tsize.x * 0.5, -tsize.y * 0.3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, Color("#1F2937"))

	# 4. Draw 8 rectangular location boxes + selection/order badges
	var visit_order := PackedStringArray(active_route.get("visit_order", PackedStringArray()))
	for nid_var in GraphData.NODES.keys():
		var nid := String(nid_var)
		var rect := _get_node_rect(nid, map_rect)
		var fill := Color.WHITE
		var border := Color("#555555")
		var border_w := clampf(line_w * 0.9, 1.5, 3.0)

		if nid == start_id:
			fill = Color("#DCFCE7")
			border = Color("#16A34A")
			border_w *= 1.5
		elif selected_dest_ids.has(nid):
			fill = Color("#DBEAFE")
			border = Color("#2563EB")
			border_w *= 1.4
		elif nid == _hovered_node_id and interactive:
			fill = Color("#F3F4F6")

		_draw_rounded_box(rect, fill, border, border_w)

		if show_labels and font != null:
			var node_font_size := clampi(int(map_rect.size.x * 0.0115), 7, 13)
			var title := String(GraphData.NODES[nid]["label"])
			_draw_centered_multiline(font, rect, title, node_font_size, Color("#111827"))

		# Order / start badges
		var badge_r := clampf(rect.size.y * 0.20, 7.0, 14.0)
		if nid == start_id:
			_draw_badge(rect.position + Vector2(rect.size.x - badge_r * 0.5, badge_r * 0.5), badge_r, Color("#16A34A"), "S", font)
		else:
			var order_labels: PackedStringArray = []
			var is_done := false
			for idx in range(visit_order.size()):
				if visit_order[idx] == nid:
					order_labels.append(str(idx + 1))
					if idx < completed_stops:
						is_done = true
			if not order_labels.is_empty():
				var badge_col := Color("#16A34A") if is_done else Color("#EA580C")
				_draw_badge(
					rect.position + Vector2(rect.size.x - badge_r * 0.5, badge_r * 0.5),
					badge_r,
					badge_col,
					",".join(order_labels),
					font
				)

	# 5. Draw player marker on minimap
	if show_player:
		var p_pos := _uv_to_screen(player_uv, map_rect)
		var r := clampf(map_rect.size.x * 0.030, 7.0, 12.0)
		var dir := Vector2(cos(player_angle), sin(player_angle))
		var perp := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([
			p_pos + dir * r * 1.35,
			p_pos - dir * r * 0.75 + perp * r * 0.85,
			p_pos - dir * r * 0.35,
			p_pos - dir * r * 0.75 - perp * r * 0.85,
		])
		draw_colored_polygon(tri, Color("#DC2626"))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color.WHITE, 1.5, true)


func _get_map_rect() -> Rect2:
	var pad := 12.0 if size.x >= 450.0 else 6.0
	var avail := (size - Vector2(pad * 2.0, pad * 2.0)).max(Vector2(10.0, 10.0))
	var aspect := GraphData.REFERENCE_ASPECT
	var w := avail.x
	var h := w / aspect
	if h > avail.y:
		h = avail.y
		w = h * aspect
	var origin := (size - Vector2(w, h)) * 0.5
	return Rect2(origin, Vector2(w, h))


func _uv_to_screen(uv: Vector2, map_rect: Rect2) -> Vector2:
	return map_rect.position + Vector2(uv.x * map_rect.size.x, uv.y * map_rect.size.y)


func _uv_array_to_screen(uvs: PackedVector2Array, map_rect: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(uvs.size())
	for i in range(uvs.size()):
		pts[i] = _uv_to_screen(uvs[i], map_rect)
	return pts


func _get_node_rect(node_id: String, map_rect: Rect2) -> Rect2:
	var center := _uv_to_screen(GraphData.NODES[node_id]["uv"], map_rect)
	var box_size := Vector2(map_rect.size.x * 0.080, map_rect.size.y * 0.108)
	return Rect2(center - box_size * 0.5, box_size)


func _find_node_at(pos: Vector2) -> String:
	var map_rect := _get_map_rect()
	for nid_var in GraphData.NODES.keys():
		var nid := String(nid_var)
		if _get_node_rect(nid, map_rect).grow(6.0).has_point(pos):
			return nid
	return ""


func _draw_rounded_box(rect: Rect2, fill: Color, border: Color, border_w: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(int(roundf(border_w)))
	sb.set_corner_radius_all(4)
	draw_style_box(sb, rect)


func _draw_centered_multiline(font: Font, rect: Rect2, text: String, font_size: int, color: Color) -> void:
	var words := text.split(" ")
	var lines: Array[String] = []
	var current := ""
	var max_w := rect.size.x - 6.0
	for word in words:
		var candidate := word if current.is_empty() else (current + " " + word)
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w or current.is_empty():
			current = candidate
		else:
			lines.append(current)
			current = word
	if not current.is_empty():
		lines.append(current)

	var line_h := font.get_height(font_size)
	var total_h := line_h * lines.size()
	var y := rect.position.y + (rect.size.y - total_h) * 0.5 + font.get_ascent(font_size)
	for line in lines:
		var lw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var x := rect.position.x + (rect.size.x - lw) * 0.5
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		y += line_h


func _draw_badge(center: Vector2, radius: float, color: Color, text: String, font: Font) -> void:
	draw_circle(center, radius, color)
	if font != null:
		var fs := maxi(int(radius * 1.1), 8)
		var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, center - Vector2(sz.x * 0.5, -font.get_ascent(fs) * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _draw_direction_arrow(pts: PackedVector2Array, color: Color, size_px: float) -> void:
	if pts.size() < 2:
		return
	var mid_idx := pts.size() / 2
	var a := pts[maxi(0, mid_idx - 1)]
	var b := pts[mini(pts.size() - 1, mid_idx)]
	var dir := (b - a).normalized()
	if dir.length_squared() < 0.01:
		return
	var mid := (a + b) * 0.5
	var perp := Vector2(-dir.y, dir.x)
	draw_colored_polygon(
		PackedVector2Array([
			mid + dir * size_px,
			mid - dir * size_px * 0.6 + perp * size_px * 0.7,
			mid - dir * size_px * 0.6 - perp * size_px * 0.7,
		]),
		color
	)
