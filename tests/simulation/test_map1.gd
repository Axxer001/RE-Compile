extends RefCounted
# Map 1, the Dark Forest [Sir, 2026-11-20; docs/spec-map1-dark-forest.md §6]:
# the rules on the branching route [plan-map1-branching-route]: the state machine (0.5 s inside, the
# 3 m blackout, a fight's hostiles from the chunk's slot budget in groups, each kill releasing the next,
# combat ending only on a clear field, the 90 s cooldown, a cleared chunk reopening without a fight, no
# combat in a pathway), then the world as the game builds it: the camp walled off from the town and
# unloaded past Pathway #0's midpoint, pathways fogging over and unloading behind, the wrap (seamless
# tiles, enemies re-centred and reaching the player across the edge), the tree's exits, and death back
# to the camp.

const DT := 1.0 / 60.0
const Rules = preload("res://scripts/core/map1_rules.gd")
const RouteTree = preload("res://scripts/core/route_tree.gd")
const World = preload("res://scripts/world/map1_world.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const N := 20000

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func put(c: Node3D, at: Vector3) -> void:
	var p: CharacterBody3D = c.player
	at.y = c.map1.height_at(Vector2(at.x, at.z)) if c.map1 else at.y # on the ground (the field has hills)
	p.global_position = at + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	c.fall_speed = 0.0

static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func kill(c: Node3D, e: CharacterBody3D, serial: int) -> void:
	e.health.apply(DamagePacket.new(serial, "player", "player", 1.0e7, "blast"), c.session.run.time)

static func live(c: Node3D) -> Array:
	return c.enemies.values().filter(func(e): return not e.reserve and e.visible and not e.health.dead)

## Gaps in the bamboo round a closed field: points just outside each edge (1.5 m and
## 4 m out) with no stem within 1.5 m and not in a pathway's lane. Returns their count.
static func bamboo_gaps(m: Node3D, c: Dictionary) -> int:
	var tc: Vector3 = c.centre + Vector3(c.tile.x * World.CHUNK, 0, c.tile.y * World.CHUNK)
	var stems: Array = []
	var holders: Array = [c.border] + m.pathways.map(func(q): return q.node)
	for h in holders:
		if not is_instance_valid(h): continue
		for mmi in (h as Node).find_children("*", "MultiMeshInstance3D", true, false):
			if not String(mmi.name) in ["Treeline", "Bamboo"]: continue
			var off: Vector3 = ((mmi as Node3D).get_parent() as Node3D).global_position
			for f3 in (mmi.get_meta("feet", PackedVector3Array()) as PackedVector3Array): stems.append(Vector2(f3.x + off.x, f3.z + off.z))
	var cards: Array = [] # near-card segments, [a, b] in xz [Sir, 2026-11-27: real stalks in front, cards behind]
	for h in holders:
		if not is_instance_valid(h): continue
		var rows: Node = (h as Node).get_node_or_null("CardRows")
		if rows == null: continue
		var sp: PackedVector3Array = rows.get_meta("segments", PackedVector3Array())
		for i in range(0, sp.size(), 2): cards.append([Vector2(sp[i].x, sp[i].z), Vector2(sp[i + 1].x, sp[i + 1].z)])
	var gaps := 0
	for d: Vector2i in World.EDGES:
		var out := Vector3(d.x, 0, d.y)
		var along := Vector3(absf(d.y), 0, absf(d.x))
		for k in range(-28, 29, 2):
			for v in [1.0, 2.0, World.CARD_EDGE.near]: # the stalks' front band, then the near cards
				var q: Vector3 = tc + along * float(k) + out * (World.HALF + v)
				var in_lane := false
				for pw in m.pathways:
					if is_instance_valid(pw.node) and float(World.path_project(pw.pts, q).gap) < World.WALL_OFF + 0.4: in_lane = true
				if in_lane: continue
				var near := false
				if v > World.EDGE_FRONT: # behind the stalks: a card within 3 m (round a corner, the next edge's row), or a pathway's own stalks
					for st in stems:
						if (st as Vector2).distance_to(Vector2(q.x, q.z)) < 1.5:
							near = true
							break
					for sg in cards:
						if Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), sg[0], sg[1]).distance_to(Vector2(q.x, q.z)) < 3.0:
							near = true
							break
					if not near: gaps += 1
					continue
				for st in stems:
					if (st as Vector2).distance_to(Vector2(q.x, q.z)) < 1.5:
						near = true
						break
				if not near: gaps += 1
	return gaps

## The steepest ground face (smallest normal.y) of the Floor meshes under `node`: a hanging
## wall of ground (a vertical face) reads as a flat slab [Sir, 2026-11-22 bug].
## Bamboo cards [Sir, 2026-11-27]: [card segments, segments nearer a loaded pathway's centreline
## than its real stalks' band allows (CULM_IN + 1.5 m) or standing on a loaded field, pathway stalks
## outside the front band].
static func card_report(m: Node3D) -> Array:
	var segs := 0
	var near := 0
	for holder in m.find_children("CardRows", "", true, false):
		var pts: PackedVector3Array = holder.get_meta("segments", PackedVector3Array())
		for i in range(0, pts.size(), 2):
			segs += 1
			for k in 5:
				var q: Vector3 = pts[i].lerp(pts[i + 1], k / 4.0)
				var bad: bool = m._in_loaded_field(q)
				for pw in m.pathways:
					if float(World.path_project(pw.pts, q).gap) < World.CULM_IN + 1.5: bad = true
				if bad:
					near += 1
					break
	var wide := 0
	for pw in m.pathways:
		for mi in (pw.node as Node).find_children("Bamboo", "MultiMeshInstance3D", true, false):
			for f: Vector3 in mi.get_meta("feet", PackedVector3Array()):
				var pr: Dictionary = World.path_project(pw.pts, (mi.get_parent() as Node3D).to_global(f))
				if float(pr.along) > 0.3 and float(pr.along) < float(pw.length) - 0.3 and float(pr.gap) > World.CULM_OUT + 0.25: wide += 1 # a bend's turned cross-sections reach ~0.1 m further # past an end it measures to the end point
	return [segs, near, wide]

## M-04 [Sir, 2026-11-27: bamboo floating above hills]: stalk feet and card bottoms with open
## ground under them. A culm reaches 0.3 m below its foot; a card's bottom edge is its lowest point.
## [floating stalks, stalks tested, floating card samples, card samples, worst gap m, where].
static func floating(c: Node3D, holders: Array, ground: MeshInstance3D = null) -> Array:
	var gf := PackedVector3Array() # a visible ground with no collider (the camp's valley): the higher of it and the colliders
	if ground:
		for v in ground.mesh.get_faces(): gf.append(ground.global_transform * v)
	var gg: Dictionary = World._tri_grid(gf)
	var under := func(hit: Dictionary, q: Vector3) -> float:
		var y: float = float(hit.position.y) if not hit.is_empty() else NAN
		var vy: float = World._surface_y(gf, gg, q) if ground else NAN
		if is_nan(y) or (not is_nan(vy) and vy > y): y = vy
		return y
	var fl := 0
	var n := 0
	var cfl := 0
	var cn := 0
	var worst := 0.0
	var where := ""
	for h in holders:
		if not is_instance_valid(h): continue
		for mi in (h as Node).find_children("*", "MultiMeshInstance3D", true, false):
			if not String(mi.name) in ["Bamboo", "Treeline", "CampBamboo"]: continue
			var par: Node3D = (mi as Node).get_parent()
			for f: Vector3 in mi.get_meta("feet", PackedVector3Array()):
				var g: Vector3 = par.to_global(f)
				var gy: float = under.call(c.world_ray(g + Vector3(0, 4, 0), g - Vector3(0, 8, 0)), g)
				if is_nan(gy): continue
				n += 1
				var gap: float = g.y - 0.3 - gy
				if gap > 0.05:
					fl += 1
					if gap > worst:
						worst = gap
						where = "%s %s" % [mi.name, g]
		var rows: Node = (h as Node).find_child("CardRows", true, false)
		if rows == null: continue
		var sp: PackedVector3Array = rows.get_meta("segments", PackedVector3Array())
		for i in range(0, sp.size(), 2):
			for k in 9:
				var q: Vector3 = sp[i].lerp(sp[i + 1], k / 8.0)
				var gy2: float = under.call(c.world_ray(q + Vector3(0, 6, 0), q - Vector3(0, 12, 0)), q)
				if is_nan(gy2): continue
				cn += 1
				var gap2: float = q.y - gy2
				if gap2 > 0.05:
					cfl += 1
					if gap2 > worst:
						worst = gap2
						where = "card %s" % q
	return [fl, n, cfl, cn, worst, where]

static func flattest_up(node: Node) -> float:
	var lowest := 1.0
	for fm in node.find_children("Floor", "MeshInstance3D", true, false):
		var mesh: Mesh = (fm as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var nrm: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_NORMAL]
			var vtx: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for vi in nrm.size():
				if absf(nrm[vi].y) < lowest:
					lowest = absf(nrm[vi].y)
					node.set_meta("steepest_at", vtx[vi])
					var t0 := vi - vi % 3
					node.set_meta("steepest_tri", [vtx[t0], vtx[t0 + 1], vtx[t0 + 2]])
	return lowest

## Holds a fight's spawns (none released) while it goes on: a long queue, no group out.
static func _hold(c: Node3D) -> void:
	c.rules.queue = []
	for i in 40: c.rules.queue.append("sprite")
	c.rules.group = 0

static func run(check: Callable, c: Node3D) -> void:
	_rules(check)
	await _world(check, c)

# ---- the rules, pure ----------------------------------------------------------------------
static func _rules(check: Callable) -> void:
	# The branching route [plan-map1-branching-route]: the rules run the tree's chunk the player is in.
	var r := Rules.new()
	r.reset(7)
	check.call(not r.has_method("encounter_roll") and not r.has_method("hud_line") and not "DROP" in Rules.new().get_script().get_script_constant_map(), "no pathway encounters, no page drops, no objectives line [plan §4, §5]")
	check.call(is_equal_approx(Rules.VIS.blackout, 3.0) and is_equal_approx(Rules.VIS.combat, 40.0), "visibility: the blackout 3 m (was 5), a fight 40 m (was 30)")
	# The state machine.
	r.reset(11)
	check.call(r.phase == "camp", "a run starts at the camp")
	r.enter_pathway()
	var in_path := []
	for i in int(200.0 / DT): in_path.append_array(r.step(DT, false, 0))
	check.call(r.phase == "pathway" and in_path.is_empty(), "in a pathway no combat ever starts (200 s)")
	var line: Array = r.tree.main_line()
	r.enter_chunk(int(line[1].id))
	var ev := []
	for i in int(20.0 / DT): ev.append_array(r.step(DT, false, 0))
	check.call(r.phase == "entering" and ev.is_empty() and r.timed_visibility() < 0.0 and r.node_id == int(line[1].id), "at a chunk's mouth, not inside, no fight starts (20 s)")
	for i in int(0.45 / DT): ev.append_array(r.step(DT, true, 0))
	var not_yet: bool = r.phase == "entering"
	for i in int(0.1 / DT): ev.append_array(r.step(DT, true, 0))
	check.call(not_yet and r.phase == "starting" and ev.size() == 1 and ev[0].event == "combat_starting", "0.5 s inside a ready chunk: In-Combat, the fight's blackout begins")
	for i in int(1.0 / DT): ev.append_array(r.step(DT, true, 0))
	var mid_fade: float = r.timed_visibility()
	ev = r.step(DT, false, 0)
	check.call(mid_fade < 60.0 and mid_fade > 3.0 and r.phase == "entering" and ev.size() == 1 and ev[0].event == "start_cancelled", "stepping back out mid-fade (%.0f m) cancels it" % mid_fade)
	ev = []
	while r.phase != "starting": ev.append_array(r.step(DT, true, 0))
	for i in int((Rules.swap_s() - 0.1) / DT): ev.append_array(r.step(DT, true, 0))
	var dark: float = r.timed_visibility()
	var before_swap: bool = r.phase == "starting" and not ev.any(func(e): return e.event == "combat_start")
	for i in int(0.2 / DT): ev.append_array(r.step(DT, true, 0))
	var starts: Array = ev.filter(func(e): return e.event == "combat_start")
	check.call(before_swap and absf(dark - 3.0) < 0.01 and r.phase == "combat" and starts.size() == 1, "the fade reaches 3 m in 3 s; the fight starts at the hold's middle (%.2f s)" % Rules.swap_s())
	var budget: int = int(line[1].budget)
	var cost := 0
	var rolled: Array = r.tree.roll_spawns(int(line[1].id)).queue
	for k in rolled: cost += int(RouteTree.COST[k])
	check.call(cost == budget and int(starts[0].hostiles) == rolled.size(), "the fight's hostiles fill main chunk 1's slot budget (%d)" % budget)
	var v0: float = r.timed_visibility()
	for i in int((float(Rules.T.hold_s) * 0.5 + float(Rules.T.fade_up_s) + 0.05) / DT): ev.append_array(r.step(DT, true, 9)) # a group out: none released
	check.call(absf(v0 - 3.0) < 0.01 and absf(r.timed_visibility() - 40.0) < 0.01, "then visibility opens out from 3 m to the fight's 40 m in %.1f s" % Rules.T.fade_up_s)
	# Groups: never more than `group` alive; each kill releases the next.
	r.reset(21)
	line = r.tree.main_line()
	var deep: Dictionary = line[5]
	r.enter_chunk(int(deep.id))
	var alive := 0
	var spawned := 0
	var peak := 0
	var kills := 0
	var ended := false
	for i in int(400.0 / DT):
		for e in r.step(DT, true, alive):
			if e.event == "spawn":
				spawned += 1
				alive += 1
			if e.event == "combat_end": ended = true
		peak = maxi(peak, alive)
		if r.phase == "combat" and alive > 0 and i % 30 == 0: # a kill every half second
			alive -= 1
			kills += 1
			r.on_kill("sprite")
		if ended: break
	check.call(ended and peak <= r.group and peak >= 2 and spawned == kills, "a fight comes in groups of %d (peak %d alive); each kill releases the next; it ends when the last of %d falls" % [r.group, peak, spawned])
	check.call(bool(deep.cleared) and float(deep.cooldown_left) > RouteTree.COOLDOWN_S - 1.0, "the cleared chunk starts its 90 s cooldown")
	var opened := []
	for i in int((Rules.swap_s() + 0.05) / DT): opened.append_array(r.step(DT, true, 0))
	var ways_n: int = r.tree.ways_out(int(deep.id)).size()
	check.call(r.phase == "cooldown" and opened.size() == 1 and opened[0].event == "exits_open" and (opened[0].ways as Array).size() == ways_n and ways_n >= 3, "at the hold's middle every way out loads: %d exits and the way back" % ways_n)
	for i in int((float(Rules.T.hold_s) * 0.5 + float(Rules.T.fade_up_s)) / DT): r.step(DT, true, 0)
	check.call(absf(r.timed_visibility() - Rules.VIS.pathway) < 0.05, "then visibility opens to the pathway's 20 m [review #2]")
	var idle := []
	for i in int(80.0 / DT): idle.append_array(r.step(DT, false, 0))
	var waits: bool = idle.is_empty() and r.phase == "cooldown" and r.cooldown_left > 0.0
	for i in int(10.0 / DT): idle.append_array(r.step(DT, false, 0))
	var stay_out: bool = idle.is_empty()
	for i in int(0.6 / DT): idle.append_array(r.step(DT, true, 0))
	check.call(waits and stay_out and idle.size() == 1 and idle[0].event == "combat_starting", "the cooldown lasts 90 s; past it a fight restarts only with the player in the field")
	# A cleared chunk re-entered on its cooldown opens without a fight.
	r.reset(33)
	line = r.tree.main_line()
	r.tree.clear_chunk(int(line[2].id))
	r.enter_chunk(int(line[2].id))
	var op := []
	for i in int((0.6 + Rules.swap_s() + 0.1) / DT): op.append_array(r.step(DT, true, 0))
	check.call(r.phase == "cooldown" and op.size() == 1 and op[0].event == "exits_open", "re-entering a cleared chunk on its cooldown: its ways out load behind the 3 m blackout, no fight (backtracking)")
	# Pathway pieces.
	var g := RandomNumberGenerator.new()
	var lens_ok := true
	var kinds := {"straight": 0, "bend": 0, "slope": 0}
	for sd in 300:
		g.seed = sd
		var L := g.randf_range(30.0, 90.0)
		var pts: Array = World.pathway_points(g, Vector3.ZERO, L)
		var got: float = World.path_length(pts)
		if got < 30.0 - 0.01 or got > 92.0 or absf(got - L) > 3.0: lens_ok = false
		for i in range(1, pts.size()):
			var d: Vector3 = pts[i] - pts[i - 1]
			if absf(d.x) > 0.01: kinds.bend += 1
			elif absf(d.y) > 0.01: kinds.slope += 1
			else: kinds.straight += 1
		if pts[pts.size() - 1].z > -20.0: lens_ok = false
	check.call(lens_ok and kinds.bend > 0 and kinds.slope > 0 and kinds.straight > 0, "pathways are seeded pieces (straight %d, bend %d, slope %d), 30-90 m long" % [kinds.straight, kinds.bend, kinds.slope])
	var dirs_ok := true
	var lean_ok := true
	for sd in 100:
		for d: Vector2i in World.EDGES:
			g.seed = sd
			var pts2: Array = World.pathway_points(g, Vector3.ZERO, 50.0, d, 1)
			var end2: Vector3 = pts2[pts2.size() - 1]
			if Vector2(end2.x, end2.z).dot(Vector2(d)) < 35.0: dirs_ok = false
			var last_side := -1.0
			for q in pts2:
				var side: float = Vector2(q.x, q.z).dot(Vector2(absf(d.y), absf(d.x)) * (1.0 if d == Vector2i(0, -1) or d == Vector2i(1, 0) else -1.0))
				if side < last_side - 0.01: lean_ok = false
				last_side = maxf(last_side, side)
	check.call(dirs_ok and lean_ok, "a pathway can head out of any edge; one leaning to a side only ever bends that way")
	# The combat field [layout pass §3, Sir]: grass only, a few rocks, hills under 25 degrees.
	var l1: Dictionary = World.chunk_layout(77)
	var l2: Dictionary = World.chunk_layout(77)
	var inside := true
	for rk in l1.rocks: if absf(rk[0]) > 28.0 or absf(rk[1]) > 28.0 or Vector2(rk[0], rk[1]).distance_to(Vector2(0, 28)) < 9.0: inside = false
	for sd in 40:
		for rk in World.chunk_layout(500 + sd).rocks:
			for d: Vector2i in World.EDGES:
				for off in [0.0, -World.SAME_EDGE_OFFSET, World.SAME_EDGE_OFFSET]:
					var mouth_l: Vector2 = Vector2(d) * (World.HALF - 2.0) + Vector2(absf(d.y), absf(d.x)) * off
					if Vector2(rk[0], rk[1]).distance_to(mouth_l) < World.EXIT_CLEAR: inside = false
	check.call(str(l1) == str(l2) and l1.trees.is_empty() and l1.rocks.size() >= World.ROCKS.x and l1.rocks.size() <= World.ROCKS.y and inside, "a combat chunk: no trees, %d rocks (the only cover), seeded, clear of the entrance and of every edge's exit mouths" % l1.rocks.size())
	var steepest := 0.0
	var seam := 0.0
	for sd in 40:
		var lay: Dictionary = World.chunk_layout(9000 + sd)
		var st: float = World.FIELD_STEP
		for i in int(World.CHUNK / st):
			for j in int(World.CHUNK / st):
				var x0: float = -World.HALF + i * st
				var z0: float = -World.HALF + j * st
				for tri in [[Vector2(0, 0), Vector2(st, 0), Vector2(0, st)], [Vector2(st, 0), Vector2(st, st), Vector2(0, st)]]:
					var v: Array = tri.map(func(q): return Vector3(x0 + q.x, World.grid_h(lay, x0 + q.x, z0 + q.y), z0 + q.y))
					var nrm: Vector3 = ((v[1] as Vector3) - v[0]).cross((v[2] as Vector3) - v[0]).normalized()
					steepest = maxf(steepest, rad_to_deg(acos(absf(nrm.y))))
		for k in 30:
			var t := -World.HALF + k * 2.0
			seam = maxf(seam, absf(World.field_h(lay, t, -World.HALF) - World.field_h(lay, t, World.HALF - 0.0001)))
			seam = maxf(seam, absf(World.field_h(lay, -World.HALF, t) - World.field_h(lay, World.HALF - 0.0001, t)))
			seam = maxf(seam, World.wave_normal(lay.phase, t, -World.HALF).distance_to(World.wave_normal(lay.phase, t, World.HALF)))
	check.call(steepest < 25.0 and steepest > 10.0, "the hills over 40 seeds: the steepest face is %.1f degrees (under 25)" % steepest)
	check.call(seam < 0.002, "the field is the same at opposite edges, heights and normals (largest gap %.4f): the wrap has no seam" % seam)

# ---- the world, as the game builds it ----------------------------------------------------
static func _world(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	c.fixed_map_seed = 4242
	s.restart()
	await tree.physics_frame
	await tree.physics_frame
	var m: Node3D = c.map1
	var p: CharacterBody3D = c.player
	check.call(c.world_kind == "forest" and m != null and m.camp_loaded and m.find_child("Town", false, false) != null and flat(p.global_position).distance_to(flat(World.SPAWN.at)) < 0.5 and c.rules.phase == "camp", "a run starts at the camp, the town in the valley behind it")
	check.call(c.alive_count() == 0, "the camp is safe: nothing spawns")
	var lo: Dictionary = c.pcombat.loadout
	check.call(String(lo.spell_1.id) == "scorch_and_burn" and String(lo.spell_2.id) == "cout_revelation" and String(lo.spell_3.id) == "int_initialized_blast" and String(lo.spell_4.id) == "bool_barrier" and String(lo.passive.id) == "main_function", "a Map 1 run starts with CIN, COUT, INT, BOOL and MAIN FUNCTION [S-05]")
	var wall: Dictionary = c.world_ray(World.CAMPFIRE + Vector3(0, 1.5, 0), Vector3(World.TOWN_AT.x, 1.5, World.CAMP_BOX[1].y + 12.0)) # toward the town, level
	check.call(not wall.is_empty() and String(wall.collider.name) == "camp_wall_town", "an invisible wall keeps the town out of reach (%s)" % (wall.collider.name if not wall.is_empty() else "nothing"))
	check.call(is_equal_approx(m.visibility_at(p.global_position, c.rules), World.CAMP_FOG_END), "the camp: 260 m visibility, the town in view [Sir, 2026-11-27] (%.0f m)" % m.visibility_at(p.global_position, c.rules))
	steps(c, 0.1) # a frame of the map at the camp: the town's lights follow the visibility
	var lit := func(on: bool) -> bool: # the town's windows and lamps (A-04: Windows/Panes `glow`, Lamps/*)
		if m.town_panes == null or m.town_lamps.size() != 3: return false
		var g: float = float(m.town_panes.get_shader_parameter("glow"))
		for lamp: OmniLight3D in m.town_lamps:
			if on != (lamp.visible and lamp.light_energy > 0.84): return false
		return absf(g - (1.0 if on else 0.0)) < 0.01
	var glow_on: bool = m.find_child("TownScene", true, false) != null and lit.call(true)
	var camp_line: String = c.zone_line()
	c.training.enter() # M-05 [Sir, 2026-11-27]: the HUD said "Camp · enter the forest" in the Training Field
	var field_line: String = c.zone_line()
	c.training.leave()
	check.call(camp_line == "" and field_line == c.TRAINING_LINE, "the HUD's zone line names the Training Field there (%s); elsewhere the objectives line is retired for the minimap ('%s') [plan §5]" % [field_line, camp_line])
	var flc: Array = floating(c, [m.camp], m.find_child("Valley", true, false))
	check.call(flc[0] == 0 and flc[2] == 0 and flc[1] > 600, "no camp bamboo floats over the valley's ground (M-04): %d of %d stalks, %d of %d card samples; worst %.2f m (%s)" % flc)
	var cr0: Array = card_report(m)
	var camp_rows: PackedVector3Array = m.camp.find_child("CardRows", false, false).get_meta("segments", PackedVector3Array()) if m.camp.find_child("CardRows", false, false) else PackedVector3Array()
	var cb_lo: Vector2 = World.CAMP_BOX[0]
	var cb_hi: Vector2 = World.CAMP_BOX[1]
	var outside := func(v: Vector3) -> bool: # not in the camp, nor down the open valley between its flanks, nor in the town
		var in_lane: bool = v.x > cb_lo.x - 6.0 and v.x < cb_hi.x + 6.0 and v.z > cb_lo.y - 6.0
		var in_town: bool = v.x > 29.0 and v.x < 119.0 and v.z > 215.0 and v.z < 280.0
		return not in_lane and not in_town
	var camp_side: bool = camp_rows.size() > 0 and Array(camp_rows).all(outside)
	var flanks: bool = Array(camp_rows).any(func(v: Vector3): return v.x < cb_lo.x - 6.0 and v.z > cb_hi.y) and Array(camp_rows).any(func(v: Vector3): return v.x > cb_hi.x + 6.0 and v.z > cb_hi.y)
	check.call(camp_side and flanks, "the camp's cards wrap it in the forest, north and down both flanks round the town, never in the camp, the valley or the town [M-02] (%d ends, flanks %s)" % [camp_rows.size(), flanks])
	check.call(cr0[0] > 20 and cr0[1] == 0 and cr0[2] == 0 and m.camp.find_child("CardRows", false, false) != null, "bamboo cards stand behind the real stalks (camp and Pathway #0: %d segments), none nearer a lane than the stalks' band (%d) and no pathway stalk past %.1f m (%d)" % [cr0[0], cr0[1], World.CULM_OUT, cr0[2]])
	# Into Pathway #0.
	var pw0: Dictionary = m.pathways[0]
	var floor_mesh: Mesh = pw0.node.get_node("Floor").mesh
	var normals: PackedVector3Array = floor_mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check.call(normals[0].y > 0.5 and normals[normals.size()/2].y > 0.5, "pathway renders its top face")

	put(c, World.path_point(pw0.pts, 1.5))
	steps(c, 0.1)
	var half_in: float = m.visibility_at(p.global_position, c.rules)
	put(c, World.path_point(pw0.pts, World.CAMP_FOG_BLEND_M))
	steps(c, 0.1)
	var at_blend: float = m.visibility_at(p.global_position, c.rules)
	var glow_off: bool = lit.call(false)
	put(c, World.path_point(pw0.pts, World.CAMP_FOG_BLEND_M + Rules.RAMP_M + 1.0))
	steps(c, 0.1)
	check.call(c.rules.phase == "pathway" and half_in < World.CAMP_FOG_END and half_in > Rules.VIS.camp and is_equal_approx(at_blend, Rules.VIS.camp) and is_equal_approx(m.visibility_at(p.global_position, c.rules), Rules.VIS.pathway) and m.camp_loaded, "into Pathway #0: visibility closes from 260 m to 30 m over its first %.0f m (%.0f m at 1.5 m), then to 20 m; the camp stays loaded" % [World.CAMP_FOG_BLEND_M, half_in])
	check.call(glow_on and glow_off, "the town (A-04) is lit from the camp, windows and lamps, and dark once the fog closes on Pathway #0 (lit %s, out %s)" % [glow_on, glow_off])
	var mid0: float = maxf(World.UNLOAD_M, float(pw0.length) * 0.5)
	put(c, World.path_point(pw0.pts, mid0 + 1.0))
	steps(c, 0.1)
	await tree.physics_frame
	var back: Dictionary = c.world_ray(World.path_point(pw0.pts, 3.0) + Vector3(0, 1.2, 0), World.path_point(pw0.pts, 1.0) + Vector3(0, 1.2, 0)) # toward the camp, at waist height
	check.call(not m.camp_loaded and m.camp == null and m.find_child("Town", false, false) == null and back.is_empty(), "%.0f m in (past the 20 m visibility) the camp unloads behind; no seal: the way back stays open (hit %s) [Sir, 2026-11-29]" % [mid0, back.collider.name if not back.is_empty() else "nothing"])
	put(c, World.path_point(pw0.pts, 8.0)) # turn round, back toward the camp
	steps(c, 0.1)
	var camp_again: bool = m.camp_loaded and m.find_child("Town", false, false) != null
	var chunk1_gone: bool = m.next_chunk.is_empty() and m.old_chunk.is_empty()
	put(c, World.path_point(pw0.pts, mid0 + 1.0)) # and on again
	steps(c, 0.1)
	var built := 0
	while m.jobs_pending() and built < 240: # main chunk 1, rebuilt ahead: its tiles and border are build jobs
		c.session.step(DT)
		built += 1
	await tree.physics_frame
	check.call(camp_again and chunk1_gone and not m.camp_loaded and not m.next_chunk.is_empty(), "turning round on Pathway #0 loads the camp again and unloads main chunk 1 behind; turning on again swaps them back (camp %s, chunk 1 gone %s)" % [camp_again, chunk1_gone])
	var fp: Node3D = c.training.forest_portal if c.training else null
	var fp_solid := false
	if fp:
		for cs in fp.find_children("*", "CollisionShape3D", true, false): fp_solid = fp_solid or not (cs as CollisionShape3D).disabled
	check.call(fp != null and not fp.visible and not fp_solid and not fp.is_visible_in_tree(), "the camp's Training Field portal (and its sign and frame) goes with the camp: nothing of the camp shows later")
	# The first combat chunk.
	var ch: Dictionary = m.next_chunk
	var main1: int = int(c.route.main_line()[1].id)
	check.call(not ch.is_empty() and int(ch.node) == main1 and absf(float(pw0.length) - float(c.route.nodes[0].exits[0].length)) < 3.0, "Pathway #0 (%.0f m, the tree's) leads to main chunk 1" % float(pw0.length))
	var only_own: bool = ch.tiles.keys().all(func(k): return ch.tiles[k].visible == (k == Vector2i.ZERO))
	put(c, ch.centre + Vector3(0, 0, World.HALF - 1.5))
	steps(c, 0.1)
	await tree.physics_frame
	var entering: bool = c.rules.phase == "entering" and m.chunk == ch
	var ramp_vis: float = m.visibility_at(p.global_position, c.rules)
	var ey: float = maxf(m.height_at(Vector2(ch.centre.x + 20, ch.centre.z)), m.height_at(Vector2(ch.centre.x + 29.5, ch.centre.z))) + 3.0
	var east: Dictionary = c.world_ray(Vector3(ch.centre.x + 20, ey, ch.centre.z), Vector3(ch.centre.x + 40, ey, ch.centre.z))
	var up0: float = minf(flattest_up(m.pathways[0].node), flattest_up(ch.border))
	check.call(up0 > 0.25, "no ground hangs as a wall at a pathway's or a field's edge: the steepest ground face's normal.y is %.2f (pathway %.2f, border %.2f)" % [up0, flattest_up(m.pathways[0].node), flattest_up(ch.border)] + " tri %s" % str((m.pathways[0].node.get_meta("steepest_tri", []) as Array).map(func(v): var pr: Dictionary = World.path_project(m.pathways[0].pts, v); return "(along %.2f, out %.2f, y %.2f)" % [float(pr.along), float(pr.gap), v.y])))
	var g1: int = bamboo_gaps(m, ch)
	var fl: Array = floating(c, [m.pathways[0].node, ch.border])
	check.call(fl[0] == 0 and fl[2] == 0 and fl[1] > 100 and fl[3] > 100, "no bamboo floats over the ground (M-04): %d of %d stalks, %d of %d card samples; worst %.2f m (%s)" % fl)
	check.call(g1 == 0, "the bamboo round the first field has no gaps, the entrance joining it (%d gaps)" % g1)
	check.call(only_own and is_instance_valid(ch.border) and not east.is_empty() and String(east.collider.name).begins_with("field_edge_e") and ramp_vis > Rules.VIS.pathway and ramp_vis < Rules.VIS.peace, "the first chunk is a closed field: its own tile only, walled in bamboo (%s); 1.5 m in, visibility is opening out (%.0f m)" % [east.collider.name if not east.is_empty() else "open", ramp_vis])
	var seam_gap := 0.0
	for lat in [-3.0, -1.5, 0.0, 1.5, 3.0]: # where Pathway #0 meets the field: one surface
		var pe: Vector3 = World.path_point(m.pathways[0].pts, float(m.pathways[0].length) - 0.3) + Vector3(lat, 0, 0)
		var hit: Dictionary = c.world_ray(pe + Vector3(0, 6, 0), pe - Vector3(0, 6, 0))
		seam_gap = maxf(seam_gap, absf(float(hit.position.y) - World.field_world(ch, pe)) if not hit.is_empty() else 99.0)
	check.call(seam_gap < 0.08, "Pathway #0's floor blends into the field: no step where they meet (%.3f m)" % seam_gap)
	put(c, ch.centre + Vector3(0, 0, World.HALF - 4.0))
	steps(c, 0.3)
	var short_of: bool = c.rules.phase == "entering"
	steps(c, 0.3)
	check.call(entering and short_of and c.rules.phase == "starting" and c.rules.node_id == main1, "0.5 s inside main chunk 1, the fight's blackout begins")
	steps(c, Rules.swap_s() - 0.3)
	var still_closed: bool = c.rules.phase == "starting" and not m.pathways.is_empty() and not ch.wrap
	steps(c, 0.4)
	await tree.physics_frame
	check.call(still_closed and c.rules.phase == "combat" and m.pathways.is_empty() and not is_instance_valid(ch.border) and ch.wrap and ch.tiles.size() == 9 and ch.tiles.values().all(func(t): return t.visible), "in the 3 m blackout the border and the pathway behind go, only the combat chunk remains, wrapped round (3 x 3 tiles)")
	steps(c, float(Rules.T.fade_up_s) + 0.2)
	check.call(absf(m.visibility_at(p.global_position, c.rules) - Rules.VIS.combat) < 0.01, "then a fight's 40 m visibility")
	# The field's collider is the surface height_at reads (navigation, spawns, drops).
	var off_ground := 0.0
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in 60:
		var q: Vector3 = ch.centre + Vector3(g.randf_range(-85, 85), 0, g.randf_range(-85, 85))
		var hit: Dictionary = c.world_ray(q + Vector3(0, 20, 0), q - Vector3(0, 20, 0))
		if hit.is_empty() or not String(hit.collider.name) == "floor": continue
		off_ground = maxf(off_ground, absf(float(hit.position.y) - m.height_at(Vector2(q.x, q.z))))
	check.call(off_ground < 0.02, "over the 3 x 3 tiles the ground's collider and height_at are the same triangles (largest gap %.4f m)" % off_ground)
	var grass_n := 0
	for k in ch.grass: grass_n += (ch.grass[k] as MultiMesh).instance_count
	check.call(grass_n >= int(World.CHUNK * World.CHUNK * World.FIELD_GRASS * 0.9), "BinbunGrass covers the field: %d cards per tile, shared by the 9 tiles" % grass_n)
	# Spawns: 34-40 m out (the 40 m fog's edge), a group at a time, still 32 m+ after wrapping, fading in.
	for e in live(c): c._to_reserve(e) # only fresh spawns count here
	c.rules.queue = []
	for i in 12: c.rules.queue.append("sprite") # the fight goes on through the checks below (chunk 1's own budget is 3)
	var ring_ok := true
	var wrap_ok := true
	var faded := true
	var most := 0
	var pc: Vector3 = ch.centre
	for i in int(30.0 / DT):
		put(c, pc)
		p.health.reset() # the fights below must not end the run
		c.session.step(DT)
		var lv := live(c)
		most = maxi(most, lv.size())
		for e in lv:
			if not e.has_meta("m1_seen"):
				e.set_meta("m1_seen", true)
				var d: float = flat(e.global_position).distance_to(flat(pc))
				if d < 33.0 or d > 41.0: ring_ok = false
				var dd: Vector3 = e.global_position - pc
				var near := Vector2(fposmod(dd.x + World.HALF, World.CHUNK) - World.HALF, fposmod(dd.z + World.HALF, World.CHUNK) - World.HALF)
				if near.length() < 31.5: wrap_ok = false
				var geo: Array = e.find_children("*", "GeometryInstance3D", true, false)
				if geo.is_empty() or (geo[0] as GeometryInstance3D).transparency < 0.5: faded = false
	check.call(most > 0 and most <= c.rules.group and ring_ok, "enemies spawn 34-40 m out, at the fog's edge, a group of %d at most (%d alive)" % [c.rules.group, most])
	check.call(wrap_ok, "every spawn is still 32 m+ away at its nearest image after wrapping (the diagonals)")
	check.call(faded, "a spawn starts faded out and fades in from the mist")
	var fade_done := true
	for e in live(c): if e.has_meta("m1_fade") or ((e.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D).transparency > 0.01 and not e.has_meta("m1_fade")): fade_done = false
	check.call(fade_done, "after %.1f s it is solid" % c.M1_FADE_S)
	# The wrap: walking off an edge, the tiles follow; enemies are re-centred.
	var t0: Vector2i = ch.tile
	put(c, pc + Vector3(World.HALF + 2.0, 0, 0))
	c.session.step(DT)
	await tree.physics_frame
	var e1: CharacterBody3D = live(c)[0] if not live(c).is_empty() else null
	check.call(ch.tile == t0 + Vector2i(1, 0) and ch.tiles[Vector2i(0, 0)].position.x > pc.x + 50.0, "off the east edge, the field goes on: the tiles move round the player")
	if e1:
		e1.global_position = p.global_position + Vector3(38.0, 0, 3.0)
		c.session.step(DT)
		var dd: Vector3 = e1.global_position - p.global_position
		check.call(absf(dd.x - (38.0 - World.CHUNK)) < 0.6 and absf(dd.z - 3.0) < 0.6, "an enemy 38 m east is at its nearest image, 22 m west (%.1f, %.1f)" % [dd.x, dd.z])
	# Enemies reach the player across the edge (on foot, through the wrap).
	for e in live(c): c._to_reserve(e)
	var anchor: Vector3 = ch.centre + Vector3(ch.tile.x * World.CHUNK, 0, ch.tile.y * World.CHUNK)
	put(c, anchor + Vector3(-World.HALF + 3.0, 0, 0)) # just inside the tile's west edge
	steps(c, 0.1)
	p.health.reset()
	var spr: CharacterBody3D = c._m1_place("sprite", p.global_position + Vector3(-14.0, 0, 0)) # across the edge, in the next tile
	var start_d: float = flat(spr.global_position).distance_to(flat(p.global_position))
	var reached := false
	_hold(c) # no more spawns while it walks; the fight goes on
	for i in int(10.0 / DT):
		c.session.step(DT)
		if flat(spr.global_position).distance_to(flat(p.global_position)) < 2.2: reached = true
	check.call(reached, "an enemy across the edge paths over it and reaches the player (from %.0f m)" % start_d)
	# On the hills: a diagonal crossing, a run up and down, a drop on a slope, a
	# fireball grazing a crest, Pounce and Charge across slopes.
	for e in live(c): c._to_reserve(e)
	c.spawning = false # no spawns while these run (combat itself goes on)
	var corner: Vector3 = ch.centre + Vector3(ch.tile.x * World.CHUNK + World.HALF - 1.0, 0, ch.tile.y * World.CHUNK + World.HALF - 1.0)
	put(c, corner)
	var t_before: Vector2i = ch.tile
	var grounded := true
	for i in int(0.6 / DT):
		p.velocity = Vector3(6.0, p.velocity.y, 6.0) # diagonally over the corner
		c.session.step(DT)
		if p.global_position.y < m.height_at(Vector2(p.global_position.x, p.global_position.z)) - 0.3: grounded = false
	check.call(ch.tile == t_before + Vector2i(1, 1) and grounded, "a diagonal crossing over a tile corner: both axes wrap, the player stays on the ground")
	var climb := true
	var hi: Vector3 = ch.centre
	var best_h := -INF
	for k in 40: # the highest point on a line through the middle: run over the crest
		var q: Vector3 = ch.centre + Vector3(-20.0 + k, 0, 0)
		var hq: float = m.height_at(Vector2(q.x, q.z))
		if hq > best_h:
			best_h = hq
			hi = q
	put(c, hi + Vector3(-8, 0, 0))
	for i in int(1.4 / DT):
		p.velocity = Vector3(12.0, p.velocity.y, 0.0) # a dash-speed run up and over the crest
		c.session.step(DT)
		if p.global_position.y < m.height_at(Vector2(p.global_position.x, p.global_position.z)) - 0.3: climb = false
	check.call(climb and p.global_position.x > hi.x + 4.0, "a dash-speed run up and over a crest: never under the ground (%.1f m past it)" % (p.global_position.x - hi.x))
	var slope_at: Vector3 = hi + Vector3(5, 0, 3)
	var slope_pid: String = c.drop_page(slope_at)
	var pg_y: float = c.page_pickups[slope_pid].global_position.y - 0.6 if slope_pid != "" else -999.0
	check.call(slope_pid != "" and absf(pg_y - m.height_at(Vector2(slope_at.x, slope_at.z))) < 0.05, "a page dropped on a slope lies on the ground")
	if slope_pid != "":
		c.page_pickups[slope_pid].set_meta("dropped", false)
		c._sync_page_pickups()
	var low: Vector3 = hi + Vector3(-14, 0, 0)
	var from: Vector3 = low + Vector3(0, m.height_at(Vector2(low.x, low.z)) - low.y + 0.7, 0)
	var crest: Vector3 = hi + Vector3(0, best_h - hi.y, 0)
	var det0: int = c.projectiles.detonations.size()
	c.projectiles.launch("basic", from, ((crest + Vector3(0, 0.5, 0)) - from).normalized(), {"damage": 1.0}) # just over the crest
	for i in int(1.0 / DT): c.session.step(DT)
	var over_ok := true
	for k in range(det0, c.projectiles.detonations.size()):
		if (c.projectiles.detonations[k].at as Vector3).x < crest.x: over_ok = false
	var det1: int = c.projectiles.detonations.size()
	c.projectiles.launch("basic", from, ((crest - Vector3(0, 0.6, 0)) - from).normalized(), {"damage": 1.0}) # into the slope below it
	for i in int(1.5 / DT): c.session.step(DT)
	var landed: bool = c.projectiles.detonations.size() > det1
	var det_at: Vector3 = c.projectiles.detonations[c.projectiles.detonations.size() - 1].at if landed else Vector3.INF
	check.call(over_ok and landed and absf(det_at.y - m.height_at(Vector2(det_at.x, det_at.z))) < 0.6 and det_at.x <= crest.x + 0.5, "a fireball skims over a crest (no burst short of it); one aimed into the slope bursts on the ground there")
	put(c, hi)
	p.health.reset()
	var spr2: CharacterBody3D = c._m1_place("sprite", hi + Vector3(-13.0, 0, 0)) # 13 m down the slope
	var dove := false
	var under := false
	for i in int(4.0 / DT):
		put(c, hi)
		c.session.step(DT)
		if spr2.state == spr2.State.DIVE: dove = true
		if spr2.global_position.y < m.height_at(Vector2(spr2.global_position.x, spr2.global_position.z)) - 0.4: under = true
	check.call(dove and spr2.pounces >= 1 and not under, "a Sprite pounces up a slope (pounces %d) and never sinks into the hill" % spr2.pounces)
	c._to_reserve(spr2)
	p.health.reset()
	var mor: CharacterBody3D = c._m1_place("mortus", hi + Vector3(0, 0, 18.0)) # 18 m across the hills
	var charged := false
	var m_under := false
	for i in int(6.0 / DT):
		put(c, hi)
		c.session.step(DT)
		if mor.state == mor.State.CHARGE or mor.charges > 0: charged = true
		if mor.global_position.y < m.height_at(Vector2(mor.global_position.x, mor.global_position.z)) - 0.4: m_under = true
	check.call(charged and not m_under, "Kostas Mortus charges across the hills and stays on the ground")
	c._to_reserve(mor)
	c.spawning = true
	# The last of the fight: each kill releases the next until the budget is spent.
	for e in live(c): c._to_reserve(e)
	c.rules.queue = ["sprite", "sprite", "sprite"]
	c.rules.group = 2
	var serial := 77000
	var released := 0
	var over_group := false
	var phase_with_alive := ""
	for i in int(20.0 / DT):
		p.health.reset()
		c.session.step(DT)
		var lv: Array = live(c)
		if lv.size() > c.rules.group: over_group = true
		if c.rules.phase != "combat": break
		phase_with_alive = c.rules.phase
		for e in lv:
			if e.has_meta("m1_fade"): continue # once it has faded in
			serial += 1
			released += 1
			kill(c, e, serial)
	check.call(released == 3 and not over_group and c.rules.phase in ["ending", "cooldown"] and phase_with_alive == "combat", "each kill releases the next (never more than the group out); the fight ends once the last falls; its blackout begins (phase %s, %d released)" % [c.rules.phase, released])
	var away := p.global_position
	steps(c, Rules.swap_s() + 0.1)
	var build_wait := 0
	while (ch.has("exit_job") or m.jobs_pending()) and build_wait < 240: # the ways out build behind the blackout (the rules wait for them)
		c.session.step(DT)
		build_wait += 1
	await tree.physics_frame
	var tc: Vector3 = ch.centre + Vector3(ch.tile.x * World.CHUNK, 0, ch.tile.y * World.CHUNK)
	var exits_n: int = c.rules.exits
	var want_n: int = c.route.ways_out(main1).size()
	check.call(c.rules.phase == "cooldown" and exits_n == want_n and exits_n >= 2 and flat(p.global_position).distance_to(flat(tc)) < 0.5 and not ch.wrap and is_instance_valid(ch.border) and ch.tiles.keys().all(func(k): return ch.tiles[k].visible == (k == Vector2i.ZERO)), "in the blackout the player is moved to the middle of the field (from %.0f m off), which closes in bamboo round its own tile; the tree's %d ways out load" % [flat(away).distance_to(flat(tc)), exits_n])
	var exits: Array = m.pathways.filter(func(q): return q.get("exit", false))
	var edge_ok: bool = exits.size() == exits_n
	var over := 0
	for q in exits:
		var d: Vector2i = q.dir
		var o: Vector3 = q.pts[0]
		if absf((o - tc).dot(Vector3(d.x, 0, d.y)) - World.HALF) > 0.05: edge_ok = false
		for a in range(1, int(q.length), 2):
			var pt := World.path_point(q.pts, float(a))
			if absf(pt.x - tc.x) < World.HALF - 0.05 and absf(pt.z - tc.z) < World.HALF - 0.05: over += 1
	for i in exits.size():
		for j in range(i + 1, exits.size()):
			for a in range(0, int(exits[i].length), 3):
				var p0 := World.path_point(exits[i].pts, float(a))
				for b in range(0, int(exits[j].length), 3):
					if flat(p0).distance_to(flat(World.path_point(exits[j].pts, float(b)))) < 2.0 * World.WALL_OFF: over += 1
	var ways_ok := true
	for q in exits:
		var match_way := false
		for w in c.route.ways_out(main1):
			if (w[0] as Vector2i) == (q.dir as Vector2i) and int(w[2]) == int(q.to) and absf(float(w[1]) - float(q.length)) < 3.0: match_way = true
		if not match_way: ways_ok = false
	check.call(ways_ok, "each exit is the tree's: its edge, its length, the chunk it leads to")
	var g2: int = bamboo_gaps(m, ch)
	check.call(g2 == 0, "the bamboo round the closed field has no gaps where its exits join it (%d gaps)" % g2)
	var cr1: Array = card_report(m)
	check.call(cr1[0] > 20 and cr1[1] == 0 and cr1[2] == 0 and is_instance_valid(ch.border) and ch.border.find_child("CardRows", false, false) != null, "the closed field's treeline and its exits have their cards (%d segments): none over a lane or the field (%d), stalks in the front band (%d)" % cr1)
	check.call(edge_ok and over == 0, "each exit's pathway starts on an edge of the field and runs outside it (and clear of the other): %d points too close" % over)
	steps(c, float(Rules.T.hold_s) * 0.5 + float(Rules.T.fade_up_s) + 0.1)
	check.call(absf(m.visibility_at(p.global_position, c.rules) - Rules.VIS.pathway) < 0.01 and (c.NEXT_WAVE_NOTICE % "1:30") in c.notices_shown, "the next wave's 1:30 shows as a notice when the fight ends; the fog opens to the pathway's 20 m, on cooldown")
	# Take an exit; no combat in the pathway, even past the cooldown.
	var pw: Dictionary = exits[0]
	put(c, World.path_point(pw.pts, 1.5))
	c.session.step(DT)
	await tree.physics_frame
	var build_frames := 0 # the next field's tiles and border are build jobs, spread over frames [M-07]
	while m.jobs_pending() and build_frames < 60:
		c.session.step(DT)
		build_frames += 1
	check.call(not m.jobs_pending() and m.next_chunk.has("grass_cursor") and m.next_chunk.tiles.has(Vector2i.ZERO) and m.next_chunk.tiles[Vector2i.ZERO].get_node("floor").get_child_count() >= 2, "destination floor and collision exist before deferred grass, built within 1 s of taking the exit (%d frames)" % build_frames)
	var closed_other := true
	if exits.size() >= 2:
		var o: Dictionary = exits[1]
		var hit_o: Dictionary = c.world_ray(World.path_point(o.pts, 3.0) + Vector3(0, 1.2, 0), (o.pts[0] as Vector3) - (World.path_point(o.pts, 3.0) - (o.pts[0] as Vector3)) + Vector3(0, 1.2, 0))
		closed_other = not hit_o.is_empty() and String(hit_o.collider.name) == "exit_closed"
	check.call(m.chunk.is_empty() and not m.old_chunk.is_empty() and not m.next_chunk.is_empty() and c.rules.phase == "pathway" and closed_other, "an exit leads into a pathway toward a new combat chunk; the field stays loaded behind, any other exit is walled off")
	put(c, World.path_point(pw.pts, 10.0))
	steps(c, 0.1)
	var kept: bool = not m.old_chunk.is_empty() and is_equal_approx(m.visibility_at(p.global_position, c.rules), Rules.VIS.pathway)
	var mid: float = maxf(World.UNLOAD_M, float(pw.length) * 0.5)
	put(c, World.path_point(pw.pts, mid + 1.0))
	steps(c, 0.1)
	await tree.physics_frame
	var seal: Dictionary = c.world_ray(World.path_point(pw.pts, 3.0) + Vector3(0, 1.2, 0), World.path_point(pw.pts, 1.0) + Vector3(0, 1.2, 0)) # toward the field behind, at waist height
	check.call(kept and m.old_chunk.is_empty() and ch.tiles.is_empty() and m.pathways.size() == 1 and seal.is_empty(), "%.0f m in (past the 20 m visibility) the field and the other branches unload behind; no seal: the way back stays open (kept %s, old %s, tiles %d, pathways %d, hit %s)" % [mid, kept, m.old_chunk.is_empty(), ch.tiles.size(), m.pathways.size(), seal.collider.name if not seal.is_empty() else "nothing"])
	var stays := true
	for i in int(130.0 / DT / 10):
		put(c, World.path_point(pw.pts, mid + 1.0))
		for k in 10: c.session.step(DT)
		if c.rules.phase != "pathway": stays = false
	check.call(not m.next_chunk.has("grass_cursor") and m.next_chunk.grass.size() == int(World.CHUNK / World.GRASS_CELL) ** 2, "destination grass finishes every cell during pathway traversal")
	check.call(stays and c.rules.phase == "pathway", "in a pathway combat never triggers, even 130 s on")
	# Death: back to the camp, the found page kept.
	p.health.apply(DamagePacket.new(99001, "x", "infected", 1.0e7, "blast"), s.run.time)
	s.restart()
	await tree.physics_frame
	check.call(m.camp_loaded and flat(p.global_position).distance_to(flat(World.SPAWN.at)) < 0.5 and c.rules.phase == "camp" and m.pathways.size() == 1, "death: back at the camp, the route rebuilt from the start")
	check.call(c.training.forest_portal.visible and c.training.forest_open, "the Training Field portal is back at the camp")
	c.fixed_map_seed = -1
