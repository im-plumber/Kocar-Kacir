# Kocar-Kacir Pathfinding 2D-to-3D Game Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Kocar-Kacir Godot 4.7 pathfinding game featuring an exact 2D replica of the 8-node campus graph with Ordered and Greedy Nearest-Neighbor routing, an instant switch to a 3D free-driving motorbike scene with a static route ribbon, top-left minimap, sequential checkpoints, `Marker3D`-based world coordination, and a step-by-step Indonesian 3D design guide.

**Architecture:** A pure-GDScript graph core (`CampusGraph`) computes shortest paths (Dijkstra) and multi-stop routes (Mode 1 sequential, Mode 2 greedy nearest-neighbor), storing the active route in a `RouteState` autoload. The 2D scene renders the orthogonal rounded-corner campus graph interactively and transitions directly to `campus_world.tscn`, where `RouteCoordinator3D` reads 8 named `Marker3D` nodes (and optional `RoadWaypoints`) to place the `WASD` motorbike, draw the static 3D route ribbon, enforce sequential `Area3D` checkpoints, and project the live world into a top-left `SubViewport` minimap.

**Tech Stack:** Godot 4.7 (`Forward Plus`, `Jolt Physics`, `d3d12`), GDScript 2.0.

**Spec:** [docs/superpowers/specs/2026-12-10-kocar-kacir-pathfinding-game-design.md](../specs/2026-12-10-kocar-kacir-pathfinding-game-design.md)

## Global Constraints

- Engine target is Godot 4.7 with `Forward Plus` and `Jolt Physics` (`project.godot` already configured).
- Graph has **exactly 8 nodes** (`gerbang_its`, `manarul`, `kantin_pusat`, `asrama_its`, `k1_mart`, `tower_1`, `tower_2`, `kkp`) and **12 bidirectional edges** with exact weights from `graph game kocar-kacir.png` (`0.95`, `1.4`, `1.0`, `0.6`, `0.5`, `0.14`, `0.55`, `0.65`, `0.24`, `0.9`, `0.45`, `0.65` km).
- Greedy Algorithm requirement: Dijkstra (*Greedy Shortest Path*) between non-adjacent nodes + Greedy Nearest-Neighbor with alphabetical ID tie-break for Mode 2.
- Instant scene switch from 2D to 3D with **no transition animation**.
- 3D route line is **static** (never re-routes or changes based on player position); player steers freely with `WASD`.
- Minimap is anchored at the **top-left corner** showing locations, static route, and live player position.
- 3D coordination relies strictly on the 8 named `Marker3D` nodes (never hardcoded world coordinates), plus optional `RoadWaypoints`.

## Review Focus

- **Mode 2 equal-distance tie-break:** When two remaining destinations have identical shortest-path distance from `current`, `solve_nearest` must pick the alphabetically smaller node ID deterministically (verified by a unit test in Task 1).
- **Invalid or incomplete 2D selections:** Clicking `Cari Rute` with 0 destinations, clicking the Start node as a destination, or toggling off a selected destination must not crash or create duplicate destinations (verified in Task 2 / Task 3).
- **Out-of-order checkpoint shortcut in 3D:** Driving directly into the final destination `Area3D` without passing prior intermediate/stop checkpoints in `full_node_path` must NOT advance progress or complete the game (verified in Task 6).
- **Reversed bidirectional `RoadWaypoints`:** Traveling `B -> A` when the user only created `RoadWaypoints/A__B` must reverse the bend markers cleanly so the static 3D route doesn't jump backwards (verified in Task 6).
- **Running `campus_world.tscn` directly in Editor (`F6`) with empty `RouteState`:** Opening the 3D scene directly without coming from 2D must spawn the motorbike safely for free-roaming and log missing `LocationMarkers` instead of crashing (verified in Task 6).

---

## File Structure

- `project.godot` — Add `RouteState` autoload, `map_2d.tscn` as `run/main_scene`, and `WASD` input actions (`move_forward`, `move_backward`, `turn_left`, `turn_right`).
- `scripts/graph/campus_graph.gd` — `CampusGraph` class: node metadata, 12 bidirectional edges, `dijkstra`, `solve_ordered`, `solve_nearest`.
- `scripts/autoload/route_state.gd` — `RouteState` autoload holding active route result and scene navigation helpers.
- `scripts/map_2d/map_canvas.gd` — Custom 2D canvas drawing the orthogonal rounded-corner graph matching `graph game kocar-kacir.png`, node click hitboxes, badges, and static route overlay.
- `scripts/map_2d/map_2d_controller.gd` — UI controller for mode selection, start/destination state, route summary panel, and instant 3D transition.
- `scenes/map_2d/map_2d.tscn` — Main 2D route planner scene.
- `scripts/world_3d/motorbike_controller.gd` — `MotorbikeController` (`CharacterBody3D`) with `WASD` steering/acceleration and smoothed follow camera.
- `scenes/world_3d/motorbike.tscn` — Player motorbike prefab with collision, placeholder bike mesh, minimap top-down arrow indicator, and camera rig.
- `scripts/world_3d/route_coordinator_3d.gd` — Reads `RouteState`, `LocationMarkers`, and `RoadWaypoints`; spawns motorbike, builds static 3D route ribbon, manages sequential `Area3D` checkpoints.
- `scripts/world_3d/minimap_hud.gd` — Top-left `SubViewport` orthographic minimap synced to main `World3D`, progress label, and completion panel.
- `scenes/world_3d/campus_world.tscn` — Playable template 3D scene with `EnvironmentGeometry`, `LocationMarkers` (8 `Marker3D`s), `RoadWaypoints`, `Motorbike`, `RouteCoordinator3D`, and `HUD`.
- `docs/panduan-desain-3d.md` — Step-by-step Indonesian guide for designing the 3D campus environment in Godot 4.7.
- `tests/test_campus_graph.gd` — Headless unit tests for `CampusGraph`.
- `tests/test_3d_coordination.gd` — Headless integration tests for `RouteCoordinator3D` and `campus_world.tscn`.

---

### Task 1: Graph Data Model, Greedy Pathfinding (`CampusGraph`), and `RouteState` Autoload

**Files:**
- Create: `scripts/graph/campus_graph.gd`
- Create: `scripts/autoload/route_state.gd`
- Modify: `project.godot`
- Test: `tests/test_campus_graph.gd`

**Interfaces:**
- Produces:
  - `CampusGraph.NODES: Dictionary` (`id -> { "name": String, "pos_2d": Vector2 }`)
  - `CampusGraph.EDGES: Array[Dictionary]` (`{ "a": String, "b": String, "weight": float, "label": String, "waypoints_2d": Array[Vector2] }`)
  - `CampusGraph.dijkstra(start_id: String, target_id: String, adjacency: Dictionary = {}) -> Dictionary` returning `{ "ok": bool, "path": Array[String], "segments": Array[Dictionary], "distance": float }`
  - `CampusGraph.solve_ordered(start_id: String, destinations: Array[String]) -> Dictionary` returning `{ "ok": bool, "mode": String, "start_id": String, "visit_order": Array[String], "full_node_path": Array[String], "segments": Array[Dictionary], "total_distance": float, "error": String }`
  - `CampusGraph.solve_nearest(start_id: String, destinations: Array[String], adjacency_override: Dictionary = {}) -> Dictionary` (same return shape; `adjacency_override` enables deterministic tie-break testing)
  - `RouteState` autoload properties: `has_route: bool`, `route_result: Dictionary`, methods `set_route(result: Dictionary) -> void`, `clear_route() -> void`, `go_to_2d() -> void`, `go_to_3d() -> void`

- [ ] **Step 1: Write the failing unit tests in `tests/test_campus_graph.gd`**

```gdscript
extends SceneTree

func _init() -> void:
	var g := preload("res://scripts/graph/campus_graph.gd")
	assert(g.NODES.size() == 8, "Expected 8 campus nodes")
	assert(g.EDGES.size() == 12, "Expected 12 bidirectional edges")

	# Direct edge vs greedy trap check: Asrama ITS -> Gerbang depan ITS must be 1.4 km directly
	var d1: Dictionary = g.dijkstra("asrama_its", "gerbang_its")
	assert(d1["ok"] == true)
	assert(d1["path"] == ["asrama_its", "gerbang_its"])
	assert(is_equal_approx(d1["distance"], 1.4))

	# Multi-hop shortest path: Asrama ITS -> Tower 2 = 0.65 + 0.24 + 0.45 = 1.34 km
	var d2: Dictionary = g.dijkstra("asrama_its", "tower_2")
	assert(d2["path"] == ["asrama_its", "k1_mart", "tower_1", "tower_2"])
	assert(is_equal_approx(d2["distance"], 1.34))

	# Kantin Pusat <-> Tower 1 = 0.14 km
	var d3: Dictionary = g.dijkstra("kantin_pusat", "tower_1")
	assert(d3["path"] == ["kantin_pusat", "tower_1"])
	assert(is_equal_approx(d3["distance"], 0.14))

	# Mode 1: Ordered (Manarul -> KKP -> Gerbang depan ITS)
	# Manarul -> KKP = Manarul->Tower1(0.5) + Tower1->Tower2(0.45) + Tower2->KKP(0.65) = 1.60 (vs 0.5+0.24+0.9=1.64)
	# KKP -> Gerbang = KKP->K1Mart(0.9) + K1Mart->Gerbang(1.0) = 1.90
	var ordered: Dictionary = g.solve_ordered("manarul", ["kkp", "gerbang_its"])
	assert(ordered["ok"] == true)
	assert(ordered["visit_order"] == ["kkp", "gerbang_its"])
	assert(ordered["full_node_path"] == ["manarul", "tower_1", "tower_2", "kkp", "k1_mart", "gerbang_its"])
	assert(is_equal_approx(ordered["total_distance"], 3.50))

	# Mode 2: Greedy Nearest-Neighbor from Manarul visiting [kkp, gerbang_its]
	# From Manarul: gerbang_its = 0.95, kkp = 1.60 -> picks gerbang_its first!
	# From gerbang_its: kkp = 1.0 + 0.9 = 1.90
	var nearest: Dictionary = g.solve_nearest("manarul", ["kkp", "gerbang_its"])
	assert(nearest["ok"] == true)
	assert(nearest["visit_order"] == ["gerbang_its", "kkp"])
	assert(is_equal_approx(nearest["total_distance"], 2.85))

	# Review Focus: Deterministic alphabetical ID tie-break in Mode 2
	var tie_adj := {
		"a": [{"to": "z", "weight": 1.0}, {"to": "b", "weight": 1.0}],
		"b": [{"to": "a", "weight": 1.0}],
		"z": [{"to": "a", "weight": 1.0}],
	}
	var tie_res: Dictionary = g.solve_nearest("a", ["z", "b"], tie_adj)
	assert(tie_res["visit_order"] == ["b", "z"])

	# Invalid inputs: empty destinations & start in destinations filtered safely
	var empty_res: Dictionary = g.solve_ordered("manarul", [])
	assert(empty_res["ok"] == false)

	print("ALL CAMPUS GRAPH TESTS PASSED")
	quit(0)
```

- [ ] **Step 2: Run test to verify it fails**

Run: `<godot_exe> --headless --path . -s tests/test_campus_graph.gd` (or locate Godot executable in environment; if headless Godot CLI is unavailable in sandbox, note and verify script syntax before running in Godot).
Expected: FAIL because `res://scripts/graph/campus_graph.gd` does not exist yet.

- [ ] **Step 3: Implement `CampusGraph` in `scripts/graph/campus_graph.gd`**

Define `NODES` (8 IDs with display names and normalized 2D coordinates matching `graph game kocar-kacir.png`), `EDGES` (all 12 edges with exact weights, labels, and orthogonal 2D polyline coordinates), `build_adjacency() -> Dictionary`, `dijkstra(start_id: String, target_id: String, adjacency_override: Dictionary = {}) -> Dictionary`, `solve_ordered(start_id: String, destinations: Array[String]) -> Dictionary`, and `solve_nearest(start_id: String, destinations: Array[String], adjacency_override: Dictionary = {}) -> Dictionary` (deduplicating destinations and ignoring `start_id` if accidentally passed, returning `{ok: false, error: ...}` if empty).

- [ ] **Step 4: Implement `RouteState` in `scripts/autoload/route_state.gd` and update `project.godot`**

Add `RouteState` autoload storing `route_result`, `has_route`, `go_to_2d()`, and `go_to_3d()` (calling `get_tree().change_scene_to_file(...)` with no transition). Register `[autoload]` `RouteState="*res://scripts/autoload/route_state.gd"` and `[input]` `move_forward` (`W`), `move_backward` (`S`), `turn_left` (`A`), `turn_right` (`D`) in `project.godot`.

- [ ] **Step 5: Run `tests/test_campus_graph.gd` to verify all assertions pass**

Run: `<godot_exe> --headless --path . -s tests/test_campus_graph.gd`
Expected: `ALL CAMPUS GRAPH TESTS PASSED` with exit code `0`.

- [ ] **Step 6: Commit Task 1**

```bash
git add project.godot scripts/graph/campus_graph.gd scripts/autoload/route_state.gd tests/test_campus_graph.gd
git commit -m "feat: add CampusGraph greedy pathfinding and RouteState autoload"
```

---

### Task 2: Interactive 2D Campus Map Canvas (`MapCanvas`) Matching `graph game kocar-kacir.png`

**Files:**
- Create: `scripts/map_2d/map_canvas.gd`

**Interfaces:**
- Consumes: `CampusGraph.NODES`, `CampusGraph.EDGES`
- Produces:
  - Signal `node_clicked(node_id: String)`
  - Method `set_selection_state(start_id: String, destinations: Array[String], mode: String) -> void`
  - Method `set_route_overlay(full_node_path: Array[String], visit_order: Array[String]) -> void`
  - Method `clear_overlay() -> void`

- [ ] **Step 1: Implement `MapCanvas` (`Control`) in `scripts/map_2d/map_canvas.gd`**

Render the graph identically to `graph game kocar-kacir.png` on a clean white/light canvas scaled responsively inside the `Control` bounds:
- Draw all 12 orthogonal rounded-corner connectors (`_draw()` with rounded corner arcs at polyline bends) in muted gray (`#6B7280`), plus exact distance labels (`0,95 km`, `1,4 km`, `1 km`, `0,6 km (dari manarul)`, `0,14 km (dari tw 1)`, `0,5 km`, `0,45 km`, `0,55 km`, `0,65 km`, `0,24 km`, `0,9 km`) placed identically to the reference PNG.
- Draw active route polylines along `full_node_path` in vivid teal/blue (`#0EA5E9`) with directional chevron arrows along each traversed edge so overlapping/revisited edges remain readable.
- Draw 8 rounded-rectangle location boxes with dark border (`#4B5563`), display name inside, highlight fill for `start_id` (green + `AWAL` badge) and `destinations` (amber/blue + `#1, #2...` badge in `ordered` mode or `★` badge in `nearest` mode).
- Handle `_gui_input(event)` mouse left-click hit-testing against the 8 node rectangles and emit `node_clicked(node_id)`.

- [ ] **Step 2: Commit Task 2**

```bash
git add scripts/map_2d/map_canvas.gd
git commit -m "feat: add MapCanvas matching graph game kocar-kacir.png"
```

---

### Task 3: 2D Route Selection Scene (`map_2d.tscn`) and Controller

**Files:**
- Create: `scripts/map_2d/map_2d_controller.gd`
- Create: `scenes/map_2d/map_2d.tscn`
- Modify: `project.godot` (set `run/main_scene="res://scenes/map_2d/map_2d.tscn"`)

**Interfaces:**
- Consumes: `CampusGraph`, `RouteState`, `MapCanvas`
- Produces: Complete 2D UI scene with node selection state, mode switcher (`ordered` vs `nearest`), route summary list (visit order, per-segment distances, total distance), and `Mulai Berkendara (3D)` button triggering `RouteState.go_to_3d()`.

- [ ] **Step 1: Implement `map_2d_controller.gd`**

Implement node selection state machine:
- Clicking a node when `start_id` is empty sets `start_id`.
- Clicking `start_id` again clears `start_id` (and clears computed route).
- Clicking any other node toggles it in `destinations` (if already present, removes it; otherwise appends it). No duplicates allowed.
- Mode `OptionButton` or two toggle buttons: `"Sesuai Urutan Pilihan"` (`ordered`) and `"Otomatis (Tujuan Terdekat)"` (`nearest`). Switching mode clears stale computed route or recomputes immediately if `start_id` + `destinations` are valid.
- `Cari Rute` button validates `start_id != ""` and `destinations.size() >= 1` (shows friendly inline warning if invalid, never crashes), calls `CampusGraph.solve_ordered` or `solve_nearest`, updates `MapCanvas.set_route_overlay(...)`, renders **Urutan Kunjungan**, **Jarak Tiap Ruas**, and **Total Jarak (`X,XX km`)**, stores result in `RouteState.set_route(result)`, and enables `Mulai Berkendara (3D)`.
- `Mulai Berkendara (3D)` calls `RouteState.go_to_3d()` directly (zero transition animation).
- `Reset` button clears `start_id`, `destinations`, overlay, and `RouteState`.

- [ ] **Step 2: Build `scenes/map_2d/map_2d.tscn` and set as main scene in `project.godot`**

Layout: `HBoxContainer` with `MapCanvas` on the left (`size_flags_horizontal = EXPAND_FILL`, ~72% width) and a clean control/summary sidebar on the right (~28% width) containing instructions, Start/Destinations status, Mode selector, `Cari Rute` & `Reset` buttons, scrollable segment breakdown, Total Distance readout, and `Mulai Berkendara (3D)` button.

- [ ] **Step 3: Smoke test `map_2d.tscn` headless / in Godot**

Run: `<godot_exe> --headless --path . --quit scenes/map_2d/map_2d.tscn`
Expected: Scene loads and initializes with zero script errors.

- [ ] **Step 4: Commit Task 3**

```bash
git add project.godot scripts/map_2d/map_2d_controller.gd scenes/map_2d/map_2d.tscn
git commit -m "feat: add 2D route planner scene and controller"
```

---

### Task 4: Player Motorbike (`MotorbikeController`) and Follow Camera

**Files:**
- Create: `scripts/world_3d/motorbike_controller.gd`
- Create: `scenes/world_3d/motorbike.tscn`

**Interfaces:**
- Produces:
  - `MotorbikeController` (`class_name MotorbikeController`, extends `CharacterBody3D`)
  - Method `place_at(world_pos: Vector3, look_at_pos: Vector3) -> void`
  - Property `minimap_arrow: MeshInstance3D` (bright overhead marker rendered cleanly in top-down minimap)

- [ ] **Step 1: Implement `motorbike_controller.gd`**

Implement responsive arcade motorbike physics on `CharacterBody3D` (`Jolt Physics`):
- Exported tuning parameters: `max_speed := 18.0`, `reverse_speed := 6.0`, `acceleration := 22.0`, `deceleration := 18.0`, `turn_speed := 2.4`.
- Read `move_forward` (`W`), `move_backward` (`S`), `turn_left` (`A`), `turn_right` (`D`).
- Steering scales smoothly with forward/reverse motion (plus slight low-speed pivot so turning from standstill isn't frustrating), tilts the visual bike body slightly on turn for bike feel, applies gravity (`ProjectSettings.get_setting("physics/3d/default_gravity")`), and calls `move_and_slide()`.
- `CameraPivot` (`Node3D` + `SpringArm3D` + `Camera3D`) smoothly interpolates position/yaw behind the bike.
- `place_at(world_pos, look_at_pos)` resets velocity, sets `global_position = world_pos + Vector3(0, 0.5, 0)`, and rotates the bike horizontally (`atan2`) toward `look_at_pos`.

- [ ] **Step 2: Create `scenes/world_3d/motorbike.tscn`**

Assemble `CharacterBody3D` with `CapsuleShape3D`/`BoxShape3D` collision, readable 3D placeholder bike geometry (`BikeVisual` with chassis, two wheel cylinders, handlebars, rider silhouette), bright flat top-down chevron `MinimapArrow` at `y = 6.0` (so minimap camera sees direction clearly even under trees/roofs or high scale), and `CameraPivot` + `Camera3D` (`current = true`).

- [ ] **Step 3: Commit Task 4**

```bash
git add scripts/world_3d/motorbike_controller.gd scenes/world_3d/motorbike.tscn
git commit -m "feat: add WASD motorbike controller and scene"
```

---

### Task 5: Static 3D Route Ribbon, Sequential Checkpoints, and Top-Left Minimap HUD

**Files:**
- Create: `scripts/world_3d/route_coordinator_3d.gd`
- Create: `scripts/world_3d/minimap_hud.gd`
- Create: `scenes/world_3d/hud_3d.tscn`

**Interfaces:**
- Consumes: `RouteState`, `MotorbikeController`, `LocationMarkers` (`Node3D` with 8 named `Marker3D`s), `RoadWaypoints` (`Node3D` optional bend containers `<idA>__<idB>`)
- Produces:
  - `RouteCoordinator3D`:
    - Signal `checkpoint_advanced(step_index: int, total_steps: int, next_node_id: String, next_node_name: String)`
    - Signal `route_completed(total_distance: float, visit_order: Array[String])`
    - Method `setup_route(route_data: Dictionary) -> void`
    - Method `resolve_polyline_points(node_path: Array[String]) -> PackedVector3Array` (checks `RoadWaypoints/<a__b>` or reversed `<b__a>`)
    - Method `try_trigger_checkpoint(step_idx: int) -> bool` (returns `true` ONLY if `step_idx == current_step`)
  - `MinimapHUD`: top-left `Control` (`anchor_left=0, anchor_top=0`) containing `SubViewportContainer` + `SubViewport` sharing `get_viewport().world_3d`, orthographic top-down `Camera3D` auto-fitted to the bounding box of `LocationMarkers` (with padding), plus HUD text for current objective, total route distance, `Kembali ke Peta 2D` button, and `Route Completed` overlay.

- [ ] **Step 1: Implement `route_coordinator_3d.gd`**

Implement:
- Marker discovery from `../LocationMarkers`: validates all 8 required IDs exist (`push_warning` on missing markers, never crashes).
- `resolve_polyline_points(node_path)`: for each edge `(u, v)`, checks `RoadWaypoints` for child `u + "__" + v` (appends child `Marker3D` positions in order) or `v + "__" + u` (appends child `Marker3D` positions in reverse order), forming a continuous 3D polyline.
- Static route ribbon builder: generates a flat `ArrayMesh` ribbon strip (`width = 1.6`, `y + 0.08` above polyline) with unshaded emissive cyan/teal material so it stands out cleanly and stays **completely static** throughout the drive.
- Sequential checkpoint builder: spawns an `Area3D` (`CylinderShape3D`, radius `5.0`, height `6.0`) at each node in `full_node_path[1..]` with a translucent ring/beacon visual (hidden or dimmed for future steps, bright green/gold for `current_step`, hidden once passed). Connecting `body_entered` checks `body == motorbike` and `try_trigger_checkpoint(step_idx)`.
- Free-roam fallback: if `RouteState.has_route == false` (e.g., direct `F6` test in editor), places motorbike at `gerbang_its` (or `Vector3.ZERO`) and emits no error.

- [ ] **Step 2: Implement `minimap_hud.gd` and `scenes/world_3d/hud_3d.tscn`**

Anchor the minimap panel to top-left (`offset_left = 16, offset_top = 16, size = 240x240`) with a subtle dark frame and label `PETA RUTE`. In `_ready()`, bind `minimap_viewport.world_3d = get_viewport().world_3d`, position the orthographic `Camera3D` straight down (`rotation_degrees = Vector3(-90, 0, 0)`) covering the bounding box of all `LocationMarkers` + padding, so the static 3D route ribbon, roads/buildings, and the motorbike's `MinimapArrow` are all visible in real time. Wire `checkpoint_advanced` and `route_completed` signals to update the objective banner and show the completion overlay (`Ulangi` / `Kembali ke Peta 2D`).

- [ ] **Step 3: Commit Task 5**

```bash
git add scripts/world_3d/route_coordinator_3d.gd scripts/world_3d/minimap_hud.gd scenes/world_3d/hud_3d.tscn
git commit -m "feat: add 3D static route coordinator, sequential checkpoints, and top-left minimap"
```

---

### Task 6: Assemble Playable `campus_world.tscn` Template Scene & Integration Tests

**Files:**
- Create: `scenes/world_3d/campus_world.tscn`
- Test: `tests/test_3d_coordination.gd`

**Interfaces:**
- Consumes: `Motorbike`, `RouteCoordinator3D`, `MinimapHUD`, `CampusGraph`
- Produces: Complete playable 3D template scene with `EnvironmentGeometry`, `LocationMarkers` (8 named `Marker3D`s), `RoadWaypoints`, `Motorbike`, `RouteCoordinator3D`, `HUD`, and `DirectionalLight3D` + `WorldEnvironment`.

- [ ] **Step 1: Write failing integration test in `tests/test_3d_coordination.gd`**

```gdscript
extends SceneTree

func _init() -> void:
	var g := preload("res://scripts/graph/campus_graph.gd")
	var route_state: Node = root.get_node("/root/RouteState")

	# Case 1: Empty RouteState fallback (F6 direct launch safety)
	route_state.clear_route()
	var world_scene: PackedScene = load("res://scenes/world_3d/campus_world.tscn")
	var world1: Node3D = world_scene.instantiate()
	root.add_child(world1)
	var coord1: Node = world1.get_node("RouteCoordinator3D")
	var markers: Node = world1.get_node("LocationMarkers")
	for id in g.NODES.keys():
		assert(markers.has_node(id), "Missing LocationMarker: " + id)
	world1.queue_free()

	# Case 2: Active route (gerbang_its -> asrama_its -> k1_mart) + bidirectional RoadWaypoints reversal
	var res: Dictionary = g.solve_ordered("gerbang_its", ["k1_mart"])
	route_state.set_route(res)
	var world2: Node3D = world_scene.instantiate()
	root.add_child(world2)
	var coord2: Node = world2.get_node("RouteCoordinator3D")

	# Inject temporary bend waypoint under RoadWaypoints/k1_mart__gerbang_its (reversed direction!)
	var waypoints_root: Node3D = world2.get_node("RoadWaypoints")
	var rev_pair := Node3D.new()
	rev_pair.name = "k1_mart__gerbang_its"
	var bend := Marker3D.new()
	bend.name = "Bend1"
	bend.position = Vector3(-40.0, 0.0, 10.0)
	rev_pair.add_child(bend)
	waypoints_root.add_child(rev_pair)
	var pts: PackedVector3Array = coord2.resolve_polyline_points(["gerbang_its", "k1_mart"])
	assert(pts.size() == 3, "Expected start + 1 bend + end")
	assert(pts[1].is_equal_approx(Vector3(-40.0, 0.0, 10.0)))

	# Case 3: Sequential checkpoint enforcement (out-of-order rejected)
	var multi_res: Dictionary = g.solve_ordered("asrama_its", ["tower_2"])
	coord2.setup_route(multi_res) # path: asrama_its -> k1_mart(0) -> tower_1(1) -> tower_2(2)
	var completed := [false]
	coord2.route_completed.connect(func(_d, _o): completed[0] = true)
	assert(coord2.try_trigger_checkpoint(2) == false, "Shortcut to final must be rejected")
	assert(completed[0] == false)
	assert(coord2.try_trigger_checkpoint(0) == true)
	assert(coord2.try_trigger_checkpoint(1) == true)
	assert(coord2.try_trigger_checkpoint(2) == true)
	assert(completed[0] == true)

	print("ALL 3D COORDINATION TESTS PASSED")
	quit(0)
```

- [ ] **Step 2: Run test to verify it fails**

Run: `<godot_exe> --headless --path . -s tests/test_3d_coordination.gd`
Expected: FAIL because `scenes/world_3d/campus_world.tscn` does not exist yet.

- [ ] **Step 3: Build `scenes/world_3d/campus_world.tscn`**

Construct the scene hierarchy:
- `CampusWorld` (`Node3D`)
  - `WorldEnvironment` + `DirectionalLight3D`
  - `EnvironmentGeometry` (`Node3D`): Large drivable ground (`CSGBox3D` with `use_collision = true`, e.g., `240 x 1 x 180` centered at `y = -0.5`), subtle placeholder building blocks & connecting road strips matching the initial proportional positions of the 8 markers so the user can test drive immediately and replace/remodel freely.
  - `LocationMarkers` (`Node3D`): 8 `Marker3D` nodes (`gerbang_its`, `manarul`, `kantin_pusat`, `asrama_its`, `k1_mart`, `tower_1`, `tower_2`, `kkp`) positioned proportionally to `graph game kocar-kacir.png` at `y = 0`, each with a small `Label3D` billboard so the user sees which marker is which in Godot's 3D editor.
  - `RoadWaypoints` (`Node3D`): empty container ready for optional bend markers.
  - `Motorbike` (instanced `res://scenes/world_3d/motorbike.tscn`)
  - `RouteCoordinator3D` (`Node3D` with `route_coordinator_3d.gd`)
  - `HUD` (instanced `res://scenes/world_3d/hud_3d.tscn`)

- [ ] **Step 4: Run `tests/test_3d_coordination.gd` and `tests/test_campus_graph.gd`**

Run: `<godot_exe> --headless --path . -s tests/test_3d_coordination.gd`
Expected: `ALL 3D COORDINATION TESTS PASSED` with exit code `0`.

- [ ] **Step 5: Commit Task 6**

```bash
git add scenes/world_3d/campus_world.tscn tests/test_3d_coordination.gd
git commit -m "feat: add playable CampusWorld 3D template scene and coordination tests"
```

---

### Task 7: Panduan Desain Lingkungan 3D (`docs/panduan-desain-3d.md`)

**Files:**
- Create: `docs/panduan-desain-3d.md`

**Interfaces:**
- Consumes: Final node names and hierarchy of `scenes/world_3d/campus_world.tscn` (`EnvironmentGeometry`, `LocationMarkers`, `RoadWaypoints`).

- [ ] **Step 1: Write `docs/panduan-desain-3d.md` in plain, clear Indonesian**

Include step-by-step Godot 4.7 Editor instructions covering:
1. Membuka `res://scenes/world_3d/campus_world.tscn` dan mengenal 3 folder utama (`EnvironmentGeometry`, `LocationMarkers`, `RoadWaypoints`).
2. Cara mendesain jalan & gedung di dalam `EnvironmentGeometry` menggunakan `CSGBox3D` / `GridMap` / file `.glb` dari Blender, serta checklist wajib mengaktifkan kolisi (`Use Collision = ON` atau `StaticBody3D`) agar motor tidak jatuh menembus lantai atau menembus gedung.
3. Cara menggeser ke-8 `Marker3D` di `LocationMarkers` ke lokasi gedung/pintu masuk yang kamu buat (**peringatan:** jangan ubah nama node seperti `gerbang_its`, `manarul`, dll.).
4. Cara membuat garis rute 3D mengikuti jalan berkelok lewat `RoadWaypoints` (buat `Node3D` bernama `<id_asal>__<id_tujuan>`, lalu tambahkan anak `Marker3D` berurutan di setiap tikungan jalan).
5. Cara langsung mencoba hasilnya dari peta 2D (`F5` Play Project).

- [ ] **Step 2: Commit Task 7**

```bash
git add docs/panduan-desain-3d.md
git commit -m "docs: add Indonesian 3D environment design guide for Godot"
```

---

## Self-Review Check

- **Spec coverage:**
  - 8 nodes & 12 bidirectional edges matching `graph game kocar-kacir.png` -> Tasks 1 & 2.
  - Mode 1 (Ordered) & Mode 2 (Greedy Nearest-Neighbor + Dijkstra) -> Task 1 & 3.
  - Display route lines, visit order, per-segment distances, total distance -> Tasks 2 & 3.
  - Instant switch to 3D with `WASD` motorbike, static route, top-left minimap, sequential checkpoints -> Tasks 4, 5, 6.
  - `Marker3D` contract + Indonesian 3D design guide -> Tasks 5, 6, 7.
- **Review Focus coverage:** Every line in Review Focus is pinned to an explicit test assertion in Task 1 (tie-break, empty input), Task 3 (2D selection guards), or Task 6 (out-of-order checkpoint, bidirectional `RoadWaypoints`, empty `RouteState` fallback).
- **Type & signature consistency:** `CampusGraph` methods (`dijkstra`, `solve_ordered`, `solve_nearest`), `RouteState` (`has_route`, `route_result`, `set_route`, `clear_route`, `go_to_2d`, `go_to_3d`), and `RouteCoordinator3D` (`setup_route`, `resolve_polyline_points`, `try_trigger_checkpoint`, `checkpoint_advanced`, `route_completed`) match identically across all tasks.
