extends Node
## Bamboo walls' frame time [Sir, 2026-11-27: real stalks in front, image cards behind]:
## four views, before and after. Measurements only, no verdicts.
##   godot --path . res://tests/performance/bamboo_cards.tscn

const World = preload("res://scripts/world/map1_world.gd")
var c: Node3D

func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	c = load("res://scenes/main.tscn").instantiate()
	c.external_driver = true
	c.fixed_map_seed = 7
	add_child(c)
	run.call_deferred()

func sample(seconds: float) -> Dictionary:
	var times: Array = []
	var last := Time.get_ticks_usec()
	var t0 := last
	while Time.get_ticks_usec() - t0 < int(seconds * 1.0e6):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	return {"p50": snappedf(times[int(times.size() * 0.5)], 0.01), "p95": snappedf(times[int(times.size() * 0.95)], 0.01)}

func put(at: Vector3, yaw: float) -> void:
	var m = c.map1
	at.y = m.height_at(Vector2(at.x, at.z)) + 0.05
	c.player.global_position = at
	c.player.yaw = deg_to_rad(yaw)
	c.player.pitch = 0.0
	c.player.apply_look()
	c._map1_step(0.0, c.session.run.time)

func view(label: String, at: Vector3, yaw: float, out: Dictionary) -> void:
	put(at, yaw)
	for i in 30: await RenderingServer.frame_post_draw
	var a: Dictionary = await sample(3.0)
	var b: Dictionary = await sample(3.0)
	out[label] = [a, b]

func run() -> void:
	c.park_enemies()
	var m = c.map1
	var out := {}
	var pw0: Dictionary = m.pathways[0]
	var p15: Vector3 = World.path_point(pw0.pts, 15.0)
	var d: Vector3 = World.path_point(pw0.pts, 17.0) - p15
	var along := rad_to_deg(atan2(-d.x, -d.z))
	await view("camp, facing the forest", c.spawn.at, 0.0, out)
	await view("pathway, along it", p15, along, out)
	await view("pathway, at its wall", p15, along + 90.0, out)
	var ch: Dictionary = m.next_chunk
	put(ch.centre + Vector3(ch.entry.x, 0, ch.entry.y) * (World.HALF - 4.0), 0.0)
	c.rules.phase = "cooldown"
	c.rules.cooldown_left = 999.0
	if c.route != null and c.route.node(c.rules.node_id).has("cooldown_left"): # [plan-map1-branching-route] the tree holds each chunk's cooldown
		c.route.node(c.rules.node_id).cleared = true
		c.route.node(c.rules.node_id).cooldown_left = 999.0
	c.rules.phase_t = 10.0
	await view("closed field, at its treeline", ch.centre + Vector3(0, 0, -12), 0.0, out)
	print("CARDS window %s" % get_viewport().get_visible_rect().size)
	for k in out: print("CARDS %s: p50 %s ms, p95 %s ms" % [k, str(out[k].map(func(r): return r.p50)), str(out[k].map(func(r): return r.p95))])
	get_tree().quit()
