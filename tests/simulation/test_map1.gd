extends RefCounted
# Map 1, "Stillmoon Heights" [Sir, 2026-11-29; docs/plan-map1-hills.md]: the rules (arrival, the 3 m
# dips and 60 m visibility, groups, the 90 s cooldown), the looping 100 m chunk (seamless hills under
# 25 degrees, its scatter), then the world as the game builds it: the lit field (the run start, the sign,
# its walls and fog wall), the stairs (the fog chasing the climber, the field unloading, the way down
# closing, In-Combat at the top), node portals (after a clear, round the player, looping with the field,
# the way back marked, arrival rules), and death back to the field.

const PortalWait = preload("res://tests/simulation/portal_wait.gd") # portals build before [F] works [Sir, 2026-12-01]
const DT := 1.0 / 60.0
const Rules = preload("res://scripts/core/map1_rules.gd")
const RouteTree = preload("res://scripts/core/route_tree.gd")
const World = preload("res://scripts/world/map1_world.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")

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

static func live(c: Node3D) -> Array:
	return c.enemies.values().filter(func(e): return not e.reserve and e.visible and not e.health.dead)

## Clears the loaded chunk's fight (nothing left to come, no one out) and waits for its portals.
static func clear_fight(c: Node3D) -> void:
	var guard := 0
	while c.rules.phase != "cooldown" and guard < 900:
		for e in live(c): c._to_reserve(e)
		c.rules.queue.clear()
		c.session.step(DT)
		guard += 1

static func run(check: Callable, c: Node3D) -> void:
	_rules(check)
	_layout(check)
	await _world(check, c)

# ---- the rules, pure ----------------------------------------------------------------------------
static func _rules(check: Callable) -> void:
	var r := Rules.new()
	r.reset(7)
	check.call(not r.has_method("hud_line") and not "DROP" in r.get_script().get_script_constant_map(), "no page drops, no objectives line [plan-map1-branching-route §4]")
	check.call(is_equal_approx(Rules.VIS.blackout, 3.0) and is_equal_approx(Rules.VIS.combat, 60.0) and is_equal_approx(Rules.VIS.peace, 60.0), "visibility: 60 m in and out of combat, dips to 3 m [plan-map1-hills §4]")
	r.reset(11)
	check.call(r.phase == "camp", "a run starts at the field")
	r.enter_pathway()
	var on_stairs := []
	for i in int(120.0 / DT): on_stairs.append_array(r.step(DT, false, 0))
	check.call(r.phase == "pathway" and on_stairs.is_empty(), "no fight ever starts on the stairs (120 s)")
	var line: Array = r.tree.main_line()
	r.arrive(int(line[1].id))
	var dark: float = r.timed_visibility()
	var ev: Array = r.step(DT, true, 9)
	var starts: Array = ev.filter(func(e): return e.event == "combat_start")
	check.call(absf(dark - 3.0) < 0.01 and starts.size() == 1 and r.phase == "combat", "arriving at a chunk off its cooldown: In-Combat at once, out of the 3 m fog")
	for i in int((float(Rules.T.hold_s) * 0.5 + float(Rules.T.fade_up_s) + 0.05) / DT): r.step(DT, true, 9)
	check.call(absf(r.timed_visibility() - 60.0) < 0.01, "then the fight's 60 m")
	# Groups: never more than `group` out; each kill releases the next; the end when the last falls.
	r.reset(21)
	line = r.tree.main_line()
	var deep: Dictionary = line[5]
	r.arrive(int(deep.id))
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
		if r.phase == "combat" and alive > 0 and i % 30 == 0:
			alive -= 1
			kills += 1
			r.on_kill("sprite")
		if ended: break
	check.call(ended and peak <= r.group and peak >= 2 and spawned == kills, "a fight comes in groups of %d (peak %d); each kill releases the next; it ends when the last of %d falls" % [r.group, peak, spawned])
	var opened := []
	for i in int((Rules.swap_s() + 0.05) / DT): opened.append_array(r.step(DT, true, 0))
	check.call(r.phase == "cooldown" and opened.size() == 1 and opened[0].event == "exits_open" and (opened[0].ways as Array).size() == r.tree.ways_out(int(deep.id)).size(), "the clear: its blackout, then the ways out (the portals)")
	for i in int((float(Rules.T.hold_s) * 0.5 + float(Rules.T.fade_up_s)) / DT): r.step(DT, true, 0)
	check.call(absf(r.timed_visibility() - 60.0) < 0.05, "then 60 m again")
	var idle := []
	for i in int(80.0 / DT): idle.append_array(r.step(DT, false, 0))
	var waits: bool = idle.is_empty() and r.phase == "cooldown" and r.cooldown_left > 0.0
	for i in int(12.0 / DT): idle.append_array(r.step(DT, true, 0))
	check.call(waits and idle.any(func(e): return e.event == "combat_starting"), "the cooldown is 90 s; past it, in the chunk, the fight comes again")
	# Arriving at a chunk on its cooldown: its portals, no fight.
	r.reset(33)
	line = r.tree.main_line()
	r.tree.clear_chunk(int(line[2].id))
	r.arrive(int(line[2].id))
	var op: Array = r.step(DT, true, 0)
	check.call(r.phase == "cooldown" and op.size() == 1 and op[0].event == "exits_open", "arriving at a chunk on its cooldown: its portals appear, no fight")
	r.arrive(r.tree.boss_id)
	check.call(r.phase == "boss", "the Boss node: the boss phase (no waves)")
	r.at_field()
	check.call(r.phase == "camp" and r.node_id == 0, "the way back from chunk 1: the field again")

# ---- the looping chunk ----------------------------------------------------------------------------
static func _layout(check: Callable) -> void:
	var l1: Dictionary = World.chunk_layout(77)
	var l2: Dictionary = World.chunk_layout(77)
	var clear := true
	for k in ["rocks", "trees", "graves"]:
		for o in l1[k]: if Vector2(float(o[0]), float(o[1])).length() < World.CENTRE_CLEAR: clear = false
	check.call(str(l1) == str(l2) and l1.rocks.size() >= World.ROCKS.x and l1.trees.size() >= World.TREES.x and l1.graves.size() >= World.GRAVES.x * 2 and clear, "a chunk's scatter is seeded: %d rocks, %d dead trees, %d graves, clear of the middle" % [l1.rocks.size(), l1.trees.size(), l1.graves.size()])
	var steepest := 0.0
	var seam := 0.0
	for sd in 20:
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
		for k in 40:
			var t := -World.HALF + k * 2.5
			seam = maxf(seam, absf(World.field_h(lay, t, -World.HALF) - World.field_h(lay, t, World.HALF - 0.0001)))
			seam = maxf(seam, absf(World.field_h(lay, -World.HALF, t) - World.field_h(lay, World.HALF - 0.0001, t)))
	check.call(steepest < 25.0 and steepest > 6.0, "rolling hills: the steepest face %.1f degrees (under 25)" % steepest)
	check.call(seam < 0.002, "the chunk is the same at opposite edges (largest gap %.4f m): the loop has no seam" % seam)

# ---- the world -----------------------------------------------------------------------------------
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
	var t: RefCounted = c.route
	var line: Array = t.main_line()
	var main1: int = int(line[1].id)
	# ---- the field [plan §2] ----
	var sign_node: Node = m.find_child("Sign", true, false)
	var sign_ok: bool = sign_node != null and String((sign_node.get_node("Title") as Label3D).text) == World.SIGN_TITLE and String((sign_node.get_node("Warning") as Label3D).text).contains("Many climb; few find the way back")
	check.call(m.camp_loaded and flat(p.global_position).distance_to(flat(World.SPAWN.at)) < 0.5 and c.rules.phase == "camp" and m.stairs != null, "a run starts in the field at the foot of the stairs")
	check.call(sign_ok, "the weathered sign: \"%s\" and its warning" % World.SIGN_TITLE)
	check.call(c.alive_count() == 0 and c.switch_block_reason() == "", "the field is safe and calm: nothing spawns; a character switch is allowed there")
	check.call(c.training.forest_portal.visible and c.training.forest_open, "the Training Field portal stands in the field")
	check.call(is_equal_approx(m.visibility_at(World.FIELD_C, c.rules), World.FIELD_VIS), "the field: a fog wall at %.0f m" % World.FIELD_VIS)
	var out_e: Dictionary = c.world_ray(World.FIELD_C + Vector3(0, 1.2, 0), World.FIELD_C + Vector3(World.FIELD_R + 6.0, 1.2, 0))
	var out_s: Dictionary = c.world_ray(World.FIELD_C + Vector3(0, 1.2, 0), World.FIELD_C + Vector3(0, 1.2, World.FIELD_R + 6.0))
	check.call(not out_e.is_empty() and String(out_e.collider.name).begins_with("field_edge") and not out_s.is_empty(), "invisible walls inside the fog: the stairs are the only way on")
	# ---- the stairs [plan §3] ----
	var foot := World.STAIRS_FOOT
	put(c, foot + Vector3(0, 0, -5.0))
	steps(c, 0.2)
	var v5: float = m.visibility_at(p.global_position, c.rules)
	check.call(c.rules.phase == "pathway" and m.camp_loaded and v5 < World.FIELD_VIS and v5 > World.STAIRS_VIS, "onto the stairs: the fog closes in from behind (%.0f m), the field still there" % v5)
	# The hillside [Sir, 2026-11-30]: the stairs climb a hill; its shoulders are walkable, nothing in the way beside the steps.
	var hill: Node = m.stairs.find_child("Hill", false, false)
	var bank_ok := true
	for along in [10.0, 30.0, 50.0]:
		if World.hill_y(foot.x + 8.0, along) < World.stairs_y(along) + 1.5 or World.hill_y(foot.x - 8.0, along) < World.stairs_y(along) + 1.5: bank_ok = false
	check.call(hill != null and m.stairs.find_child("HillTrees", false, false) != null and bank_ok, "the stairs climb a hill: its shoulders rise either side of the steps, dead trees on them")
	var beside_hits: Array = []
	for side in [-1.0, 1.0]:
		var dx: float = side * 7.0
		for along in [0.0, 6.0, 12.0]: # up the shoulder from the foot of the stairs
			var a0 := foot + Vector3(dx, World.hill_y(foot.x + dx, along) + 1.7, -along)
			var a1 := foot + Vector3(dx, World.hill_y(foot.x + dx, along + 6.0) + 1.7, -(along + 6.0))
			var h1: Dictionary = c.world_ray(a0, a1)
			if not h1.is_empty(): beside_hits.append(String(h1.collider.name))
		var l0 := foot + Vector3(0, World.stairs_y(10.0) + 1.7, -10.0) # sideways off the steps onto the shoulder
		var l1 := foot + Vector3(side * 10.0, World.hill_y(foot.x + side * 10.0, 10.0) + 1.7, -10.0)
		var h2: Dictionary = c.world_ray(l0, l1)
		if not h2.is_empty(): beside_hits.append(String(h2.collider.name))
	check.call(beside_hits.is_empty(), "no barrier beside the stairs: the hillside is walkable either side of them (%s)" % str(beside_hits))
	var edge: Dictionary = c.world_ray(foot + Vector3(0, World.stairs_y(30.0) + 1.7, -30.0), foot + Vector3(World.HILL_HALF + 3.0, World.stairs_y(30.0) + 4.5, -30.0))
	check.call(not edge.is_empty() and String(edge.collider.name).begins_with("hill_edge"), "the hillside's edges are walled where its cliffs drop away, inside the fog")
	put(c, foot + Vector3(0, 0, -(World.STAIRS_UNLOAD_M + 1.0)))
	steps(c, 0.2)
	await tree.physics_frame
	var wall_back: Dictionary = c.world_ray(foot + Vector3(0, World.stairs_y(World.STAIRS_CLOSE_M + 2.0) + 1.2, -(World.STAIRS_CLOSE_M + 2.0)), foot + Vector3(0, World.stairs_y(World.STAIRS_CLOSE_M - 2.0) + 1.2, -(World.STAIRS_CLOSE_M - 2.0)))
	check.call(not m.camp_loaded and m.find_child("Field", true, false) == null and is_equal_approx(m.visibility_at(p.global_position, c.rules), World.STAIRS_VIS) and not c.training.forest_portal.visible, "%.0f m up the field has unloaded behind, the fog at %.0f m" % [World.STAIRS_UNLOAD_M, World.STAIRS_VIS])
	check.call(not wall_back.is_empty() and String(wall_back.collider.name) == "fog_wall" and m.stairs.find_child("FogWall", false, false) != null, "the way down closes in a fog wall (only fog past it)")
	put(c, foot + Vector3(0, 0, -(World.STAIRS_TOP_M - 1.0)))
	steps(c, 0.05)
	var dusk: float = m.visibility_at(p.global_position, c.rules)
	var still_climbing: bool = m.chunk.is_empty()
	check.call(still_climbing and dusk < 7.0 and World.STAIRS_TOP_M <= World.STAIRS_LEN - 4.0, "near the top the fog closes in (%.1f m); the fight waits for the last steps, not a walk past them" % dusk)
	put(c, foot + Vector3(0, 0, -(World.STAIRS_TOP_M + 0.6)))
	steps(c, 0.05)
	var sp: Node3D = m.stairs_portal
	put(c, sp.global_position + sp.global_transform.basis.z.normalized() * 2.2)
	await PortalWait.ready(tree, sp)
	c.session.step(DT)
	c.publish(0.0)
	check.call(m.chunk.is_empty() and is_instance_valid(sp) and c.target_in_view().kind == "portal" and c.hud.prompt.text == "F  Enter", "at the top: an open portal on the landing; walking there doesn't start a fight, [F] is offered (%s)" % c.hud.prompt.text)
	await enter(c, sp) # [F]: through it [plan-tutorial §7]
	await tree.physics_frame
	var ch: Dictionary = m.chunk
	var arrive_vis: float = m.visibility_at(p.global_position, c.rules)
	check.call(not ch.is_empty() and int(ch.node) == main1 and bool(ch.wrap) and (ch.tiles as Dictionary).size() == 9 and m.stairs == null and c.rules.phase in ["starting", "combat"], "through the stairs' portal: In-Combat in main chunk 1 (%s, fog %.0f m); the stairs unload; the chunk loops (3 x 3 tiles)" % [c.rules.phase, arrive_vis])
	steps(c, float(Rules.T.hold_s) + float(Rules.T.fade_up_s) + 0.3)
	check.call(c.rules.phase == "combat" and absf(m.visibility_at(p.global_position, c.rules) - 60.0) < 0.01, "then a fight at 60 m")
	# Spawns at the fog's edge, a group at a time.
	var most := 0
	var ring_ok := true
	var pc: Vector3 = p.global_position
	for i in int(20.0 / DT):
		put(c, pc)
		p.health.reset()
		c.session.step(DT)
		var lv := live(c)
		most = maxi(most, lv.size())
		for e in lv:
			if e.has_meta("m1_seen"): continue
			e.set_meta("m1_seen", true)
			var d: float = flat(e.global_position).distance_to(flat(pc))
			if d < 50.0 or d > 72.0: ring_ok = false
	check.call(most > 0 and most <= c.rules.group and ring_ok, "hostiles come out at the fog's edge, a group of %d at most (%d alive)" % [c.rules.group, most])
	# The wrap: walking off an edge, the tiles follow (the chunk never ends).
	var t0: Vector2i = ch.tile
	put(c, pc + Vector3(World.HALF + 4.0, 0, 0))
	c.session.step(DT)
	check.call(ch.tile == t0 + Vector2i(1, 0) and m.region_of(p.global_position).kind == "chunk", "off the east edge the chunk goes on: its tiles move round the player")
	# ---- the clear and the portals [plan §5] ----
	var before := p.global_position
	clear_fight(c)
	var portals: Array = ch.portals
	var ways: Array = t.ways_out(main1)
	var dist_ok := true
	var apart := true
	for i in portals.size():
		var d: float = flat(portals[i].node.global_position).distance_to(flat(p.global_position))
		if d < World.PORTAL_DIST.x - 0.5 or d > World.PORTAL_DIST.y + 0.5: dist_ok = false
		for j in range(i + 1, portals.size()):
			var a1 := flat(portals[i].node.global_position - p.global_position).angle()
			var a2 := flat(portals[j].node.global_position - p.global_position).angle()
			if absf(wrapf(a1 - a2, -PI, PI)) < deg_to_rad(40.0): apart = false
	var backs: Array = portals.filter(func(pt): return pt.kind == "back")
	var mains: Array = portals.filter(func(pt): return bool(pt.main))
	check.call(c.rules.phase == "cooldown" and flat(p.global_position).distance_to(flat(before)) < 0.6, "the clear: the player is not moved [plan §4]")
	check.call(portals.size() == ways.size() and portals.size() >= 2 and portals.size() <= 3 and dist_ok and apart, "then %d portals, 15-40 m away in different directions" % portals.size())
	check.call(backs.size() == 1 and int(backs[0].to) == 0 and mains.size() == 1 and int(mains[0].to) == int(line[2].id) and m.main_portal() == mains[0].node, "one is the way back (to the field, a pale variant); one continues the main line (the compass marks it)")
	# The portals loop with the field.
	put(c, p.global_position + Vector3(0, 0, -(World.CHUNK + 30.0)))
	c.session.step(DT)
	var near := true
	for pt in portals:
		var g: Vector3 = (pt.node as Node3D).global_position - p.global_position
		if absf(g.x) > World.HALF + 0.5 or absf(g.z) > World.HALF + 0.5: near = false
	check.call(near, "walk 130 m away: the portals stay round the player (the field loops)")
	# Through the main portal: chunk 2, off its cooldown: In-Combat at once, no portals.
	var main2: int = int(line[2].id)
	# ---- entering a portal [Sir, 2026-11-30]: [F] near it, the walk in, its light, the other side ----
	var mp: Node3D = mains[0].node
	check.call(c.route_hud.marker_target().get("node") == mp and String(c.route_hud.marker_target().kind) == "portal", "the compass marks the main-line portal (gold); no boss marker before the Boss node's portal is out")
	# Solid [Sir, 2026-11-30]: walking straight at it stops at its box; [F] from there is the only way in.
	var front: Vector3 = mp.global_transform.basis.z
	front.y = 0.0
	front = front.normalized()
	put(c, mp.global_position + front * 8.0)
	await PortalWait.ready(tree, mp) # built: solid and usable
	c.player.yaw = mp.rotation.y # facing it
	c.session.step(DT)
	await c.get_tree().physics_frame
	var was_solid: bool = mp.solid()
	var walk_from: Vector3 = p.global_position
	for i in 180: c.simulate({"move": Vector2(0, 1)}, DT) # 3 s straight at it
	var gap: float = (mp.to_local(p.global_position)).z
	check.call(was_solid and flat(p.global_position).distance_to(flat(walk_from)) > 4.0 and gap > mp.SOLID.z + 0.2 and gap < mp.SOLID.z + 0.6 and int(m.chunk.get("node", -1)) == main1 and not c.portal_entry.active(), "walking straight at a portal stops at its edge (%.2f m from its middle), not through it" % gap)
	c.session.step(DT)
	await PortalWait.ready_all(c)
	c.publish(0.0)
	var prompt_txt: String = c.hud.prompt.text
	check.call(c.target_in_view().kind == "portal" and prompt_txt == "F  Enter", "near a portal the HUD offers \"F  Enter\" (%s)" % prompt_txt)
	var start_at: Vector3 = p.global_position
	c.try_interact(false)
	var went: String = c.try_interact(true)
	c.try_interact(false)
	var blocked: String = c.switch_block_reason()
	steps(c, c.portal_entry.LIGHT_FROM + 0.35)
	var walked: float = flat(p.global_position).distance_to(flat(start_at))
	var light_mid: float = c.portal_entry.light()
	steps(c, c.portal_entry.SWAP_AT - c.portal_entry.t - 0.04)
	var light_full: float = c.portal_entry.light()
	var before_swap: bool = int(m.chunk.get("node", -1)) == main1
	var guard := 0
	while c.portal_entry.active() and guard < 240:
		c.session.step(DT)
		guard += 1
	var main2a: int = int(line[2].id)
	check.call(went == "portal" and blocked != "" and walked > 1.0 and light_mid > 0.05 and light_mid < 0.95, "[F]: input locks, the player walks into the portal (%.1f m), its light swells (%.2f)" % [walked, light_mid])
	check.call(light_full > 0.9 and before_swap and int(m.chunk.get("node", -1)) == main2a and c.portal_entry.light() < 0.01 and guard * DT < c.portal_entry.END_S - c.portal_entry.SWAP_AT + 0.10, "the light fills the screen (%.2f), the world moves under it, the light fades on the other side; within the cinematic duration" % light_full)
	steps(c, 0.6)
	var aggro_all := true
	var lv2 := live(c)
	for e in lv2:
		if not bool(e.aggroed) or not is_equal_approx(float(e.aggro_r), c.M1_DETECT_R): aggro_all = false
	var told: bool = c.notices_shown.any(func(n): return String(n).ends_with("has seen you"))
	check.call(c.rules.phase == "combat" and lv2.size() > 0 and aggro_all and told, "off its cooldown: In-Combat at once; hostiles out within 0.6 s, already on the player (detection 100 m), and the player told")
	check.call(c.route_hud.marker_target().is_empty(), "in a fight no portals, no compass gem")
	var ch2: Dictionary = m.chunk
	check.call(int(ch2.get("node", -1)) == main2 and c.rules.phase in ["starting", "combat"] and (ch2.portals as Array).is_empty(), "through the main portal: chunk 2, In-Combat at once (no portals until it is cleared)")
	clear_fight(c)
	var back2: Array = (m.chunk.portals as Array).filter(func(pt): return pt.kind == "back")
	check.call(back2.size() == 1 and int(back2[0].to) == main1, "chunk 2 cleared: its way back leads to chunk 1")
	await enter(c, (back2[0].node as Node3D))
	c.session.step(DT)
	steps(c, 0.2)
	check.call(int(m.chunk.get("node", -1)) == main1 and c.rules.phase == "cooldown" and c.alive_count() == 0 and (m.chunk.portals as Array).size() == ways.size(), "back through it: chunk 1, on its cooldown: its portals at once, no fight")
	var home: Array = (m.chunk.portals as Array).filter(func(pt): return int(pt.to) == 0)
	await enter(c, (home[0].node as Node3D))
	c.session.step(DT)
	await tree.physics_frame
	check.call(m.camp_loaded and m.chunk.is_empty() and c.rules.phase == "camp" and flat(p.global_position).distance_to(flat(World.SPAWN.at)) < 0.5 and c.training.forest_portal.visible, "chunk 1's way back: the field again, at the foot of the stairs")
	# Death: back to the field.
	put(c, World.STAIRS_FOOT + Vector3(0, 0, -(World.STAIRS_TOP_M + 0.6)))
	c.session.step(DT)
	p.health.apply(DamagePacket.new(99001, "x", "infected", 1.0e7, "blast"), s.run.time)
	s.restart()
	await tree.physics_frame
	check.call(m.camp_loaded and m.chunk.is_empty() and flat(p.global_position).distance_to(flat(World.SPAWN.at)) < 0.5 and c.rules.phase == "camp", "death: back in the field at the foot of the stairs")
	c.fixed_map_seed = -1
