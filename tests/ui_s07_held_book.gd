extends "res://tests/render/run_render.gd"
## S-07 [producer, 2026-11-28]: the held book shows the active page. Each spell page
## is turned to with its key (page_1..page_5), the turn plays out, and the shot is
## taken with the book in hand; the ink must name the page that is now active.
##   godot --path . --resolution 1920x1080 res://tests/ui_s07_held_book.tscn -- --out=<dir>

const DT := 1.0 / 60.0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
	get_window().size = Vector2i(1920, 1080)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.fixed_map_seed = 7
	add_child(main)
	run.call_deferred(main)

func tick(c: Node3D, intent: Dictionary, n: int) -> void:
	var s = c.session
	for i in n:
		s.run.time += DT
		c.pcombat.simulate(intent, DT, s.run.time)
		c.pcombat.rig.step(DT)

func run(c: Node3D) -> void:
	c.park_enemies()
	place(c, c.spawn.at, 0.0, 0.0)
	var pc: Node3D = c.pcombat
	var rig = pc.rig
	for k in [3, 4, 2, 1]: # INT, BOOL, COUT, CIN in the start loadout's slots
		tick(c, {"page_%d" % k: true}, 1)
		tick(c, {}, int(pc.TURN_S * 4.0 / DT) + 6) # long enough for the farthest turn
		for i in 3: await frame()
		var pg: Resource = pc.loadout.get(pc.SPELL_SLOTS[k - 1])
		var info: Dictionary = rig.page_info(rig.shown)
		var title := String(pg.title) if pg else "none"
		check(pc.active == k - 1 and rig.shown == pc.active and String(info.get("title", "")) == title, "key %d: active page %d, the held book shows %s (ink: %s)" % [k, pc.active + 1, title, info.get("title", "")])
		shot("held-page-%d-%s.png" % [k, String(pg.id) if pg else "empty"])
	finish()
