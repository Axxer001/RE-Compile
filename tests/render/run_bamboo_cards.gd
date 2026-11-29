extends "res://tests/render/run_map1_edges.gd"
const World = preload("res://scripts/world/map1_world.gd")
## Bamboo cards [Sir, 2026-11-27: real stalks in front, image cards behind]: walking
## sideways along a wall, a tight bend, the camp, a closed field's treeline. Captures only.
##   godot --path . res://tests/render/bamboo_cards.tscn -- --out=<dir>

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.fixed_map_seed = 7
	add_child(main)
	cards.call_deferred(main)

static func facing(pts: Array, a: float) -> float:
	var d: Vector3 = World.path_point(pts, a + 1.0) - World.path_point(pts, a - 1.0)
	return rad_to_deg(atan2(-d.x, -d.z))

func cards(c: Node3D) -> void:
	c.spawning = false
	c.park_enemies()
	c.pcombat.rig.visible = false
	var m = c.map1
	await view(c, c.spawn.at, 0.0, 0.0, "cards-1-camp.png")
	await view(c, c.spawn.at + Vector3(-10, 0, -6), 30.0, 0.0, "cards-1-camp-west.png")
	for yaw in [-90.0, 90.0, 180.0, 135.0, -135.0]: # the camp's flanks and the valley [M-02]: east, west, the town, and between
		await view(c, c.spawn.at, yaw, 0.0, "cards-1-camp-yaw%d.png" % int(yaw))
	place(c, c.spawn.at + Vector3(0, 0, -20), 180.0, -38.0) # where the grove stands, down the valley, from 60 m up [M-02]
	c.player.global_position.y += 60.0
	c._map1_step(0.0, c.session.run.time)
	for i in 4: await frame()
	shot("cards-1-camp-overhead.png")
	await view(c, Vector3(c.spawn.at.x, 0, World.CAMP_BOX[0].y + 3.2), 0.0, 8.0, "cards-1-stalk-3m.png") # a culm's nodes at 3 m [A-01c]
	await view(c, Vector3(World.valley_trail(190.0), 0, 190.0), 180.0, -6.0, "cards-1-trail-town.png") # the trail meeting the town [slab]
	var pw0: Dictionary = m.pathways[0]
	for a in [10.0, 13.0, 16.0]: # sideways along the wall: do the layers part as you move?
		await view(c, m.path_point(pw0.pts, a), facing(pw0.pts, a) + 90.0, 0.0, "cards-2-wall-a%d.png" % int(a))
	await view(c, m.path_point(pw0.pts, 12.0), facing(pw0.pts, 12.0) + 45.0, 0.0, "cards-2-wall-oblique.png")
	var best := 0.0
	var turn := 0.0
	for a in range(10, int(pw0.length) - 10):
		var t: float = absf(wrapf(facing(pw0.pts, a + 6.0) - facing(pw0.pts, a - 6.0), -180.0, 180.0))
		if t > turn:
			turn = t
			best = float(a)
	print("CARDS tightest bend at %.0f m: %.0f deg over 12 m" % [best, turn])
	for dy in [0.0, 40.0, -40.0]:
		await view(c, m.path_point(pw0.pts, best - 6.0), facing(pw0.pts, best - 6.0) + dy, 0.0, "cards-3-bend-%d.png" % int(dy))
	# The seal behind the player [M-03]: walk on past UNLOAD_M, let the curtain's cover tween in, look back.
	place(c, m.path_point(pw0.pts, World.UNLOAD_M + 1.0), 0.0, 0.0)
	c._map1_step(0.0, c.session.run.time)
	await get_tree().create_timer(World.CURTAIN_TWEEN_S + 0.3).timeout
	for back in [9.0, 5.5, 3.0]: # metres beyond the curtain (it stands at 3.8 m along)
		var at: float = 2.0 + World.CURTAIN_AHEAD + back
		await view(c, m.path_point(pw0.pts, at), facing(pw0.pts, at) + 180.0, 0.0, "cards-5-seal-%dm.png" % int(back))
	var ch: Dictionary = m.next_chunk
	place(c, ch.centre + Vector3(ch.entry.x, 0, ch.entry.y) * (World.HALF - 4.0), 0.0, 0.0)
	c._map1_step(0.0, c.session.run.time)
	c.rules.phase = "cooldown"
	c.rules.cooldown_left = 999.0
	if c.route != null and c.route.node(c.rules.node_id).has("cooldown_left"): # [plan-map1-branching-route] the tree holds each chunk's cooldown
		c.route.node(c.rules.node_id).cleared = true
		c.route.node(c.rules.node_id).cooldown_left = 999.0
	c.rules.phase_t = 10.0
	for yaw in [0.0, 90.0]:
		await view(c, ch.centre + Vector3(0, 0, -12), yaw, 0.0, "cards-4-treeline-%d.png" % int(yaw))
	get_tree().quit()
