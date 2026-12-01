extends Node3D
## Map 1, "Stillmoon Heights" [Sir, 2026-11-29; docs/plan-map1-hills.md]: the geometry.
##   THE FIELD   the start: a lit, flat field ringed by fog (a fog wall at ~40 m; invisible walls
##               inside it), the Training Field portal, the sign. It takes the camp's jobs: run start,
##               character switch, death return (the foot of the stairs).
##   THE STAIRS  one stone flight north, ~60 m up. The fog closes behind the climber; past
##               STAIRS_CLOSE_M the field unloads and a fog wall shuts the way down. At the top the
##               first combat chunk.
##   CHUNKS      100 x 100 m, always looping (3 x 3 tiles that follow the player), never a border;
##               low-poly hills, dead trees, rocks and graves. One loaded at a time, at COMBAT_AT:
##               node portals (scripts/world/node_portal.gd) carry the player between them.
##   PORTALS     after a clear, or on arriving at a chunk on its cooldown: one per way out of the
##               tree node (route_tree.ways_out), 15-40 m away in different directions, looping with
##               the field. The Boss node is one more looping chunk; its way back opens when Mortis falls.
## The rules live in map1_rules.gd; main.gd drives both. World axes: +X east, -Z north, +Y up; metres.

const DarkForest = preload("res://scripts/world/dark_forest.gd") # kit rocks, props, materials
const ArtDirection = preload("res://scripts/render/art_direction.gd")
const Map1Fog = preload("res://scripts/world/map1_fog.gd")
const Map1Rules = preload("res://scripts/core/map1_rules.gd")
const RouteTree = preload("res://scripts/core/route_tree.gd")
const NodePortal = preload("res://scripts/world/node_portal.gd")
const MIST_SHADER := "res://assets/shaders/map1/mist.gdshader"
const HOLLOWS := 8               # mist patches gather in this many of a field's lowest spots

# ---- the chunks -----------------------------------------------------------------------------
const CHUNK := 100.0             # [plan §4] 100 x 100 m, always looping
const HALF := 50.0
# Every combat chunk (and the Boss node) is built here, one at a time. Near the origin on purpose [2026-11-30]: at
# z -2000 a position resolved to ~0.12-0.24 mm, only ~8 steps of the player's 1 mm collision margin, and at some exact
# heights on a slope the motion test pinned the player (every move a hit with zero travel: the Playthrough's
# side-chunk-8 stop). At -300 the tiles (+-150 m) stay within ~450 m, 190 m clear of the stairs' top (z 40).
const COMBAT_AT := Vector3(75, 0, -300)
const HILL_K := 0.8              # the two waves' scale over 100 m (the rolling hills)
const FIELD_STEP := 2.0          # the surface grid (mesh, collider and height_at share its triangles)
const GRASS_CELL := 20.0         # grass drawn per cell (shared by the 9 tiles)
const FIELD_GRASS := 3.0         # cards per m² [perf: was 5 over a 60 m chunk]
const CENTRE_CLEAR := 9.0        # an open middle: where the player arrives
const ROCKS := Vector2i(8, 12)
const TREES := Vector2i(10, 16)  # dead trees per chunk
const GRAVES := Vector2i(5, 8)   # grave clusters (2-4 stones each)
const WALL_H := 8.0

# ---- the field and the stairs -----------------------------------------------------------------
const FIELD_C := Vector3(75, 0, 130)   # the old camp's spot (the Training Field portal stands in it)
const FIELD_R := 32.0                  # walkable radius; invisible walls here, the fog wall beyond
const FIELD_VIS := 40.0                # [plan §2] the fog wall
const SPAWN := {"at": Vector3(75, 0, 106), "yaw": 0.0}  # the foot of the stairs, facing up them (north)
const STAIRS_FOOT := Vector3(75, 0, 100)
const STAIRS_LEN := 60.0               # [plan §3] ~60 m of steps
const STAIRS_RISE := 18.0
const STAIRS_HALF_W := 2.6
const STAIRS_VIS := 14.0               # the fog closes to this as the climber goes up
const STAIRS_FOG_M := 20.0             # ... over the first metres of the climb
const STAIRS_UNLOAD_M := 26.0          # this far up the field unloads (out of sight) ...
const STAIRS_CLOSE_M := 18.0           # ... and a fog wall closes the way down here
const STAIRS_TOP_M := 55.0             # the last steps: In-Combat (no walk on into nothing) [Sir, 2026-11-30]
const STAIRS_DUSK_M := 10.0            # over the climb's last metres the fog closes from STAIRS_VIS ...
const STAIRS_DUSK_VIS := 5.0           # ... to this, so it runs straight into the 3 m dip
const HILL_HALF := 22.0                # the hillside the stairs climb [Sir, 2026-11-30]: walkable this far either side
const HILL_BANK := 2.6                 # its shoulders rise this much above the steps ...
const HILL_BANK_RATE := 0.45           # ... at this many metres per metre out from them
const HILL_STEP := 2.0
const CAMP_MOUTH := STAIRS_FOOT        # (callers' name for where the way on starts)
const CAMP_FOG_END := FIELD_VIS
const CAMP_FOG_BLEND_M := 12.0
const CAMPFIRE := FIELD_C
const SIGN_AT := Vector3(70.5, 0, 101.5)
const SIGN_TITLE := "STILLMOON HEIGHTS"
const SIGN_TEXT := "Beyond these steps the hills turn on themselves.\nMany climb; few find the way back."
const CURTAIN_TWEEN_S := 1.2
const UNLOAD_M := STAIRS_UNLOAD_M

# ---- portals [plan §5] -------------------------------------------------------------------------
const PORTAL_R := 1.4            # stepping this close to a portal's middle goes through
const PORTAL_DIST := Vector2(15.0, 40.0)
const RETURN_PORTAL_OFF := 8.0   # Mortis falls: the way back opens this far ahead of the player

var rng := RandomNumberGenerator.new()
var seed_value := 0
var tree: RefCounted             # RouteTree: each chunk's ways out
var ground_mat: Material
var field: Node3D                # the field (and the sign), while loaded
var stairs: Node3D               # the stairs, while loaded
var stairs_portal: Node3D        # the open portal on the landing at their top: [F] to main chunk 1 [plan-tutorial §7]
const STAIRS_PORTAL_TO := -3     # (portal_in_reach's `to` for it: main's arrive maps it to main chunk 1)
var sandbox_portal: Node3D       # "Start Sandbox" [Sir, 2026-12-01]: an open Boss Node portal right behind the spawn
const SANDBOX_PORTAL_TO := -4    # (main's arrive maps it to the Boss node)
var camp_loaded := false         # the field is loaded (callers' name)
var stairs_closed := false       # the fog wall has shut the way down
var pathways: Array = []         # none since Stillmoon Heights (callers read it)
var chunk := {}                  # the loaded combat chunk: {centre, base_y, layout, tiles, tile, wrap, node, index, portals}
var next_chunk := {}             # unused (one chunk at a time); kept for callers
var old_chunk := {}
var vis_now := 40.0              # the player's visibility this frame (main sets it)
var grass_reach := 25.0
const PEACE_GRASS := {"low": 25.0, "medium": 32.0, "high": 40.0}
var chunks_built := 0
var log_lines: Array = []
var fog: Node3D
var _lamps: Array[OmniLight3D] = []
## The route journal: every change to what is built or loaded, in order, as [op, args...]; replay()
## rebuilds the same world from the seed by running them again.
var journal: Array = []
var _replaying := false
var replay_failed := false

func sealing() -> bool:
	return false

func _log(op: Array) -> void:
	if not _replaying: journal.append(op)

## Rebuilds the world a journal describes: reset(seed), then every logged change in order.
func replay(seed_in: int, ops: Array, tree_in: RefCounted = null) -> void:
	_replaying = true
	replay_failed = false
	reset(seed_in, tree_in)
	for op in ops:
		match String(op[0]):
			"stairs_close": _close_stairs()
			"field_unload": _unload_field()
			"travel": travel(int(op[1]))
			"portals": end_combat(op[1], tree.ways_out(int(chunk.get("node", 0))) if not chunk.is_empty() else [])
			"start_combat": start_combat()
			"tile":
				if not chunk.is_empty():
					chunk.tile = op[1]
					_place_tiles(chunk)
			"boss_defeated": boss_defeated(op[1])
			_: replay_failed = true # a journal from another map
		flush_jobs()
	flush_jobs()
	journal = ops.duplicate(true)
	_replaying = false
	streaming = true

# ---- diagnostics (tests/render/map1_transitions.gd) ------------------------------------------------
static var prof := {}
static var prof_on := false
static var prof_log: Array = []
static func mark(stage: String, started_us: int) -> void:
	if not prof_on: return
	var row: Array = prof.get(stage, [0, 0])
	row[0] = int(row[0]) + (Time.get_ticks_usec() - started_us)
	row[1] = int(row[1]) + 1
	prof[stage] = row
	prof_log.append([Engine.get_process_frames(), stage, Time.get_ticks_usec() - started_us])
static func prof_reset() -> void:
	prof.clear()
	prof_log.clear()

# ---- build ---------------------------------------------------------------------------------

## The fixed part, once: the moon and the field's lamps. Returns {node, spawn, solids, bounds, lamps}.
func build(parent: Node3D) -> Dictionary:
	name = "StillmoonHeights"
	parent.add_child(self)
	ground_mat = _ground_material()
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-35, 165, 0) # 35° up over the stairs: the sky's moon disc is seen climbing [Sir, 2026-11-30]
	moon.light_energy = 0.9
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = ArtDirection.FOG_END
	add_child(moon)
	for i in 3: # the field's lanterns (well lit: the field is the safe place) [plan §2]; the third by the sign and the stairs
		var l := OmniLight3D.new()
		l.name = "FieldLamp%d" % i
		l.position = FIELD_C + Vector3(-9.0 + 18.0 * i, 3.4, -6.0) if i < 2 else SIGN_AT + Vector3(2.2, 3.0, 2.5)
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 4.0
		l.omni_range = 28.0
		l.shadow_enabled = false
		l.set_meta("base_energy", 4.0)
		l.set_meta("flicker", "fire")
		add_child(l)
		_lamps.append(l)
	fog = Map1Fog.new()
	add_child(fog)
	fog.setup(1)
	return {"node": self, "spawn": SPAWN, "solids": [], "bounds": nav_bounds(), "lamps": _lamps}

static func _ground_material() -> Material:
	const GM := "res://assets/BinbunGrass/src/materials/grass_01/grass_ground_01.tres"
	const GS := "res://assets/BinbunGrass/src/shader/ground_lit.gdshader"
	if ResourceLoader.exists(GM) and ResourceLoader.exists(GS):
		var gm: ShaderMaterial = (load(GM) as ShaderMaterial).duplicate()
		gm.shader = load(GS)
		gm.set_shader_parameter("color_gradient", load("res://scripts/world/grass_field.gd").night_palette())
		return gm
	return DarkForest.material("ground")

## A new run (or the first): the field and the stairs, everything else gone.
func reset(seed_in: int, tree_in: RefCounted = null) -> void:
	tree = tree_in if tree_in != null else RouteTree.make(seed_in, "wizard")
	streaming = false
	_jobs.clear()
	journal = []
	seed_value = seed_in
	rng.seed = seed_in ^ 0x6d61
	_free_chunk(chunk)
	chunk = {}
	next_chunk = {}
	old_chunk = {}
	chunks_built = 0
	log_lines = []
	_unload_field(false)
	_build_field()

## A chunk's layout seed: one per tree node, so a chunk revisited is the same field.
func node_layout_seed(id: int) -> int:
	return seed_value * 31 + id * 1009 + 1

# ---- the field and the stairs -----------------------------------------------------------------

var field_solids: Array = []

func _build_field() -> void:
	field = Node3D.new()
	field.name = "Field"
	add_child(field)
	field_solids = []
	# The ground: a flat disc, wider than the fog wall (no edge is ever seen).
	var disc := MeshInstance3D.new()
	disc.name = "Ground"
	var cm := CylinderMesh.new()
	cm.top_radius = FIELD_R + 40.0
	cm.bottom_radius = FIELD_R + 40.0
	cm.height = 0.4
	cm.radial_segments = 48
	disc.mesh = cm
	disc.material_override = ground_mat
	disc.position = FIELD_C + Vector3(0, -0.2, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(disc)
	var body := StaticBody3D.new()
	body.name = "field_floor"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3((FIELD_R + 40.0) * 2.0, 0.4, (FIELD_R + 40.0) * 2.0)
	cs.shape = box
	body.add_child(cs)
	body.position = FIELD_C + Vector3(0, -0.2, 0)
	field.add_child(body)
	# Grass over the walkable field.
	var gr := RandomNumberGenerator.new()
	gr.seed = 77
	var spots := []
	for i in int(PI * FIELD_R * FIELD_R * 1.6):
		var a := gr.randf() * TAU
		var r := sqrt(gr.randf()) * (FIELD_R + 6.0)
		var q := FIELD_C + Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(q.x - STAIRS_FOOT.x) < STAIRS_HALF_W + 0.5 and q.z < STAIRS_FOOT.z + 0.5: continue
		spots.append(q)
	_grass(field, spots, "FieldGrass", gr)
	# Invisible walls round it, open only at the foot of the stairs.
	var n := 28
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var p0 := FIELD_C + Vector3(cos(a0), 0, sin(a0)) * FIELD_R
		var p1 := FIELD_C + Vector3(cos(a1), 0, sin(a1)) * FIELD_R
		var mid := (p0 + p1) * 0.5
		if absf(p0.x - STAIRS_FOOT.x) < HILL_HALF and absf(p1.x - STAIRS_FOOT.x) < HILL_HALF and mid.z < FIELD_C.z: continue # open onto the hillside
		_wall(field, p0, p1, field_solids, "field_edge_%d" % k)
	_build_sign()
	camp_loaded = true
	for l in _lamps: l.visible = true
	_build_stairs()
	log_lines.append("the field")

## The weathered sign [plan §2]: two posts, a board, the name and the warning.
func _build_sign() -> void:
	var sign_node := Node3D.new()
	sign_node.name = "Sign"
	sign_node.position = SIGN_AT
	sign_node.rotation.y = deg_to_rad(12.0)
	field.add_child(sign_node)
	var board := preload("res://assets/stillmoon_retro/pilgrim_warning.glb").instantiate() as Node3D
	sign_node.add_child(board)
	var title := Label3D.new()
	title.name = "Title"
	title.text = SIGN_TITLE
	title.font_size = 64
	title.pixel_size = 0.0028
	title.modulate = Color(0.93, 0.86, 0.7)
	title.outline_size = 0
	title.position = Vector3(0, 1.82, 0.1)
	title.rotation.z = board.rotation.z
	sign_node.add_child(title)
	var warn := Label3D.new()
	warn.name = "Warning"
	warn.text = SIGN_TEXT
	warn.font_size = 30
	warn.pixel_size = 0.0030
	warn.modulate = Color(0.85, 0.78, 0.64)
	warn.outline_size = 0
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.position = Vector3(0, 1.43, 0.1)
	warn.rotation.z = board.rotation.z
	sign_node.add_child(warn)

## The stairs [plan §3]: a stone flight up from the field's north edge; a ramp collider under the steps.
func _build_stairs() -> void:
	stairs = Node3D.new()
	stairs.name = "Stairs"
	_stairs_pw = STAIRS_PW.duplicate(true) # entered afresh
	add_child(stairs)
	stairs_closed = false
	var flight := preload("res://assets/stillmoon_retro/penitent_stair.glb").instantiate() as Node3D
	flight.name = "Steps"
	flight.position = STAIRS_FOOT
	stairs.add_child(flight)
	var ramp := StaticBody3D.new()
	ramp.name = "stairs_floor"
	ramp.collision_layer = 1
	ramp.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var slope := Vector2(STAIRS_LEN, STAIRS_RISE).length()
	box.size = Vector3(STAIRS_HALF_W * 2.0, 0.5, slope + 1.0)
	cs.shape = box
	ramp.add_child(cs)
	ramp.position = STAIRS_FOOT + Vector3(0, STAIRS_RISE * 0.5 - 0.25, -STAIRS_LEN * 0.5)
	ramp.rotation.x = atan2(STAIRS_RISE, STAIRS_LEN)
	stairs.add_child(ramp)
	var top := StaticBody3D.new() # a landing at the top
	top.name = "stairs_landing"
	var tcs := CollisionShape3D.new()
	var tb := BoxShape3D.new()
	tb.size = Vector3(STAIRS_HALF_W * 2.0 + 1.0, 0.5, 6.0)
	tcs.shape = tb
	top.add_child(tcs)
	top.position = STAIRS_FOOT + Vector3(0, STAIRS_RISE - 0.25, -STAIRS_LEN - 2.5)
	stairs.add_child(top)
	# [Sir, 2026-12-01; plan-tutorial §7] an open portal stands on the landing, facing down the stairs: [F] enters main
	# chunk 1 (no longer a walk straight into its fight).
	stairs_portal = NodePortal.make(stairs, STAIRS_FOOT + Vector3(0, STAIRS_RISE, -STAIRS_LEN - 3.0), 0.0, "node")
	stairs_portal.name = "StairsPortal"
	_portal_lanterns(stairs, stairs_portal.position)
	var solids := []
	_build_hill(solids)
	for s in [-1.0, 1.0]: # walls only at the hillside's cliff edges, inside the climb's fog
		var a := STAIRS_FOOT + Vector3(s * HILL_HALF, 0, 12.0) # from inside the field's ring: no gap at the corners
		_wall(stairs, a, STAIRS_FOOT + Vector3(s * HILL_HALF, STAIRS_RISE, -STAIRS_LEN - 6.0), solids, "hill_edge_%d" % int(s))
	_wall(stairs, STAIRS_FOOT + Vector3(-HILL_HALF, STAIRS_RISE, -STAIRS_LEN - 6.0), STAIRS_FOOT + Vector3(HILL_HALF, STAIRS_RISE, -STAIRS_LEN - 6.0), solids, "stairs_top")
	stairs.set_meta("solids", solids)

## "Start Sandbox" [Sir, 2026-12-01]: the Boss Node shortcut, 5 m behind the spawn, facing it (it goes with the field).
func set_sandbox_portal(on: bool) -> void:
	if on and camp_loaded and field != null and not is_instance_valid(sandbox_portal):
		sandbox_portal = NodePortal.make(field, SPAWN.at + Vector3(0, 0, 5.0), PI, "boss")
		sandbox_portal.name = "SandboxBossPortal"
		_portal_lanterns(sandbox_portal, Vector3.ZERO) # its own children: they face the spawn and go with it
	elif not on and is_instance_valid(sandbox_portal):
		sandbox_portal.queue_free()
		sandbox_portal = null

## Two lanterns flanking a portal, on its front side (+z of `parent`'s frame at `at`) [Sir, 2026-12-01]: it reads in the
## fog at night (the stairs' top, the Sandbox's shortcut). The portal's own build and look are untouched (node_portal.gd).
func _portal_lanterns(parent: Node3D, at: Vector3) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.18, 0.13, 0.09)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.84, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.74, 0.38)
	glow.emission_energy_multiplier = 4.0
	glow.disable_fog = true # the flame shows through the top's 5 m fog (the light itself still fogs)
	for side in [-1.0, 1.0]:
		var base := at + Vector3(side * 2.6, 0, 1.4)
		var post := MeshInstance3D.new()
		post.name = "PortalLanternPost_%s" % ("w" if side < 0.0 else "e")
		var pm := CylinderMesh.new()
		pm.top_radius = 0.06
		pm.bottom_radius = 0.08
		pm.height = 2.4
		pm.material = wood
		post.mesh = pm
		post.position = base + Vector3(0, 1.2, 0)
		parent.add_child(post)
		var lamp := MeshInstance3D.new()
		lamp.name = "PortalLanternGlass_%s" % ("w" if side < 0.0 else "e")
		var lm := BoxMesh.new()
		lm.size = Vector3(0.28, 0.38, 0.28)
		lm.material = glow
		lamp.mesh = lm
		lamp.position = base + Vector3(0, 2.55, 0)
		parent.add_child(lamp)
		var l := OmniLight3D.new()
		l.name = "PortalLantern_%s" % ("w" if side < 0.0 else "e") # (siblings need their own names)
		l.position = base + Vector3(0, 2.5, 0.3)
		l.light_color = Color(1.0, 0.8, 0.5)
		l.light_energy = 4.5
		l.omni_range = 8.0
		l.light_volumetric_fog_energy = 4.0 # a halo in the top's fog: it reads from the landing
		l.shadow_enabled = false
		parent.add_child(l)
	var arch := OmniLight3D.new() # a soft light inside the arch, in the portal's own cool tint
	arch.name = "PortalArchLight"
	arch.position = at + Vector3(0, 2.4, 1.0)
	arch.light_color = Color(0.6, 0.8, 1.0)
	arch.light_energy = 3.0
	arch.omni_range = 7.0
	arch.light_volumetric_fog_energy = 3.0
	arch.shadow_enabled = false
	parent.add_child(arch)

## The hillside the stairs climb [Sir, 2026-11-30: "not even a hill"]: a grassy slope rising with the
## steps, its shoulders banked up either side of them, dropping in cliffs at its edges; dead trees and
## grass on it. One mesh and one collider (the shoulders are walkable; the steps keep their ramp).
static func hill_y(x: float, along: float) -> float:
	var base := stairs_y(along)
	var dx := absf(x - STAIRS_FOOT.x)
	var lane := STAIRS_HALF_W + 0.4
	if dx <= lane: return base
	var bank := minf(HILL_BANK, (dx - lane) * HILL_BANK_RATE)
	bank += 0.6 * sin(along * 0.23 + dx * 0.41) * smoothstep(lane, lane + 6.0, dx) # gentle lumps on the shoulders
	var edge := maxf(dx - HILL_HALF, 0.0) * 3.5 # past the edge: a cliff down to the plain
	return maxf(base + bank - edge, -3.0)

func _build_hill(solids_out: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var xs := []
	var x := -(HILL_HALF + 5.0)
	while x <= HILL_HALF + 5.0 + 0.01:
		xs.append(x)
		x += HILL_STEP
	var zs := []
	var a := -2.0
	while a <= STAIRS_LEN + 8.0 + 0.01:
		zs.append(a)
		a += HILL_STEP
	var pt := func(dx: float, along: float) -> Vector3:
		var y := hill_y(STAIRS_FOOT.x + dx, maxf(along, 0.0)) - (0.3 if absf(dx) <= STAIRS_HALF_W + 0.4 else 0.0) # under the steps: just below them
		if along < 0.0: y = minf(y, 0.0) # the foot meets the field's ground
		return STAIRS_FOOT + Vector3(dx, y, -along)
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var q00: Vector3 = pt.call(xs[i], zs[j])
			var q10: Vector3 = pt.call(xs[i + 1], zs[j])
			var q01: Vector3 = pt.call(xs[i], zs[j + 1])
			var q11: Vector3 = pt.call(xs[i + 1], zs[j + 1])
			for v in [q00, q01, q10, q10, q01, q11]:
				st.set_uv(Vector2(v.x, v.z) * 0.31)
				st.add_vertex(v)
				faces.append(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Hill"
	mi.mesh = st.commit()
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stairs.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "hill_floor"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	stairs.add_child(body)
	# Dead trees and grass on the shoulders.
	var r := RandomNumberGenerator.new()
	r.seed = 6060
	var trees := []
	for k in 14:
		var side := -1.0 if k % 2 == 0 else 1.0
		var dx := side * r.randf_range(STAIRS_HALF_W + 5.0, HILL_HALF - 1.5)
		var along := r.randf_range(4.0, STAIRS_LEN - 2.0)
		var at := STAIRS_FOOT + Vector3(dx, hill_y(STAIRS_FOOT.x + dx, along) - 0.3, -along)
		var h := r.randf_range(4.5, 8.0)
		trees.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * h), at))
		solids_out.append(AABB(at - Vector3(0.35, 0, 0.35), Vector3(0.7, h * 0.7, 0.7)))
		_collider_box(stairs, at + Vector3(0, h * 0.35, 0), Vector3(0.5, h * 0.7, 0.5), "tree")
	DarkForest._multimesh(stairs, _dead_tree_mesh(1), trees, "HillTrees", false)
	var spots := []
	for k in 2600:
		var dx := r.randf_range(-HILL_HALF, HILL_HALF)
		if absf(dx) <= STAIRS_HALF_W + 0.6: continue
		var along := r.randf_range(0.0, STAIRS_LEN + 4.0)
		spots.append(STAIRS_FOOT + Vector3(dx, hill_y(STAIRS_FOOT.x + dx, along), -along))
	_grass(stairs, spots, "HillGrass", r)

## Height of the stairs' walking surface at `along` metres up them.
static func stairs_y(along: float) -> float:
	if along >= STAIRS_LEN: return STAIRS_RISE
	return STAIRS_RISE * clampf(along, 0.0, STAIRS_LEN) / STAIRS_LEN

## Metres up the stairs at `p` (or -1 off them).
static func stairs_along(p: Vector3) -> float:
	if absf(p.x - STAIRS_FOOT.x) > HILL_HALF + 4.0: return -1.0 # the stairs and the hillside round them
	var a := STAIRS_FOOT.z - p.z
	if a < 0.0 or a > STAIRS_LEN + 5.0: return -1.0
	return a

## The way down closes [plan §3]: a fog wall across the stairs (and an invisible one inside it).
func _close_stairs() -> void:
	if stairs_closed or stairs == null: return
	_log(["stairs_close"])
	stairs_closed = true
	var at := STAIRS_FOOT + Vector3(0, stairs_y(STAIRS_CLOSE_M), -STAIRS_CLOSE_M)
	var solids: Array = stairs.get_meta("solids", [])
	_wall(stairs, at + Vector3(-HILL_HALF, 0, 0), at + Vector3(HILL_HALF, 0, 0), solids, "fog_wall")
	stairs.set_meta("solids", solids)
	var m := MeshInstance3D.new()
	m.name = "FogWall"
	var q := QuadMesh.new()
	q.size = Vector2(HILL_HALF * 2.0 + 4.0, 12.0)
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/map1/fog_curtain.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://assets/BinbunSky/textures/clouds/clouds_01.tres"))
	mat.set_shader_parameter("density", 0.0)
	mat.set_shader_parameter("cover", 1.0)
	m.material_override = mat
	m.position = at + Vector3(0, 4.5, -1.2)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stairs.add_child(m)

func _unload_field(log_it := true) -> void:
	if log_it and camp_loaded: _log(["field_unload"])
	for n in [field, stairs] if not log_it else [field]:
		if n != null and is_instance_valid(n): n.free()
	field = null
	if not log_it: stairs = null
	camp_loaded = false
	field_solids = []
	for l in _lamps: l.visible = false

func _unload_stairs() -> void:
	stairs_portal = null
	if stairs != null and is_instance_valid(stairs): stairs.free()
	stairs = null

# ---- the combat chunk --------------------------------------------------------------------------

## A chunk's contents in its own frame (x/z in [-50, 50], 0 = centre): the hills' phases, rocks, dead
## trees and grave clusters, clear of the middle (where the player arrives). Pure per seed.
static func chunk_layout(seed_in: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_in
	var phase := Vector3(r.randf_range(0, CHUNK), r.randf_range(0, CHUNK), r.randf_range(0, CHUNK))
	var taken := [] # [x, z, radius]
	var free_at := func(pnt: Vector2, rad: float, gap: float) -> bool:
		if pnt.length() < CENTRE_CLEAR + rad: return false
		for o in taken: if pnt.distance_to(Vector2(o[0], o[1])) < rad + float(o[2]) + gap: return false
		return true
	var rocks := []
	var want := r.randi_range(ROCKS.x, ROCKS.y)
	var tries := 0
	while rocks.size() < want and tries < 400:
		tries += 1
		var w := r.randf_range(1.4, 3.6)
		var dd := r.randf_range(1.2, 3.0)
		var h := r.randf_range(0.7, 2.2)
		var rad := Vector2(w, dd).length() * 0.5
		var pnt := Vector2(r.randf_range(-HALF + 2.0, HALF - 2.0), r.randf_range(-HALF + 2.0, HALF - 2.0))
		if not free_at.call(pnt, rad, 6.0): continue
		rocks.append([pnt.x, pnt.y, w, dd, h, r.randf_range(0, 180), r.randi() % 3])
		taken.append([pnt.x, pnt.y, rad])
	var trees := []
	want = r.randi_range(TREES.x, TREES.y)
	tries = 0
	while trees.size() < want and tries < 400:
		tries += 1
		var pnt := Vector2(r.randf_range(-HALF + 1.0, HALF - 1.0), r.randf_range(-HALF + 1.0, HALF - 1.0))
		if not free_at.call(pnt, 1.0, 5.0): continue
		trees.append([pnt.x, pnt.y, r.randf_range(4.5, 8.5), r.randf_range(0, TAU), r.randi() % 3])
		taken.append([pnt.x, pnt.y, 1.0])
	var graves := []
	want = r.randi_range(GRAVES.x, GRAVES.y)
	tries = 0
	while graves.size() < want * 3 and tries < 400:
		tries += 1
		var pnt := Vector2(r.randf_range(-HALF + 3.0, HALF - 3.0), r.randf_range(-HALF + 3.0, HALF - 3.0))
		if not free_at.call(pnt, 2.5, 4.0): continue
		var yaw := r.randf_range(-0.5, 0.5)
		var n := r.randi_range(2, 4)
		for k in n: # a short row, a little crooked
			var off := Vector2(cos(yaw), sin(yaw)) * (k - (n - 1) * 0.5) * 1.3
			graves.append([pnt.x + off.x, pnt.y + off.y, yaw + r.randf_range(-0.2, 0.2), r.randi() % 2, r.randf_range(-0.12, 0.12)])
		taken.append([pnt.x, pnt.y, 2.5])
	return {"seed": seed_in, "phase": phase, "trees": trees, "rocks": rocks, "graves": graves}

## The hills: two CHUNK-periodic waves at HILL_K, a phase per chunk; the same at opposite edges (no seam).
static func waves(phase: Vector3, x: float, z: float) -> float:
	var a := TAU / CHUNK
	return HILL_K * (3.8 * sin(a * (x + phase.x)) * cos(a * (z + phase.y)) + 2.1 * sin(a * (x - 2.0 * z + phase.z)))

static func wave_normal(phase: Vector3, x: float, z: float) -> Vector3:
	var a := TAU / CHUNK
	var dx := HILL_K * (3.8 * a * cos(a * (x + phase.x)) * cos(a * (z + phase.y)) + 2.1 * a * cos(a * (x - 2.0 * z + phase.z)))
	var dz := HILL_K * (-3.8 * a * sin(a * (x + phase.x)) * sin(a * (z + phase.y)) - 4.2 * a * cos(a * (x - 2.0 * z + phase.z)))
	return Vector3(-dx, 1.0, -dz).normalized()

## The field's height over its base, at a grid corner (the middle is 0).
static func grid_h(lay: Dictionary, x: float, z: float) -> float:
	return waves(lay.phase, x, z) - waves(lay.phase, 0.0, 0.0)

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

static func _grid(lay: Dictionary) -> PackedFloat32Array:
	if lay.has("grid"): return lay.grid
	var n := int(CHUNK / FIELD_STEP) + 1
	var g := PackedFloat32Array()
	g.resize(n * n)
	for j in n:
		for i in n: g[j * n + i] = grid_h(lay, -HALF + i * FIELD_STEP, -HALF + j * FIELD_STEP)
	lay.grid = g
	return g

## A field's world height at `q` ({layout, centre, base_y}: a chunk).
static func field_world(f: Dictionary, q: Vector3) -> float:
	return float(f.base_y) + field_h(f.layout, q.x - (f.centre as Vector3).x, q.z - (f.centre as Vector3).z)

## The field's lowest spots (local, on the ground), apart from each other: where the mist lies.
static func hollows_of(lay: Dictionary) -> Array:
	var pts := []
	var st := 5.0
	for i in int(CHUNK / st):
		for j in int(CHUNK / st):
			var x := -HALF + (i + 0.5) * st
			var z := -HALF + (j + 0.5) * st
			pts.append(Vector3(x, field_h(lay, x, z), z))
	pts.sort_custom(func(a, b): return a.y < b.y)
	var out := []
	for q in pts:
		var ok := true
		for o in out: if Vector2(o.x - q.x, o.z - q.z).length() < 18.0: ok = false
		if ok: out.append(q)
		if out.size() >= HOLLOWS: break
	return out

## The chunk's shared surface: one mesh and one collider shape for all 9 tiles.
static func field_surface(lay: Dictionary) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var n := int(CHUNK / FIELD_STEP)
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

func set_grass_reach(m: float) -> void:
	if is_equal_approx(m, grass_reach): return
	grass_reach = m
	if _grass_material:
		_grass_material.set_shader_parameter("fade_start", m * 0.7)
		_grass_material.set_shader_parameter("fade_end", m)
	if chunk.has("tiles"):
		for k in chunk.tiles:
			if is_instance_valid(chunk.tiles[k]):
				for gi in chunk.tiles[k].find_children("Grass", "MultiMeshInstance3D", false, false):
					(gi as GeometryInstance3D).visibility_range_end = m + GRASS_CELL * 0.5

## Combat chunk `id` at COMBAT_AT: its 9 tiles, looping from the start (no border) [plan §4].
func _build_chunk(id: int) -> Dictionary:
	var _prof_t := Time.get_ticks_usec()
	chunks_built += 1
	var lay := chunk_layout(node_layout_seed(id))
	var c := {"centre": COMBAT_AT, "base_y": COMBAT_AT.y, "layout": lay, "tiles": {}, "tile": Vector2i.ZERO,
		"wrap": true, "entry": Vector2i.ZERO, "index": chunks_built, "entered": true, "border": null, "edge_solids": [],
		"node": id, "portals": []}
	c.surface = field_surface(lay)
	c.grass = {}
	if load("res://scripts/world/grass_field.gd").available():
		_grass(self, [Vector3.ZERO], "_probe").free()
		var grass_rng := RandomNumberGenerator.new()
		grass_rng.seed = int(lay.seed) * 7 + 3
		c.grass_rng = grass_rng
		c.grass_cursor = 0
		while c.has("grass_cursor"): _build_grass_cell(c)
	c.hollows = hollows_of(lay)
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			c.tiles[Vector2i(dx, dz)] = _build_tile(c, "Chunk%d_tile_%d_%d" % [c.index, dx + 1, dz + 1])
	_place_tiles(c)
	log_lines.append("chunk %d (node %d)" % [c.index, id])
	mark("build_chunk", _prof_t)
	return c

func _build_grass_cell(c: Dictionary) -> void:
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
	if index + 1 == cells * cells:
		c.erase("grass_cursor")
		c.erase("grass_rng")
	else:
		c.grass_cursor = index + 1

func _attach_grass(tile: Node3D, mesh: MultiMesh) -> void:
	var gi := MultiMeshInstance3D.new()
	gi.name = "Grass"
	gi.multimesh = mesh
	gi.material_override = _grass_material
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.visibility_range_end = grass_reach + GRASS_CELL * 0.5
	tile.add_child(gi)

const ROCK_VARIANTS := [
	preload("res://assets/stillmoon_retro/scree.obj"),
	preload("res://assets/stillmoon_retro/faultstone.obj"),
	preload("res://assets/stillmoon_retro/moon_shale.obj")
]
const TREE_VARIANTS := [
	preload("res://assets/stillmoon_retro/gallows_ash.obj"),
	preload("res://assets/stillmoon_retro/crooked_yew.obj"),
	preload("res://assets/stillmoon_retro/forked_thorn.obj")
]
const GRAVE_VARIANTS := [
	preload("res://assets/stillmoon_retro/votive_headstone.obj"),
	preload("res://assets/stillmoon_retro/iron_cross.obj")
]

static func _dead_tree_mesh(kind: int) -> Mesh:
	return TREE_VARIANTS[kind]

static func _grave_mesh(kind: int) -> Mesh:
	return GRAVE_VARIANTS[kind]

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
	for mesh in c.grass.values(): _attach_grass(tile, mesh)
	# Rocks: kit rocks half-buried in the slope; a box collider over the visible part.
	for i in lay.rocks.size():
		var rk: Array = lay.rocks[i]
		var gy := field_h(lay, float(rk[0]), float(rk[1]))
		var top := gy + float(rk[4])
		var box := DarkForest._box(tile, Vector3(rk[0], (gy - 0.4 + top) * 0.5, rk[1]), Vector3(float(rk[2]) * 0.9, top - gy + 0.4, float(rk[3]) * 0.9), DarkForest.material("rock"), "rock_%d" % i, solids, true, rk[5])
		for v in box.find_children("*", "MeshInstance3D", true, false): (v as MeshInstance3D).visible = false
		var rock: Mesh = ROCK_VARIANTS[int(rk[6]) % ROCK_VARIANTS.size()]
		var bounds := rock.get_aabb()
		var dimensions := Vector3(float(rk[2]), float(rk[4]) * 2.0, float(rk[3]))
		var scale_to_fit := dimensions / bounds.size
		var mi := MeshInstance3D.new()
		mi.name = "kit_rock_%d" % i
		mi.mesh = rock
		var basis := Basis(Vector3.UP, deg_to_rad(float(rk[5]))) * Basis.from_scale(scale_to_fit)
		mi.transform = Transform3D(basis, Vector3(rk[0], gy, rk[1]) - basis * bounds.get_center())
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(mi)
	# Dead trees and graves: one MultiMesh per kind; a thin collider each (arrows, Mortus's stun).
	for kind in 3:
		var xf := []
		for t in lay.trees:
			if int(t[4]) != kind: continue
			var y := field_h(lay, float(t[0]), float(t[1])) - 0.3
			xf.append(Transform3D(Basis(Vector3.UP, float(t[3])).scaled(Vector3.ONE * float(t[2])), Vector3(t[0], y, t[1])))
			var cb := Vector3(t[0], y + float(t[2]) * 0.35, t[1])
			solids.append(AABB(cb - Vector3(0.35, float(t[2]) * 0.35, 0.35), Vector3(0.7, float(t[2]) * 0.7, 0.7)))
			_collider_box(tile, cb, Vector3(0.5, float(t[2]) * 0.7, 0.5), "tree")
		if not xf.is_empty(): DarkForest._multimesh(tile, _dead_tree_mesh(kind), xf, "DeadTrees%d" % kind, false)
	for kind in 2:
		var xg := []
		for g in lay.graves:
			if int(g[3]) != kind: continue
			var y := field_h(lay, float(g[0]), float(g[1])) - 0.08
			xg.append(Transform3D(Basis(Vector3.UP, float(g[2])) * Basis(Vector3.FORWARD, float(g[4])), Vector3(g[0], y, g[1])))
			_collider_box(tile, Vector3(g[0], y + 0.45, g[1]), Vector3(0.6, 0.9, 0.2), "grave")
			solids.append(AABB(Vector3(float(g[0]) - 0.45, y, float(g[1]) - 0.45), Vector3(0.9, 0.95, 0.9))) # navigation walks round it
		if not xg.is_empty(): DarkForest._multimesh(tile, _grave_mesh(kind), xg, "Graves%d" % kind, false)
	# Low mist in the hollows.
	var mist_mat := ShaderMaterial.new()
	mist_mat.shader = load(MIST_SHADER)
	for hp in c.hollows:
		var mm_i := MeshInstance3D.new()
		mm_i.name = "Mist"
		var qm := QuadMesh.new()
		qm.size = Vector2(14.0, 2.4)
		qm.center_offset = Vector3(0, 1.0, 0)
		mm_i.mesh = qm
		mm_i.material_override = mist_mat
		mm_i.position = hp
		mm_i.rotation.y = hp.x * 0.13
		mm_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_i.visibility_range_end = 64.0
		tile.add_child(mm_i)
	tile.set_meta("solids", solids)
	return tile

func _collider_box(parent: Node3D, at: Vector3, size: Vector3, nm: String) -> void:
	var b := StaticBody3D.new()
	b.name = nm
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = at
	parent.add_child(b)

## The tiles round the chunk's current tile: all nine, always (it loops).
func _place_tiles(c: Dictionary) -> void:
	for k in c.tiles:
		var tile: Node3D = c.tiles[k]
		var cell: Vector2i = c.tile + k
		tile.position = Vector3(c.centre.x + cell.x * CHUNK, c.base_y, c.centre.z + cell.y * CHUNK)
		tile.visible = true
		tile.set_meta("on", true)

func _free_chunk(c: Dictionary) -> void:
	if c.is_empty(): return
	c.freed = true
	for pt in c.get("portals", []): if is_instance_valid(pt.node): pt.node.free()
	c.portals = []
	if is_instance_valid(c.get("return_portal")): c.return_portal.free()
	for k in c.tiles:
		if is_instance_valid(c.tiles[k]): c.tiles[k].free()
	c.tiles = {}

static func tile_of(c: Dictionary, p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - c.centre.x + HALF) / CHUNK), floori((p.z - c.centre.z + HALF) / CHUNK))

func in_chunk(c: Dictionary, p: Vector3) -> bool:
	if c.is_empty(): return false
	var k: Vector2i = tile_of(c, p) - (c.tile as Vector2i)
	return absi(k.x) <= 1 and absi(k.y) <= 1

## The nearest image of `q` round `p` in the looping chunk (a shift of whole chunks).
static func nearest_image(q: Vector3, p: Vector3) -> Vector3:
	var d := q - p
	return Vector3(p.x + fposmod(d.x + HALF, CHUNK) - HALF, q.y, p.z + fposmod(d.z + HALF, CHUNK) - HALF)

# ---- travel: a portal (or the top of the stairs) -------------------------------------------------

## Unloads what is loaded and loads node `id`: the field (0) or a combat chunk / the Boss node at
## COMBAT_AT. Returns where the player arrives.
func travel(id: int) -> Vector3:
	_log(["travel", id])
	var _prof_t := Time.get_ticks_usec()
	_free_chunk(chunk)
	chunk = {}
	if id == 0:
		_unload_field(false)
		_unload_stairs()
		_build_field()
		mark("travel", _prof_t)
		return SPAWN.at
	if camp_loaded: _unload_field(false)
	_unload_stairs()
	chunk = _build_chunk(id)
	if tree != null and String(tree.node(id).kind) == "boss": chunk.arena = true
	var at: Vector3 = chunk.centre
	at.y = field_world(chunk, at)
	mark("travel", _prof_t)
	return at

## A fight starts: the chunk's portals go (they come back when it is clear) [plan §5].
func start_combat() -> void:
	if chunk.is_empty(): return
	_log(["start_combat"])
	for pt in chunk.get("portals", []): if is_instance_valid(pt.node): pt.node.free()
	chunk.portals = []

## A clear (or arriving on a cooldown): the chunk's ways out as portals, 15-40 m from the player in
## different directions, the way back marked [plan §5]. The player is not moved. Returns `p`.
func end_combat(p: Vector3, ways: Array) -> Vector3:
	if chunk.is_empty(): return p
	_log(["portals", p])
	for pt in chunk.get("portals", []): if is_instance_valid(pt.node): pt.node.free()
	chunk.portals = []
	var here := int(chunk.get("node", -1))
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, here, int(tree.node(here).get("visits", 0)) if tree else 0, "portals"])
	var n := maxi(ways.size(), 1)
	var a0 := r.randf() * TAU
	var main_next := _main_next(here)
	for i in ways.size():
		var w: Array = ways[i]
		var to := int(w[2])
		var a := a0 + TAU * i / n + r.randf_range(-0.35, 0.35) * TAU / n
		var dist := r.randf_range(PORTAL_DIST.x, PORTAL_DIST.y)
		var at := p + Vector3(cos(a), 0, sin(a)) * dist
		at.y = field_world(chunk, at)
		var back := tree != null and int(tree.node(here).parent) == to
		var kind := "back" if back else ("boss" if tree != null and String(tree.node(to).kind) == "boss" else "node")
		var node := NodePortal.make(self, at, atan2(p.x - at.x, p.z - at.z), kind)
		chunk.portals.append({"node": node, "to": to, "kind": kind, "main": to == main_next})
	return p

## The main line's next node from `id` (the Boss node after chunk 5), or -1.
func _main_next(id: int) -> int:
	if tree == null: return -1
	for e in tree.node(id).exits:
		if bool(e.main): return int(e.to)
	return -1

## The Boss node is reached by a portal like any other; entering it builds the looping arena.
func enter_boss_arena() -> Vector3:
	return travel(tree.boss_id)

func leave_boss_arena() -> Vector3:
	return travel(int(tree.node(tree.boss_id).parent))

## Mortis has fallen [hook: main.boss_defeated()]: the way back opens ahead of the player.
func boss_defeated(p: Vector3) -> void:
	if not bool(chunk.get("arena", false)) or is_instance_valid(chunk.get("return_portal")): return
	_log(["boss_defeated", p])
	var at := p + Vector3(0, 0, -RETURN_PORTAL_OFF)
	at.y = field_world(chunk, at)
	chunk.return_portal = NodePortal.make(self, at, 0.0, "back")

# ---- the frame -------------------------------------------------------------------------------

## The region at `p`: "camp" (the field), "pathway" (the stairs, with {pathway, along}), "chunk", or "".
const STAIRS_PW := {"index": 0, "from": "camp", "length": STAIRS_LEN, "from_node": 0, "to": -1, "entered": false, "pts": []}
var _stairs_pw := STAIRS_PW.duplicate(true)

func region_of(p: Vector3) -> Dictionary:
	if not chunk.is_empty() and in_chunk(chunk, p): return {"kind": "chunk", "chunk": chunk}
	if stairs != null:
		var a := stairs_along(p)
		if a > 0.0:
			_stairs_pw.to = _main_next(0)
			return {"kind": "pathway", "pathway": _stairs_pw, "along": a}
	if camp_loaded and Vector2(p.x - FIELD_C.x, p.z - FIELD_C.z).length() <= FIELD_R + 6.0: return {"kind": "camp"}
	return {"kind": ""}

func height_at(p: Vector2) -> float:
	var q := Vector3(p.x, 0, p.y)
	if not chunk.is_empty() and in_chunk(chunk, q): return field_world(chunk, q)
	if stairs != null:
		var a := stairs_along(q)
		if a >= 0.0: return hill_y(q.x, a)
	if not chunk.is_empty(): return field_world(chunk, q)
	return 0.0

var streaming := false
var _jobs: Array[Callable] = []
var job_us_frame := 0
var frame_build_us := 0
var hold_frame := false

func _job(f: Callable) -> void:
	if streaming: _jobs.append(f)
	else: f.call()

func jobs_pending() -> bool:
	return not _jobs.is_empty()

func flush_jobs() -> void:
	while not _jobs.is_empty(): _jobs.pop_front().call()

## One frame of the map: the stairs (the fog closing behind, the field unloading, the top), portals, the
## loop. Returns events for main.gd: {event: entered_pathway | camp_unloaded | stairs_top | portal (to,
## kind) | return_portal | wrap_shift (shift)}.
func update(p: Vector3, dt: float) -> Array:
	var _frame_t := Time.get_ticks_usec()
	streaming = true
	hold_frame = false
	job_us_frame = 0
	var out := []
	var reg := region_of(p)
	if reg.kind == "pathway":
		var a := float(reg.along)
		if not bool(_stairs_pw.entered):
			_stairs_pw.entered = true
			out.append({"event": "entered_pathway", "pathway": _stairs_pw})
		if a >= STAIRS_UNLOAD_M and camp_loaded:
			_unload_field()
			out.append({"event": "camp_unloaded"})
		if a >= STAIRS_UNLOAD_M and not stairs_closed: _close_stairs()
		if a >= STAIRS_TOP_M: out.append({"event": "stairs_top"}) # (the portal ahead; main enters only through it)
	if not chunk.is_empty():
		var t := tile_of(chunk, p)
		if t != chunk.tile:
			var shift: Vector2i = t - (chunk.tile as Vector2i)
			chunk.tile = t
			_log(["tile", t])
			_place_tiles(chunk)
			for pt in chunk.get("portals", []): _follow(pt.node, p)
			if is_instance_valid(chunk.get("return_portal")): _follow(chunk.return_portal, p)
			out.append({"event": "wrap_shift", "shift": shift})
		for pt in chunk.get("portals", []): if is_instance_valid(pt.node): pt.node.arm(p) # solid once the player is clear
		if is_instance_valid(chunk.get("return_portal")): chunk.return_portal.arm(p)
	frame_build_us = Time.get_ticks_usec() - _frame_t
	return out

## A portal loops with the field: its nearest image round the player.
func _follow(n: Node3D, p: Vector3) -> void:
	if not is_instance_valid(n): return
	var q := nearest_image(n.global_position, p)
	q.y = field_world(chunk, q)
	n.global_position = q

## The portal the player stands in: {event: portal, to, kind} or {event: return_portal}, or {}.
func _portal_step(p: Vector3) -> Dictionary:
	if chunk.is_empty(): return {}
	for pt in chunk.get("portals", []):
		if not is_instance_valid(pt.node): continue
		var q: Vector3 = (pt.node as Node3D).global_position
		if Vector2(p.x - q.x, p.z - q.z).length() < PORTAL_R and absf(p.y - q.y) < 3.0: return {"event": "portal", "to": int(pt.to), "kind": String(pt.kind)}
	if is_instance_valid(chunk.get("return_portal")):
		var q2: Vector3 = (chunk.return_portal as Node3D).global_position
		if Vector2(p.x - q2.x, p.z - q2.z).length() < PORTAL_R and absf(p.y - q2.y) < 3.0: return {"event": "return_portal"}
	return {}

var PORTAL_USE_R: float = NodePortal.reach() # [F] enters a portal this close: past its solid box's corners (~3.7 m) [Sir, 2026-11-30]

## The portal within [F]'s reach of `p` (the nearest): {node, to, kind}, or {} . The way back from the
## Boss node answers with to = -2.
func portal_in_reach(p: Vector3) -> Dictionary:
	if chunk.is_empty():
		if camp_loaded and is_instance_valid(sandbox_portal): # the Sandbox's shortcut to the Boss node
			var q1: Vector3 = sandbox_portal.global_position
			if Vector2(p.x - q1.x, p.z - q1.z).length() <= PORTAL_USE_R and absf(p.y - q1.y) < 3.0:
				return {"node": sandbox_portal, "to": SANDBOX_PORTAL_TO, "kind": "boss"}
		if stairs != null and is_instance_valid(stairs_portal): # the stairs' top portal [plan-tutorial §7]
			var q0: Vector3 = stairs_portal.global_position
			if Vector2(p.x - q0.x, p.z - q0.z).length() <= PORTAL_USE_R and absf(p.y - q0.y) < 3.0:
				return {"node": stairs_portal, "to": STAIRS_PORTAL_TO, "kind": "node"}
		return {}
	var best := {}
	var best_d := PORTAL_USE_R
	for pt in chunk.get("portals", []):
		if not is_instance_valid(pt.node): continue
		var q: Vector3 = (pt.node as Node3D).global_position
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d <= best_d and absf(p.y - q.y) < 3.0:
			best_d = d
			best = {"node": pt.node, "to": int(pt.to), "kind": String(pt.kind)}
	if is_instance_valid(chunk.get("return_portal")):
		var q2: Vector3 = (chunk.return_portal as Node3D).global_position
		var d2 := Vector2(p.x - q2.x, p.z - q2.z).length()
		if d2 <= best_d and absf(p.y - q2.y) < 3.0: best = {"node": chunk.return_portal, "to": -2, "kind": "back"}
	return best

## The portal to the Boss node in the loaded chunk (chunk 5's, once it is out), or null.
func boss_portal() -> Node3D:
	for pt in chunk.get("portals", []):
		if String(pt.kind) == "boss" and is_instance_valid(pt.node): return pt.node
	return null

## The portal that continues the main line in the loaded chunk (the compass marks it), or null.
func main_portal() -> Node3D:
	for pt in chunk.get("portals", []):
		if bool(pt.main) and is_instance_valid(pt.node): return pt.node
	return null

# ---- nav and visibility ------------------------------------------------------------------------

func solids() -> Array:
	var out := field_solids.duplicate() if camp_loaded else []
	if stairs != null: out.append_array(stairs.get_meta("solids", []))
	if not chunk.is_empty():
		for k in chunk.tiles:
			var tile: Node3D = chunk.tiles[k]
			if not is_instance_valid(tile): continue
			for b in tile.get_meta("solids"):
				var bb: AABB = b
				out.append(AABB(bb.position + tile.position, bb.size))
		# The open portals' solid boxes [2026-11-30]: the walkers' grid routes round them (the Playthrough's bot
		# pressed into a return portal on its way to a page behind it; hostiles share the grid).
		var standing: Array = (chunk.get("portals", []) as Array).map(func(pt): return pt.node)
		standing.append(chunk.get("return_portal"))
		for n in standing:
			if is_instance_valid(n): out.append(NodePortal.solid_aabb(n))
	return out

func nav_bounds() -> Array:
	var pts: Array[Vector2] = []
	if camp_loaded:
		pts.append(Vector2(FIELD_C.x - FIELD_R, FIELD_C.z - FIELD_R))
		pts.append(Vector2(FIELD_C.x + FIELD_R, FIELD_C.z + FIELD_R))
	if stairs != null:
		pts.append(Vector2(STAIRS_FOOT.x - HILL_HALF - 4.0, STAIRS_FOOT.z - STAIRS_LEN - 8.0))
		pts.append(Vector2(STAIRS_FOOT.x + HILL_HALF + 4.0, STAIRS_FOOT.z + 8.0))
	if not chunk.is_empty():
		for k in chunk.tiles:
			var tile: Node3D = chunk.tiles[k]
			if not is_instance_valid(tile): continue
			pts.append(Vector2(tile.position.x - HALF, tile.position.z - HALF))
			pts.append(Vector2(tile.position.x + HALF, tile.position.z + HALF))
	if pts.is_empty(): return [Vector2(FIELD_C.x - FIELD_R, FIELD_C.z - FIELD_R), Vector2(FIELD_C.x + FIELD_R, FIELD_C.z + FIELD_R)]
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts: r = r.expand(q)
	return [r.position - Vector2(6, 6), r.end + Vector2(6, 6)]

## The player's visibility (the fog's opaque distance, m) at `p`: the field's fog wall (40 m), closing on
## the stairs to 14 m, a chunk's 60 m (the rules' dips while a fight starts, ends or the player arrives).
func visibility_at(p: Vector3, rules: RefCounted) -> float:
	var V: Dictionary = Map1Rules.VIS
	var reg := region_of(p)
	var timed: float = rules.timed_visibility() if rules != null else -1.0
	match String(reg.kind):
		"camp": return FIELD_VIS
		"pathway":
			var a := float(reg.along)
			var v := lerpf(FIELD_VIS, STAIRS_VIS, clampf(a / STAIRS_FOG_M, 0.0, 1.0))
			return lerpf(v, STAIRS_DUSK_VIS, clampf((a - (STAIRS_TOP_M - STAIRS_DUSK_M)) / STAIRS_DUSK_M, 0.0, 1.0)) # the top: closing in
		"chunk":
			if timed >= 0.0: return timed
			return float(V.peace)
	return float(V.peace)

## The player is in the loaded chunk (it loops: always inside).
func settled(p: Vector3) -> bool:
	return not chunk.is_empty() and in_chunk(chunk, p)

## Tests and the performance suite: straight into main chunk 1, fighting.
func skip_to_field() -> void:
	travel(_main_next(0))
	start_combat()

# ---- small builders ------------------------------------------------------------------------------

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

## A wall between a and b (a rotated box for the physics) and, for the nav grid, 1 m boxes along it.
func _wall(parent: Node3D, a: Vector3, b: Vector3, solids_out: Array, nm: String) -> void:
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
		var q := a.lerp(b, float(k) / maxf(n, 1))
		solids_out.append(AABB(Vector3(q.x - 0.4, q.y, q.z - 0.4), Vector3(0.8, WALL_H, 0.8)))
