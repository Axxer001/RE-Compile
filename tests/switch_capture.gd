extends SceneTree
## CH-01 stage 4 evidence [Sir, 2026-11-29]: the 5 s character switch in the forest, every frame saved
## (switch-###.png in --out), from Pathway #0 as the Wizard to the Wizardess at the camp. Each frame is
## also measured for the void: the share of near-black pixels (the map or the fogged world should
## always fill the screen). Prints RESULT {frames, worst_black_fraction, seconds}.
##   godot --path . -s res://tests/switch_capture.gd -- --out=<dir>     (windowed: it renders)

const World = preload("res://scripts/world/map1_world.gd")
var out := "user://"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	root.add_child(main)
	run.call_deferred(main)

func run(c: Node3D) -> void:
	for i in 6: await process_frame
	c.fixed_map_seed = 5151
	c.session.restart()
	for i in 4: await process_frame
	c.park_enemies()
	var pw0: Dictionary = c.map1.pathways[0]
	var at: Vector3 = World.path_point(pw0.pts, 16.0)
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	c.player.global_position = at + Vector3(0, 0.05, 0)
	var ahead: Vector3 = World.path_point(pw0.pts, 24.0)
	c.player.yaw = atan2(-(ahead.x - at.x), -(ahead.z - at.z))
	c.player.apply_look()
	for i in 20:
		c.game_step(1.0 / 60.0)
		await process_frame
	var seq: Node = c.switch_seq
	c.switching = true
	seq.start("wizardess")
	var n := 0
	var worst := 0.0
	var t0 := Time.get_ticks_msec()
	while seq.active() and n < 400:
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png(out.path_join("switch-%03d.png" % n))
		var dark := 0
		var total := 0
		for y in range(0, img.get_height(), 12):
			for x in range(0, img.get_width(), 12):
				total += 1
				if img.get_pixel(x, y).get_luminance() < 0.004: dark += 1
		worst = maxf(worst, float(dark) / maxf(total, 1))
		n += 1
	for i in 10: await process_frame
	print("RESULT ", JSON.stringify({"frames": n, "worst_black_fraction": snappedf(worst, 0.0001), "seconds": (Time.get_ticks_msec() - t0) / 1000.0, "character": c.session.settings.character, "log": seq.log}))
	quit(0)
