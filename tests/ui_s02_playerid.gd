extends "res://tests/render/run_render.gd"
## S-02 (Atk Spd removed) [Sir, 2026-11-28]: the Player ID card, front and back,
## with no Atk Spd row; the page rows that used it now read a fixed 5 per second.
##   godot --path . --resolution 1920x1080 res://tests/ui_s02_playerid.tscn -- --out=<dir>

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

func settle(c: Node3D, seconds: float) -> void:
	var vw: Node = c.grimoire_panel.view
	var stg: Node3D = c.grimoire_panel.stage
	for i in int(seconds * 60.0):
		if vw: vw.step(1.0 / 60.0)
		if stg: stg._process(1.0 / 60.0)
	await frame()
	await frame()

func _texts(n: Node) -> String:
	var out := ""
	if n == null: return out
	for l in n.find_children("*", "Label", true, false): out += (l as Label).text + " | "
	for r in n.find_children("*", "RichTextLabel", true, false): out += (r as RichTextLabel).get_parsed_text() + " | "
	return out

func run(c: Node3D) -> void:
	c.park_enemies()
	var gp = c.grimoire_panel
	check(not c.session.stats.STATS.has("atk_spd") and not gp.STAT_LABELS.has("atk_spd"), "atk_spd is gone from the stats and their labels")
	check(not gp.player_id_text().contains("Atk Spd"), "the Player ID text has no Atk Spd line")
	c.session.handle_action("grimoire")
	gp.show_tab("player_id")
	await settle(c, 2.5)
	shot("playerid-front.png")
	check(not _texts(gp.body).contains("Atk Spd"), "the card front has no Atk Spd")
	gp.flip_card()
	await settle(c, 1.0)
	var table: Node = gp.page_control("StatTable")
	var tt := _texts(table)
	check(table != null and not tt.contains("Atk Spd") and tt.contains("Mov Spd") and gp.page_control("value_atk_spd") == null, "the card back's stat table: no Atk Spd row (%s)" % tt)
	shot("playerid-back.png")
	for id in ["cultivate", "scorch_and_burn", "heads_or_tails", "let_it_ride", "all_in"]:
		var pg = c.session.grimoire.page(id)
		if pg == null: continue
		var rows: String = str(gp.page_stats(id)) if gp.has_method("page_stats") else ""
		check(rows != "" and not rows.contains("Atk Spd"), "%s's rows have no Atk Spd: %s" % [id, rows])
	# (the fixed-rate and Phoenix rows went with S-06: every page row now comes from the page's own fields)
	finish()
