extends RefCounted
## Regression [Sir, 2026-11-30; the Playthrough's side-chunk-8 stop]: on map seed 20261112, main chunk 1, the player
## at (64.80675, 0.449092, -1991.513) walking (-7.9, 0, 6.1) m/s was pinned: every move_and_slide hit the floor with
## zero travel. The chunk was built at z -2000, where a position resolves to ~0.12 mm, only ~8 steps of the 1 mm
## collision margin. Built near the origin (map1_world COMBAT_AT), the same terrain, at the same spot relative to the
## chunk and at 401 exact heights round it, never pins.

const LOCAL := Vector3(-10.19325, 0.449092, 8.487) # the stuck spot, relative to its chunk's centre
const VEL := Vector3(-7.90425, 0.0, 6.125588)

static func run(check: Callable, c: Node3D) -> void:
	var tree: SceneTree = c.get_tree()
	c.park_enemies()
	c.fixed_map_seed = 20261112
	c.session.restart()
	await tree.physics_frame
	var line: Array = c.route.main_line()
	c._m1_arrive(int(line[1].id))
	for i in 6: await tree.physics_frame
	var pl: CharacterBody3D = c.player
	var centre: Vector3 = c.map1.chunk.get("centre")
	check.call(centre == c.map1.COMBAT_AT and centre.length() < 500.0, "combat chunks are built near the origin (%s): positions keep sub-0.05 mm precision" % centre)
	var at: Vector3 = centre + LOCAL
	pl.global_position = at
	var q := pl.global_position
	for k in 20:
		pl.velocity = VEL
		pl.move_and_slide()
	var moved := Vector2(pl.global_position.x - q.x, pl.global_position.z - q.z).length()
	var pinned := 0
	var fy: float = c.map1.height_at(Vector2(at.x, at.z))
	for i in 401: # heights in 0.02 mm steps over +-4 mm round the trap's
		pl.global_position = Vector3(at.x, fy + 0.0137 - 0.004 + i * 0.00002, at.z)
		var p0 := pl.global_position
		for k in 3:
			pl.velocity = VEL
			pl.move_and_slide()
		if Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length() < 0.05: pinned += 1
	check.call(moved > 2.0 and pinned == 0, "the side-chunk-8 trap: from the exact stuck spot the player walks on (%.2f m in 20 ticks); none of 401 nearby heights pins (%d)" % [moved, pinned])
	# The walkers' grid knows the open portals' solid boxes [2026-11-30: the bot pressed into a return portal on its way
	# to a page behind it]: a path through a portal's spot goes round its box.
	const NodePortal = preload("res://scripts/world/node_portal.gd")
	var node4 := int(line[4].id) if line.size() > 4 else int(line[1].id)
	c.route.clear_chunk(node4)
	c._m1_arrive(node4)
	await tree.physics_frame
	for i in 6: c.session.step(1.0 / 60.0)
	c.rules.phase = "cooldown"
	c.rules.phase_t = 30.0
	for i in 12: c.session.step(1.0 / 60.0)
	await tree.physics_frame
	var through := 0
	var crossed := []
	var standing: Array = (c.map1.chunk.get("portals", []) as Array).map(func(q): return q.node)
	for n in standing:
		var box: AABB = NodePortal.solid_aabb(n)
		var fwd: Vector3 = -(n as Node3D).global_basis.z
		var a: Vector3 = (n as Node3D).global_position - fwd * 6.0
		var b: Vector3 = (n as Node3D).global_position + fwd * 6.0
		var r: Dictionary = c.nav.find_path(a, b)
		if not r.ok: continue
		through += 1
		for w in r.path:
			var wp: Vector3 = w
			if wp.x > box.position.x and wp.x < box.end.x and wp.z > box.position.z and wp.z < box.end.z: crossed.append(wp)
	check.call(standing.size() >= 1 and through >= 1 and crossed.is_empty(), "the walkers' grid routes round the open portals' solid boxes (%d portals, %d paths through their spots, %d waypoints inside a box)" % [standing.size(), through, crossed.size()])
	c.fixed_map_seed = -1
	c.session.restart()
	await tree.physics_frame
