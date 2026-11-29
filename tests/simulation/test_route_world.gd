extends RefCounted
## Map 1's branching route in the built world [docs/plan-map1-branching-route.md §2, §4; Phases 2 and 4]:
## pages lie in their chunks (no drops), backtracking reloads a cleared chunk, the tree drives the exits.

const World = preload("res://scripts/world/map1_world.gd")
const DT := 1.0 / 60.0

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(seconds / DT): c.session.step(DT)

static func put(c: Node3D, at: Vector3) -> void:
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	c.player.global_position = at + Vector3(0, 0.05, 0)
	c.player.velocity = Vector3.ZERO
	c.fall_speed = 0.0

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	c.fixed_map_seed = 8181
	s.restart()
	await tree.physics_frame
	var m: Node3D = c.map1
	var t: RefCounted = c.route
	var line: Array = t.main_line()
	var main1: Dictionary = line[1]
	# ---- pages lie in their chunks ----
	for n in t.nodes: n.page = false # this test places one where it can look
	main1.page = true
	c._m1_pages()
	var id := String(main1.page_id)
	var pg: Node3D = c.page_pickups.get(id) if id != "" else null
	var ch: Dictionary = m.next_chunk
	var inside: bool = pg != null and absf(pg.global_position.x - ch.centre.x) < World.HALF and absf(pg.global_position.z - ch.centre.z) < World.HALF
	var on_ground: bool = pg != null and absf(pg.global_position.y - 0.6 - m.height_at(Vector2(pg.global_position.x, pg.global_position.z))) < 0.05
	check.call(id != "" and pg.visible and inside and on_ground and not s.grimoire.is_found(id), "a page chunk's page lies on its ground once the chunk loads (%s)" % id)
	var spot: Vector2 = main1.page_at
	t.nodes[int(main1.id)].page_id = ""
	pg.set_meta("dropped", false)
	c._sync_page_pickups()
	c._m1_pages()
	check.call(String(main1.page_id) == id and main1.page_at == spot, "the same tree puts the same page at the same spot")
	# No drops: a kill in a fight leaves nothing.
	var before := 0
	for pid in c.page_pickups: if c.page_pickups[pid].visible: before += 1
	c.rules.phase = "combat"
	var foe: CharacterBody3D = c._m1_place("sprite", c.player.global_position + Vector3(3, 0, 3))
	foe.health.apply(load("res://scripts/combat/damage_packet.gd").new(55001, "test", "player", 1.0e7, "blast"), s.run.time)
	c.session.step(DT)
	var after := 0
	for pid in c.page_pickups: if c.page_pickups[pid].visible: after += 1
	check.call(after == before, "a kill drops no page [plan §4] (%d pages out before, %d after)" % [before, after])
	c._to_reserve(foe)
	c.rules.phase = "camp"
	# Taken: picked up (F), gone for good.
	put(c, pg.global_position - Vector3(0, 0.6, 0))
	c.session.step(DT)
	var took: String = c.try_interact(true)
	c.try_interact(false)
	c._m1_pages()
	check.call(took == "page" and s.grimoire.is_found(id) and bool(main1.page_taken) and not pg.visible, "the page is picked up by touching it (F), then gone for good")
	# Unloaded: a page chunk not loaded shows nothing.
	var side: Dictionary = {}
	for n in t.nodes: if n.kind == "side" and side.is_empty(): side = n
	side.page = true
	c._m1_pages()
	check.call(String(side.page_id) == "", "a page chunk not yet loaded holds no page out in the world")
	# ---- the tree drives the world: Pathway #0 and main chunk 1, its exits, the way back ----
	s.restart()
	await tree.physics_frame
	m = c.map1
	t = c.route
	line = t.main_line()
	var pw0: Dictionary = m.pathways[0]
	for a in [3.0, 15.0, maxf(World.UNLOAD_M, float(pw0.length) * 0.5) + 1.0, float(pw0.length) - 3.0]:
		put(c, World.path_point(pw0.pts, a))
		steps(c, 0.1)
	put(c, m.next_chunk.centre if not m.next_chunk.is_empty() else m.chunk.centre)
	steps(c, 0.2)
	check.call(c.rules.node_id == int(line[1].id) and bool(t.node(int(line[1].id)).explored), "Pathway #0's end is main chunk 1, now explored")
	# Clear it (nothing left to come, no one out) and wait for the ways out.
	var guard := 0
	while c.rules.phase != "combat" and guard < 600:
		c.session.step(DT)
		guard += 1
	for e in c.enemies.values(): c._to_reserve(e)
	c.rules.queue.clear()
	guard = 0
	while (c.rules.phase != "cooldown" or m.chunk.has("exit_job") or m.jobs_pending()) and guard < 900:
		c.session.step(DT)
		guard += 1
	var outs: Array = t.ways_out(int(line[1].id))
	var exits: Array = m.pathways.filter(func(q): return q.get("exit", false))
	var home1: Vector3 = m.chunk.centre
	check.call(c.rules.phase == "cooldown" and exits.size() == outs.size() and bool(t.node(int(line[1].id)).cleared) and exits.any(func(q): return int(q.to) == 0), "main chunk 1 cleared: its %d ways out load, the way back to the camp among them" % outs.size())
	# Take the main exit to main chunk 2, clear it, and walk back to chunk 1 (backtracking).
	var main_pw: Dictionary = {}
	for q in exits: if int(q.to) == int(line[2].id): main_pw = q
	check.call(not main_pw.is_empty(), "one exit is the main line's, to main chunk 2")
	if main_pw.is_empty(): return
	# Halfway, turn round [Sir, 2026-11-29]: the chunk behind reloads at its place, no barrier on the way.
	var mlen: float = float(main_pw.length)
	for a0 in [2.0, 10.0, maxf(World.FAR_M, mlen * 0.5) + 1.0]:
		put(c, World.path_point(main_pw.pts, a0))
		steps(c, 0.1)
	var left_behind: bool = not m._end_loaded(int(line[1].id))
	put(c, World.path_point(main_pw.pts, mlen * 0.5 - 4.0))
	steps(c, 0.2)
	await tree.physics_frame
	var turn_hits: Array = []
	var ta := mlen * 0.5 - 4.0
	while ta > 1.0:
		var r0: Vector3 = World.path_point(main_pw.pts, ta)
		var r1: Vector3 = World.path_point(main_pw.pts, maxf(ta - 2.0, 1.0))
		var hit: Dictionary = c.world_ray(Vector3(r0.x, m.height_at(Vector2(r0.x, r0.z)) + 1.2, r0.z), Vector3(r1.x, m.height_at(Vector2(r1.x, r1.z)) + 1.2, r1.z))
		if not hit.is_empty(): turn_hits.append(String(hit.collider.name))
		ta -= 2.0
	var back1: Dictionary = m.next_chunk
	var same_place: bool = int(back1.get("node", -1)) == int(line[1].id) and (back1.centre as Vector3).distance_to(home1) < 0.01
	var ahead_gone: bool = (mlen - (mlen * 0.5 - 4.0) < World.FAR_M) or not m._end_loaded(int(line[2].id))
	check.call(left_behind and same_place and turn_hits.is_empty() and ahead_gone, "halfway along, turned round: main chunk 1 reloads at its own place, no barrier on the way back (%s), the chunk ahead unloads once out of sight" % str(turn_hits))
	for a in [2.0, 10.0, float(main_pw.length) * 0.5 + 2.0, float(main_pw.length) - 3.0]:
		put(c, World.path_point(main_pw.pts, a))
		steps(c, 0.1)
		guard = 0
		while m.jobs_pending() and guard < 120:
			c.session.step(DT)
			guard += 1
	put(c, m.next_chunk.centre if not m.next_chunk.is_empty() else m.chunk.centre)
	steps(c, 0.2)
	check.call(c.rules.node_id == int(line[2].id), "the main exit leads to main chunk 2")
	guard = 0
	while c.rules.phase != "combat" and guard < 600:
		c.session.step(DT)
		guard += 1
	for e in c.enemies.values(): c._to_reserve(e)
	c.rules.queue.clear()
	guard = 0
	while (c.rules.phase != "cooldown" or m.chunk.has("exit_job") or m.jobs_pending()) and guard < 900:
		c.session.step(DT)
		guard += 1
	var back: Dictionary = {}
	for q in m.pathways: if q.get("exit", false) and int(q.to) == int(line[1].id): back = q
	check.call(not back.is_empty() and (back.dir as Vector2i) == (t.node(int(line[2].id)).back.edge as Vector2i), "after a clear the way back loads too, out of the edge it came in by [review #1]")
	if back.is_empty(): return
	var back_hits: Array = []
	var bl: float = float(back.length)
	var ba := 1.0
	while ba < bl - 1.0: # the way back from chunk 2, at waist height: nothing in the way
		var q0: Vector3 = World.path_point(back.pts, ba)
		var q1: Vector3 = World.path_point(back.pts, minf(ba + 2.0, bl - 1.0))
		var hit: Dictionary = c.world_ray(Vector3(q0.x, m.height_at(Vector2(q0.x, q0.z)) + 1.2, q0.z), Vector3(q1.x, m.height_at(Vector2(q1.x, q1.z)) + 1.2, q1.z))
		if not hit.is_empty(): back_hits.append(String(hit.collider.name))
		ba += 2.0
	check.call(back_hits.is_empty() and (back.pts.back() as Vector3).distance_to(m.edge_pts(int(line[1].id), int(line[2].id))[0]) < 0.01, "the way back from chunk 2 is the pathway it came by, reversed, with no barrier on it (%s)" % str(back_hits))
	var lay1: Dictionary = World.chunk_layout(m.node_layout_seed(int(line[1].id)))
	for a in [2.0, 10.0, float(back.length) * 0.5 + 2.0, float(back.length) - 3.0]:
		put(c, World.path_point(back.pts, a))
		steps(c, 0.1)
		guard = 0
		while m.jobs_pending() and guard < 120:
			c.session.step(DT)
			guard += 1
	put(c, m.next_chunk.centre if not m.next_chunk.is_empty() else m.chunk.centre)
	steps(c, 0.2)
	var same_field: bool = str((m.chunk.get("layout", {}) as Dictionary).get("rocks", [])) == str(lay1.rocks)
	check.call(c.rules.node_id == int(line[1].id) and same_field and (m.chunk.centre as Vector3).distance_to(home1) < 0.01, "back into main chunk 1: the same field at the same place, cleared ground crossed again")
	guard = 0
	while c.rules.phase != "cooldown" and guard < 600:
		c.session.step(DT)
		guard += 1
	check.call(c.rules.phase == "cooldown" and c.alive_count() == 0, "on its cooldown it opens without a fight (%s)" % c.rules.phase)
	guard = 0
	while (m.chunk.has("exit_job") or m.jobs_pending()) and guard < 600:
		c.session.step(DT)
		guard += 1
	# ... and on, back down to the camp [Sir, 2026-11-29]: the way back is Pathway #0, reversed.
	var home: Dictionary = {}
	for q in m.pathways: if q.get("exit", false) and int(q.to) == 0: home = q
	check.call(not home.is_empty(), "main chunk 1 opens its way back to the camp")
	if home.is_empty(): return
	var pts0: Array = m.edge_pts(0, int(line[1].id))
	var same_line: bool = (home.pts[0] as Vector3).distance_to(pts0.back()) < 0.01 and (home.pts.back() as Vector3).distance_to(pts0[0]) < 0.01
	var len0: float = World.path_length(pts0)
	var hits: Array = []
	var ray_along := func(from_a: float, to_a: float) -> void: # Pathway #0's centreline, walked toward the camp, at waist height
		var a2 := from_a
		while a2 > to_a:
			var p0: Vector3 = World.path_point(pts0, a2) + Vector3(0, 1.2, 0)
			var p1: Vector3 = World.path_point(pts0, maxf(a2 - 2.0, to_a)) + Vector3(0, 1.2, 0)
			p0.y = m.height_at(Vector2(p0.x, p0.z)) + 1.2
			p1.y = m.height_at(Vector2(p1.x, p1.z)) + 1.2
			var hit: Dictionary = c.world_ray(p0, p1)
			if not hit.is_empty(): hits.append(String(hit.collider.name))
			a2 -= 2.0
	var mouth_in: Vector3 = home1 + ((pts0.back() as Vector3) - home1) * 0.8 # from inside the field to its south mouth
	var hit_mouth: Dictionary = c.world_ray(Vector3(mouth_in.x, m.height_at(Vector2(mouth_in.x, mouth_in.z)) + 1.2, mouth_in.z), World.path_point(pts0, len0 - 2.0) + Vector3(0, 1.2, 0))
	if not hit_mouth.is_empty(): hits.append(String(hit_mouth.collider.name))
	var mid0: float = maxf(World.UNLOAD_M, len0 * 0.5)
	put(c, World.path_point(home.pts, 2.0))
	steps(c, 0.2)
	await tree.physics_frame
	ray_along.call(len0 - 1.0, len0 - mid0 + 1.0)
	put(c, World.path_point(home.pts, mid0 + 1.0))
	steps(c, 0.2)
	await tree.physics_frame
	ray_along.call(len0 - mid0 - 1.0, 1.0)
	var blocked: bool = not hits.is_empty()
	var at_camp_side: bool = m.camp_loaded and m.find_child("Town", false, false) != null and m.pathways.has(home) and not m._end_loaded(int(line[1].id))
	check.call(same_line and not blocked and at_camp_side, "walking back from main chunk 1: Pathway #0 reversed, no barrier on the way (%s), the camp and the town load ahead, main chunk 1 unloads behind (camp %s)" % [str(hits), m.camp_loaded])
	put(c, World.SPAWN.at)
	steps(c, 0.2)
	check.call(m.region_of(c.player.global_position).kind == "camp" and c.training.forest_open, "back at the camp, its Training Field portal open again")
	await _boss(check, c)
	c.fixed_map_seed = -1

## Chunk 5's portal, the Boss node's endless field, the way back when Mortis falls [Sir, 2026-11-29].
static func _boss(check: Callable, c: Node3D) -> void:
	var tree: SceneTree = c.get_tree()
	var m: Node3D = c.map1
	var t: RefCounted = c.route
	var c5: int = int(t.main_line()[5].id)
	var ways5: Array = t.ways_out(c5)
	check.call(ways5.all(func(w): return int(w[2]) != t.boss_id) and t.ways_out(t.boss_id).is_empty(), "no pathway leads to or from the Boss node: chunk 5 has a portal instead")
	put(c, m.leave_boss_arena()) # chunk 5 at its place, cleared and open (the state a clear leaves it in)
	c.rules.enter_chunk(c5)
	c.rules._go("cooldown")
	t.clear_chunk(c5)
	steps(c, 0.1)
	var portal: Node3D = m.chunk.get("boss_portal")
	var at: Vector3 = m.boss_portal_at(m.chunk)
	var d5: Vector2i = m.boss_edge(c5)
	check.call(is_instance_valid(portal) and portal.global_position.distance_to(at) < 0.01 and d5 != Vector2i.ZERO and m.pathways.size() == ways5.size(), "chunk 5 open: its portal stands %.0f m from its middle toward the Boss node, beside its %d pathways" % [World.BOSS_PORTAL_OFF, ways5.size()])
	put(c, portal.global_position)
	steps(c, 0.1)
	await tree.physics_frame
	var arena: Dictionary = m.chunk
	var all_tiles: bool = arena.get("tiles", {}).size() == 9 and (arena.tiles as Dictionary).values().all(func(tl): return tl.visible)
	check.call(c.rules.phase == "boss" and int(arena.get("node", -1)) == t.boss_id and bool(arena.get("wrap", false)) and all_tiles and m.pathways.is_empty() and not is_instance_valid(arena.get("border")) and not m.camp_loaded, "through it: the Boss node, one field looping in every direction (3 x 3 tiles), no pathways, no bamboo border")
	var start: Vector3 = c.player.global_position
	var looped := true
	for k in 6: # walk 6 fields east: the ground is always there
		var q: Vector3 = start + Vector3(10.0 * (k + 1), 0, 0)
		put(c, q)
		steps(c, 0.05)
		if absf(m.height_at(Vector2(q.x, q.z)) - World.field_world(arena, q)) > 0.05 or m.region_of(q).kind != "chunk": looped = false
	var hit: Dictionary = c.world_ray(start + Vector3(0, 1.2, 0), start + Vector3(80, 1.2, 0))
	check.call(looped and (hit.is_empty() or not String(hit.collider.name).begins_with("field_edge")), "it never ends: 60 m east the field goes on, no wall")
	c.boss_defeated() # Mortis falls (its hook)
	var back: Node3D = m.chunk.get("return_portal")
	put(c, c.player.global_position + Vector3(95, 0, 40)) # far off: the way back loops with the field
	steps(c, 0.2)
	var near: bool = is_instance_valid(back) and Vector2(back.global_position.x - c.player.global_position.x, back.global_position.z - c.player.global_position.z).length() <= World.HALF * 1.5
	check.call(is_instance_valid(back) and near and c.rules.phase == "boss", "Mortis defeated: a portal back opens, and it loops with the field (never left behind); still the endless field")
	put(c, back.global_position)
	steps(c, 0.1)
	await tree.physics_frame
	var home: Dictionary = m.chunk
	var beside: bool = is_instance_valid(home.get("boss_portal")) and Vector2(c.player.global_position.x - home.boss_portal.global_position.x, c.player.global_position.z - home.boss_portal.global_position.z).length() < 6.0
	check.call(int(home.get("node", -1)) == c5 and beside and not bool(home.get("wrap", false)) and m.pathways.size() == ways5.size() and c.rules.phase == "cooldown", "through it: back in chunk 5 at its place, beside the Boss node's portal, its ways out open")
