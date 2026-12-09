# Kocar-Kacir Pathfinding Game Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Godot 4.7 pathfinding navigation game starting in a 2D map matching `graph game kocar-kacir.png` (sequential vs. greedy nearest-neighbor routing) and switching instantly to a 3D motorbike scene with WASD controls, 3D route guides, a top-left 2D minimap, and a `Marker3D`-based 2D-to-3D coordinate bridge.

**Architecture:** Pure GDScript core modules (`GraphData`, `Pathfinder`, `CoordMapper`) power both the 2D route-planning scene and the 3D driving scene via a shared `RouteSession` autoload. A single reusable `Map2DCanvas` control renders the exact 2D diagram from `graph game kocar-kacir.png` for both full-screen selection and the 3D top-left minimap. In 3D, `LocationAnchors` (`Marker3D` nodes named by node ID) let the user freely design the 3D campus while automatically aligning 3D route guides, checkpoints, spawn position, and minimap tracking.

**Tech Stack:** Godot 4.7 (GDScript, Forward Plus, Jolt Physics)

**Spec:** User requirements + reference diagram [graph game kocar-kacir.png](../../../graph%20game%20kocar-kacir.png) + [README.md](../../../README.md)

## Global Constraints

- Godot project lives inside `kocar-kacir-game/` targeting Godot 4.7 (`Forward Plus`, `Jolt Physics`).
- 2D map must reproduce `graph game kocar-kacir.png` exactly: 8 named locations (`Gerbang depan ITS`, `Manarul`, `Kantin Pusat`, `Asrama ITS`, `K1 Mart`, `Tower 1`, `Tower 2`, `KKP`) and 12 weighted edges with rounded orthogonal road paths and distance labels (`0,95 km`, `1,4 km`, `1 km`, `0,65 km`, `0,6 km (dari manarul)`, `0,14 km (dari tw 1)`, `0,5 km`, `0,24 km`, `0,45 km`, `0,55 km`, `0,65 km`, `0,9 km`).
- Routing supports two modes: Mode 1 (`SEQUENTIAL` — visits destinations in user-chosen order using shortest path per leg) and Mode 2 (`NEAREST_NEIGHBOR` — ignores user order, always picks nearest unvisited destination via shortest graph distance from current position).
- Both modes display the route line on the map, visit order, distance per leg (ruas), and total distance.
- Scene change from 2D to 3D must be instant (`get_tree().change_scene_to_file`), with no fade/transition animation.
- 3D mode features WASD motorbike driving, 3D route visualization, ordered destination checkpoints, and a 2D minimap pinned to the top-left corner.
- 3D world layout uses named `Marker3D` anchors so the user can design custom 3D buildings/roads and have 2D <-> 3D coordinates synchronize automatically.

## Review Focus

- **Invalid destination selection:** Selecting `start` as a destination, toggling the same destination twice, or trying to launch 3D with zero destinations must never create duplicate stops or empty routes; UI keeps "Mulai 3D" disabled until valid.
- **Mode 2 intermediate pass-through & loops:** When nearest-neighbor travels from `A` to `C` via another selected destination `B`, or backtracks over shared junctions, Dijkstra + greedy loop must terminate cleanly without revisiting completed targets or miscounting total distance.
- **Unknown or disconnected graph queries:** Querying `Pathfinder` with an unknown node ID or disconnected target must return `{ "reachable": false }` cleanly without crashing or returning `INF` distances.
- **Out-of-order checkpoints & final completion in 3D:** Driving through a later destination checkpoint before the current target must not advance progress prematurely; reaching the final stop must display completion UI with total distance and return-to-2D option.
- **Degenerate or rotated 3D anchors in `CoordMapper`:** Scaling, rotating, or passing collinear 3D `LocationAnchors` must not cause division-by-zero or NaN minimap coordinates; `CoordMapper` must fall back safely and clamp normalized `(u, v)` to `[0.0, 1.0]`.

---

## File Structure

- `kocar-kacir-game/project.godot` — Register `RouteSession` autoload, `Main` scene (`scenes/map_selection_2d.tscn`), and WASD/reset input actions.
- `kocar-kacir-game/scripts/data/graph_data.gd` — `GraphData` class holding the 8 nodes, 12 edges, weights, and exact normalized 2D polyline coordinates matching `graph game kocar-kacir.png`.
- `kocar-kacir-game/scripts/pathfinding/pathfinder.gd` — `Pathfinder` class implementing Dijkstra shortest path, `compute_sequential_route`, and `compute_nearest_neighbor_route`.
- `kocar-kacir-game/scripts/state/route_session.gd` — `RouteSession` autoload storing selected start, destinations, routing mode, and computed `RouteResult` across scenes.
- `kocar-kacir-game/scripts/math/coord_mapper.gd` — `CoordMapper` class projecting 2D routes onto 3D `LocationAnchors` (+ optional `RoadAnchors`) and fitting 3D `(x, z)` -> 2D `(u, v)` affine transform for the minimap.
- `kocar-kacir-game/scripts/ui/map_2d_canvas.gd` — Reusable `Control` drawing the exact `graph game kocar-kacir.png` map, interactive node clicks, route overlay, visit badges, and live player arrow.
- `kocar-kacir-game/scripts/scenes/map_selection_2d.gd` + `kocar-kacir-game/scenes/map_selection_2d.tscn` — 2D planning screen with `Map2DCanvas`, start/destination/mode controls, per-ruas distance list, total distance, and instant 3D launch.
- `kocar-kacir-game/scripts/player/motorbike_controller.gd` + `kocar-kacir-game/scenes/motorbike.tscn` — `CharacterBody3D` motorbike with WASD arcade steering, body lean, gravity, and follow `Camera3D`.
- `kocar-kacir-game/scripts/scenes/world_3d.gd` + `kocar-kacir-game/scenes/world_3d.tscn` — 3D world with `LocationAnchors` (`Marker3D` x8), `RoadAnchors`, starter environment geometry, 3D route ribbon/beacons, sequential `Area3D` checkpoints, and top-left `Map2DCanvas` minimap HUD.
- `kocar-kacir-game/tests/test_runner.gd` — Headless Godot test runner (`SceneTree`) executing unit and integration assertions for Tasks 1–6.

---

### Task 1: Project Configuration, Test Runner, and Exact 2D Graph Data

**Files:**
- Modify: `kocar-kacir-game/project.godot`
- Create: `kocar-kacir-game/scripts/data/graph_data.gd`
- Create: `kocar-kacir-game/tests/test_runner.gd`

**Interfaces:**
- Produces:
  - `GraphData.NODES: Dictionary` (`id -> { "id": String, "label": String, "uv": Vector2 }`)
  - `GraphData.EDGES: Array[Dictionary]` (`{ "id": String, "a": String, "b": String, "weight_km": float, "label": String, "label_uv": Vector2, "uv_points": PackedVector2Array }`)
  - `GraphData.get_neighbors(node_id: String) -> Array[Dictionary]`
  - `GraphData.get_edge(a: String, b: String) -> Dictionary`
  - `GraphData.get_edge_polyline_uv(a: String, b: String) -> PackedVector2Array` (oriented from `a` to `b`)

- [ ] **Step 1: Write the failing test in `kocar-kacir-game/tests/test_runner.gd`**

Create a headless `SceneTree` test script with `assert_eq` / `assert_true` helpers and `test_graph_data()`:
```gdscript
func test_graph_data() -> void:
	assert_eq(GraphData.NODES.size(), 8, "Expected 8 campus nodes")
	assert_eq(GraphData.EDGES.size(), 12, "Expected 12 road edges")
	var edge := GraphData.get_edge("tower_1", "kantin_pusat")
	assert_true(is_equal_approx(edge["weight_km"], 0.14), "Tower 1 -> Kantin Pusat must be 0.14 km")
	var rev_poly := GraphData.get_edge_polyline_uv("kantin_pusat", "tower_1")
	assert_true(rev_poly[0].distance_to(GraphData.NODES["kantin_pusat"]["uv"]) < 0.08, "Reversed polyline must start near Kantin Pusat")
	assert_eq(GraphData.get_neighbors("unknown_node").size(), 0, "Unknown node returns empty neighbors")
```

- [ ] **Step 2: Run test to verify it fails**

Run (from `kocar-kacir-game/`): `godot --headless --script res://tests/test_runner.gd`
Expected: FAIL with parse/script error because `GraphData` does not exist yet.

- [ ] **Step 3: Implement `GraphData` in `kocar-kacir-game/scripts/data/graph_data.gd`**

Define `class_name GraphData extends RefCounted` with the 8 nodes and 12 edges matching `graph game kocar-kacir.png` (`4447x3288` normalized `[0..1]` coordinates):
- Nodes (`uv`):
  - `gerbang_depan_its`: `"Gerbang depan ITS"`, `Vector2(0.132, 0.133)`
  - `manarul`: `"Manarul"`, `Vector2(0.448, 0.200)`
  - `kantin_pusat`: `"Kantin Pusat"`, `Vector2(0.852, 0.200)`
  - `asrama_its`: `"Asrama ITS"`, `Vector2(0.132, 0.866)`
  - `k1_mart`: `"K1 Mart"`, `Vector2(0.391, 0.658)`
  - `tower_1`: `"Tower 1"`, `Vector2(0.614, 0.491)`
  - `tower_2`: `"Tower 2"`, `Vector2(0.852, 0.491)`
  - `kkp`: `"KKP"`, `Vector2(0.852, 0.813)`
- Edges (`weight_km`, `label`, `label_uv`, orthogonal `uv_points` matching every L-bend and T-branch in the PNG):
  1. `gerbang_depan_its` — `manarul`: `0.95`, `"0,95 km"`, points `[(0.172, 0.107), (0.448, 0.107), (0.448, 0.146)]`
  2. `gerbang_depan_its` — `asrama_its`: `1.4`, `"1,4 km"`, points `[(0.132, 0.187), (0.132, 0.812)]`
  3. `gerbang_depan_its` — `k1_mart`: `1.0`, `"1 km"`, points `[(0.132, 0.187), (0.132, 0.397), (0.391, 0.397), (0.391, 0.604)]`
  4. `asrama_its` — `k1_mart`: `0.65`, `"0,65 km"`, points `[(0.172, 0.866), (0.261, 0.866), (0.261, 0.658), (0.351, 0.658)]`
  5. `manarul` — `kantin_pusat`: `0.6`, `"0,6 km (dari manarul)"`, points `[(0.488, 0.200), (0.812, 0.200)]`
  6. `tower_1` — `kantin_pusat`: `0.14`, `"0,14 km (dari tw 1)"`, points `[(0.614, 0.437), (0.614, 0.200), (0.812, 0.200)]`
  7. `manarul` — `tower_1`: `0.5`, `"0,5 km"`, points `[(0.448, 0.254), (0.448, 0.491), (0.574, 0.491)]`
  8. `k1_mart` — `tower_1`: `0.24`, `"0,24 km"`, points `[(0.431, 0.658), (0.614, 0.658), (0.614, 0.545)]`
  9. `tower_1` — `tower_2`: `0.45`, `"0,45 km"`, points `[(0.654, 0.491), (0.812, 0.491)]`
  10. `kantin_pusat` — `tower_2`: `0.55`, `"0,55 km"`, points `[(0.852, 0.254), (0.852, 0.437)]`
  11. `tower_2` — `kkp`: `0.65`, `"0,65 km"`, points `[(0.852, 0.545), (0.852, 0.759)]`
  12. `k1_mart` — `kkp`: `0.9`, `"0,9 km"`, points `[(0.391, 0.712), (0.391, 0.813), (0.812, 0.813)]`
- Implement `get_neighbors(node_id)`, `get_edge(a, b)`, and `get_edge_polyline_uv(a, b)` (reversing `uv_points` when queried as `b -> a`).
- Add `input/` actions in `kocar-kacir-game/project.godot` for `move_forward` (`W` / `Up`), `move_backward` (`S` / `Down`), `turn_left` (`A` / `Left`), `turn_right` (`D` / `Right`), and `handbrake` (`Space`).

- [ ] **Step 4: Run test to verify it passes**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: `PASS: test_graph_data` (exit code 0).

- [ ] **Step 5: Commit**

```bash
git add kocar-kacir-game/project.godot kocar-kacir-game/scripts/data/graph_data.gd kocar-kacir-game/tests/test_runner.gd
git commit -m "feat: add exact Kocar-Kacir graph data and headless test runner"
```

---

### Task 2: Pathfinding Engine (Dijkstra, Sequential Mode, and Nearest-Neighbor Auto Mode)

**Files:**
- Create: `kocar-kacir-game/scripts/pathfinding/pathfinder.gd`
- Modify: `kocar-kacir-game/tests/test_runner.gd`

**Interfaces:**
- Consumes: `GraphData.NODES`, `GraphData.EDGES`, `GraphData.get_neighbors`, `GraphData.get_edge`
- Produces:
  - `enum RouteMode { SEQUENTIAL, NEAREST_NEIGHBOR }`
  - `Pathfinder.shortest_path(start_id: String, goal_id: String, nodes := GraphData.NODES, edges := GraphData.EDGES) -> Dictionary`
    Returns `{ "reachable": bool, "nodes": PackedStringArray, "distance_km": float }`
  - `Pathfinder.compute_route(start_id: String, dest_ids: PackedStringArray, mode: int) -> Dictionary`
    Returns `{ "reachable": bool, "mode": int, "start_id": String, "visit_order": PackedStringArray, "legs": Array[Dictionary], "full_node_path": PackedStringArray, "total_distance_km": float }`
    Each leg in `legs`: `{ "from": String, "to": String, "nodes": PackedStringArray, "distance_km": float }`

- [ ] **Step 1: Write failing tests in `kocar-kacir-game/tests/test_runner.gd`**

Add `test_pathfinder_modes()` covering normal behavior + Review Focus cases (unknown/disconnected query, duplicate/start-in-dest filtering, Mode 2 intermediate pass-through):
```gdscript
func test_pathfinder_modes() -> void:
	# Mode 1: Gerbang -> Asrama -> KKP
	var seq := Pathfinder.compute_route("gerbang_depan_its", PackedStringArray(["asrama_its", "kkp"]), Pathfinder.RouteMode.SEQUENTIAL)
	assert_true(seq["reachable"], "Sequential route must be reachable")
	assert_eq(Array(seq["visit_order"]), ["asrama_its", "kkp"], "Sequential preserves user order")
	# Leg 1: Gerbang -> Asrama (1.40), Leg 2: Asrama -> K1 Mart (0.65) -> KKP (0.90) = 1.55; total = 2.95
	assert_true(is_equal_approx(seq["total_distance_km"], 2.95), "Sequential total should be 2.95 km")
	assert_eq(seq["legs"].size(), 2, "Should have 2 legs")

	# Mode 2: From Gerbang with targets [asrama_its, k1_mart, tower_1] -> nearest is k1_mart (1.0), then tower_1 (0.24), then asrama_its (0.24+0.65=0.89)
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: FAIL because `Pathfinder` does not exist yet.

- [ ] **Step 3: Implement `Pathfinder` in `kocar-kacir-game/scripts/pathfinding/pathfinder.gd`**

Implement `class_name Pathfinder extends RefCounted`:
- `shortest_path(start_id, goal_id, nodes, edges)`: standard Dijkstra over `nodes` and `edges` (building adjacency list from `edges` so custom test graphs work cleanly); returns `{ "reachable": false, "nodes": PackedStringArray(), "distance_km": 0.0 }` when `start_id` or `goal_id` is missing or unreachable.
- `compute_route(start_id, dest_ids, mode)`:
  - Deduplicate `dest_ids` preserving order and excluding `start_id`; if empty or `start_id` not in `GraphData.NODES`, return `{ "reachable": false, ... }`.
  - `SEQUENTIAL`: iterate filtered targets in order, calling `shortest_path(current, target)`.
  - `NEAREST_NEIGHBOR`: maintain `unvisited` array; at each step compute `shortest_path(current, candidate)` for every `candidate` in `unvisited`, pick minimum `distance_km` (tie-break by input order), append leg, advance `current = chosen`, remove `chosen` from `unvisited`.
  - Concatenate `legs[i]["nodes"]` into `full_node_path` without duplicating shared junction nodes, and sum `total_distance_km`.

- [ ] **Step 4: Run test to verify it passes**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: `PASS: test_graph_data`, `PASS: test_pathfinder_modes`.

- [ ] **Step 5: Commit**

```bash
git add kocar-kacir-game/scripts/pathfinding/pathfinder.gd kocar-kacir-game/tests/test_runner.gd
git commit -m "feat: implement Dijkstra, sequential, and nearest-neighbor pathfinder"
```

---

### Task 3: `RouteSession` Autoload and `CoordMapper` (2D <-> 3D Bridge)

**Files:**
- Create: `kocar-kacir-game/scripts/state/route_session.gd`
- Create: `kocar-kacir-game/scripts/math/coord_mapper.gd`
- Modify: `kocar-kacir-game/project.godot` (add `RouteSession="*res://scripts/state/route_session.gd"` under `[autoload]`)
- Modify: `kocar-kacir-game/tests/test_runner.gd`

**Interfaces:**
- Consumes: `GraphData.NODES`, `GraphData.get_edge_polyline_uv`, `Pathfinder.compute_route`
- Produces:
  - `RouteSession`: properties `start_id: String`, `selected_dest_ids: PackedStringArray`, `route_mode: int`, `active_route: Dictionary`, `has_valid_route() -> bool`, `set_route(start_id: String, dest_ids: PackedStringArray, mode: int) -> Dictionary`, `clear() -> void`
  - `CoordMapper.build_3d_waypoints(full_node_path: PackedStringArray, location_positions: Dictionary, road_anchors: Dictionary = {}) -> PackedVector3Array`
  - `CoordMapper.fit_3d_to_2d_transform(location_positions: Dictionary, nodes_2d: Dictionary = GraphData.NODES) -> Dictionary`
  - `CoordMapper.world_to_minimap_uv(world_pos: Vector3, mapper_data: Dictionary) -> Vector2`
  - `CoordMapper.world_yaw_to_minimap_angle(forward_xz: Vector2, mapper_data: Dictionary) -> float`

- [ ] **Step 1: Write failing tests in `kocar-kacir-game/tests/test_runner.gd`**

Add `test_coord_mapper()` testing:
1. 2D -> 3D waypoint generation: with 8 scaled+rotated 3D positions (`pos_3d = Vector3(uv.x * 200.0, 0.0, uv.y * 150.0)`) and optional `road_anchors["gerbang_depan_its__manarul"]` intermediate `Vector3` points, `build_3d_waypoints` starts at `gerbang_depan_its`, preserves custom `road_anchors` when provided, and projects 2D polyline corners proportionally when `road_anchors` is absent.
2. 3D -> 2D minimap transform: `fit_3d_to_2d_transform` maps every 3D anchor back to its `GraphData.NODES[id]["uv"]` within `0.005` even under 90-degree Y-rotation + non-uniform scale.
3. Review Focus (degenerate/collinear anchors): if all 3D anchors are collinear (`z == 0`), `fit_3d_to_2d_transform` does not produce `NaN` and `world_to_minimap_uv` returns clamped `Vector2` inside `[0, 1]`.

- [ ] **Step 2: Run test to verify it fails**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: FAIL because `CoordMapper` and `RouteSession` do not exist yet.

- [ ] **Step 3: Implement `RouteSession` and `CoordMapper`**

- In `kocar-kacir-game/scripts/state/route_session.gd` (`extends Node`): store `start_id`, `selected_dest_ids`, `route_mode`, `active_route`; implement `set_route` calling `Pathfinder.compute_route`, `has_valid_route()`, and `clear()`.
- In `kocar-kacir-game/scripts/math/coord_mapper.gd` (`class_name CoordMapper extends RefCounted`):
  - `build_3d_waypoints`: for each consecutive pair `(a, b)` in `full_node_path`:
    1. If `road_anchors` has key `"%s__%s" % [a, b]` (or reversed `"%s__%s" % [b, a]`), append anchor points in traversal order between `location_positions[a]` and `location_positions[b]`.
    2. Otherwise, use `GraphData.get_edge_polyline_uv(a, b)` intermediate bend points projected onto the `(location_positions[a], location_positions[b])` segment via the fitted 2D->3D affine inverse (or local segment interpolation when collinear). Deduplicate consecutive points closer than `0.05` m.
  - `fit_3d_to_2d_transform`: solve ordinary least squares for 2D affine matrix `u = a0*x + a1*z + a2`, `v = b0*x + b1*z + b2` using normal equations (`3x3` Gaussian elimination) over the matching `(pos_3d.xz, node.uv)` pairs; if determinant `< 1e-6` (collinear/empty), fall back to bounding-box normalization. Store both forward (`3D -> 2D`) and inverse (`2D -> 3D`) coefficients so `build_3d_waypoints` can project 2D L-bends cleanly into 3D space!
  - `world_to_minimap_uv`: apply fitted matrix and clamp `x, y` to `[0.0, 1.0]`.
  - `world_yaw_to_minimap_angle`: transform `(forward_xz.x, forward_xz.y)` through the linear 2x2 part of the matrix and return `atan2(uv_dir.y, uv_dir.x)`.
- Register `RouteSession` autoload in `kocar-kacir-game/project.godot`.

- [ ] **Step 4: Run test to verify it passes**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: `PASS: test_coord_mapper` alongside earlier tests.

- [ ] **Step 5: Commit**

```bash
git add kocar-kacir-game/project.godot kocar-kacir-game/scripts/state/route_session.gd kocar-kacir-game/scripts/math/coord_mapper.gd kocar-kacir-game/tests/test_runner.gd
git commit -m "feat: add RouteSession autoload and 2D-to-3D CoordMapper"
```

---

### Task 4: Reusable `Map2DCanvas` and Full 2D Route Planning Scene

**Files:**
- Create: `kocar-kacir-game/scripts/ui/map_2d_canvas.gd`
- Create: `kocar-kacir-game/scripts/scenes/map_selection_2d.gd`
- Create: `kocar-kacir-game/scenes/map_selection_2d.tscn`
- Modify: `kocar-kacir-game/project.godot` (set `run/main_scene="res://scenes/map_selection_2d.tscn"`)
- Modify: `kocar-kacir-game/tests/test_runner.gd`

**Interfaces:**
- Consumes: `GraphData`, `Pathfinder`, `RouteSession`
- Produces:
  - `Map2DCanvas` (`class_name Map2DCanvas extends Control`):
    - Signal: `node_clicked(node_id: String)`
    - Properties: `interactive: bool = true`, `start_id: String = ""`, `selected_dest_ids: PackedStringArray`, `active_route: Dictionary`, `show_player: bool = false`, `player_uv: Vector2`, `player_angle: float`, `completed_stops: int = 0`
    - Helper: `build_rounded_polyline(pts: PackedVector2Array, corner_radius: float) -> PackedVector2Array`
  - `MapSelection2D` (`scenes/map_selection_2d.tscn`): main 2D screen with `Map2DCanvas` + right/bottom control panel.

- [ ] **Step 1: Write failing tests in `kocar-kacir-game/tests/test_runner.gd`**

Add `test_map_selection_state()` verifying the 2D selection state logic & rounded polyline helper (without requiring a GPU display):
- Instantiates `Map2DCanvas`, verifies `build_rounded_polyline` produces smooth corner subdivisions for an L-bend (`pts.size() == 3` -> `> 3` output points).
- Instantiates `map_selection_2d.tscn`, simulates:
  1. Selecting `gerbang_depan_its` as start, then clicking `gerbang_depan_its` in destination mode does NOT add `start` to destinations (Review Focus).
  2. Clicking `k1_mart` adds it; clicking `k1_mart` again toggles it off (Review Focus).
  3. With `destinations.is_empty()`, `start_3d_button.disabled == true`.
  4. With `k1_mart` and `tower_2` selected, switching between `SEQUENTIAL` and `NEAREST_NEIGHBOR` updates `RouteSession.active_route`, renders per-leg summary text containing `"km"` and `"Total"`, and enables `start_3d_button`.

- [ ] **Step 2: Run test to verify it fails**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: FAIL because `Map2DCanvas` and `map_selection_2d.tscn` do not exist yet.

- [ ] **Step 3: Implement `Map2DCanvas` and `MapSelection2D`**

- In `kocar-kacir-game/scripts/ui/map_2d_canvas.gd`:
  - Compute an aspect-ratio-preserving `map_rect` (`aspect = 4447.0 / 3288.0`) centered inside `size` so proportions match `graph game kocar-kacir.png` at any window size or minimap box size.
  - Draw crisp white background (`Color.WHITE`) with subtle border when in minimap mode.
  - Draw all 12 edges in dark gray (`#555555`) using `build_rounded_polyline` so every corner rounds smoothly just like `graph game kocar-kacir.png`.
  - When `active_route.get("reachable", false)`: draw traversed edges in bright route color (`#1A73E8` / orange `#F97316` with direction chevrons) along the exact same rounded polylines!
  - Draw edge distance labels at `edge["label_uv"]` when `size.x >= 450` (hidden automatically in compact minimap mode so text doesn't overlap).
  - Draw the 8 rectangular location boxes (`#FFFFFF` fill, `#555555` border, colored border/fill for Start = green, Destination = blue/orange, Completed = muted green) with centered label text (`Gerbang depan ITS`, `Manarul`, etc.) and numbered visit-order badges (`START`, `1`, `2`, ...) from `active_route["visit_order"]`.
  - When `show_player` is true, draw a rotated motorbike/navigation arrow triangle at `player_uv` rotated by `player_angle`.
  - On `_gui_input` when `interactive`: detect clicks inside any node's `Rect2` and emit `node_clicked(node_id)`.
- In `kocar-kacir-game/scenes/map_selection_2d.tscn` + `kocar-kacir-game/scripts/scenes/map_selection_2d.gd`:
  - Split layout (`HBoxContainer`): left `Map2DCanvas` (`size_flags_horizontal = EXPAND_FILL`), right control sidebar (`320px` wide) with:
    - Pick Mode toggle: `"Pilih Titik Awal"` vs `"Pilih Titik Tujuan"` (auto-advances to `"Pilih Titik Tujuan"` after picking Start if desired, while letting user switch back anytime).
    - Routing Mode radio/option buttons: `"1. Sesuai Urutan Pilihan (Google Maps)"` and `"2. Otomatis Terdekat (Nearest Neighbor)"`.
    - Scrollable route breakdown list displaying visit order (`Start -> 1 -> 2...`), distance of each leg/ruas (`"1. Gerbang depan ITS -> K1 Mart: 1.00 km"`), and bold total distance (`"Total Jarak: X.XX km"`).
    - `"Reset"` button and `"Mulai Berkendara (3D)"` button (disabled until `RouteSession.has_valid_route()`).
    - Pressing `"Mulai Berkendara (3D)"` calls `get_tree().change_scene_to_file("res://scenes/world_3d.tscn")` directly (zero transition).

- [ ] **Step 4: Run test to verify it passes**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: `PASS: test_map_selection_state`.

- [ ] **Step 5: Commit**

```bash
git add kocar-kacir-game/project.godot kocar-kacir-game/scripts/ui/map_2d_canvas.gd kocar-kacir-game/scripts/scenes/map_selection_2d.gd kocar-kacir-game/scenes/map_selection_2d.tscn kocar-kacir-game/tests/test_runner.gd
git commit -m "feat: implement 2D map matching reference diagram and route selection UI"
```

---

### Task 5: 3D Motorbike Controller (`WASD`) and Chase Camera

**Files:**
- Create: `kocar-kacir-game/scripts/player/motorbike_controller.gd`
- Create: `kocar-kacir-game/scenes/motorbike.tscn`
- Modify: `kocar-kacir-game/tests/test_runner.gd`

**Interfaces:**
- Produces:
  - `MotorbikeController` (`class_name MotorbikeController extends CharacterBody3D`):
    - `@export var max_speed: float = 22.0`
    - `@export var reverse_speed: float = 8.0`
    - `@export var acceleration: float = 18.0`
    - `@export var brake_deceleration: float = 28.0`
    - `@export var turn_speed: float = 2.4`
    - `apply_drive_input(throttle: float, steer: float, braking: bool, delta: float) -> void`
    - `get_forward_xz() -> Vector2`

- [ ] **Step 1: Write failing test in `kocar-kacir-game/tests/test_runner.gd`**

Add `test_motorbike_physics()` instantiating `motorbike.tscn`:
- Verifies `apply_drive_input(1.0, 0.0, false, 0.5)` increases forward speed (`velocity.length() > 0.0`) along `-transform.basis.z`.
- Verifies `apply_drive_input(0.0, 1.0, false, 0.25)` while moving rotates heading around Y.
- Verifies `apply_drive_input(0.0, 0.0, true, 0.5)` decelerates toward zero.
- Verifies `get_forward_xz()` returns a unit `Vector2`.

- [ ] **Step 2: Run test to verify it fails**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: FAIL because `motorbike.tscn` and `MotorbikeController` do not exist yet.

- [ ] **Step 3: Implement `MotorbikeController` and `motorbike.tscn`**

- Build `kocar-kacir-game/scenes/motorbike.tscn` as a `CharacterBody3D` containing:
  - `CollisionShape3D` (capsule/box sized ~`0.7m x 1.2m x 2.0m`)
  - `VisualPivot` (`Node3D` that tilts gently on Z when steering) containing a clean stylized starter motorbike (`BoxMesh` / `CylinderMesh` chassis, front & rear wheels, handlebars, headlight) that the user can easily swap for a `.glb` model later.
  - `CameraRig` (`SpringArm3D` with `spring_length = 6.5`, pitched `-18°`, containing `Camera3D`).
- Implement `kocar-kacir-game/scripts/player/motorbike_controller.gd` (`class_name MotorbikeController extends CharacterBody3D`):
  - `_physics_process(delta)` reads `Input.get_axis("move_backward", "move_forward")`, `Input.get_axis("turn_right", "turn_left")`, and `Input.is_action_pressed("handbrake")`, then calls `apply_drive_input` and `move_and_slide()`.
  - `apply_drive_input(throttle, steer, braking, delta)`: handles forward/reverse acceleration, speed-scaled turning (allows gentle low-speed turn and crisp cruising steer), lateral grip damping, body lean animation on `VisualPivot`, and gravity (`-9.8`).

- [ ] **Step 4: Run test to verify it passes**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: `PASS: test_motorbike_physics`.

- [ ] **Step 5: Commit**

```bash
git add kocar-kacir-game/scripts/player/motorbike_controller.gd kocar-kacir-game/scenes/motorbike.tscn kocar-kacir-game/tests/test_runner.gd
git commit -m "feat: add WASD motorbike controller and chase camera scene"
```

---

### Task 6: 3D World Scene, `LocationAnchors`, 3D Route Guide, Sequential Checkpoints, and Top-Left Minimap HUD

**Files:**
- Create: `kocar-kacir-game/scripts/scenes/world_3d.gd`
- Create: `kocar-kacir-game/scenes/world_3d.tscn`
- Modify: `kocar-kacir-game/tests/test_runner.gd`

**Interfaces:**
- Consumes: `GraphData`, `RouteSession`, `CoordMapper`, `Map2DCanvas`, `MotorbikeController`
- Produces:
  - `World3D` (`scripts/scenes/world_3d.gd`):
    - Reads `Marker3D` children under `$LocationAnchors` (8 anchors matching `GraphData.NODES` keys) and optional `Marker3D` bend sequences under `$RoadAnchors/<edge_a__edge_b>`.
    - `setup_from_session(route_override: Dictionary = {}) -> void`
    - `try_reach_checkpoint(node_id: String) -> bool` (returns `true` only if `node_id` matches the current ordered destination stop)
    - `get_current_target_id() -> String`

- [ ] **Step 1: Write failing tests in `kocar-kacir-game/tests/test_runner.gd`**

Add `test_world_3d_coordination()` loading `world_3d.tscn` with a seeded `RouteSession`:
- Sets `RouteSession.set_route("gerbang_depan_its", PackedStringArray(["k1_mart", "tower_2"]), Pathfinder.RouteMode.SEQUENTIAL)`.
- Instantiates `world_3d.tscn` and calls `setup_from_session()`:
  1. Verifies all 8 `Marker3D` nodes exist inside `$LocationAnchors`.
  2. Verifies `$Motorbike` spawns near `$LocationAnchors/gerbang_depan_its` facing toward the first waypoint.
  3. Verifies top-left `$HUD/MinimapPanel/MinimapCanvas` has `interactive == false`, `show_player == true`, and `active_route` synced.
  4. Review Focus (out-of-order checkpoints + final completion):
     - `try_reach_checkpoint("tower_2")` returns `false` while `get_current_target_id() == "k1_mart"`.
     - `try_reach_checkpoint("k1_mart")` returns `true` and advances `get_current_target_id()` to `"tower_2"`.
     - `try_reach_checkpoint("tower_2")` returns `true`, marks route completed, and makes `$HUD/CompletionPanel.visible == true`.

- [ ] **Step 2: Run test to verify it fails**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: FAIL because `world_3d.tscn` and `World3D` do not exist yet.

- [ ] **Step 3: Implement `world_3d.tscn` and `scripts/scenes/world_3d.gd`**

- Build `kocar-kacir-game/scenes/world_3d.tscn` with a clean, artist-friendly hierarchy:
  - `World3D` (`Node3D`, script `world_3d.gd`)
  - `Environment` (`WorldEnvironment` + `DirectionalLight3D` with soft shadows)
  - `EnvironmentDesign` (`Node3D` — starter flat ground `StaticBody3D` + starter placeholder landmark blocks/labels & subtle road strips corresponding to the default `LocationAnchors` positions so the 3D scene works immediately out-of-the-box and shows the user exactly where to sculpt/replace buildings & roads!)
  - `LocationAnchors` (`Node3D` containing 8 `Marker3D` nodes named `gerbang_depan_its`, `manarul`, `kantin_pusat`, `asrama_its`, `k1_mart`, `tower_1`, `tower_2`, `kkp`, placed proportionally to the 2D map at `~250m x 185m` scale, `y = 0.0`)
  - `RoadAnchors` (`Node3D` — optional container where the user can add `<node_a>__<node_b>` `Node3D` folders with `Marker3D` bend points if their custom 3D road curves differently)
  - `RouteVisuals3D` (`Node3D` populated at runtime with glowing 3D guide strip `MeshInstance3D` along `CoordMapper.build_3d_waypoints` + vertical beacon cylinder at the active target stop)
  - `Checkpoints` (`Node3D` populated at runtime with `Area3D` triggers at each destination `Marker3D`)
  - `Motorbike` (instanced `res://scenes/motorbike.tscn`)
  - `HUD` (`CanvasLayer`):
    - `MinimapPanel` anchored **top-left** (`offset_left = 16, offset_top = 16, offset_right = 296, offset_bottom = 224`) containing `MinimapCanvas` (`Map2DCanvas` with `interactive = false`, `show_player = true`)
    - `ObjectivePanel` (top-right or under minimap): current target name, remaining distance/stops, `"Kembali ke Peta 2D"` button (`change_scene_to_file("res://scenes/map_selection_2d.tscn")`)
    - `CompletionPanel` (hidden until final destination reached): congratulatory summary with visit order, total distance, `"Pilih Rute Baru"` button returning to 2D map.
- Implement `world_3d.gd`:
  - In `_ready()`: if `RouteSession.has_valid_route()`, call `setup_from_session()`.
  - In `_process(delta)`: update `MinimapCanvas.player_uv` and `player_angle` via `CoordMapper.world_to_minimap_uv` and `CoordMapper.world_yaw_to_minimap_angle`.
  - Connect checkpoint `Area3D.body_entered` to `try_reach_checkpoint(node_id)` (checking `body == motorbike`).

- [ ] **Step 4: Run full test suite to verify everything passes**

Run: `godot --headless --script res://tests/test_runner.gd`
Expected: ALL tests (`test_graph_data`, `test_pathfinder_modes`, `test_coord_mapper`, `test_map_selection_state`, `test_motorbike_physics`, `test_world_3d_coordination`) PASS with exit code 0.

- [ ] **Step 5: Manual playtest verification & Commit**

Launch `kocar-kacir-game/scenes/map_selection_2d.tscn` in Godot Editor (`F5`):
1. Verify 2D layout matches `graph game kocar-kacir.png` visually.
2. Select Start + 3 Destinations, test Mode 1 vs Mode 2, verify route line, numbers, per-ruas distance, and total distance.
3. Click `"Mulai Berkendara (3D)"`, verify instant switch to 3D, WASD motorbike movement, 3D route guide, top-left minimap tracking, and checkpoint completion.

```bash
git add kocar-kacir-game/scripts/scenes/world_3d.gd kocar-kacir-game/scenes/world_3d.tscn kocar-kacir-game/tests/test_runner.gd
git commit -m "feat: implement 3D world coordination, route beacons, checkpoints, and top-left minimap"
```

---

## Panduan Desain Lingkungan 3D (Untuk Pengguna)

Bagian ini menjelaskan cara kamu mendesain lingkungan 3D di Godot 4.7 agar koordinasinya dengan peta 2D berjalan otomatis:

1. **Buka `res://scenes/world_3d.tscn` di Godot Editor.**
2. **Jangan hapus atau ubah nama node di dalam `LocationAnchors`:**
   - Di dalam `LocationAnchors` ada 8 `Marker3D` bernama persis:
     `gerbang_depan_its`, `manarul`, `kantin_pusat`, `asrama_its`, `k1_mart`, `tower_1`, `tower_2`, `kkp`.
   - Kamu bebas **menggeser posisi `(X, Y, Z)`** ke-8 `Marker3D` ini sesuka hati sesuai letak bangunan yang kamu buat di dunia 3D.
3. **Bangun lingkungan 3D di dalam node `EnvironmentDesign`:**
   - Tambahkan tanah/terrain (`StaticBody3D` + `CollisionShape3D` + `MeshInstance3D` atau `CSGBox3D` dengan `use_collision = true`).
   - Tambahkan bangunan/landmark (misal gerbang ITS, masjid Manarul, Kantin Pusat, K1 Mart, Tower 1, Tower 2, KKP, pohon, trotoar, lampu jalan) di sekitar masing-masing `Marker3D`.
   - Pastikan jalan yang bisa dilewati motor memiliki collider rata (`StaticBody3D` / `CSG` collision) dan cukup lebar (disarankan lebar jalan minimal `6m–10m` agar motor nyaman dikendarai dengan WASD).
   - **Penting:** Letakkan tiap `Marker3D` di **tengah badan jalan / area parkir** depan bangunan tersebut (pada ketinggian tanah `Y` yang sama dengan permukaan jalan), supaya motor spawn tepat di jalan dan checkpoint tidak nyangkut di dalam tembok bangunan!
4. **Jika jalan 3D kamu punya belokan khusus (tidak lurus atau beda bentuk dengan L-bend 2D):**
   - Buat child `Node3D` di dalam `RoadAnchors` dengan nama `<id_asal>__<id_tujuan>` (contoh: `gerbang_depan_its__manarul`).
   - Masukkan beberapa `Marker3D` berurutan di dalamnya mengikuti titik tengah tikungan jalan 3D kamu. Sistem `CoordMapper` otomatis akan membelokkan garis panduan 3D mengikuti `Marker3D` tersebut!
5. **Cara koordinasi 2D <-> 3D bekerja otomatis:**
   - **2D -> 3D:** Garis rute & checkpoint 3D otomatis membaca posisi `Marker3D` di `LocationAnchors` (dan `RoadAnchors` jika ada).
   - **3D -> 2D Minimap:** `CoordMapper` otomatis mencocokkan posisi `(X, Z)` ke-8 `LocationAnchors` terhadap posisi 2D di peta, sehingga di mana pun kamu meletakkan bangunan di 3D (mau diperbesar, digeser, atau diputar), ikon motor di minimap kiri atas tetap akurat.
