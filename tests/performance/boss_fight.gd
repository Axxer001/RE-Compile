extends Node
## The Boss node's frame time [Sir, 2026-11-30; docs/plan-mortis-boss.md]: measurements only, no verdicts.
##   before: the empty Boss node (the looping field, no boss)
##   statue: Mortis standing, no AI (his draw cost alone)
##   alone:  Mortis alone, casting (Soul Snatch and Soul Steal again and again), no raised undead
##   alone_untouched: the same with the player immune (no hit reactions on screen: what the hits cost)
##   after:  Mortis fighting 12 m off, 6 raised undead on the player, the Soul Field down, Soul Steal's and
##           Soul Snatch's orbs in flight (the player cannot die: the measurement is the load, not the fight)
## The session is stepped once per drawn frame (1/60 s), so a frame holds the simulation too. Alternates
## before/after twice to see through a throttling machine.
##   godot --path . res://tests/performance/boss_fight.tscn

var c: Node3D

func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	c = load("res://scenes/main.tscn").instantiate()
	c.external_driver = true
	c.fixed_map_seed = 7
	add_child(c)
	run.call_deferred()

func sample(seconds: float, keep: Callable) -> Dictionary:
	var times: Array = []
	var sim := 0.0
	var draws := 0.0
	var last := Time.get_ticks_usec()
	var t0 := last
	while Time.get_ticks_usec() - t0 < int(seconds * 1.0e6):
		var s0 := Time.get_ticks_usec()
		keep.call()
		c.session.step(1.0 / 60.0)
		c.publish(1.0 / 60.0)
		sim += (Time.get_ticks_usec() - s0) / 1000.0
		await RenderingServer.frame_post_draw
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var sum := 0.0
	for x in times: sum += x
	return {"sim_ms": snappedf(sim / times.size(), 0.01), "draws": int(draws / times.size()), "avg": snappedf(sum / times.size(), 0.01), "p50": snappedf(times[int(times.size() * 0.5)], 0.01), "p95": snappedf(times[int(times.size() * 0.95)], 0.01), "n": times.size()}

func god() -> void:
	c.player.health.max_hp = 1.0e9
	c.player.health.hp = 1.0e9
	c.player.velocity = Vector3.ZERO

func run() -> void:
	for i in 10: await RenderingServer.frame_post_draw
	c._m1_arrive(c.route.boss_id)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var at: Vector3 = c.player.global_position
	var out := {"before": [], "statue": [], "alone": [], "alone_untouched": [], "after": []}
	for round_i in 2:
		# before: the empty Boss node
		c.park_enemies()
		c.boss_orbs.reset()
		c.soul_field.end()
		c.player.global_position = at
		for i in 60:
			god()
			c.session.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
		out.before.append(await sample(10.0, god))
		# alone: Mortis casting, nothing raised
		c.player.global_position = at
		var fwd := Vector3(-sin(c.player.yaw), 0, -cos(c.player.yaw))
		var m: CharacterBody3D = c._m1_place("mortis", at + fwd * 12.0)
		m.inert = true
		for i in 30:
			god()
			c.session.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
		out.statue.append(await sample(8.0, god))
		m.inert = false
		m.summon_ready = 1.0e9
		m.steal_ready = c.session.run.time
		var keep_alone := func() -> void:
			god()
			m.summon_ready = 1.0e9
			if m.act == "" and m.steal_ready > c.session.run.time + 1.0: m.steal_ready = c.session.run.time
		for i in 60:
			keep_alone.call()
			c.session.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
		out.alone.append(await sample(10.0, keep_alone))
		c.player.health.grant_immunity(INF, ["*"], -INF, "boss_perf")
		out.alone_untouched.append(await sample(8.0, keep_alone))
		c.player.health._immunity.erase("boss_perf")
		# after: Mortis, 6 raised, the field, the orbs
		c.park_enemies()
		c.player.global_position = at
		m = c._m1_place("mortis", at + fwd * 12.0)
		m.health.hp = m.health.max_hp * 0.49 # Soul Shackle first
		for i in 90:
			god()
			c.session.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
		for k in 2: # two calls: 6 raised alive
			m.act = ""
			m.summon_ready = c.session.run.time
			for i in 140:
				god()
				c.session.step(1.0 / 60.0)
				await RenderingServer.frame_post_draw
		m.steal_ready = c.session.run.time
		var keep := func() -> void:
			god()
			if m.act == "" and m.steal_ready > c.session.run.time + 1.0: m.steal_ready = c.session.run.time # Soul Steal again and again
		out.after.append(await sample(10.0, keep))
		print("BOSS round %d: raised %d, orbs %d, field %s, Mortis act %s" % [round_i, c.raised_alive(), c.boss_orbs.orbs.size(), c.soul_field.active(c.session.run.time), m.act])
	print("BOSS window %s, renderer %s" % [get_viewport().get_visible_rect().size, RenderingServer.get_current_rendering_method()])
	for k in out: print("BOSS %s: %s" % [k, str(out[k])])
	get_tree().quit()
