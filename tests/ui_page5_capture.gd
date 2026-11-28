extends "res://tests/render/run_render.gd"
## U-01: page 5 (held status page) at 1920 x 1080, FOV 90, with edge-case rows:
## a long name, a timer over 60 s, a permanent effect, a ×12 stack and 5 rows.
##   godot --path . --resolution 1920x1080 res://tests/ui_page5_capture.tscn -- --out=<dir>
## The rows are fed through a stub rig, so only page_ink.gd's drawing is under test.

const Ink = preload("res://scripts/ui/page_ink.gd")

class StubRig extends Node:
	var real: Node
	var shown := 4
	var rows: Array = []
	func page_info(i: int) -> Dictionary: return real.page_info(i)
	func status_info() -> Dictionary: return {"passive": "", "effects": rows}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
	get_window().size = Vector2i(1920, 1080)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.fixed_map_seed = 7
	add_child(main)
	page5.call_deferred(main)

func page5(c: Node3D) -> void:
	c.park_enemies()
	var s = c.session
	var pc = c.pcombat
	place(c, c.spawn.at, 0.0, 0.0)
	pc.turn_to_page(pc.STATUS_PAGE, s.run.time)
	s.run.time += pc.TURN_S * pc.flips() + 0.01
	pc.simulate({}, 0.0, s.run.time)
	c.publish(0.0)
	for i in 4: await frame()
	var stub := StubRig.new()
	stub.real = pc.rig
	add_child(stub)
	stub.rows = [
		{"name": "Cultivate", "kind": "buff", "s": 125.0},
		{"name": "Burn", "kind": "debuff", "s": 6.0, "stacks": 12},
		{"name": "Whispering Curse of the Endless Bamboo Grove", "kind": "debuff", "s": 30.0},
		{"name": "Sage Arts", "kind": "buff", "s": 1e9},
		{"name": "Concussed", "kind": "debuff", "s": -0.4}, # expired: hidden, so 4 rows -> Burn, the long name, "+2 more"
	]
	_set_rig(pc.rig, stub)
	print("PAGE5 window=%s fov=%.0f times=%s" % [get_viewport().get_visible_rect().size, c.player.camera.fov,
		str(stub.rows.map(func(r): return Ink.time_left(float(r.s))))])
	for i in 4: await frame()
	shot("page5-1080-five-rows.png")
	stub.rows = stub.rows.slice(1, 4) # exactly 3: no "+N more"; long name, ×12, ∞
	pc.rig.repaint()
	for i in 4: await frame()
	shot("page5-1080-three-rows.png")
	check(Ink.time_left(125.0) == "2:05" and Ink.time_left(-0.4) == "0.0 s" and Ink.time_left(1e6) == "∞" and Ink.time_left(59.94) == "59.9 s", "time_left formats")
	check(not Ink._live({"s": -0.4}) and not Ink._live({"s": 0.05}) and Ink._live({"s": 0.06}) and Ink._live({"s": 1e9}) and Ink._live({"s": 0.0, "until_text": "while equipped"}), "expired rows hidden, permanent and labelled kept")
	finish()

func _set_rig(rig: Node, stub: Node) -> void:
	for v in rig.pages:
		v.get_child(0).rig = stub
	rig.repaint()
