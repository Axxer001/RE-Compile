extends "res://tests/render/run_map1_edges.gd"
## QA capture (2026-11-27): camp at standing height, facing N/E/S/W. Captures only.
##   godot --path . res://production/qa/tools/capture_camp_compass.tscn -- --out=<dir>

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.fixed_map_seed = 7
	add_child(main)
	go.call_deferred(main)

func go(c: Node3D) -> void:
	c.spawning = false
	c.park_enemies()
	c.pcombat.rig.visible = false
	# yaw 0 looks down -Z; +90 turns left (toward -X)
	for d in [["north", 0.0], ["east", -90.0], ["south", 180.0], ["west", 90.0]]:
		await view(c, c.spawn.at, d[1], 0.0, "camp-%s.png" % d[0])
	get_tree().quit()
