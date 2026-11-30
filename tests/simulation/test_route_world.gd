extends RefCounted
## Map 1's route in the built world [docs/plan-map1-hills.md §5-6; plan-map1-branching-route §4]: pages
## lie in their chunks (no drops); chunk 5's portal to the Boss node; the Boss node is one looping field;
## Mortis falls, a way back to chunk 5 opens [Sir, 2026-11-29].

const PortalWait = preload("res://tests/simulation/portal_wait.gd") # portals build before [F] works [Sir, 2026-12-01]
const World = preload("res://scripts/world/map1_world.gd")
const DT := 1.0 / 60.0

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(seconds / DT): c.session.step(DT)

static func put(c: Node3D, at: Vector3) -> void:
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	c.player.global_position = at + Vector3(0, 0.05, 0)
	c.player.velocity = Vector3.ZERO
	c.fall_speed = 0.0

## Through a node portal as a player does [Sir, 2026-11-30]: near it, [F], the sequence plays out.
static func enter(c: Node3D, portal: Node3D) -> void:
	var q: Vector3 = portal.global_position
	put(c, q + portal.global_transform.basis.z.normalized() * 2.2) # in front, clear of its solid box
	await PortalWait.ready(c.get_tree(), portal) # built (and a seal deployed) before [F]
	var ct: Dictionary = c.chant_target() # a Breakthrough Chant's seal: broken here (test_breakthrough tests the chant)
	if not ct.is_empty(): c.chant_unlock(String(ct.key))
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	var guard := 0
	while c.portal_entry.active() and guard < 240:
		c.session.step(1.0 / 60.0)
		guard += 1

static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func clear_fight(c: Node3D) -> void:
	var guard := 0
	while c.rules.phase != "cooldown" and guard < 900:
		for e in c.enemies.values(): if not e.reserve: c._to_reserve(e)
		c.rules.queue.clear()
		c.session.step(DT)
		guard += 1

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
	check.call(String(main1.page_id) == "", "a page chunk not yet loaded holds no page out in the world")
	c._m1_arrive(int(main1.id))
	clear_fight(c)
	c._m1_pages()
	var id := String(main1.page_id)
	var pg: Node3D = c.page_pickups.get(id) if id != "" else null
	var on_ground: bool = pg != null and absf(pg.global_position.y - 0.6 - m.height_at(Vector2(pg.global_position.x, pg.global_position.z))) < 0.05
	var in_reach: bool = pg != null and absf(pg.global_position.x - c.player.global_position.x) <= World.HALF + 0.5 and absf(pg.global_position.z - c.player.global_position.z) <= World.HALF + 0.5
	check.call(id != "" and pg.visible and on_ground and in_reach and not s.grimoire.is_found(id), "a page chunk's page lies on its ground once it loads, at its nearest image round the player (%s)" % id)
	var spot: Vector2 = main1.page_at
	t.nodes[int(main1.id)].page_id = ""
	pg.set_meta("dropped", false)
	c._sync_page_pickups()
	c._m1_pages()
	check.call(String(main1.page_id) == id and main1.page_at == spot, "the same tree puts the same page at the same spot")
	var before := 0
	for pid in c.page_pickups: if c.page_pickups[pid].visible: before += 1
	c.rules.phase = "combat"
	var foe: CharacterBody3D = c._m1_place("sprite", c.player.global_position + Vector3(3, 0, 3))
	foe.health.apply(load("res://scripts/combat/damage_packet.gd").new(55001, "test", "player", 1.0e7, "blast"), s.run.time)
	c.session.step(DT)
	var after := 0
	for pid in c.page_pickups: if c.page_pickups[pid].visible: after += 1
	check.call(after == before, "a kill drops no page (%d pages out before, %d after)" % [before, after])
	c._to_reserve(foe)
	c.rules._go("cooldown")
	put(c, pg.global_position - Vector3(0, 0.6, 0))
	c.session.step(DT)
	var took: String = c.try_interact(true)
	c.try_interact(false)
	c._m1_pages()
	check.call(took == "page" and s.grimoire.is_found(id) and bool(main1.page_taken) and not pg.visible, "the page is picked up by touching it (F), then gone for good")
	await _boss(check, c)
	c.fixed_map_seed = -1

## Chunk 5's portal, the Boss node's endless field, the way back when Mortis falls [Sir, 2026-11-29].
static func _boss(check: Callable, c: Node3D) -> void:
	var tree: SceneTree = c.get_tree()
	var m: Node3D = c.map1
	var t: RefCounted = c.route
	var c5: int = int(t.main_line()[5].id)
	check.call(t.ways_out(t.boss_id).is_empty() and t.ways_out(c5).any(func(w): return int(w[2]) == t.boss_id), "the Boss node is reached from chunk 5 only, and has no ways out of its own")
	t.clear_chunk(c5)
	c._m1_arrive(c5) # on its cooldown: its portals at once
	steps(c, 0.1)
	var bp: Array = (m.chunk.portals as Array).filter(func(pt): return int(pt.to) == t.boss_id)
	check.call(bp.size() == 1 and String(bp[0].kind) == "boss" and bool(bp[0].main) and m.main_portal() == bp[0].node, "chunk 5 open: one portal leads to the Boss node (violet); it continues the main line, so the compass marks it")
	if bp.is_empty(): return
	var mk: Dictionary = c.route_hud.marker_target()
	check.call(String(mk.get("kind", "")) == "boss" and mk.get("node") == bp[0].node, "the Boss node's portal is out: the compass shows its (violet) marker, at that portal")
	await enter(c, bp[0].node as Node3D)
	c.session.step(DT)
	await tree.physics_frame
	var arena: Dictionary = m.chunk
	var all_tiles: bool = (arena.get("tiles", {}) as Dictionary).size() == 9
	check.call(c.rules.phase == "boss" and int(arena.get("node", -1)) == t.boss_id and bool(arena.get("arena", false)) and bool(arena.get("wrap", false)) and all_tiles and (arena.portals as Array).is_empty() and not m.camp_loaded, "through it: the Boss node, one field looping in every direction, no portals out (Mortis alive)")
	var start: Vector3 = c.player.global_position
	var looped := true
	for k in 8: # walk 1.5 fields east: the ground is always there
		var q: Vector3 = start + Vector3(20.0 * (k + 1), 0, 0)
		put(c, q)
		steps(c, 0.05)
		if absf(m.height_at(Vector2(q.x, q.z)) - World.field_world(arena, q)) > 0.05 or m.region_of(q).kind != "chunk": looped = false
	check.call(looped and c.rules.phase == "boss", "it never ends: 160 m east the field goes on")
	check.call(c.route_hud.marker_target().is_empty(), "inside the Boss node the boss marker is gone")
	c.boss_defeated() # Mortis falls (the boss's hook)
	var back: Node3D = m.chunk.get("return_portal")
	put(c, c.player.global_position + Vector3(160, 0, 70)) # far off: the way back loops with the field
	steps(c, 0.2)
	var near: bool = is_instance_valid(back) and absf(back.global_position.x - c.player.global_position.x) <= World.HALF + 0.5 and absf(back.global_position.z - c.player.global_position.z) <= World.HALF + 0.5
	check.call(is_instance_valid(back) and near and c.rules.phase == "boss" and bool(m.chunk.get("wrap", false)), "Mortis defeated: a way back opens and loops with the field; still the endless field")
	await enter(c, back)
	c.session.step(DT)
	steps(c, 0.1)
	await tree.physics_frame
	var home: Dictionary = m.chunk
	var boss_again: Array = (home.get("portals", []) as Array).filter(func(pt): return int(pt.to) == t.boss_id)
	check.call(int(home.get("node", -1)) == c5 and c.rules.phase == "cooldown" and boss_again.size() == 1 and c.alive_count() == 0, "through it: back to chunk 5, its portals out (the Boss node's among them), no fight")
