extends Node3D
## Map 1, the Dark Forest [Sir, 2026-11-20; docs/spec-map1-dark-forest.md;
## docs/plan-map1-dark-forest.md]: the geometry. The camp (with the town in the
## valley behind it, walled off), seeded pathways (straight, bend, slope pieces,
## lined with bamboo and walls) and the 60 x 60 m wrap-around combat chunk,
## drawn as 3 x 3 identical tiles that follow the player. The rules live in
## map1_rules.gd; main.gd drives both. World axes: +X east, -Z north (the map
## runs north from the camp), +Y up; metres.

const DarkForest = preload("res://scripts/world/dark_forest.gd") # kit trees, props, materials
const ArtDirection = preload("res://scripts/render/art_direction.gd")
const Map1Fog = preload("res://scripts/world/map1_fog.gd")
const Map1Rules = preload("res://scripts/core/map1_rules.gd")
const RouteTree = preload("res://scripts/core/route_tree.gd")
const MIST_SHADER := "res://assets/shaders/map1/mist.gdshader"
const HOLLOWS := 8               # mist patches gather in this many of a field's lowest spots

# ---- layout (spec §1-§3) ------------------------------------------------------------
const CHUNK := 60.0
const HALF := 30.0
const PATH_HALF := 3.0           # walkable half width of a pathway
const WALL_OFF := 3.4            # invisible walls this far from the centreline
const BAMBOO_OFF := 4.6          # region test: a point this close to the centreline is in the pathway
# The layout pass [Sir, 2026-11-20; docs/plan-map1-layout-pass.md §1]: irregular
# ranks of culms set into raised banks, lit inside, black behind; grass verges.
const CULM_IN := 3.75            # the nearest stems (outside the 3.4 m walls)
const CULM_OUT := 6.0            # real stalks only in the front band; image cards behind [Sir, 2026-11-27]
const CULMS_PER_M := 8.0         # per side, across the front band (was 20 over 3.75-10.5 m)
# Bamboo cards [Sir, 2026-11-27; Astra's brief RECompile-Astra-Bamboo-Impostors.md]: two layers of
# image cards behind the real stalks, a dense grove in alpha-scissored tiles.
const CARD_LAT := {"near": 7.5, "far": 10.5}    # their distance from a path's centreline
const CARD_EDGE := {"near": 4.0, "far": 7.0}    # ... and out from a closed field's edge
const CARD_CAMP := {"near": 8.5, "far": 12.0}   # ... and out from the camp's grove line (below)
const CAMP_FLANK_OFF := 6.0                      # the grove line: this far outside the camp's box ...
const CAMP_FLANK_WIDEN := Vector2(140.0, 215.0)  # ... bowing out gently between these z (a sharp bow drops the inside row: a gap) ...
const CAMP_FLANK_X := Vector2(35.0, 113.0)       # ... to these x: its near cards (8.5 m out) clear the town (x 29..119) ...
const CAMP_FLANK_STALKS_PAST := 10.0             # real stalks down the flanks to this far past the camp's south edge
const CAMP_FLANK_END := 300.0                    # ... to the ridge behind it
const CARD_W := 8.0              # one tile: 8 m wide ...
const CARD_H := 24.0             # ... 24 m tall, its baseline on the ground (the bank)
const CARD_SINK := 0.4           # the baseline sits this far into the ground (no light under it on a slope)
const CARD_OVERLAP := 0.5        # each card reaches this far past its segment's ends (the joins stay shut at bends)
const CARD_VARIANTS := 4
const CARD_SCISSOR := 0.5
const CARD_DIR := "res://assets/map1_bamboo/" # Astra's cards (HANDOFF.md): grove_0<1-4>_<near|far>.tres
const CARD_FAR_SHIFT := 4.0      # the far row starts this far along, so its gaps show other stalks
const BANK_H := 2.2              # the banks rise this much over 2.5-8 m from the centreline
const BANK_R := Vector2(2.5, 8.0)
const STRIP_X := [-16.0, -13.0, -9.0, -6.5, -4.6, -3.4, -2.0, 0.0, 2.0, 3.4, 4.6, 6.5, 9.0, 13.0, 16.0] # floor cross-section
const FLOOR_HALF := 13.0         # the floor proper (lane and banks); past it the ground slopes away into the earth
const TURN_SPREAD_M := 8.0       # a floor cross-section faces the centreline this far either side
const FALL_OFF := 3.6            # ... this far down over the last 3 m: no edge ever hangs in the air
const VERGE_DENSITY := 3.2       # grass cards per m² along the verges
const LANE_TUFTS := 0.035        # a few tufts on the walking line
const BAMBOO_SHADER := "res://assets/shaders/map1/bamboo.gdshader"
const WALL_H := 8.0
const CAMPFIRE := Vector3(75, 0, 129)
const SPAWN := {"at": Vector3(75, 0, 134), "yaw": 0.0}  # the camp, facing north (the forest)
const CAMP_BOX := [Vector2(61, 115), Vector2(92, 146)]   # walled camp floor (x/z min, max)
const CAMP_MOUTH := Vector3(75, 0, 115)                 # Pathway #0 starts here
const CAMP_FOG_END := 260.0      # the camp: the town and the valley in view [Sir, 2026-11-27: the town is seen from the camp]
const CAMP_FOG_BLEND_M := 12.0   # ... closing to VIS.camp (30 m) over Pathway #0's first metres, then the pathway's ramp to 20 m
const EDGE_FRONT := 2.6          # a closed field's real stalks: this deep past its edge; cards behind
const EDGE_DEPTH := 8.0          # a closed field's treeline (and the ground under it) reaches this far beyond its edge
const CURTAIN_SIZE := Vector2(BAMBOO_OFF * 2.0 + 4.0, WALL_H + 2.0) # a seal's fog curtain, 13.2 x 10 m [M-03, A-02]
const CURTAIN_AHEAD := 1.8       # in front of the seal's wall (the wall inside the fog; the thicket past the shader's 2.5 m soft contact)
const CURTAIN_TWEEN_S := 1.2     # its cover 0 -> 1 (fog_curtain.gdshader)
const UNLOAD_M := 22.0           # into a pathway this far (past the 20 m visibility): the area behind unloads [plan-map1-visibility]
const SAME_EDGE_OFFSET := 18.0   # two exits on one edge sit this far either side of its middle, bending apart
const EDGES := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)] # N E S W: a field's edges, outward
const ENTRANCE_CLEAR := 9.0
const EXIT_CLEAR := 5.5
const CENTRE_CLEAR := 7.0        # an open middle to fight in
# The combat field [layout pass §3, Sir]: grass only, a few natural rocks, hills.
const ROCKS := Vector2i(6, 9)    # half-buried rocks per chunk: the only cover
const HILL_K := 0.52             # the two waves' scale: steepest face ~24 degrees on the 2 m triangles (under 25)
const FIELD_STEP := 2.0          # the surface grid (mesh, collider and height_at share its triangles)
const GRASS_CELL := 10.0         # grass drawn per cell (shared by the 9 tiles)
const FIELD_GRASS := 5.0         # cards per m²: no bare ground from eye height
const BLEND_M := 10.0            # a pathway's floor blends into the field over its last (or first) metres
const TOWN_AT := Vector3(75, -7, 240)  # the town's anchor, ~106 m from the spawn [layout pass §2]
const TOWN_TINT := Color(0.82, 0.78, 0.9) # the night palette over the kit's colour map

var rng := RandomNumberGenerator.new()
var seed_value := 0
var tree: RefCounted             # RouteTree [plan-map1-branching-route]: what each chunk's ways out are, where they lead
var ground_mat: Material
var camp: Node3D
var town: Node3D
var camp_loaded := false
var pathways: Array = []         # {node, pts, length, index, sealed, seal_t, from}
var chunk := {}                  # the combat chunk: {centre, base_y, layout, tiles, tile, wrap, entry, border, edge_solids, index}
var next_chunk := {}             # built when a pathway is committed, entered at its end
var old_chunk := {}              # being left: unloads when the pathway behind seals
var vis_now := 30.0             # the player's visibility this frame (main sets it): the camp's sky and lights follow
var grass_reach := 25.0         # how far the field's grass draws now (set_grass_reach)
const PEACE_GRASS := {"low": 25.0, "medium": 32.0, "high": 40.0} # a closed field's grass reach per preset [plan-map1-visibility]
var chunks_built := 0
var log_lines: Array = []
var fog: Node3D                  # Map1Fog: banks, sheets, breathing visibility
## CH-01 [Sir, 2026-11-29]: the route journal. Every change to what is built or loaded is logged, in
## order, as [op, args...]; replay() rebuilds the same world from the seed by running them again. The
## world's draws (one shared rng) come out the same, so do the pathways, seals, borders and exits.
var journal: Array = []
var _replaying := false
var seal_busy_until_ms := 0     # a fog seal's curtain is closing until then (no character switch)

## A fog seal or its curtain is in progress.
func sealing() -> bool:
	return Time.get_ticks_msec() < seal_busy_until_ms

func _log(op: Array) -> void:
	if not _replaying: journal.append(op)

func _pathway_by_index(index: int) -> Dictionary:
	for pw in pathways:
		if int(pw.index) == index: return pw
	return {}

## Rebuilds the world a journal describes: reset(seed), then every logged change in order, with any
## field-closing exit build run to its end and every queued build job flushed.
var replay_failed := false
func replay(seed_in: int, ops: Array, tree_in: RefCounted = null) -> void:
	_replaying = true
	replay_failed = false
	reset(seed_in, tree_in)
	for op in ops:
		match String(op[0]):
			"enter_pw":
				var pw := _pathway_by_index(int(op[1]))
				if not pw.is_empty(): pw.entered = true
			"take_exit":
				var pw := _pathway_by_index(int(op[1]))
				if not pw.is_empty():
					pw.entered = true
					_take_exit(pw)
			"seal":
				var pw := _pathway_by_index(int(op[1]))
				if not pw.is_empty(): _seal(pw, float(op[2]), bool(op[3]))
			"unload_camp": _unload_camp()
			"unload_behind": _unload_behind(_pathway_by_index(int(op[1])))
			"enter_chunk": _enter_next_chunk()
			"tile":
				if not chunk.is_empty():
					chunk.tile = op[1]
					_place_tiles(chunk)
			"start_combat": start_combat()
			"end_combat":
				if not (op[2] is Array): # a journal from before the branching route: unknown layout
					replay_failed = true
					break
				end_combat(op[1], op[2])
				while chunk.has("exit_job"):
					flush_jobs()
					_advance_exit_build(chunk)
			"skip_to_field": skip_to_field()
			"camp_return":
				var pw := _pathway_by_index(int(op[1]))
				if not pw.is_empty(): _return_to_camp(pw)
			"boss_enter": enter_boss_arena()
			"boss_leave": leave_boss_arena()
			"boss_defeated": boss_defeated(op[1])
			"load_end":
				var pw := _pathway_by_index(int(op[1]))
				if not pw.is_empty(): _load_end(pw, int(op[2]))
			"unload_end":
				var pw := _pathway_by_index(int(op[1]))
				if not pw.is_empty(): _unload_end(pw, int(op[2]))
		flush_jobs()
	flush_jobs()
	journal = ops.duplicate(true)
	_replaying = false
	streaming = true

# ---- diagnostics [2026-11-25] -------------------------------------------------------
# Per-stage build cost, off unless a harness turns it on (tests/render/map1_transitions.gd).
# Nothing here changes behaviour: mark() returns at once when prof_on is false.
static var prof := {}            # stage -> [total usec, calls]
static var prof_on := false
static func mark(stage: String, started_us: int) -> void:
	if not prof_on: return
	var row: Array = prof.get(stage, [0, 0])
	row[0] = int(row[0]) + (Time.get_ticks_usec() - started_us)
	row[1] = int(row[1]) + 1
	prof[stage] = row
	prof_log.append([Engine.get_process_frames(), stage, Time.get_ticks_usec() - started_us]) # which frame paid for it (M-07)
static var prof_log: Array = []   # [process frame, stage, usec], while prof_on
static func prof_reset() -> void:
	prof.clear()
	prof_log.clear()

# ---- build ---------------------------------------------------------------------------

## The fixed part, once: the moon and the camp fire light (kept as lamps). Returns
## {node, spawn, solids, bounds, lamps} like the other levels.
func build(parent: Node3D) -> Dictionary:
	name = "DarkForest"
	parent.add_child(self)
	ground_mat = _ground_material()
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-50, -30, 0)
	moon.light_energy = 0.9
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = ArtDirection.FOG_END # nothing past the opaque fog is seen: no shadows drawn there [perf]
	add_child(moon)
	var fire := OmniLight3D.new()
	fire.name = "CampFire"
	fire.position = CAMPFIRE + Vector3(0, 1.2, 0)
	fire.light_color = Color(1.0, 0.55, 0.25)
	fire.light_energy = 3.5
	fire.omni_range = 16.0
	fire.shadow_enabled = false
	fire.set_meta("base_energy", 3.5)
	fire.set_meta("flicker", "fire")
	add_child(fire)
	fog = Map1Fog.new()
	add_child(fog)
	fog.setup(1)
	var lamps: Array[OmniLight3D] = [fire]
	return {"node": self, "spawn": SPAWN, "solids": [], "bounds": nav_bounds(), "lamps": lamps}

static func _ground_material() -> Material:
	const GM := "res://assets/BinbunGrass/src/materials/grass_01/grass_ground_01.tres"
	const GS := "res://assets/BinbunGrass/src/shader/ground_lit.gdshader"
	if ResourceLoader.exists(GM) and ResourceLoader.exists(GS):
		var gm: ShaderMaterial = (load(GM) as ShaderMaterial).duplicate()
		gm.shader = load(GS)
		gm.set_shader_parameter("color_gradient", load("res://scripts/world/grass_field.gd").night_palette())
		return gm
	return DarkForest.material("ground")

## A new run (or the first): the camp, Pathway #0 and the first combat chunk,
## everything else gone. Same seed, same corridor.
func reset(seed_in: int, tree_in: RefCounted = null) -> void:
	tree = tree_in if tree_in != null else RouteTree.make(seed_in, "wizard")
	streaming = false # a load: everything built at once [M-07]
	_jobs.clear()
	journal = []
	seed_value = seed_in
	rng.seed = seed_in ^ 0x6d61
	for n in [camp, town]:
		if n != null and is_instance_valid(n): n.free()
	for pw in pathways: if is_instance_valid(pw.node): pw.node.free()
	for c in [chunk, next_chunk, old_chunk]: _free_chunk(c)
	pathways = []
	chunk = {}
	next_chunk = {}
	old_chunk = {}
	chunks_built = 0
	log_lines = []
	var fire: Node3D = get_node_or_null("CampFire")
	if fire: fire.visible = true
	_geo = {}
	_place = {}
	_build_camp_side()

## The camp, the town, Pathway #0 and main chunk 1 at the end of it: a run's start, and a return to the
## camp (backtracking) [plan-map1-branching-route §1]. Everything is at its fixed place.
func _build_camp_side() -> void:
	var first: Dictionary = tree.nodes[0].exits[0] # the camp's one way: Pathway #0 to main chunk 1
	var to := int(first.to)
	var pts: Array = edge_pts(0, to)
	var f: Dictionary = node_field(to)
	var pw := _build_pathway(CAMP_MOUTH, float(first.length), 0, "camp", {"flat": CAMP_MOUTH.y}, f.layout, Vector2i(0, -1), 0, pts, f) # its banks settle onto the camp's ground
	pw.to = to
	pw.from_node = 0
	_build_camp(pw.pts)
	_build_town()
	camp_loaded = true
	var fire: Node3D = get_node_or_null("CampFire")
	if fire: fire.visible = true
	next_chunk = _build_chunk(pw.pts[pw.pts.size() - 1], f.layout, Vector2i(0, -1), false, float(f.base_y))
	next_chunk.node = to

# ---- the fixed layout [plan-map1-branching-route §1-§2]: every tree node has one place in the world and
# every tree edge one pathway, so a way back is the same pathway reversed to the same chunk, down to the
# camp. Pure per (seed, tree): computed on demand and cached.
var _geo := {}                   # "a>b" (a the parent) -> the pathway's centreline, from a's mouth to b's
var _place := {}                 # node id -> {layout, centre, base_y}: its field

## The edge a -> b's centreline (a is b's parent), from a's exit mouth to b's entrance.
func edge_pts(a: int, b: int) -> Array:
	var k := "%d>%d" % [a, b]
	if _geo.has(k): return _geo[k]
	var d: Vector2i = tree.node(b).cell - tree.node(a).cell
	var length := 50.0
	for e in tree.node(a).exits: if int(e.to) == b: length = float(e.length)
	var r := RandomNumberGenerator.new()
	var start := CAMP_MOUTH
	if a == 0:
		r.seed = seed_value ^ 0x6d61 # Pathway #0 keeps the shape this seed always gave it
		r.randf()
	else:
		r.seed = hash([seed_value, a, b])
		var fa := node_field(a)
		start = (fa.centre as Vector3) + Vector3(d.x, 0, d.y) * HALF
		start.y = field_world(fa, start)
	var pts := pathway_points(r, start, length, d)
	_geo[k] = pts
	return pts

## A node's field: its layout, centre and base height (where its pathway in arrives).
func node_field(id: int) -> Dictionary:
	if _place.has(id): return _place[id]
	var parent := int(tree.node(id).parent)
	var d: Vector2i = tree.node(id).cell - tree.node(parent).cell
	var pts := edge_pts(parent, id)
	var e: Vector3 = pts[pts.size() - 1]
	var f := {"layout": chunk_layout(node_layout_seed(id)), "centre": Vector3(e.x, e.y, e.z) + Vector3(d.x, 0, d.y) * HALF, "base_y": e.y}
	_place[id] = f
	return f

## The way between two neighbouring nodes, from `from` to `to`: the edge's centreline, reversed when it
## runs back toward the parent.
func way_pts(from: int, to: int) -> Array:
	if int(tree.node(to).parent) == from: return edge_pts(from, to)
	var pts: Array = edge_pts(to, from).duplicate()
	pts.reverse()
	return pts

## A pathway's dressing seed: one per edge, whichever way it is walked (Pathway #0 keeps its own).
func way_dress_seed(a: int, b: int) -> int:
	if mini(a, b) == 0: return seed_value * 7919 + 17
	return hash([seed_value, mini(a, b), maxi(a, b), "dress"]) & 0x7fffffff

## A chunk's layout seed: one per tree node, so a chunk revisited (backtracking) is the same field.
func node_layout_seed(id: int) -> int:
	return seed_value * 31 + id * 1009 + 1

# ---- the camp and the town -----------------------------------------------------------

var camp_solids: Array = []

func _build_camp(path_points: Array) -> void:
	camp_solids = []
	camp = Node3D.new()
	camp.name = "Camp"
	add_child(camp)
	var size := CAMP_BOX[1] - CAMP_BOX[0]
	var floor_body := DarkForest._box(camp, Vector3(CAMP_BOX[0].x + size.x * 0.5, -0.1, CAMP_BOX[0].y + size.y * 0.5), Vector3(size.x, 0.2, size.y), null, "floor", [], false)
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size # the valley mesh (shoulders) carries on round it
	fm.mesh = pm
	fm.position = Vector3(0, 0.1, 0)
	fm.material_override = ground_mat
	floor_body.add_child(fm)
	for i in 3: # benches round the fire (log colliders)
		var a := TAU * float(i) / 3.0 + 0.4
		var at := CAMPFIRE + Vector3(cos(a) * 2.6, 0.0, sin(a) * 2.6)
		var has_bench := DarkForest.prop_available("Bench")
		DarkForest._box(camp, at + Vector3(0, 0.2, 0), Vector3(1.8, 0.4, 0.45), DarkForest.material("log"), "log_%d" % i, camp_solids, not has_bench, rad_to_deg(-a) + 90.0)
		if has_bench:
			var b := DarkForest.prop("Bench", 1.8)
			b.name = "bench_%d" % i
			b.position = at
			b.rotation.y = -a + PI * 0.5
			camp.add_child(b)
	DarkForest._dress_camp(camp, camp_solids)
	# Walls: round the camp floor, open only at the forest mouth (north) [spec §1].
	var lo: Vector2 = CAMP_BOX[0]
	var hi: Vector2 = CAMP_BOX[1]
	var mouth_l := CAMP_MOUTH.x - PATH_HALF
	var mouth_r := CAMP_MOUTH.x + PATH_HALF
	for w in [[Vector3(lo.x - 0.3, WALL_H * 0.5, (lo.y + hi.y) * 0.5), Vector3(0.6, WALL_H, size.y + 1.0), "camp_wall_w"],
			[Vector3(hi.x + 0.3, WALL_H * 0.5, (lo.y + hi.y) * 0.5), Vector3(0.6, WALL_H, size.y + 1.0), "camp_wall_e"],
			[Vector3((lo.x + hi.x) * 0.5, WALL_H * 0.5, hi.y + 0.3), Vector3(size.x + 1.0, WALL_H, 0.6), "camp_wall_town"], # the town: in view, out of reach
			[Vector3((lo.x + mouth_l) * 0.5, WALL_H * 0.5, lo.y - 0.3), Vector3(mouth_l - lo.x, WALL_H, 0.6), "camp_wall_nw"],
			[Vector3((mouth_r + hi.x) * 0.5, WALL_H * 0.5, lo.y - 0.3), Vector3(hi.x - mouth_r, WALL_H, 0.6), "camp_wall_ne"]]:
		DarkForest._box(camp, w[0], w[1], null, w[2], camp_solids, false)
	# The forest edge [layout pass §2]: ranks of bamboo behind the north wall (the
	# entrance, its own sightline); grassy shoulders on the other sides; no trees.
	var stems := []
	for k in 830: # two rows of real stalks [Sir, 2026-11-27]; the third is the cards behind

		var x := rng.randf_range(lo.x - 16.0, hi.x + 16.0)
		if absf(x - CAMP_MOUTH.x) < PATH_HALF + 0.6: continue
		var row: int = k % 2
		var back: float = [1.2, 5.8][row] + rng.randf_range(-0.75, 0.75) + sin(x * 0.28 + row) * 0.65
		var z := lo.y - back + (maxf(lo.x - x, x - hi.x) * 0.8 if (x < lo.x or x > hi.x) else 0.0) # round the corners onto the shoulders
		if float(path_project(path_points, Vector3(x, 0, z)).gap) < CULM_IN: continue
		stems.append([Vector3(x, valley_y(x, z), z), clampf(back / 12.0, 0.0, 1.0)])
	var frng := RandomNumberGenerator.new() # its own: the world's draws after this stay as they were
	frng.seed = seed_value * 131 + 7
	for k in 360: # the same two rows down both flanks [M-02]: the lit wall wraps the camp, the cards carry on behind
		var east := k % 2 == 0
		var row2: int = (k / 2) % 2
		var fz := frng.randf_range(lo.y + 2.0, hi.y + CAMP_FLANK_STALKS_PAST)
		var back2: float = [1.2, 5.8][row2] + frng.randf_range(-0.75, 0.75) + sin(fz * 0.28 + row2) * 0.65
		var fx: float = hi.x + back2 if east else lo.x - back2
		stems.append([Vector3(fx, valley_y(fx, fz), fz), clampf(back2 / 12.0, 0.0, 1.0)])
	_culms(camp, stems, "CampBamboo")
	# The grove wraps the camp [M-02, 2026-11-27]: up the west flank, along the forest edge, down
	# the east flank, and on down the valley round the town to its ridge (no wall end in the 260 m view).
	var edge_line := []
	var flank := func(z: float, west: bool) -> Vector3:
		var k := smoothstep(CAMP_FLANK_WIDEN.x, CAMP_FLANK_WIDEN.y, z)
		return Vector3(lerpf(lo.x - CAMP_FLANK_OFF, CAMP_FLANK_X.x, k) if west else lerpf(hi.x + CAMP_FLANK_OFF, CAMP_FLANK_X.y, k), 0, z)
	var z := CAMP_FLANK_END
	while z > lo.y:
		edge_line.append(flank.call(z, true))
		z -= 10.0
	edge_line.append(flank.call(lo.y, true))
	edge_line.append(flank.call(lo.y, false))
	z = lo.y + 10.0
	while z <= CAMP_FLANK_END:
		edge_line.append(flank.call(z, false))
		z += 10.0
	var camp_h := func(q: Vector3, _along: float, _lat: float) -> float: return valley_y(q.x, q.z)
	var off_path := func(q: Vector3) -> bool: return float(path_project(path_points, q).gap) > FLOOR_HALF
	for set in CARD_CAMP:
		_card_row(camp, edge_line, -1.0, float(CARD_CAMP[set]), set, camp_h, off_path, 9000 + (1 if set == "far" else 0)) # -1: the line's left, always outward (west, north, east)
	var tufts := []
	for k in int(size.x * size.y * 2.2):
		var q := Vector3(rng.randf_range(lo.x, hi.x), 0.0, rng.randf_range(lo.y, hi.y))
		if Vector2(q.x - CAMPFIRE.x, q.z - CAMPFIRE.z).length() < 4.2: continue # the fire and its seats
		if absf(q.x - CAMPFIRE.x) < 1.6 and q.z > CAMPFIRE.z: continue # the trail down to the town
		tufts.append(q)
	_grass(camp, tufts, "CampGrass")

## The valley behind the camp [layout pass §2]: open grassy banks either side of a
## trail winding down toward the town (y falls 9 m per 100 m), then a ridge.
## Height at world (x, z); the camp floor (inside CAMP_BOX) stays flat.
static func valley_y(x: float, z: float) -> float:
	var u := z - CAMP_BOX[1].y
	var out: float = maxf(CAMP_BOX[0].x - x, x - CAMP_BOX[1].x)
	var bank_shape: float = 4.0 + 3.8 * sin(z * 0.14) + (3.2 if x > CAMP_MOUTH.x else -2.4)
	var shoulder: float = smoothstep(0.0, 14.0, out) * bank_shape
	if u <= 0.0:
		return shoulder
	var dx := x - valley_trail(z)
	var open := 1.0 - smoothstep(50.0, 78.0, u) # the banks part where the valley opens onto the town
	var far_slope := smoothstep(70.0, 135.0, u) * 18.0 # the town climbs the far side, facing the camp
	return shoulder * (1.0 - smoothstep(0.0, 18.0, u)) + 1.45 * far_slope - 0.09 * u + smoothstep(3.0, 16.0, absf(dx)) * (3.8 + 2.8 * sin(u * 0.13 + dx * 0.12)) * smoothstep(0.0, 14.0, u) * open + 1.1 * sin(u * 0.18) * smoothstep(4.0, 24.0, u) * open

static func valley_trail(z: float) -> float:
	return CAMPFIRE.x + 6.0 * sin((z - CAMP_BOX[1].y) * 0.065)

func _build_town() -> void:
	town = Node3D.new()
	town.name = "Town"
	add_child(town)
	# The ground: one mesh from the camp's sides down the valley (2 m grid).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := 15.0
	var x1 := 135.0
	var z0: float = CAMP_BOX[0].y - 14.0
	var z1 := TOWN_AT.z + 70.0
	var step := 2.0
	var x := x0
	while x < x1:
		var z := z0
		while z < z1:
			for q in [Vector2(0, 0), Vector2(step, 0), Vector2(0, step), Vector2(step, 0), Vector2(step, step), Vector2(0, step)]:
				var px: float = x + q.x
				var pz: float = z + q.y
				var py := valley_y(px, pz)
				if px > CAMP_BOX[0].x and px < CAMP_BOX[1].x and pz > CAMP_BOX[0].y and pz < CAMP_BOX[1].y: py = -0.05 # under the camp floor
				st.set_uv(Vector2(px, pz) * 0.31)
				st.add_vertex(Vector3(px, py, pz))
			z += step
		x += step
	st.generate_normals()
	var slope := MeshInstance3D.new()
	slope.name = "Valley"
	slope.mesh = st.commit()
	slope.material_override = ground_mat
	slope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(slope)
	# The trail: a strip conforming to the ground, ~2.6 m wide, down toward the roofs.
	var earth: StandardMaterial3D = earth_material().duplicate()
	earth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR # [Dark Forest swap 2026-11-24]
	earth.alpha_scissor_threshold = 0.5
	earth.vertex_color_use_as_albedo = true
	earth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zt: float = CAMP_BOX[1].y - 8.0
	while zt < TOWN_AT.z - 24.0:
		var za := zt
		var zb := zt + 2.0
		var w := lerpf(1.6, 1.0, clampf((za - CAMP_BOX[1].y) / 90.0, 0.0, 1.0))
		var quad := []
		for v in [[za, -w], [za, w], [zb, w], [zb, -w]]:
			var tx: float = valley_trail(v[0]) + float(v[1]) if v[0] > CAMP_BOX[1].y else CAMPFIRE.x + float(v[1])
			var ty: float = (valley_y(tx, v[0]) if v[0] > CAMP_BOX[1].y else 0.0) + 0.04
			quad.append(Vector3(tx, ty, v[0]))
		for i in [0, 1, 2, 0, 2, 3]:
			var fade: float = smoothstep(CAMP_BOX[1].y - 8.0, CAMP_BOX[1].y + 3.0, quad[i].z)
			ps.set_color(Color(1, 1, 1, 0.82 * fade))
			ps.set_normal(Vector3.UP)
			ps.set_uv(Vector2(quad[i].x, quad[i].z) * 0.31)
			ps.add_vertex(quad[i])
		zt = zb
	var path := MeshInstance3D.new()
	path.name = "TownPath"
	path.mesh = ps.commit()
	path.material_override = earth
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(path)
	# Grass on the banks near the camp (it fades out with distance anyway).
	var tufts := []
	for k in 9000:
		var q := Vector3(rng.randf_range(CAMP_BOX[0].x - 14.0, CAMP_BOX[1].x + 14.0), 0, rng.randf_range(CAMP_BOX[1].y, CAMP_BOX[1].y + 40.0))
		if absf(q.x - valley_trail(q.z)) < 2.0 and rng.randf() > 0.035: continue
		q.y = valley_y(q.x, q.z)
		tufts.append(q)
	for k in 2500: # and the shoulders beside the camp
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var qx: float = (CAMP_BOX[0].x - rng.randf_range(0.5, 14.0)) if side < 0.0 else (CAMP_BOX[1].x + rng.randf_range(0.5, 14.0))
		var q2 := Vector3(qx, 0, rng.randf_range(CAMP_BOX[0].y, CAMP_BOX[1].y))
		q2.y = valley_y(q2.x, q2.z)
		tufts.append(q2)
	_grass(town, tufts, "ValleyGrass")
	# The town: Astra's A-04 scene (Quaternius Medieval Village, CC0), its root at TOWN_AT,
	# unit scale, no rotation; heights baked to that anchor (assets/map1_town/HANDOFF.md).
	var houses: Node3D = preload("res://assets/map1_town/town.tscn").instantiate()
	houses.name = "TownScene"
	houses.position = TOWN_AT
	town.add_child(houses)
	town_panes = (houses.get_node("Windows/Panes") as MeshInstance3D).material_override
	town_lamps = []
	for lamp in ["Gate", "Market", "WestLane"]: town_lamps.append(houses.get_node("Lamps/" + lamp))
	_town_lights(smoothstep(30.0, CAMP_FOG_END, vis_now))
	var ridge_m := StandardMaterial3D.new()
	ridge_m.albedo_color = Color(0.13, 0.16, 0.2)
	ridge_m.roughness = 1.0
	for k in 12:
		var hill := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 16
		sm.rings = 8
		hill.mesh = sm
		hill.material_override = ridge_m
		var hx := TOWN_AT.x - 76.0 + k * 13.0
		hill.position = Vector3(hx, TOWN_AT.y + 9.0, TOWN_AT.z + 62.0 + 8.0 * cos(hx))
		hill.scale = Vector3(65, 32 + 23 * absf(sin(hx * 0.08)), 45)
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		town.add_child(hill)
	var vista: Node3D = preload("res://assets/map1_vista/valley_layers.tscn").instantiate()
	vista.position = CAMPFIRE
	town.add_child(vista)
	var skyline := MeshInstance3D.new()
	skyline.name = "ValleySky"
	var dome := SphereMesh.new()
	dome.radius = 224.0
	dome.height = 448.0
	skyline.mesh = dome
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://assets/shaders/map1/valley_sky.gdshader")
	sky_material.set_shader_parameter("cloud_tex_01", preload("res://assets/BinbunSky/textures/clouds/clouds_01.tres"))
	sky_material.set_shader_parameter("cloud_tex_02", preload("res://assets/BinbunSky/textures/clouds/clouds_02.tres"))
	skyline.material_override = sky_material
	skyline.position = CAMPFIRE
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(skyline)

const TOWN_LAMP_ENERGY := 0.85   # each lamp at full (HANDOFF.md)
var town_panes: ShaderMaterial   # the town's lit windows (town_windows.gdshader, `glow` 0..1)
var town_lamps: Array = []       # its three OmniLight3D lamps
## The town's windows and lamps at `v` (0 dark .. 1 lit): they fade with the camp's fog.
func _town_lights(v: float) -> void:
	if town_panes: town_panes.set_shader_parameter("glow", v)
	for lamp: OmniLight3D in town_lamps:
		if not is_instance_valid(lamp): continue
		lamp.light_energy = TOWN_LAMP_ENERGY * v
		lamp.visible = v > 0.001

## Earth.png (the layout pack's original 128 px ground detail) as a night soil.
static var _earth: StandardMaterial3D
static func earth_material() -> StandardMaterial3D:
	if _earth != null: return _earth
	_earth = StandardMaterial3D.new()
	_earth.albedo_color = Color(0.66, 0.6, 0.48)
	if ResourceLoader.exists("res://assets/textures/map1/earth.png"): _earth.albedo_texture = load("res://assets/textures/map1/earth.png")
	_earth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST # [Dark Forest swap 2026-11-24]
	_earth.roughness = 1.0
	return _earth

# ---- pathways ---------------------------------------------------------------------------

## A pathway's centreline from `start`, heading north, `length` metres along the
## ground: seeded pieces (straight, bend = a sideways jog, slope up or down),
## ending in a 10 m straight into the next chunk. Pure (same rng state, same path).
static func pathway_points(r: RandomNumberGenerator, start: Vector3, length: float, dir := Vector2i(0, -1), lean := 0) -> Array:
	var pts: Array = [start]
	var p := start + Vector3(0, 0, -5)
	pts.append(p)
	var coin := r.randf()
	var drift := (5.5 if coin < 0.5 else -5.5) if lean == 0 else 5.5 * float(lean) # `lean`: bends only to that side (two exits on one edge bend apart)
	p += Vector3(drift, 0.8, -8)
	pts.append(p)
	var along := path_length(pts)
	while along < length - 10.0:
		var left := length - 10.0 - along
		var pick := r.randf()
		var step := 0.0
		var q := p
		if pick < 0.4 or left < 8.0: # straight
			step = minf(r.randf_range(8.0, 16.0), left)
			q = p + Vector3(0, 0, -step)
		elif pick < 0.75: # bend: jog sideways and on
			var lat := r.randf_range(3.0, 6.0) * (1.0 if r.randf() < 0.5 else -1.0)
			if lean != 0: lat = absf(lat) * float(lean)
			if absf(drift + lat) > 10.0: lat = 0.0 if lean != 0 else -lat
			drift += lat
			var fwd := minf(12.0, left)
			step = Vector2(lat, fwd).length()
			q = p + Vector3(lat, 0, -fwd)
		else: # slope up or down
			var fwd2 := minf(14.0, left)
			var dy := r.randf_range(1.0, 2.5) * (1.0 if r.randf() < 0.5 else -1.0) * fwd2 / 14.0
			step = Vector2(fwd2, dy).length()
			q = p + Vector3(0, dy, -fwd2)
		pts.append(q)
		p = q
		along += step
	pts.append(p + Vector3(0, 0, -maxf(10.0, length - along)))
	if dir != Vector2i(0, -1): # built heading north, turned to head `dir`
		var yaw := atan2(-float(dir.x), -float(dir.y))
		for i in pts.size(): pts[i] = start + (pts[i] - start).rotated(Vector3.UP, yaw)
	return pts

static func path_length(pts: Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()): n += Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
	return n

## Ground distance along the centreline to the point nearest `p`, the gap to it,
## and the height there: {along, gap, y}.
static func path_project(pts: Array, p: Vector3) -> Dictionary:
	var best := {"along": 0.0, "gap": INF, "y": float(pts[0].y)}
	var acc := 0.0
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1].x, pts[i - 1].z)
		var b := Vector2(pts[i].x, pts[i].z)
		var ab := b - a
		var u := clampf((Vector2(p.x, p.z) - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var gap := Vector2(p.x, p.z).distance_to(a + ab * u)
		if gap < float(best.gap):
			best = {"along": acc + ab.length() * u, "gap": gap, "y": lerpf(pts[i - 1].y, pts[i].y, u)}
		acc += ab.length()
	return best

static func path_point(pts: Array, along: float) -> Vector3:
	var acc := 0.0
	for i in range(1, pts.size()):
		var seg := Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
		if acc + seg >= along or i == pts.size() - 1:
			return (pts[i - 1] as Vector3).lerp(pts[i], clampf((along - acc) / maxf(seg, 1e-6), 0.0, 1.0))
		acc += seg
	return pts[pts.size() - 1]

## The banks: height over the lane at `lateral` metres from the centreline.
static func bank(lateral: float) -> float:
	var a := absf(lateral)
	return smoothstep(BANK_R.x, BANK_R.y, a) * BANK_H - maxf(0.0, a - FLOOR_HALF) / 3.0 * FALL_OFF

func _build_pathway(start: Vector3, length: float, index: int, from: String, start_field := {}, end_layout := {}, dir := Vector2i(0, -1), lean := 0, pts_in := [], end_field_in := {}, dress_seed := -1) -> Dictionary:
	var _prof_t := Time.get_ticks_usec()
	var pts: Array = pts_in if not pts_in.is_empty() else pathway_points(rng, start, length, dir, lean)
	var end_field := end_field_in
	if end_field.is_empty() and not end_layout.is_empty():
		var e: Vector3 = pts[pts.size() - 1]
		end_field = {"layout": end_layout, "centre": e + Vector3(dir.x, 0, dir.y) * HALF, "base_y": e.y}
	var plen := path_length(pts)
	var node := Node3D.new()
	node.name = "Pathway_%d" % index
	add_child(node)
	var solids := []
	# The floor: a strip across the lane and up the banks (one cross-section per
	# centreline point, joined), with a matching collider.
	var mouth_end := 0
	var mouth_visual := Node3D.new()
	mouth_visual.name = "FirstBend"
	node.add_child(mouth_visual)
	var rows := []
	var acc := 0.0
	for i in range(1, pts.size()): # a cross-section every metre or so (the blends into a field are curves)
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg := Vector2(b.x - a.x, b.z - a.z).length()
		var n_sub := maxi(1, int(ceilf(seg / 1.25)))
		for k in range(0 if i == 1 else 1, n_sub + 1):
			var t := float(k) / n_sub
			var c0: Vector3 = a.lerp(b, t)
			# The cross-section faces along the centreline 8 m either side: a bend's turn spreads
			# over ~16 m, so even the floor's outer edge keeps moving forward (no fold on the inside).
			var here := acc + seg * t
			var pa: Vector3 = path_point(pts, maxf(here - TURN_SPREAD_M, 0.0))
			var pb: Vector3 = path_point(pts, minf(here + TURN_SPREAD_M, plen))
			var d := Vector3(pb.x - pa.x, 0, pb.z - pa.z).normalized()
			var side := Vector3(-d.z, 0, d.x)
			var row := []
			for x in STRIP_X:
				var q: Vector3 = c0 + side * float(x) + Vector3(0, bank(x), 0)
				q.y = _blend_field(q, acc + seg * t, plen, start_field, end_field)
				row.append(q)
			rows.append(row)
		if i == 2: mouth_end = rows.size()-1
		acc += seg
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for i in range(1, rows.size()):
		for k in range(1, STRIP_X.size()):
			var quad := [rows[i - 1][k - 1], rows[i - 1][k], rows[i][k], rows[i][k - 1]]
			if _folded(quad): continue # the inside of a tight bend: the floor overlaps itself there, the rest covers it
			for q in [0, 2, 1, 0, 3, 2]:
				st.set_uv(Vector2(quad[q].x, quad[q].z) * 0.25)
				st.add_vertex(quad[q])
				faces.append(quad[q])
		if i == mouth_end and from == "chunk":
			_path_surface(mouth_visual, st)
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_path_surface(node, st)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	node.add_child(body)
	# Walls along both sides, now (the lane's collision); the dressing (bamboo ranks, grass
	# verges, cards) as jobs: at once at load, spread over frames at run time [M-07].
	for i in range(1, pts.size()):
		var n := Vector3(-(pts[i].z - pts[i - 1].z), 0, pts[i].x - pts[i - 1].x).normalized()
		for s in [-1.0, 1.0]:
			_wall(node, pts[i - 1] + n * WALL_OFF * float(s), pts[i] + n * WALL_OFF * float(s), solids, "wall_%d_%d" % [i, int(s)])
	var drng := RandomNumberGenerator.new() # the dressing's own draws: the world's stay in order however it is spread
	drng.seed = dress_seed if dress_seed >= 0 else seed_value * 7919 + index * 131 + 17
	var dress := {"stems": [], "tufts": [], "culms": 0, "grid": {}}
	_job(func(): dress.grid = _tri_grid(faces))
	for i in range(1, pts.size()):
		_job(func(): if is_instance_valid(node): _dress_segment(pts, i, faces, dress, drng, plen, start_field, end_field))
		if i == 2 and from == "chunk":
			_job(func():
				if not is_instance_valid(mouth_visual): return
				_culms(mouth_visual, dress.stems, "Bamboo", drng)
				_grass(mouth_visual, dress.tufts, "Verge", drng)
				dress.culms += dress.stems.size()
				dress.stems = []
				dress.tufts = [])
	_job(func():
		if not is_instance_valid(node): return
		_culms(node, dress.stems, "Bamboo", drng)
		_grass(node, dress.tufts, "Verge", drng)
		dress.culms += dress.stems.size())
	var path_h := func(q: Vector3, along: float, lat: float) -> float:
		return _blend_field(q + Vector3(0, bank(lat), 0), along, plen, start_field, end_field)
	var off_fields := func(q: Vector3) -> bool: return not _in_loaded_field(q)
	for side in [-1.0, 1.0]:
		for set in CARD_LAT:
			_job(func(): if is_instance_valid(node): _card_row(node, pts, side, float(CARD_LAT[set]), set, path_h, off_fields, index * 7 + (1 if side > 0 else 0) + (10 if set == "far" else 0)))
	var pw := {"node": node, "pts": pts, "length": plen, "index": index, "sealed": false, "seal_t": -1.0, "from": from, "solids": solids, "entered": false,
		"start_field": start_field, "end_field": end_field, "dir": dir}
	var bounds := Rect2(Vector2(pts[0].x, pts[0].z), Vector2.ZERO)
	for pt in pts:
		bounds = bounds.expand(Vector2(pt.x, pt.z))
	pw.sample_bounds = bounds.grow(BAMBOO_OFF + 2.51)
	pathways.append(pw)
	log_lines.append("pathway %d: %.0f m, %d pieces" % [index, pw.length, pts.size() - 1])
	mark("build_pathway", _prof_t)
	return pw

## A row of bamboo cards beside `line` (its points, any direction): on `side` (+1 the line's
## right, heading along it), `lat` m out, in CARD_W segments that follow its bends, each
## a random variant. `height(q, along, lat)` is the ground there; `keep(q)` false skips a
## spot (a field, another path's floor). A segment that comes within lat - 1.5 m of the
## line (the inside of a bend) is halved, then dropped: no card ever stands nearer the
## lane than its row. One MultiMesh per (set, variant).
func _card_row(parent: Node3D, line: Array, side: float, lat: float, set: String, height: Callable, keep: Callable, seed_in: int) -> void:
	var r := RandomNumberGenerator.new() # its own: the world's draws stay as they were
	r.seed = seed_value * 977 + seed_in
	var plen := path_length(line)
	var spans: Array = []
	var a := 0.0
	if set == "far" and plen > CARD_FAR_SHIFT + 1.0:
		spans.append(Vector2(0.0, CARD_FAR_SHIFT))
		a = CARD_FAR_SHIFT
	while a < plen - 0.05:
		spans.append(Vector2(a, minf(a + CARD_W, plen)))
		a += CARD_W
	var xforms := {}
	var segs := PackedVector3Array()
	var recent: Array = [] # the last three variants: the next is none of them (HANDOFF.md)
	while not spans.is_empty():
		var sp: Vector2 = spans.pop_front()
		var p0 := _card_foot(line, sp.x, side, lat)
		var p1 := _card_foot(line, sp.y, side, lat)
		var ok := true
		for k in 5:
			var q := p0.lerp(p1, k / 4.0)
			if float(path_project(line, q).gap) < lat - 1.5 or not keep.call(q): ok = false
		if not ok:
			if sp.y - sp.x > CARD_W * 0.3: # halve it once or twice; else leave the gap to the stalks and the fog
				spans.push_front(Vector2((sp.x + sp.y) * 0.5, sp.y))
				spans.push_front(Vector2(sp.x, (sp.x + sp.y) * 0.5))
			continue
		var run := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
		var w := run.length()
		if w < 0.5: continue
		var x_axis := run / w * (-1.0 if side > 0.0 else 1.0) # the quad's front (+Z = x cross up) toward the line
		var y0 := INF # the lowest ground under it (5 samples): no light under a card where the ground dips mid-span
		for k in 5: y0 = minf(y0, height.call(p0.lerp(p1, k / 4.0), lerpf(sp.x, sp.y, k / 4.0), lat))
		y0 -= CARD_SINK
		var mid := (p0 + p1) * 0.5
		var basis := Basis(x_axis * (w + CARD_OVERLAP * 2.0), Vector3.UP * CARD_H, x_axis.cross(Vector3.UP))
		var pick: Array = range(CARD_VARIANTS).filter(func(v): return not v in recent)
		var variant: int = pick[r.randi() % pick.size()]
		recent.append(variant)
		if recent.size() > 3: recent.pop_front()
		var key := "%s_%d" % [set, variant]
		if not xforms.has(key): xforms[key] = []
		xforms[key].append(Transform3D(basis, Vector3(mid.x, y0 + CARD_H * 0.5, mid.z) - parent.global_position))
		segs.append(Vector3(p0.x, y0, p0.z))
		segs.append(Vector3(p1.x, y0, p1.z))
	for key in xforms:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _card_quad()
		mm.instance_count = xforms[key].size()
		for i in mm.instance_count: mm.set_instance_transform(i, xforms[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Cards_" + key
		mi.multimesh = mm
		mi.material_override = _card_material(key)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	if not segs.is_empty():
		var holder := parent.get_node_or_null("CardRows")
		if holder == null:
			holder = Node3D.new()
			holder.name = "CardRows"
			parent.add_child(holder)
		var all: PackedVector3Array = holder.get_meta("segments", PackedVector3Array()) # world-space pairs (tests read them headless)
		all.append_array(segs)
		holder.set_meta("segments", all)

## A card row's foot `along` the line: out to `side` by `lat`, square to the line's
## direction over TURN_SPREAD_M either side (so a bend's cards turn with the floor).
static func _card_foot(line: Array, along: float, side: float, lat: float) -> Vector3:
	var plen := path_length(line)
	var c0 := path_point(line, along)
	var pa := path_point(line, maxf(along - TURN_SPREAD_M, 0.0))
	var pb := path_point(line, minf(along + TURN_SPREAD_M, plen))
	var d := Vector3(pb.x - pa.x, 0, pb.z - pa.z).normalized()
	return c0 + Vector3(-d.z, 0, d.x) * lat * side

## Inside any loaded closed field's own tile (cards never stand on a field).
func _in_loaded_field(q: Vector3) -> bool:
	for c in [chunk, next_chunk, old_chunk]:
		if c.is_empty() or c.get("wrap", false): continue
		var tc: Vector3 = c.centre + Vector3(c.tile.x * CHUNK, 0, c.tile.y * CHUNK)
		if absf(q.x - tc.x) < HALF and absf(q.z - tc.z) < HALF: return true
	return false

static var _card_mesh: QuadMesh
static func _card_quad() -> QuadMesh:
	if _card_mesh == null:
		_card_mesh = QuadMesh.new()
		_card_mesh.size = Vector2.ONE
	return _card_mesh

## A card's material: Astra's tile if imported, else a generated stand-in. Alpha scissor,
## a normal map, lit and fogged, both faces, no shadows (set on the instance).
static var _card_mats := {}
static func _card_material(key: String) -> StandardMaterial3D:
	if _card_mats.has(key): return _card_mats[key]
	var parts := key.split("_") # <set>_<variant>
	var path := CARD_DIR + "grove_%02d_%s.tres" % [int(parts[1]) + 1, parts[0]]
	var m: StandardMaterial3D
	if ResourceLoader.exists(path):
		m = (load(path) as StandardMaterial3D).duplicate()
	else:
		m = StandardMaterial3D.new()
		var gen: Array = _card_stand_in(key)
		m.albedo_texture = gen[0]
		m.normal_enabled = true
		m.normal_texture = gen[1]
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = CARD_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS # crisp texels (the low-poly retro anchor, docs/decisions.md); mipmaps keep the distance from shimmering
	m.roughness = 1.0
	_card_mats[key] = m
	return m

## The stand-in until Astra's cards arrive: stalks with nodes on clear ground, hard alpha,
## a rounded normal across each stalk; the far set darker, toward the fog. 256 x 768 (8 x 24 m).
static func _card_stand_in(key: String) -> Array:
	var far := key.begins_with("far")
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var w := 256
	var h := 768
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var nimg := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0, 0, 0, 0))
	nimg.fill(Color(0.5, 0.5, 1.0))
	var fog := Color("1a1f1c")
	for k in 26:
		var cx := r.randf_range(0.0, float(w))
		var half_w := r.randf_range(2.5, 6.5)
		var tone := r.randf_range(0.6, 1.0) * (0.55 if far else 1.0)
		var base := Color(0.07, 0.11, 0.095).lerp(fog, 0.55 if far else 0.15) * tone
		var node_gap := r.randf_range(38.0, 64.0)
		for y in h:
			for x in range(int(cx - half_w), int(cx + half_w) + 1):
				var xx := posmod(x, w) # tiles across the card's edges
				var u := (float(x) - cx) / half_w
				var ring := 1.25 if fposmod(float(y), node_gap) < 2.0 else 1.0
				var col := base * (0.75 + 0.25 * (1.0 - u * u)) * ring
				col.a = 1.0
				img.set_pixel(xx, y, col)
				nimg.set_pixel(xx, y, Color(0.5 + 0.45 * u, 0.5, sqrt(maxf(0.0, 1.0 - 0.2 * u * u)) * 0.5 + 0.5))
	img.generate_mipmaps()
	nimg.generate_mipmaps()
	return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(nimg)]

## A floor quad standing steeper than MAX_FLOOR_TILT_DEG (or turned over): only where the
## wide floor overlaps itself on the inside of a bend. Drawn, it is a slab of ground.
const MAX_FLOOR_TILT_DEG := 72.0
static func _folded(quad: Array) -> bool:
	var lim := cos(deg_to_rad(MAX_FLOOR_TILT_DEG))
	for tri in [[0, 2, 1], [0, 3, 2]]:
		var n: Vector3 = ((quad[tri[1]] as Vector3) - quad[tri[0]]).cross((quad[tri[2]] as Vector3) - quad[tri[0]])
		if n.length() < 1e-6: continue
		if -n.normalized().y < lim: return true # facing up is -y for Godot's clockwise front faces
	return false

## One centreline segment's dressing (pathway `pts`, segment i): bamboo stems in the front
## band and grass tufts on the banks and lane, onto `dress` [M-07: one job per segment].
func _dress_segment(pts: Array, i: int, faces: PackedVector3Array, dress: Dictionary, r: RandomNumberGenerator, plen: float, start_field: Dictionary, end_field: Dictionary) -> void:
	var a: Vector3 = pts[i - 1]
	var b: Vector3 = pts[i]
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var d := flat.normalized()
	var n := Vector3(-d.z, 0, d.x)
	var seg_len := flat.length()
	for s in [-1.0, 1.0]:
		for k in int(seg_len * CULMS_PER_M): # the stands overlap at the joints (a little past each end)
			var t := r.randf_range(-1.5, seg_len + 1.5)
			var lat := r.randf_range(CULM_IN, CULM_OUT)
			var base: Vector3 = a.lerp(b, clampf(t / maxf(seg_len, 0.01), 0.0, 1.0)) + d * (t - clampf(t, 0.0, seg_len)) + n * lat * float(s)
			base.y += bank(lat)
			var ab := path_project(pts, base)
			if float(ab.gap) < CULM_IN - 0.05: continue # a bend's overlap reaching into the next segment's lane
			base.y = _blend_field(base, float(ab.along), plen, start_field, end_field)
			var fy := _surface_y(faces, dress.grid, base) # on the floor as built (M-04: a bend's turned sections sit lower)
			if not is_nan(fy): base.y = fy
			dress.stems.append([base, (lat - CULM_IN) / (CULM_OUT - CULM_IN)])
		for k in int(seg_len * (BANK_R.y + 1.0 - 2.2) * VERGE_DENSITY):
			var t2 := r.randf() * seg_len
			var lat2 := r.randf_range(2.2, BANK_R.y + 1.0)
			var q: Vector3 = a.lerp(b, t2 / maxf(seg_len, 0.01)) + n * lat2 * float(s)
			q.y += bank(lat2)
			q.y = _blend_field(q, float(path_project(pts, q).along), plen, start_field, end_field)
			var qy := _surface_y(faces, dress.grid, q)
			if not is_nan(qy): q.y = qy
			dress.tufts.append(q)
	for k in int(seg_len * 4.4 * VERGE_DENSITY * LANE_TUFTS):
		var q2: Vector3 = a.lerp(b, r.randf()) + n * r.randf_range(-2.2, 2.2)
		q2.y = _blend_field(q2, float(path_project(pts, q2).along), plen, start_field, end_field)
		dress.tufts.append(q2)

# ---- build jobs [M-07] ----------------------------------------------------------------------
# Run-time building is split into jobs and spread over frames under a budget, so no frame
# pays for a whole pathway or chunk. At load (streaming off) a job runs at once.
const JOB_BUDGET_US := 6000      # per frame: the frame's other work and the render fit beside it at 60 Hz
var streaming := false           # true while the run is live (main turns it on once the map is built)
var _jobs: Array[Callable] = []
var job_us_frame := 0            # what the jobs cost this frame
var frame_build_us := 0          # what update() cost this frame: main defers a nav rebuild past a busy frame
var hold_frame := false          # main sets it when it rebuilds navigation: that frame builds nothing more

func _job(f: Callable) -> void:
	if streaming: _jobs.append(f)
	else: f.call()

## Run queued jobs until the budget is spent (at least one). Returns true when the queue
## has just emptied.
func _run_jobs(frame_t: int = -1) -> bool:
	job_us_frame = 0
	if _jobs.is_empty(): return false
	var t0 := Time.get_ticks_usec()
	var since := frame_t if frame_t >= 0 else t0 # the frame's map work so far (a streamed grass cell) counts
	while not _jobs.is_empty():
		var f: Callable = _jobs.pop_front()
		var t1 := Time.get_ticks_usec()
		f.call()
		mark("job", t1)
		if Time.get_ticks_usec() - since >= JOB_BUDGET_US: break
	job_us_frame = Time.get_ticks_usec() - t0
	return _jobs.is_empty()

func jobs_pending() -> bool:
	return not _jobs.is_empty()

## Everything queued, now (tests, and anything that must see the finished world).
func flush_jobs() -> void:
	while not _jobs.is_empty(): (_jobs.pop_front() as Callable).call()

const TRI_CELL := 2.0
## Triangles (`faces`, three points each) bucketed by TRI_CELL m cells of their xz bounds.
static func _tri_grid(faces: PackedVector3Array) -> Dictionary:
	var grid := {}
	for t in range(0, faces.size(), 3):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		for cx in range(floori(minf(a.x, minf(b.x, c.x)) / TRI_CELL), floori(maxf(a.x, maxf(b.x, c.x)) / TRI_CELL) + 1):
			for cz in range(floori(minf(a.z, minf(b.z, c.z)) / TRI_CELL), floori(maxf(a.z, maxf(b.z, c.z)) / TRI_CELL) + 1):
				var key := Vector2i(cx, cz)
				if not grid.has(key): grid[key] = PackedInt32Array()
				grid[key].append(t)
	return grid

## The top of the surface `faces` at q's xz (where overlapping triangles meet, the highest,
## as a ray from above finds it), or NAN off it.
static func _surface_y(faces: PackedVector3Array, grid: Dictionary, q: Vector3) -> float:
	var best := NAN
	var p := Vector2(q.x, q.z)
	for t: int in grid.get(Vector2i(floori(q.x / TRI_CELL), floori(q.z / TRI_CELL)), PackedInt32Array()):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		var bc := Geometry3D.get_triangle_barycentric_coords(Vector3(p.x, 0, p.y), Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), Vector3(c.x, 0, c.z))
		if bc == Vector3.ZERO or bc.x < -1e-4 or bc.y < -1e-4 or bc.z < -1e-4: continue
		var y := a.y * bc.x + b.y * bc.y + c.y * bc.z
		if is_nan(best) or y > best: best = y
	return best

func _path_surface(parent: Node3D, st: SurfaceTool) -> void:
	st.generate_normals()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = st.commit()
	floor_mesh.material_override = ground_mat # the field's own ground (world-space noise): no seam where the floor blends into a field
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(floor_mesh)

## Bamboo culms (one shared stem mesh, Bamboo.gdshader), [base, darkness] each:
## Tall, leaning culms and a sparse overhead canopy.
func _culms(parent: Node3D, stems: Array, nm: String, r: RandomNumberGenerator = null) -> MultiMeshInstance3D:
	var g: RandomNumberGenerator = r if r else rng
	var culm := CylinderMesh.new()
	culm.radial_segments = 5 # [Dark Forest swap 2026-11-24: the pack's culm budget]
	culm.rings = 0
	culm.height = 1.0
	culm.top_radius = 0.5
	culm.bottom_radius = 0.5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = culm
	mm.instance_count = stems.size()
	for i in stems.size():
		var h := g.randf_range(36.0, 59.0) + 18.0 * float(stems[i][1])
		var w := g.randf_range(0.23, 0.48)
		var b := Basis(Vector3.FORWARD, g.randf_range(-0.095, 0.095)) * Basis(Vector3.RIGHT, g.randf_range(-0.06, 0.06))
		var base: Vector3 = stems[i][0]
		mm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(w, h, w)), base + b * Vector3(0, h * 0.5 - 0.3, 0)))
		mm.set_instance_custom_data(i, Color(float(stems[i][1]), 0, 0, 0))
	var inst := MultiMeshInstance3D.new()
	inst.name = nm
	inst.multimesh = mm
	var feet := PackedVector3Array() # the stems' feet (parent space): a multimesh's instances are not readable headless
	for st in stems: feet.append(st[0])
	inst.set_meta("feet", feet)
	var mat := ShaderMaterial.new()
	mat.shader = load(BAMBOO_SHADER)
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	if nm != "ClosedThicket" and stems.size() >= 48:
		var fronds := MultiMesh.new()
		fronds.transform_format = MultiMesh.TRANSFORM_3D
		fronds.mesh = _leaf_spray()
		fronds.instance_count = stems.size() / 48
		for i in fronds.instance_count:
			var base: Vector3 = stems[i * 48][0]
			var angle := float(i) * 2.4
			fronds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, angle), base + Vector3.UP * (11.0 + 5.0 * sin(angle))))
		var leaves := MultiMeshInstance3D.new()
		leaves.multimesh = fronds
		leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(leaves)
	return inst

static var leaf_mesh: Mesh
static func _leaf_spray() -> Mesh:
	if leaf_mesh: return leaf_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var base := Vector3(float(i)*0.19, sin(float(i)*0.15)*0.6, 0)
		var side := 1.0 if i%2 == 0 else -1.0
		var tip := base + Vector3(1.0, -0.35, side * 1.1)
		for q in [base, base + Vector3(0.32,0,side*0.68), tip, base, tip, base+Vector3(0.65,0,side*0.32)]: st.add_vertex(q)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color("36483e")
	st.set_material(m)
	leaf_mesh = st.commit()
	return leaf_mesh

## BinbunGrass cards (the project's grass material, fading out with distance) at `spots`.
static var _grass_material: ShaderMaterial
static var _grass_card: QuadMesh
func _grass(parent: Node3D, spots: Array, nm: String, r: RandomNumberGenerator = null) -> MultiMeshInstance3D:
	var g: RandomNumberGenerator = r if r else rng
	var GrassField = load("res://scripts/world/grass_field.gd")
	if not GrassField.available() or spots.is_empty(): return null
	if _grass_material == null:
		_grass_material = (load(GrassField.MATERIAL) as ShaderMaterial).duplicate()
		_grass_material.shader = load(GrassField.FADE_SHADER)
		_grass_material.set_shader_parameter("color_gradient", GrassField.night_palette())
		_grass_material.set_shader_parameter("fade_start", GrassField.view_distance * 0.7)
		_grass_material.set_shader_parameter("fade_end", GrassField.view_distance)
		_grass_card = QuadMesh.new()
		_grass_card.size = Vector2(0.85, 0.55)
		_grass_card.subdivide_width = 2
		_grass_card.subdivide_depth = 2
		_grass_card.center_offset = Vector3(0, 0.275, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_card
	mm.instance_count = spots.size()
	for i in spots.size():
		var sc := g.randf_range(0.8, 1.3)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * sc), spots[i]))
	var inst := MultiMeshInstance3D.new()
	inst.name = nm
	inst.multimesh = mm
	inst.material_override = _grass_material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst

## A wall between a and b (a rotated box for the physics) and, for the nav grid,
## 1 m boxes along it (a rotated box's AABB would close the path).
func _wall(parent: Node3D, a: Vector3, b: Vector3, solids: Array, nm: String) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var wall_len := flat.length() + 1.2
	var mid := (a + b) * 0.5
	var body := StaticBody3D.new()
	body.name = nm
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, WALL_H + absf(b.y - a.y), wall_len)
	col.shape = box
	body.add_child(col)
	body.transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), mid + Vector3(0, WALL_H * 0.5, 0))
	parent.add_child(body)
	var n := int(ceilf(wall_len))
	for k in n + 1:
		var p := a.lerp(b, float(k) / maxf(n, 1))
		solids.append(AABB(Vector3(p.x - 0.4, p.y, p.z - 0.4), Vector3(0.8, WALL_H, 0.8)))

# ---- the combat chunk ---------------------------------------------------------------------

## A pathway point's floor height: the lane and banks (q.y), blended into the
## field's own surface over the BLEND_M metres next to a field (the seams match).
func _blend_field(q: Vector3, along: float, plen: float, start_field: Dictionary, end_field: Dictionary) -> float:
	var y := q.y
	if not end_field.is_empty():
		var w := smoothstep(BLEND_M, 0.0, plen - along)
		if w > 0.0: y = lerpf(y, float(end_field.flat) if end_field.has("flat") else field_world(end_field, q), w)
	if not start_field.is_empty():
		var w2 := smoothstep(BLEND_M, 0.0, along)
		if w2 > 0.0: y = lerpf(y, float(start_field.flat) if start_field.has("flat") else field_world(start_field, q), w2)
	return y + (0.035 if not start_field.is_empty() else 0.0)

## A chunk's contents in its own frame (x/z in [-30, 30], 0 = centre): the hills'
## phases and a few half-buried rocks [[x, z, w, d, h, yaw, kind]], clear of the
## entrance (south), the exit mouths (north) and the middle. Pure per seed.
static func chunk_layout(seed_in: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_in
	var phase := Vector3(r.randf_range(0, CHUNK), r.randf_range(0, CHUNK), r.randf_range(0, CHUNK))
	var clear := [[Vector2(0, HALF - 2.0), ENTRANCE_CLEAR], [Vector2.ZERO, CENTRE_CLEAR]]
	for d: Vector2i in EDGES: # an exit may open on any edge, in its middle or SAME_EDGE_OFFSET either side
		for off in [0.0, -SAME_EDGE_OFFSET, SAME_EDGE_OFFSET]:
			clear.append([Vector2(d) * (HALF - 2.0) + Vector2(absf(d.y), absf(d.x)) * off, EXIT_CLEAR])
	var rocks := []
	var want := r.randi_range(ROCKS.x, ROCKS.y)
	var tries := 0
	while rocks.size() < want and tries < 300:
		tries += 1
		var w := r.randf_range(1.4, 3.4)
		var dd := r.randf_range(1.2, 3.0)
		var h := r.randf_range(0.7, 2.0)
		var rad := Vector2(w, dd).length() * 0.5
		var pnt := Vector2(r.randf_range(-HALF + 3.0, HALF - 3.0), r.randf_range(-HALF + 3.0, HALF - 3.0))
		var ok := absf(pnt.x) < HALF - 2.0 - rad and absf(pnt.y) < HALF - 2.0 - rad
		for c in clear: if pnt.distance_to(c[0]) < float(c[1]) + rad: ok = false
		for o in rocks: if pnt.distance_to(Vector2(o[0], o[1])) < rad + 6.0: ok = false
		if ok: rocks.append([pnt.x, pnt.y, w, dd, h, r.randf_range(0, 180), r.randi() % 3])
	return {"seed": seed_in, "phase": phase, "trees": [], "rocks": rocks}

## The hills [layout pass §3]: layout.gd's two 60 m-periodic waves at HILL_K, a
## phase per chunk; the same at opposite edges (the wrap has no seam).
static func waves(phase: Vector3, x: float, z: float) -> float:
	var a := TAU / CHUNK
	return HILL_K * (3.8 * sin(a * (x + phase.x)) * cos(a * (z + phase.y)) + 2.1 * sin(a * (x - 2.0 * z + phase.z)))

static func wave_normal(phase: Vector3, x: float, z: float) -> Vector3:
	var a := TAU / CHUNK
	var dx := HILL_K * (3.8 * a * cos(a * (x + phase.x)) * cos(a * (z + phase.y)) + 2.1 * a * cos(a * (x - 2.0 * z + phase.z)))
	var dz := HILL_K * (-3.8 * a * sin(a * (x + phase.x)) * sin(a * (z + phase.y)) - 4.2 * a * cos(a * (x - 2.0 * z + phase.z)))
	return Vector3(-dx, 1.0, -dz).normalized()

## The field's height over its base, at a grid corner (the entrance's middle is 0).
static func grid_h(lay: Dictionary, x: float, z: float) -> float:
	return waves(lay.phase, x, z) - waves(lay.phase, 0.0, HALF)

## The field's height at local (x, z), on the same triangles as its mesh and collider.
static func field_h(lay: Dictionary, x: float, z: float) -> float:
	x = fposmod(x + HALF, CHUNK) - HALF
	z = fposmod(z + HALF, CHUNK) - HALF
	var gx := floorf((x + HALF) / FIELD_STEP) * FIELD_STEP - HALF
	var gz := floorf((z + HALF) / FIELD_STEP) * FIELD_STEP - HALF
	var fx := (x - gx) / FIELD_STEP
	var fz := (z - gz) / FIELD_STEP
	var g: PackedFloat32Array = _grid(lay)
	var n := int(CHUNK / FIELD_STEP) + 1
	var i := clampi(int(roundf((gx + HALF) / FIELD_STEP)), 0, n - 2)
	var j := clampi(int(roundf((gz + HALF) / FIELD_STEP)), 0, n - 2)
	var y00 := g[j * n + i]
	var y10 := g[j * n + i + 1]
	var y01 := g[(j + 1) * n + i]
	if fx + fz <= 1.0: return y00 + fx * (y10 - y00) + fz * (y01 - y00)
	var y11 := g[(j + 1) * n + i + 1]
	return y11 + (1.0 - fx) * (y01 - y11) + (1.0 - fz) * (y10 - y11)

## The grid corners' heights, computed once per layout (height_at runs for every
## nav waypoint and every actor each tick).
static func _grid(lay: Dictionary) -> PackedFloat32Array:
	if lay.has("grid"): return lay.grid
	var n := int(CHUNK / FIELD_STEP) + 1
	var g := PackedFloat32Array()
	g.resize(n * n)
	for j in n:
		for i in n: g[j * n + i] = grid_h(lay, -HALF + i * FIELD_STEP, -HALF + j * FIELD_STEP)
	lay.grid = g
	return g

## A field's world height at `q` ({layout, centre, base_y}: a chunk, or a chunk to be).
static func field_world(f: Dictionary, q: Vector3) -> float:
	return float(f.base_y) + field_h(f.layout, q.x - (f.centre as Vector3).x, q.z - (f.centre as Vector3).z)

## The field's lowest spots (local, on the ground), apart from each other: where the mist lies.
static func hollows_of(lay: Dictionary) -> Array:
	var pts := []
	var st := 4.0
	for i in int(CHUNK / st):
		for j in int(CHUNK / st):
			var x := -HALF + (i + 0.5) * st
			var z := -HALF + (j + 0.5) * st
			pts.append(Vector3(x, field_h(lay, x, z), z))
	pts.sort_custom(func(a, b): return a.y < b.y)
	var out := []
	for q in pts:
		var ok := true
		for o in out: if Vector2(o.x - q.x, o.z - q.z).length() < 12.0: ok = false
		if ok: out.append(q)
		if out.size() >= HOLLOWS: break
	return out

## How far a seal behind the player has got (0..1): the fog closes in meanwhile.
## The chunk's shared surface: one mesh and one collider shape for all 9 tiles.
static func field_surface(lay: Dictionary) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var n := int(CHUNK / FIELD_STEP)
	# Each grid point's height and normal once (they were evaluated for every corner that
	# shares them: 6x the work), then the same triangles from the table [M-07].
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	pts.resize((n + 1) * (n + 1))
	nrm.resize((n + 1) * (n + 1))
	for i in n + 1:
		for j in n + 1:
			var vx := -HALF + i * FIELD_STEP
			var vz := -HALF + j * FIELD_STEP
			pts[i * (n + 1) + j] = Vector3(vx, grid_h(lay, vx, vz), vz)
			nrm[i * (n + 1) + j] = wave_normal(lay.phase, vx, vz)
	for i in n:
		for j in n:
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var k: int = (i + q.x) * (n + 1) + (j + q.y)
				var v := pts[k]
				st.set_normal(nrm[k])
				st.set_uv(Vector2(v.x, v.z) * 0.31)
				st.add_vertex(v)
				faces.append(v)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return {"mesh": st.commit(), "shape": shape}

## The field's grass draw distance: the setting's in a fight and on the way, a
## preset's PEACE_GRASS in a closed field (60 m visibility; no fight to pay for).
func set_grass_reach(m: float) -> void:
	if is_equal_approx(m, grass_reach): return
	var _prof_t := Time.get_ticks_usec()
	grass_reach = m
	if _grass_material:
		_grass_material.set_shader_parameter("fade_start", m * 0.7)
		_grass_material.set_shader_parameter("fade_end", m)
	# The cull range follows the reach, so the per-frame cost stays what it was;
	# the rate limiter upstream is what keeps it from snapping.
	for t in [chunk, next_chunk, old_chunk]:
		if t is Dictionary and t.has("tiles"):
			for k in t.tiles:
				if is_instance_valid(t.tiles[k]):
					for gi in t.tiles[k].find_children("Grass", "MultiMeshInstance3D", false, false):
						(gi as GeometryInstance3D).visibility_range_end = m + GRASS_CELL * 0.5
	mark("set_grass_reach", _prof_t)

## A combat chunk whose entrance is at `entrance`, reached heading `dir`: closed in
## bamboo (open only where the pathway arrives) until its fight starts.
func _build_chunk(entrance: Vector3, lay := {}, dir := Vector2i(0, -1), stream_grass := false, base_y := NAN) -> Dictionary:
	var _prof_t := Time.get_ticks_usec()
	chunks_built += 1
	if lay.is_empty(): lay = chunk_layout(seed_value * 31 + chunks_built)
	if is_nan(base_y): base_y = entrance.y
	var c := {"centre": entrance + Vector3(dir.x, 0, dir.y) * HALF, "base_y": base_y, "layout": lay, "tiles": {}, "tile": Vector2i.ZERO,
		"wrap": false, "entry": -dir, "index": chunks_built, "entered": false, "border": null, "edge_solids": []}
	c.centre.y = base_y
	var _st := Time.get_ticks_usec()
	c.surface = lay.surface if lay.has("surface") else field_surface(lay) # an exit's layout has it ready [M-07]
	mark("chunk_surface", _st)
	c.grass = {}
	_st = Time.get_ticks_usec()
	if load("res://scripts/world/grass_field.gd").available():
		_grass(self, [Vector3.ZERO], "_probe").free()
		var grass_rng := RandomNumberGenerator.new()
		grass_rng.seed = int(lay.seed) * 7 + 3
		c.grass_rng = grass_rng
		c.grass_cursor = 0
		if not stream_grass:
			while c.has("grass_cursor"):
				_build_grass_cell(c)
	mark("chunk_grass", _st)
	_st = Time.get_ticks_usec()
	c.hollows = hollows_of(lay)
	mark("chunk_hollows", _st)
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			_job(func():
				if c.get("freed", false): return
				var _tile_t := Time.get_ticks_usec()
				var t := _build_tile(c, "Chunk%d_tile_%d_%d" % [c.index, dx + 1, dz + 1])
				mark("build_tile", _tile_t)
				c.tiles[Vector2i(dx, dz)] = t)
	_job(func():
		if c.get("freed", false): return
		var _place_t := Time.get_ticks_usec()
		_place_tiles(c)
		mark("place_tiles", _place_t))
	_job(func():
		if c.get("freed", false): return
		var _border_t := Time.get_ticks_usec()
		c.border = _build_border(c, [[c.entry, 0.0]])
		mark("build_border", _border_t))
	log_lines.append("chunk %d at (%.0f, %.0f)" % [c.index, c.centre.x, c.centre.z])
	mark("build_chunk", _prof_t)
	return c

## The field's grass: GRASS_CELL cells of BinbunGrass cards over the whole surface
## (none inside a rock), built once and shared by the 9 tiles.
func _build_grass_cell(c: Dictionary) -> void:
	var started := Time.get_ticks_usec()
	var cells := int(CHUNK / GRASS_CELL)
	var index: int = c.grass_cursor
	@warning_ignore("integer_division")
	var cx := index / cells
	var cz := index % cells
	var g: RandomNumberGenerator = c.grass_rng
	var lay: Dictionary = c.layout
	var xs := []
	for k in int(GRASS_CELL * GRASS_CELL * FIELD_GRASS):
		var x := -HALF + (cx + g.randf()) * GRASS_CELL
		var z := -HALF + (cz + g.randf()) * GRASS_CELL
		var inside := false
		for rk in lay.rocks:
			if Vector2(x - float(rk[0]), z - float(rk[1])).length() < minf(float(rk[2]), float(rk[3])) * 0.45: inside = true
		if inside: continue
		var sc := g.randf_range(0.8, 1.3)
		xs.append(Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, field_h(lay, x, z), z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_card
	mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	c.grass[Vector2i(cx, cz)] = mm
	for tile in c.tiles.values():
		_attach_grass(tile, mm)
	if index + 1 == cells * cells:
		c.erase("grass_cursor")
		c.erase("grass_rng")
	else:
		c.grass_cursor = index + 1
	mark("field_grass_cell", started)

func _attach_grass(tile: Node3D, mesh: MultiMesh) -> void:
	var gi := MultiMeshInstance3D.new()
	gi.name = "Grass"
	gi.multimesh = mesh
	gi.material_override = _grass_material
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.visibility_range_end = grass_reach + GRASS_CELL * 0.5 # past the blades' own fade: not drawn at all [perf trim: far grass]
	tile.add_child(gi)

static var _rock_mats := {}
func _build_tile(c: Dictionary, nm: String) -> Node3D:
	var tile := Node3D.new()
	tile.name = nm
	add_child(tile)
	var lay: Dictionary = c.layout
	var solids := []
	var floor_body := StaticBody3D.new()
	floor_body.name = "floor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var fcs := CollisionShape3D.new()
	fcs.shape = c.surface.shape
	floor_body.add_child(fcs)
	var fm := MeshInstance3D.new()
	fm.name = "Ground"
	fm.mesh = c.surface.mesh
	fm.material_override = ground_mat
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_body.add_child(fm)
	tile.add_child(floor_body)
	for mesh in c.grass.values():
		_attach_grass(tile, mesh)
	# Rocks: kit rocks half-buried in the slope, tinted moss and soil; a box collider
	# over the visible part (Mortus stuns on them; they stop arrows).
	for i in lay.rocks.size():
		var rk: Array = lay.rocks[i]
		var gy := field_h(lay, float(rk[0]), float(rk[1]))
		var low := minf(minf(field_h(lay, float(rk[0]) - float(rk[2]) * 0.5, float(rk[1])), field_h(lay, float(rk[0]) + float(rk[2]) * 0.5, float(rk[1]))), minf(field_h(lay, float(rk[0]), float(rk[1]) - float(rk[3]) * 0.5), field_h(lay, float(rk[0]), float(rk[1]) + float(rk[3]) * 0.5)))
		var top := gy + float(rk[4])
		var box := DarkForest._box(tile, Vector3(rk[0], (low + top) * 0.5, rk[1]), Vector3(float(rk[2]) * 0.9, top - low, float(rk[3]) * 0.9), DarkForest.material("rock"), "rock_%d" % i, solids, true, rk[5])
		for v in box.find_children("*", "MeshInstance3D", true, false): (v as MeshInstance3D).visible = false
		var kind: String = DarkForest.ROCK_KINDS[int(rk[6]) % DarkForest.ROCK_KINDS.size()]
		var e: Array = DarkForest._kit(kind)
		if e.is_empty():
			for v in box.find_children("*", "MeshInstance3D", true, false): (v as MeshInstance3D).visible = true
			continue
		var aabb: AABB = (e[0][1] as Transform3D) * (e[0][0] as Mesh).get_aabb()
		var full_h := float(rk[4]) * 2.0 # half of it under the ground
		var sc := Vector3(float(rk[2]) / maxf(aabb.size.x, 0.1), full_h / maxf(aabb.size.y, 0.1), float(rk[3]) / maxf(aabb.size.z, 0.1))
		var mi := MeshInstance3D.new()
		mi.name = "kit_rock_%d" % i
		mi.mesh = e[0][0]
		mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(rk[5]))).scaled(sc), Vector3(rk[0], gy - float(rk[4]) - aabb.position.y * sc.y, rk[1])) * (e[0][1] as Transform3D)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for si in (e[0][0] as Mesh).get_surface_count():
			var src := (e[0][0] as Mesh).surface_get_material(si) as BaseMaterial3D
			if src == null: continue
			if not _rock_mats.has(src):
				var t: BaseMaterial3D = src.duplicate()
				t.albedo_color = src.albedo_color * Color(0.58, 0.64, 0.52) # moss and soil, toward the palette
				t.roughness = 1.0
				_rock_mats[src] = t
			mi.set_surface_override_material(si, _rock_mats[src])
		tile.add_child(mi)
	# Low mist in the hollows [layout pass §4]: patches at several angles, faded at every edge.
	var mist_mat := ShaderMaterial.new()
	mist_mat.shader = load(MIST_SHADER)
	for hp in c.hollows:
		for k in 2:
			var mm_i := MeshInstance3D.new()
			mm_i.name = "Mist"
			var qm := QuadMesh.new()
			qm.size = Vector2(11.0, 2.4)
			qm.center_offset = Vector3(0, 1.0, 0)
			mm_i.mesh = qm
			mm_i.material_override = mist_mat
			mm_i.position = hp
			mm_i.rotation.y = float(k) * 1.7 + hp.x * 0.13
			mm_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mm_i.visibility_range_end = ArtDirection.FOG_END + 4.0
			tile.add_child(mm_i)
	tile.set_meta("solids", solids) # in the tile's own frame (y from the chunk's base)
	return tile

## Moves the tiles round the chunk's current tile: all nine while it wraps (combat),
## only its own when it is closed in bamboo (before and after a fight).
func _place_tiles(c: Dictionary) -> void:
	for k in c.tiles:
		var tile: Node3D = c.tiles[k]
		var cell: Vector2i = c.tile + k
		tile.position = Vector3(c.centre.x + cell.x * CHUNK, c.base_y, c.centre.z + cell.y * CHUNK)
		_tile_on(tile, c.wrap or k == Vector2i.ZERO)

func _tile_on(tile: Node3D, on: bool) -> void:
	tile.visible = on
	tile.set_meta("on", on)
	for b in tile.find_children("*", "StaticBody3D", true, false):
		for cs in b.get_children():
			if cs is CollisionShape3D: (cs as CollisionShape3D).disabled = not on

func _free_chunk(c: Dictionary) -> void:
	if c.is_empty(): return
	var _prof_t := Time.get_ticks_usec()
	c.freed = true # its queued build jobs (if any) skip it [M-07]
	if is_instance_valid(c.get("border")): c.border.free()
	for k in ["boss_portal", "return_portal"]:
		if is_instance_valid(c.get(k)): c[k].free()
	for k in c.tiles:
		if is_instance_valid(c.tiles[k]): c.tiles[k].free()
	c.tiles = {}
	mark("free_chunk", _prof_t)

## The chunk's tile holding `p` (in chunk cells; 0,0 = the chunk itself).
static func tile_of(c: Dictionary, p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - c.centre.x + HALF) / CHUNK), floori((p.z - c.centre.z + HALF) / CHUNK))

func in_chunk(c: Dictionary, p: Vector3) -> bool:
	if c.is_empty(): return false
	var k: Vector2i = tile_of(c, p) - (c.tile as Vector2i)
	if c.wrap: return absi(k.x) <= 1 and absi(k.y) <= 1
	return k == Vector2i.ZERO

# ---- the frame: where the player is -----------------------------------------------------

## The region at `p`: "camp", "pathway" (with {pathway}), "chunk", or "".
func region_of(p: Vector3) -> Dictionary:
	if not chunk.is_empty() and in_chunk(chunk, p): return {"kind": "chunk", "chunk": chunk}
	for pw in pathways:
		if not is_instance_valid(pw.node): continue
		var pr := path_project(pw.pts, p)
		if float(pr.gap) <= BAMBOO_OFF and float(pr.along) > 0.0 and float(pr.along) < float(pw.length) - 0.01: return {"kind": "pathway", "pathway": pw, "along": pr.along}
	if not next_chunk.is_empty() and in_chunk(next_chunk, p): return {"kind": "chunk", "chunk": next_chunk}
	if not old_chunk.is_empty() and in_chunk(old_chunk, p): return {"kind": "chunk", "chunk": old_chunk}
	if camp_loaded and p.x >= CAMP_BOX[0].x - 2 and p.x <= CAMP_BOX[1].x + 2 and p.z >= CAMP_BOX[0].y - 1 and p.z <= CAMP_BOX[1].y + 2: return {"kind": "camp"}
	return {"kind": ""}

## The ground height under `p` (x/z): the nav grid's and the spawner's surface.
func height_at(p: Vector2) -> float:
	var q := Vector3(p.x, 0, p.y)
	for c in [chunk, next_chunk]:
		if not c.is_empty() and in_chunk(c, q): return field_world(c, q)
	for pw in pathways:
		if not is_instance_valid(pw.node): continue
		if not (pw.sample_bounds as Rect2).has_point(p): continue
		var pr := path_project(pw.pts, q)
		if float(pr.gap) <= BAMBOO_OFF + 2.5:
			var lat := float(pr.gap)
			return _blend_field(Vector3(q.x, float(pr.y) + bank(lat), q.z), float(pr.along), float(pw.length), pw.start_field, pw.end_field)
	if not old_chunk.is_empty() and in_chunk(old_chunk, q): return field_world(old_chunk, q)
	if not chunk.is_empty(): return field_world(chunk, q)
	return 0.0

## One frame of the map: entering pathways and chunks, unloading what lies behind
## (past the visibility), the wrap. Returns events for main.gd: {event:
## entered_pathway (pathway) | exit_taken | camp_sealed | sealed | entered_chunk |
## wrap_shift (shift)}.
func update(p: Vector3, dt: float) -> Array:
	var _frame_t := Time.get_ticks_usec()
	if not hold_frame: # a frame that rebuilt navigation streams no grass either [M-07]
		for field in [next_chunk, chunk]:
			if field.has("grass_cursor"):
				_build_grass_cell(field)
				break
	streaming = true # built at load; from the first frame on, run-time building is spread [M-07]
	var out := []
	var held := hold_frame # navigation was rebuilt this frame: no building on top of it
	hold_frame = false
	job_us_frame = 0
	if not held and _run_jobs(_frame_t): out.append({"event": "built"}) # the queue just emptied: new solids for navigation
	if chunk.has("exit_job"):
		if not held and job_us_frame == 0 and _advance_exit_build(chunk): out.append({"event": "exit_geometry_ready"}) # one step per otherwise idle frame
		frame_build_us = Time.get_ticks_usec() - _frame_t
		return out
	var through := _portal_step(p)
	if through != "": # a portal: main moves the player (the Boss node, or back to chunk 5)
		out.append({"event": through})
		frame_build_us = Time.get_ticks_usec() - _frame_t
		return out
	var reg := region_of(p)
	if camp_loaded:
		var sky_mat: ShaderMaterial = town.get_node("ValleySky").material_override
		var town_visibility: float = smoothstep(30.0, CAMP_FOG_END, vis_now)
		sky_mat.set_shader_parameter("amount", town_visibility)
		_town_lights(town_visibility)
	if reg.kind == "pathway":
		var pw: Dictionary = reg.pathway
		if not pw.entered:
			pw.entered = true
			if pw.get("exit", false) and not chunk.is_empty():
				_take_exit(pw)
				out.append({"event": "exit_taken", "pathway": pw})
			else:
				_log(["enter_pw", int(pw.index)])
				out.append({"event": "entered_pathway", "pathway": pw})
		out.append_array(_ends_step(pw, float(reg.along)))
	if reg.kind == "chunk" and chunk.is_empty() and reg.chunk == old_chunk and not old_chunk.is_empty(): # walked into the end behind (a turn too quick to read)
		var swap := next_chunk
		next_chunk = old_chunk
		old_chunk = swap
	if reg.kind == "chunk" and reg.chunk == next_chunk and not next_chunk.is_empty():
		_enter_next_chunk()
		out.append({"event": "entered_chunk", "node": int(chunk.get("node", -1))})
	if not chunk.is_empty() and chunk.wrap:
		var t := tile_of(chunk, p)
		if t != chunk.tile:
			var shift: Vector2i = t - (chunk.tile as Vector2i)
			chunk.tile = t
			_log(["tile", t])
			_place_tiles(chunk)
			if is_instance_valid(chunk.get("return_portal")): # the way back loops with the field: never left behind
				var rp: Node3D = chunk.return_portal
				var dd: Vector3 = rp.global_position - p
				var near := p + Vector3(fposmod(dd.x + HALF, CHUNK) - HALF, 0, fposmod(dd.z + HALF, CHUNK) - HALF)
				near.y = field_world(chunk, near)
				rp.global_position = near
			out.append({"event": "wrap_shift", "shift": shift}) # the same obstacles, one field over: the nav grids just move
	frame_build_us = Time.get_ticks_usec() - _frame_t
	return out

## The next chunk becomes the chunk (the field behind unloads if it is still there).
func _enter_next_chunk() -> void:
	_log(["enter_chunk"])
	if not old_chunk.is_empty(): _unload_behind({})
	chunk = next_chunk
	next_chunk = {}
	chunk.entered = true

## The field and the exits left behind (and any exit not taken), once out of sight.
func _unload_behind(taken: Dictionary) -> void:
	_log(["unload_behind", int(taken.get("index", -1))])
	_free_chunk(old_chunk)
	old_chunk = {}
	for pw in pathways.duplicate():
		if pw == taken or not pw.get("exit", false): continue
		if is_instance_valid(pw.node): pw.node.free()
		pathways.erase(pw)
	log_lines.append("the field behind unloaded")

func _seal(pw: Dictionary, along: float, camp_side: bool) -> void:
	_log(["seal", int(pw.index), along, camp_side])
	if not _replaying: seal_busy_until_ms = Time.get_ticks_msec() + int(CURTAIN_TWEEN_S * 1000.0)
	pw.sealed = true
	var at := path_point(pw.pts, along)
	var ahead := path_point(pw.pts, along + 0.5)
	var d := Vector3(ahead.x - at.x, 0, ahead.z - at.z).normalized()
	var n := Vector3(-d.z, 0, d.x)
	var wall_solids := []
	_wall(pw.node, at - pw.node.position - n * (WALL_OFF + 0.4), at - pw.node.position + n * (WALL_OFF + 0.4), wall_solids, "no_return" if camp_side else "seal_wall")
	for box: AABB in wall_solids: pw.solids.append(AABB(box.position + pw.node.position, box.size))
	pw.curtain = _curtain(pw.node, at + d * CURTAIN_AHEAD, d)
	var bank_mesh := MeshInstance3D.new()
	var mound := SphereMesh.new()
	mound.radial_segments = 16
	mound.rings = 6
	bank_mesh.mesh = mound
	bank_mesh.material_override = ground_mat
	bank_mesh.position = at - pw.node.position - d * 5.0 - Vector3.UP * 0.8
	bank_mesh.scale = Vector3(22, 5, 7)
	bank_mesh.rotation.y = atan2(d.x, d.z)
	pw.node.add_child(bank_mesh)
	var closure := []
	for i in 160:
		var behind := at - d * rng.randf_range(0.9, 3.2) + n * rng.randf_range(-6.0, 6.0)
		closure.append([behind - pw.node.position - Vector3.UP * 0.6, rng.randf_range(0.3, 0.9)])
	_culms(pw.node, closure, "ClosedThicket")
	log_lines.append("pathway %d sealed at %.0f m" % [pw.index, along])

## A seal's fog curtain (fog_curtain.gdshader, its own material) across the lane at `at`,
## facing along `d`; its cover tweens 0 -> 1 over CURTAIN_TWEEN_S [M-03].
func _curtain(parent: Node3D, at: Vector3, d: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "SealCurtain"
	var q := QuadMesh.new()
	q.size = CURTAIN_SIZE
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/map1/fog_curtain.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://assets/BinbunSky/textures/clouds/clouds_01.tres"))
	mat.set_shader_parameter("density", 0.0) # the legacy alias stays at 0: cover drives it
	mat.set_shader_parameter("cover", 0.0)
	m.material_override = mat
	m.position = at - parent.position + Vector3(0, CURTAIN_SIZE.y * 0.5 - 0.5, 0)
	m.rotation.y = atan2(d.x, d.z)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.set_meta("cover_to", 1.0)
	if is_inside_tree():
		var tw := m.create_tween()
		tw.tween_method(func(v: float): mat.set_shader_parameter("cover", v), 0.0, 1.0, CURTAIN_TWEEN_S)
	else:
		mat.set_shader_parameter("cover", 1.0)
	return m

func _unload_camp() -> void:
	_log(["unload_camp"])
	camp_loaded = false
	for n in [camp, town]:
		if n != null and is_instance_valid(n): n.free()
	camp = null
	town = null
	var fire: Node3D = get_node_or_null("CampFire")
	if fire: fire.visible = false

	log_lines.append("camp unloaded")

## The combat-start blackout's swap [plan-map1-visibility]: the border and every
## pathway (the entrance, or a cooldown's exits) go; the field wraps round.
func start_combat() -> void:
	if chunk.is_empty(): return
	_log(["start_combat"])
	if is_instance_valid(chunk.get("border")): chunk.border.free()
	chunk.border = null
	chunk.edge_solids = []
	for pw in pathways: if is_instance_valid(pw.node): pw.node.free()
	pathways = []
	chunk.entry = Vector2i.ZERO
	var _prof_t := Time.get_ticks_usec()
	chunk.wrap = true
	_place_tiles(chunk)
	log_lines.append("combat: the field opens")
	mark("start_combat", _prof_t)

## The combat-end blackout's swap: the field closes round the tile the player is on,
## in bamboo with `count` exits on random edges (a pathway heading straight out of
## each). Returns the tile's middle, where main puts the player.
func end_combat(p: Vector3, ways: Array) -> Vector3:
	_log(["end_combat", p, ways.duplicate(true)])
	var _prof_t := Time.get_ticks_usec()
	var c := chunk
	if is_instance_valid(c.get("border")): c.border.free() # a chunk opened on its cooldown: its closed border and the pathway in go
	c.border = null
	c.edge_solids = []
	for pw in pathways: if is_instance_valid(pw.node): pw.node.free()
	pathways = []
	c.tile = Vector2i.ZERO # its own place, not the image the fight ended in: the ways out lead where the tree says
	c.wrap = false
	c.entry = Vector2i.ZERO
	_place_tiles(c)
	var tc: Vector3 = c.centre + Vector3(c.tile.x * CHUNK, 0, c.tile.y * CHUNK)
	var field := {"layout": c.layout, "centre": c.centre, "base_y": c.base_y}
	var edges := []
	for w in ways: edges.append(w[0])
	c.exit_job = {"edges": edges, "ways": ways.duplicate(true), "gaps": [], "field": field, "centre": tc}
	var at := tc
	at.y = field_world(field, tc)
	mark("end_combat", _prof_t)
	return at

## The player is already on the solid middle tile. Prepare one exit per step,
## then close the perimeter and notify navigation before the reveal advances.
func _advance_exit_build(c: Dictionary) -> bool:
	var job: Dictionary = c.exit_job
	var i: int = job.gaps.size()
	var tc: Vector3 = job.centre
	var field: Dictionary = job.field
	if i < job.edges.size():
		var same: bool = job.edges.size() == 2 and job.edges[0] == job.edges[1]
		var d: Vector2i = job.edges[i]
		var along_edge := Vector3(absf(d.y), 0, absf(d.x))
		var off: float = (SAME_EDGE_OFFSET * (-1.0 if i == 0 else 1.0)) if same else 0.0
		var flip := 1 if d == Vector2i(0, -1) or d == Vector2i(1, 0) else -1 # the pathway's own right is +along_edge heading N or E
		var lean: int = int(signf(off)) * flip if same else 0
		var start: Vector3 = tc + Vector3(d.x, 0, d.y) * HALF + along_edge * off
		start.y = field_world(field, start)
		var way: Array = job.ways[i]
		var to := int(way[2])
		var here := int(c.get("node", -1))
		var wpts: Array = way_pts(here, to)
		var end_f: Dictionary = {"flat": CAMP_MOUTH.y} if to == 0 else node_field(to)
		var lay: Dictionary = {} if to == 0 else end_f.layout
		var pw := _build_pathway(wpts[0], float(way[1]), c.index * 10 + i, "chunk", node_field(here), lay, d, lean, wpts, end_f, way_dress_seed(here, to))
		pw.lay = lay
		pw.to = int(way[2])
		pw.from_node = int(c.get("node", -1))
		pw.exit = true
		if to != 0 and not lay.has("surface"): _job(func(): lay.surface = field_surface(lay)) # the field at its far end: ready before anyone takes it [M-07]
		job.gaps.append([d, off])
		return false
	if not _jobs.is_empty(): return false # the exits' dressing first; the border gets a frame of its own (the reveal waits behind the fog)
	if is_instance_valid(c.get("border")): c.border.free()
	var started := Time.get_ticks_usec()
	c.border = _build_border(c, job.gaps)
	mark("build_border", started)
	if boss_edge(int(c.get("node", -1))) != Vector2i.ZERO: _place_boss_portal(c) # clearing chunk 5 opens the portal [plan §1]
	log_lines.append("combat over: %d exit(s) on %s" % [i, str(job.edges)])
	c.erase("exit_job")
	return true

const PORTAL_SCENE := "res://assets/BinbunVFX/portal_vfx/effects/simple/simple_portal_vfx.tscn"
const BOSS_PORTAL_SIZE := Vector2(5.2, 5.0)

const BOSS_PORTAL_OFF := 12.0   # chunk 5's portal stands this far from its middle, toward the Boss node
const PORTAL_R := 1.4            # stepping this close to a portal's middle goes through
const RETURN_PORTAL_OFF := 6.0   # Mortis falls: the way back opens this far ahead of the player

## The edge of chunk `id` that faces the Boss node (ZERO: it has none). Only main chunk 5 has one.
func boss_edge(id: int) -> Vector2i:
	if id < 0 or tree == null: return Vector2i.ZERO
	for e in tree.node(id).exits:
		if String(tree.node(int(e.to)).kind) == "boss": return e.edge
	return Vector2i.ZERO

## A portal (the Training Field's VFX in the boss's violet), standing at `at` facing `yaw`.
func _portal(at: Vector3, yaw: float, nm: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = nm
	add_child(holder)
	holder.global_position = at
	holder.rotation.y = yaw
	if ResourceLoader.exists(PORTAL_SCENE):
		var p: Node3D = (load(PORTAL_SCENE) as PackedScene).instantiate()
		p.name = "Portal"
		p.position.y = BOSS_PORTAL_SIZE.y * 0.5 + 0.05
		holder.add_child(p)
		if "size" in p: p.size = BOSS_PORTAL_SIZE
		if "primary_color" in p: p.primary_color = Color(0.62, 0.36, 1.0)
		if "secondary_color" in p: p.secondary_color = Color(0.12, 0.04, 0.2)
		for l in p.find_children("*", "OmniLight3D", true, false): (l as OmniLight3D).omni_range = 6.0
	return holder

## The portal the player stands in ("boss_portal" | "return_portal"), or "".
func _portal_step(p: Vector3) -> String:
	if chunk.is_empty() or chunk.has("exit_job"): return ""
	for k in ["boss_portal", "return_portal"]:
		if not is_instance_valid(chunk.get(k)): continue
		var q: Vector3 = (chunk[k] as Node3D).global_position
		if Vector2(p.x - q.x, p.z - q.z).length() < PORTAL_R and absf(p.y - q.y) < 3.0: return k
	return ""

## Where chunk 5's portal stands (world): BOSS_PORTAL_OFF from its middle toward the Boss node, on the ground.
func boss_portal_at(c: Dictionary) -> Vector3:
	var d := boss_edge(int(c.get("node", -1)))
	var tc: Vector3 = c.centre + Vector3(c.tile.x * CHUNK, 0, c.tile.y * CHUNK)
	var at := tc + Vector3(d.x, 0, d.y) * BOSS_PORTAL_OFF
	at.y = field_world(c, at)
	return at

## Chunk 5 cleared: its portal to the Boss node [Sir, 2026-11-29: a portal, not a pathway].
func _place_boss_portal(c: Dictionary) -> void:
	if is_instance_valid(c.get("boss_portal")): return
	var d := boss_edge(int(c.get("node", -1)))
	c.boss_portal = _portal(boss_portal_at(c), atan2(float(d.x), float(d.y)), "BossPortal")

## Through chunk 5's portal: everything else unloads; the Boss node is one field looping without end in
## every direction (the 3 x 3 tiles of a fight, for good): no border, no bamboo, no pathways, Mortis alive or
## dead [Sir, 2026-11-29]. Returns where the player stands: its middle.
func enter_boss_arena() -> Vector3:
	_log(["boss_enter"])
	var keep_streaming := streaming
	streaming = false
	for o in pathways: if is_instance_valid(o.node): o.node.free()
	pathways = []
	for c in [chunk, next_chunk, old_chunk]: _free_chunk(c)
	next_chunk = {}
	old_chunk = {}
	if camp_loaded: _unload_camp()
	var id: int = tree.boss_id
	var f := node_field(id)
	var c := _build_chunk((f.centre as Vector3) + Vector3(0, 0, HALF), f.layout, Vector2i(0, -1), false, float(f.base_y))
	c.node = id
	c.entry = Vector2i.ZERO
	flush_jobs()
	if is_instance_valid(c.get("border")): c.border.free()
	c.border = null
	c.edge_solids = []
	c.wrap = true
	c.arena = true
	c.entered = true
	_place_tiles(c)
	chunk = c
	streaming = keep_streaming
	var at: Vector3 = c.centre
	at.y = field_world(c, at)
	log_lines.append("the Boss node: an endless field")
	return at

## Mortis has fallen [hook for the boss: main.boss_defeated()]: the way back opens ahead of the player.
func boss_defeated(p: Vector3) -> void:
	if not bool(chunk.get("arena", false)) or is_instance_valid(chunk.get("return_portal")): return
	_log(["boss_defeated", p])
	var at := p + Vector3(0, 0, -RETURN_PORTAL_OFF)
	at.y = field_world(chunk, at)
	chunk.return_portal = _portal(at, 0.0, "ReturnPortal")

## Through the way back: the arena unloads; chunk 5 stands again at its place, open (its ways out and its
## portal), the player beside the portal. Returns where the player stands.
func leave_boss_arena() -> Vector3:
	_log(["boss_leave"])
	var keep_streaming := streaming
	streaming = false
	for c in [chunk, next_chunk, old_chunk]: _free_chunk(c)
	chunk = {}
	next_chunk = {}
	old_chunk = {}
	var id := int(tree.node(tree.boss_id).parent)
	var f := node_field(id)
	var c := _build_chunk((f.centre as Vector3) + Vector3(0, 0, HALF), f.layout, Vector2i(0, -1), false, float(f.base_y))
	c.node = id
	c.entry = Vector2i.ZERO
	c.entered = true
	flush_jobs()
	chunk = c
	var was_replaying := _replaying
	_replaying = true # the opening below is part of this op
	end_combat(c.centre, tree.ways_out(id))
	while chunk.has("exit_job"):
		flush_jobs()
		_advance_exit_build(chunk)
	_replaying = was_replaying
	flush_jobs()
	streaming = keep_streaming
	var portal_at := boss_portal_at(chunk)
	var toward_middle: Vector3 = ((chunk.centre as Vector3) - portal_at)
	toward_middle.y = 0.0
	var at: Vector3 = portal_at + toward_middle.normalized() * 4.0
	at.y = field_world(chunk, at)
	log_lines.append("back from the Boss node to chunk %d" % id)
	return at

# ---- both ways [Sir, 2026-11-29]: on a pathway the player has taken, the end they head toward is loaded
# (at its fixed place: node_field, or the camp) and the end behind unloads once FAR_M behind them, past the
# 20 m visibility. Turning round reloads it at once, still out of sight. No seals: at most the two ends.
const FAR_M := 22.5
const TURN_M := 2.0              # this much walking along the pathway reads as a heading (a dodge does not)

func _end_loaded(id: int) -> bool:
	if id == 0: return camp_loaded
	return int(next_chunk.get("node", -1)) == id or int(old_chunk.get("node", -1)) == id or int(chunk.get("node", -1)) == id

func _ends_step(pw: Dictionary, along: float) -> Array:
	var out := []
	if not (bool(pw.get("taken", false)) or String(pw.from) == "camp"): return out
	var a := int(pw.get("from_node", -1))
	var b := int(pw.get("to", -1))
	if a < 0 or b < 0: return out
	if not pw.has("heading"):
		pw.heading = 1
		pw.last_along = along
	if absf(along - float(pw.last_along)) >= TURN_M:
		pw.heading = 1 if along > float(pw.last_along) else -1
		pw.last_along = along
	var ahead := b if int(pw.heading) > 0 else a
	var behind := a if ahead == b else b
	var to_behind := along if behind == a else float(pw.length) - along
	if not _end_loaded(ahead):
		_load_end(pw, ahead)
		out.append({"event": "camp_returned" if ahead == 0 else "end_loaded"})
	elif ahead != 0 and int(old_chunk.get("node", -1)) == ahead: # loaded behind, now ahead: it is the one to enter
		var swap := next_chunk
		next_chunk = old_chunk
		old_chunk = swap
	if to_behind >= FAR_M and _end_loaded(behind) and int(chunk.get("node", -1)) != behind:
		_unload_end(pw, behind)
		out.append({"event": "camp_unloaded" if behind == 0 else "end_unloaded"})
	return out

## Loads the end `id` of `pw` at its fixed place: the camp, or a closed field open toward the pathway.
func _load_end(pw: Dictionary, id: int) -> void:
	_log(["load_end", int(pw.index), id])
	if id == 0:
		_load_camp()
		return
	if int(old_chunk.get("node", -1)) == id:
		var swap := next_chunk
		next_chunk = old_chunk
		old_chunk = swap
		return
	var f := node_field(id)
	var at_start := id == int(pw.get("from_node", -1))
	var entrance: Vector3 = pw.pts[0] if at_start else pw.pts[pw.pts.size() - 1]
	var into: Vector2i = -(pw.dir as Vector2i) if at_start else (pw.dir as Vector2i)
	if not old_chunk.is_empty(): _free_chunk(old_chunk)
	old_chunk = next_chunk
	next_chunk = _build_chunk(entrance, f.layout, into, true, float(f.base_y))
	next_chunk.node = id
	log_lines.append("chunk %d loaded ahead" % id)

## Unloads the end `id` of `pw` (and the other ways out of that chunk).
func _unload_end(pw: Dictionary, id: int) -> void:
	_log(["unload_end", int(pw.index), id])
	if id == 0:
		_unload_camp()
		return
	for slot in ["old_chunk", "next_chunk"]:
		var c: Dictionary = get(slot)
		if int(c.get("node", -1)) == id:
			_free_chunk(c)
			set(slot, {})
	for o in pathways.duplicate():
		if o == pw: continue
		if is_instance_valid(o.node): o.node.free()
		pathways.erase(o)
	log_lines.append("chunk %d unloaded behind" % id)

## The camp and the town at their fixed places, round Pathway #0's centreline.
func _load_camp() -> void:
	if camp_loaded: return
	_build_camp(edge_pts(0, int(tree.nodes[0].exits[0].to)))
	_build_town()
	camp_loaded = true
	var fire: Node3D = get_node_or_null("CampFire")
	if fire: fire.visible = true
	log_lines.append("camp loaded")

## Backtracking to the camp [Sir, 2026-11-29]: past the midpoint of main chunk 1's way back, the chunk
## behind unloads and the camp side reloads at its fixed place: the camp, the town, Pathway #0 (the same
## centreline the player stands on) and main chunk 1 at its end. Built at once, under the pathway's fog.
func _return_to_camp(pw: Dictionary) -> void:
	_log(["camp_return", int(pw.index)])
	var keep_streaming := streaming
	streaming = false
	for o in pathways: if is_instance_valid(o.node): o.node.free()
	pathways = []
	for c in [chunk, next_chunk, old_chunk]: _free_chunk(c)
	chunk = {}
	next_chunk = {}
	old_chunk = {}
	_build_camp_side()
	flush_jobs()
	streaming = keep_streaming
	log_lines.append("back at the camp side")

## An exit's pathway is entered: the field behind stops being the chunk (it stays
## loaded, unseen beyond the fog, until UNLOAD_M in); the next chunk is built at the
## pathway's end; any other exit is walled off (invisibly: it is still in view).
func _take_exit(pw: Dictionary) -> void:
	_log(["take_exit", int(pw.index)])
	var _prof_t := Time.get_ticks_usec()
	pw.taken = true
	for o in pathways:
		if o == pw or not o.get("exit", false) or not is_instance_valid(o.node): continue
		var a: Vector3 = o.pts[0]
		var b: Vector3 = path_point(o.pts, 0.6)
		var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var n := Vector3(-d.z, 0, d.x)
		_wall(o.node, b - n * (WALL_OFF + 0.4), b + n * (WALL_OFF + 0.4), o.solids, "exit_closed")
	old_chunk = chunk
	chunk = {}
	var to := int(pw.get("to", -1))
	if to == 0: # the way back to the camp: the camp loads as the end ahead (_ends_step)
		next_chunk = {}
		log_lines.append("the way back to the camp taken")
		mark("take_exit", _prof_t)
		return
	next_chunk = _build_chunk(pw.pts.back(), pw.lay, pw.dir, true, float(node_field(to).base_y) if to > 0 else NAN)
	next_chunk.node = to
	log_lines.append("exit taken toward %s" % str(pw.dir))
	mark("take_exit", _prof_t)

## A closed field's border: on every edge a wall (open only at the gaps, [edge,
## offset] pairs, as wide as a pathway's lane) and, beyond it, a treeline on a strip
## of ground that follows the hills (open as wide as a pathway's floor).
func _build_border(c: Dictionary, gaps: Array) -> Node3D:
	var node := Node3D.new()
	node.name = "Border"
	add_child(node)
	c.edge_solids = []
	var tc: Vector3 = c.centre + Vector3(c.tile.x * CHUNK, 0, c.tile.y * CHUNK)
	var f := {"layout": c.layout, "centre": c.centre, "base_y": c.base_y}
	var lane := FLOOR_HALF
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := 0
	var stems := []
	var names := {Vector2i(0, -1): "n", Vector2i(1, 0): "e", Vector2i(0, 1): "s", Vector2i(-1, 0): "w"}
	# The pathways that meet this field (one end on its edge): the treeline closes up to their
	# bamboo and the strip of ground stops under their floor, following their real centrelines.
	var attached: Array = []
	for pw in pathways:
		if not is_instance_valid(pw.node): continue
		for end in [pw.pts[0], pw.pts[pw.pts.size() - 1]]:
			var rel: Vector3 = (end as Vector3) - tc
			if absf(maxf(absf(rel.x), absf(rel.z)) - HALF) < 1.0: attached.append(pw)
	var clear_of := func(q: Vector3, gap: float) -> bool:
		for pw in attached:
			if not (pw.sample_bounds as Rect2).grow(gap).has_point(Vector2(q.x, q.z)): continue
			if float(path_project(pw.pts, q).gap) < gap: return false
		return true
	for d: Vector2i in EDGES:
		var out_dir := Vector3(d.x, 0, d.y)
		var along_edge := Vector3(absf(d.y), 0, absf(d.x))
		var offs: Array = []
		for g in gaps: if g[0] == d: offs.append(float(g[1]))
		var span := HALF + EDGE_DEPTH if d.y != 0 else HALF # the north and south strips cover the corners
		var k := 0
		for seg in _open_segments(-HALF, HALF, offs, WALL_OFF):
			var a := _edge_point(f, tc, along_edge, out_dir, seg.x, 0.3)
			var b := _edge_point(f, tc, along_edge, out_dir, seg.y, 0.3)
			_wall(node, a, b, c.edge_solids, "field_edge_%s_%d" % [names[d], k])
			k += 1
		for seg in [Vector2(-span, span)]:
			var u: float = seg.x
			while u < seg.y - 0.01:
				var u1 := minf(u + FIELD_STEP, seg.y)
				var q := [_edge_point(f, tc, along_edge, out_dir, u, 0.0), _edge_point(f, tc, along_edge, out_dir, u1, 0.0),
					_edge_point(f, tc, along_edge, out_dir, u1, EDGE_DEPTH), _edge_point(f, tc, along_edge, out_dir, u, EDGE_DEPTH)]
				if not clear_of.call(_edge_point(f, tc, along_edge, out_dir, (u + u1) * 0.5, EDGE_DEPTH * 0.5), lane - 0.5): # a pathway's floor is there
					u = u1
					continue
				var fall_a := _edge_point(f, tc, along_edge, out_dir, u1, EDGE_DEPTH + 3.0) - Vector3(0, FALL_OFF, 0)
				var fall_b := _edge_point(f, tc, along_edge, out_dir, u, EDGE_DEPTH + 3.0) - Vector3(0, FALL_OFF, 0)
				q.append(fall_a)
				q.append(fall_b)
				for tri in [[0, 1, 2], [0, 2, 3], [3, 2, 4], [3, 4, 5]]: # the strip, then its outer edge sloping into the earth
					var t0: Vector3 = q[tri[0]]
					var t1: Vector3 = q[tri[1]]
					var t2: Vector3 = q[tri[2]]
					if (t1 - t0).cross(t2 - t0).y > 0.0: # face up (Godot's front faces wind clockwise)
						var sw := t1
						t1 = t2
						t2 = sw
					for v in [t0, t1, t2]:
						st.set_uv(Vector2(v.x, v.z) * 0.25)
						st.add_vertex(v)
					faces += 1
				u = u1
			var us: float = seg.x
			while us < seg.y:
				for i in 2:
					var sp := _edge_point(f, tc, along_edge, out_dir, us + rng.randf_range(-0.3, 0.3), rng.randf_range(0.35, EDGE_FRONT))
					if not clear_of.call(sp, CULM_IN): continue # in a pathway's lane
					sp.y -= 0.3
					stems.append([sp, rng.randf()])
				us += 0.6
	if faces > 0: _path_surface(node, st)
	_culms(node, stems, "Treeline")
	var strip_h := func(q: Vector3, _along: float, _lat: float) -> float: return field_world(f, q)
	var off_paths := func(q: Vector3) -> bool: return clear_of.call(q, FLOOR_HALF - 1.5)
	for d: Vector2i in EDGES:
		var out_dir := Vector3(d.x, 0, d.y)
		var along_edge := Vector3(absf(d.y), 0, absf(d.x))
		var span := HALF + EDGE_DEPTH
		var line := [tc + out_dir * HALF - along_edge * span, tc + out_dir * HALF + along_edge * span]
		var side: float = 1.0 if out_dir.dot(Vector3(-along_edge.z, 0, along_edge.x)) > 0.0 else -1.0 # the side facing out
		for set in CARD_EDGE:
			_job(func(): if is_instance_valid(node): _card_row(node, line, side, float(CARD_EDGE[set]), set, strip_h, off_paths, c.index * 101 + d.x * 3 + d.y * 5 + (50 if set == "far" else 0)))
	return node

## A point by a field's edge: `u` along it, `v` out from it, on the field's hills.
static func _edge_point(f: Dictionary, tc: Vector3, along_edge: Vector3, out_dir: Vector3, u: float, v: float) -> Vector3:
	var q: Vector3 = tc + along_edge * u + out_dir * (HALF + v)
	q.y = field_world(f, q)
	return q

## [lo, hi] with a gap of half-width `gap` round each offset: the open stretches.
static func _open_segments(lo: float, hi: float, offs: Array, gap: float) -> Array:
	var out: Array = []
	var cur := lo
	var sorted := offs.duplicate()
	sorted.sort()
	for o in sorted:
		if float(o) - gap > cur: out.append(Vector2(cur, float(o) - gap))
		cur = maxf(cur, float(o) + gap)
	if cur < hi: out.append(Vector2(cur, hi))
	return out

## Tests and the performance suite: straight into the first combat chunk, wrapped
## round, the camp and the pathways unloaded (as after a combat start).
func skip_to_field() -> void:
	_log(["skip_to_field"])
	if chunk.is_empty():
		chunk = next_chunk
		next_chunk = {}
	if camp_loaded: _unload_camp()
	chunk.entered = true
	start_combat()

# ---- nav and spawns ------------------------------------------------------------------------

## Every loaded solid as a world AABB (the nav grids).
func solids() -> Array:
	var out := camp_solids.duplicate() if camp_loaded else []
	for pw in pathways: if is_instance_valid(pw.node): out.append_array(pw.solids)
	for c in [chunk, next_chunk, old_chunk]:
		if c.is_empty(): continue
		out.append_array(c.get("edge_solids", []))
		for k in c.tiles:
			var tile: Node3D = c.tiles[k]
			if not is_instance_valid(tile) or not tile.get_meta("on", false): continue
			for b in tile.get_meta("solids"):
				var bb: AABB = b
				out.append(AABB(bb.position + tile.position, bb.size))
	return out

## The nav grid's extent: everything loaded, with a margin.
func nav_bounds() -> Array:
	var pts: Array[Vector2] = []
	if camp_loaded:
		pts.append(CAMP_BOX[0])
		pts.append(CAMP_BOX[1])
	for pw in pathways:
		if not is_instance_valid(pw.node): continue
		for q in pw.pts: pts.append(Vector2(q.x, q.z))
	for c in [chunk, next_chunk, old_chunk]:
		if c.is_empty(): continue
		for k in c.tiles:
			var tile: Node3D = c.tiles[k]
			if not is_instance_valid(tile) or not tile.get_meta("on", false): continue
			pts.append(Vector2(tile.position.x - HALF, tile.position.z - HALF))
			pts.append(Vector2(tile.position.x + HALF, tile.position.z + HALF))
	if pts.is_empty(): return [Vector2(CAMP_BOX[0]), Vector2(CAMP_BOX[1])]
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts: r = r.expand(q)
	return [r.position - Vector2(6, 6), r.end + Vector2(6, 6)]

## The player's visibility (the fog's opaque distance, m) at `p` [plan-map1-visibility]:
## the camp 30, a pathway 20 (reached RAMP_M in), a closed field 60 (likewise), and
## the rules' blackouts and combat while a fight starts, runs or ends.
func visibility_at(p: Vector3, rules: RefCounted) -> float:
	var V: Dictionary = Map1Rules.VIS
	var reg := region_of(p)
	var timed: float = rules.timed_visibility() if rules != null else -1.0
	if reg.kind == "chunk" and reg.chunk == chunk and timed >= 0.0: return timed
	match String(reg.kind):
		"camp": return CAMP_FOG_END
		"pathway":
			var a := float(reg.along)
			if int(reg.pathway.get("to", -1)) == 0: a = float(reg.pathway.length) - a # the way back: the camp is at its far end
			if String(reg.pathway.from) == "camp" or int(reg.pathway.get("to", -1)) == 0:
				if a < CAMP_FOG_BLEND_M: return lerpf(CAMP_FOG_END, float(V.camp), smoothstep(0.0, CAMP_FOG_BLEND_M, a))
				return lerpf(float(V.camp), float(V.pathway), clampf((a - CAMP_FOG_BLEND_M) / Map1Rules.RAMP_M, 0.0, 1.0))
			return lerpf(float(V.peace), float(V.pathway), clampf(a / Map1Rules.RAMP_M, 0.0, 1.0))
		"chunk":
			if reg.chunk.wrap: return float(V.combat)
			return lerpf(float(V.pathway), float(V.peace), clampf(depth_into(reg.chunk, p) / Map1Rules.RAMP_M, 0.0, 1.0))
	return float(V.pathway)

## How far `p` is past a closed chunk's entrance edge (very far when it has none).
func depth_into(c: Dictionary, p: Vector3) -> float:
	var e: Vector2i = c.get("entry", Vector2i.ZERO)
	if e == Vector2i.ZERO: return 1.0e9
	var tc: Vector3 = c.centre + Vector3(c.tile.x * CHUNK, 0, c.tile.y * CHUNK)
	return HALF - (p - tc).dot(Vector3(e.x, 0, e.y))

## The player is in the current chunk and RAMP_M past its entrance (full visibility):
## the rules may start a fight.
func settled(p: Vector3) -> bool:
	if chunk.is_empty() or not in_chunk(chunk, p): return false
	return chunk.wrap or depth_into(chunk, p) >= 0.3 # inside (the rules count the 0.5 s) [plan §2]

