extends RefCounted
# MVP close-out VFX (handoff P2/P4): fireball trails, blast bursts and fading
# scorch marks, a larger special blast, Quick Step's flash at both ends,
# Everything is pooled:
# after the pools fill, more shots and blasts add no nodes.

const DT := 1.0 / 60.0

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func nodes_under(n: Node) -> int:
	return n.get_child_count() + n.get_children().reduce(func(a, ch): return a + nodes_under(ch), 0)

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	s.restart()
	await tree.physics_frame
	c.park_enemies()
	var vfx: Node3D = c.vfx
	var ps: RefCounted = c.projectiles
	check.call(vfx != null and ps.vfx == vfx and vfx.pooled_nodes() == vfx.BURST_POOL * 2 + 4 + vfx.DECAL_POOL + vfx.FLASH_POOL + vfx.BINBUN_POOL.values().reduce(func(x, y): return x + y, 0) and vfx.binbun_ready("special") and vfx.binbun_ready("step"), "the VFX pools are built up front, BinbunVFX scenes included (%d nodes)" % vfx.pooled_nodes())

	# Binbun effects play once [Sir's bug, 2026-11-13]: no looping animation, and
	# each hides itself when it finishes (the demo scenes replayed forever).
	var looping := []
	for kind in vfx._bb:
		for fx in vfx._bb[kind]:
			if "one_shot" in fx and not fx.one_shot: looping.append("%s one_shot" % kind)
			for ap in fx.find_children("*", "AnimationPlayer", true, false):
				for an in ap.get_animation_list():
					if ap.get_animation(an).loop_mode != Animation.LOOP_NONE: looping.append("%s %s" % [kind, an])
	vfx.reset() # earlier suites' blasts may still be playing (the pool is round-robin)
	vfx._play_burst("special", Vector3(60, 1, 50))
	var played: Array = vfx._bb.special.filter(func(n): return n.visible)
	var sfx_node: Node3D = played[0] if not played.is_empty() else vfx._bb.special[0]
	var shown: bool = sfx_node.visible
	sfx_node.finished.emit()
	check.call(looping.is_empty() and shown and not sfx_node.visible, "Binbun blasts play once and hide when they finish %s" % str(looping))
	vfx.reset()

	# Blasts: a burst and a scorch each; the special's is bigger; scorches fade.
	var b0: int = vfx.counts.bursts
	var d0: int = vfx.counts.decals
	ps._burst(Vector3(60, 1, 50), "basic", s.run.time)
	var small: float = vfx._decals[(vfx._next_decal - 1) % vfx.DECAL_POOL][2]
	ps._burst(Vector3(62, 1, 50), "special", s.run.time)
	var big: float = vfx._decals[(vfx._next_decal - 1) % vfx.DECAL_POOL][2]
	var sb: GPUParticles3D = vfx._bursts.special[0]
	var bb: GPUParticles3D = vfx._bursts.basic[0]
	check.call(vfx.counts.bursts == b0 + 2 and vfx.counts.decals == d0 + 2 and big > small and sb.amount > bb.amount and sb.amount <= 12 and bb.amount <= 6, "a blast: a particle burst and a scorch; the special's is bigger (scorch %.1f vs %.1f m, %d vs %d particles)" % [big, small, sb.amount, bb.amount])
	var live0: int = vfx.live_decals()
	steps(c, vfx.SCORCH_S + 0.2)
	check.call(live0 >= 2 and vfx.live_decals() == 0, "scorch marks fade out after %.0f s" % vfx.SCORCH_S)

	# Pooled: after a warm-up pass, another 100 blasts and 200 fireballs at play pace add no nodes.
	var clock: Array = [s.run.time] # a lambda captures locals by value: the clock lives in an array
	var pass_fn := func() -> void:
		for i in 100:
			clock[0] += 0.2 # a blast every 0.2 s: each light flash ends before long
			ps._burst(Vector3(60 + i % 5, 1, 50), "basic" if i % 3 else "special", clock[0])
			ps.tick(0.0, clock[0], {"targets": []})
			vfx.tick(clock[0])
		for i in 200:
			ps.launch("basic", Vector3(60, 1, 50), Vector3(0, 0, -1), {"damage": 0.0})
			if i % 4 == 3: ps.reset()
		ps.reset()
	pass_fn.call()
	await tree.process_frame
	var before: int = nodes_under(vfx) + nodes_under(ps.root)
	pass_fn.call()
	await tree.process_frame
	var after: int = nodes_under(vfx) + nodes_under(ps.root)
	check.call(after == before and vfx.live_decals() <= vfx.DECAL_POOL, "pooled: another 100 blasts and 200 fireballs add no nodes (%d -> %d)" % [before, after])

	# Trails: one per pooled fireball visual, never a second on reuse.
	var shot: Dictionary = ps.launch("basic", Vector3(60, 1, 50), Vector3(1, 0, 0), {"damage": 0.0})
	var trails: int = shot.node.find_children("BinbunCore", "", false, false).size()
	var core: Node3D = shot.node.get_node_or_null("BinbunCore")
	var lite: bool = core != null and vfx.LITE_STRIP.all(func(nm): return core.get_node_or_null(nm) == null) and core.find_children("*", "Light3D", true, false).is_empty()
	var sphere_hidden: bool = shot.node.get_children().filter(func(ch): return ch is MeshInstance3D and ch.visible).is_empty()
	ps.reset()
	var again: Dictionary = ps.launch("basic", Vector3(60, 1, 50), Vector3(1, 0, 0), {"damage": 0.0})
	ps.tick(DT, s.run.time, {"targets": []})
	var fwd: Vector3 = -again.node.global_transform.basis.z
	check.call(trails == 1 and again.node.find_children("BinbunCore", "", false, false).size() == 1 and not again.node.has_node("Trail") and fwd.dot(Vector3(1, 0, 0)) > 0.99, "each fireball is one Binbun fire projectile, kept with its pooled visual, facing its flight")
	check.call(lite and sphere_hidden, "a basic fireball wears the lite projectile (no sparks, no own light); the old sphere is hidden [Phase 2]")
	var sp: Dictionary = ps.launch("special", Vector3(60, 1, 50), Vector3(1, 0, 0), {"damage": 0.0})
	var sp_core: Node3D = sp.node.get_node_or_null("BinbunCore")
	var ball: bool = sp_core != null and sp_core.scene_file_path == vfx.SPECIAL_PROJECTILE and core.scene_file_path == vfx.BASIC_PROJECTILE
	var bigger: bool = sp_core != null and sp_core.scale.x > core.scale.x * 1.4
	ps.reset()
	check.call(ball and bigger, "fireballs are DarkMagicFX: the basic the evil projectile, the special the evil ball, %.1fx its size [Sir, 2026-11-13]" % (sp_core.scale.x / core.scale.x if sp_core else 0.0))
	# Not sideways: the projectile's own flight axis (+X) points where the shot flies.
	var aim := Vector3(0.6, 0.0, -0.8).normalized()
	var fly: Dictionary = ps.launch("basic", Vector3(60, 1, 50), aim, {"damage": 0.0})
	ps.tick(DT, s.run.time, {"targets": []})
	var axis: Vector3 = fly.node.get_node("BinbunCore").global_transform.basis.x.normalized()
	ps.reset()
	check.call(axis.dot(aim) > 0.99, "a fireball flies nose first, not sideways (axis . aim = %.2f)" % axis.dot(aim))
	# Blasts: a different explosion per attack, each the size of its damage radius.
	var bb_b: Node3D = vfx._bb.basic[0]
	var bb_s: Node3D = vfx._bb.special[0]
	var r_b: float = bb_b.scale.x * vfx.BLAST_NATIVE_R.basic
	var r_s: float = bb_s.scale.x * vfx.BLAST_NATIVE_R.special
	check.call(bb_b.scene_file_path != bb_s.scene_file_path and bb_b.scene_file_path.contains("ExplosionFX") and bb_s.scene_file_path.contains("ExplosionFX") and is_equal_approx(r_b, ps.KINDS.basic.aoe) and is_equal_approx(r_s, ps.KINDS.special.aoe), "ExplosionFX blasts: air for the basic (%.1f m), nuke for the special (%.1f m), each its damage radius" % [r_b, r_s])
	ps.reset()


	# Small blasts are Binbun impacts too (pooled, own lights off).
	var bb_basic: bool = vfx.binbun_ready("basic") and vfx._bb.basic.all(func(fx): return fx.find_children("*", "Light3D", true, false).all(func(l): return not l.visible))
	check.call(bb_basic, "basic blasts are Binbun impacts from a pool of %d, their own lights off" % vfx.BINBUN_POOL.basic)

	# Perf option A: only the 8 shots nearest the camera carry a light.
	ps.reset()
	var eye: Vector3 = c.player.camera.global_position
	for i in 20: ps.launch("basic", eye + Vector3(0, 0, -3.0 - 2.0 * i), Vector3(1, 0, 0), {"damage": 0.0})
	ps.tick(DT, s.run.time, {"targets": []})
	var lit_ids: Array = ps.lit_shots().map(func(sh): return sh.id)
	var by_dist: Array = ps.shots.duplicate()
	by_dist.sort_custom(func(a, b): return eye.distance_squared_to(a.pos) < eye.distance_squared_to(b.pos))
	var nearest: Array = by_dist.slice(0, ps.LIT_MAX).map(func(sh): return sh.id)
	lit_ids.sort(); nearest.sort()
	check.call(ps.shots.size() == 20 and lit_ids == nearest and ps.lit_shots().size() == ps.LIT_MAX, "of 20 fireballs only the %d nearest the camera are lit; Ring of Fire's orbs stay lit [perf A]" % ps.LIT_MAX)
	ps.reset()
	s.restart()
	await tree.physics_frame
