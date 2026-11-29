extends "res://tests/render/run_render.gd"
## Map 1 transition harness [2026-11-25]: the visible state and the real displayed
## frame interval across the three transition windows, plus per-stage build costs
## (Map1World.prof). Evidence only; the acceptance numbers come from the CSV.
##   godot --path . res://tests/render/map1_transitions.tscn -- --out=<dir> --seed=7 \
##         [--passes=3] [--fog-off] [--uncapped] [--tag=before]
## Windows: 1 = entering a chunk (the blackout), 2 = combat end (close/hold/reveal),
## 3 = an exit taken (the next nine-tile field built).
## Pass 0 is the cold traversal (camp -> Pathway #0 -> the field); later passes
## enter the next generated field with the renderer already warm. Rows are buffered and written at the end,
## so logging never adds a hitch.

const World = preload("res://scripts/world/map1_world.gd")

var seed_value := 7
var screenshots := false
var passes := 3
var fog_off := false
var uncapped := false
var tag := "run"
var rows: Array = []
var frame_i := 0
var last_us := 0
var logging := false
var window := 0
var pass_i := 0
var pass_kind := "cold"
var main_ref: Node3D
var env_ref: Environment
var stage_marks: Array = []
var traversal_errors: Array[String] = []

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
		elif arg.begins_with("--seed="): seed_value = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--passes="): passes = maxi(1, int(arg.trim_prefix("--passes=")))
		elif arg.begins_with("--tag="): tag = arg.trim_prefix("--tag=")
		elif arg == "--fog-off": fog_off = true
		elif arg == "--screenshots": screenshots = true
		elif arg == "--uncapped": uncapped = true
	if DisplayServer.get_name() == "headless":
		print("RESULT ", JSON.stringify({"suite": "map1_transitions", "status": "FAIL", "reason": "needs a GPU display server"}))
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not uncapped: Engine.max_fps = 60 # the 60 Hz presentation the budget is stated at
	main_ref = load("res://scenes/main.tscn").instantiate()
	main_ref.external_driver = true
	main_ref.fixed_map_seed = seed_value
	add_child(main_ref)
	World.prof_on = true
	World.prof_reset()
	go.call_deferred(main_ref)

# ---- logging -------------------------------------------------------------------------

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - last_us) / 1000.0 if last_us > 0 else 0.0
	last_us = now
	frame_i += 1
	if main_ref == null or not logging: return
	if env_ref == null:
		for n in main_ref.get_children():
			if n is WorldEnvironment: env_ref = (n as WorldEnvironment).environment
	if env_ref == null: return
	var m = main_ref.map1
	var r = main_ref.rules
	rows.append([frame_i, snappedf(dt, 0.001), String(r.phase), snappedf(float(r.phase_t), 0.001),
		str(main_ref.get("map1_zone")), snappedf(env_ref.fog_depth_begin, 0.001), snappedf(env_ref.fog_depth_end, 0.001),
		snappedf(env_ref.fog_depth_curve, 0.001), snappedf(main_ref.player.camera.far, 0.01), snappedf(float(m.grass_reach), 0.01),
		1 if m.next_chunk.is_empty() else 0, window, pass_i, pass_kind,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		Engine.get_process_frames()]) # the process frame: stages-*.csv names the work each one paid for [M-07]

func mark(label: String) -> void:
	if label.begins_with("no-") or label.ends_with("-timeout"):
		traversal_errors.append("%s pass %d" % [label, pass_i])
	stage_marks.append([frame_i, "%s %s%d" % [label, pass_kind, pass_i]])

# ---- driving -------------------------------------------------------------------------

func step(c: Node3D, dt := 1.0 / 60.0) -> void:
	c.session.run.time += dt
	c.nav_step() # the frame start's navigation, as actors_step runs it [M-07]
	c._map1_step(dt, c.session.run.time)
	await get_tree().process_frame

func settle(c: Node3D, n: int) -> void:
	for i in n: await step(c)

func go(c: Node3D) -> void:
	c.spawning = false
	c.park_enemies()
	c.pcombat.rig.visible = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	await frame()
	for n in c.get_children():
		if n is WorldEnvironment: env_ref = (n as WorldEnvironment).environment
	if fog_off:
		env_ref.fog_enabled = false
		env_ref.volumetric_fog_enabled = false # the A/B: graphics cost vs synchronous construction
	await settle(c, 60) # shaders, first chunks, the HUD
	for p in passes:
		pass_i = p
		pass_kind = "cold" if p == 0 else "warm"
		await one_pass(c, p)
	write_evidence()
	var status := "PASS" if not rows.is_empty() and traversal_errors.is_empty() else "FAIL"
	print("RESULT ", JSON.stringify({"suite": "map1_transitions", "status": status, "tag": tag, "seed": seed_value,
		"passes": passes, "fog_off": fog_off, "max_fps": Engine.max_fps, "frames": rows.size(), "out": out_dir}))
	get_tree().quit(0 if status == "PASS" else 1)

func one_pass(c: Node3D, idx: int) -> void:
	logging = false
	window = 0
	if idx == 0:
		await to_field(c)
	else:
		await rearm(c)
	await fight_and_end(c)
	await take_exit(c)
	logging = false
	window = 0
	await settle(c, 5)

# Cold: the camp, Pathway #0 (its 30 -> 20 m ramp), the field's entrance blackout.
func to_field(c: Node3D) -> void:
	var m = c.map1
	await settle(c, 10)
	logging = true
	mark("camp")
	await settle(c, 30)
	var camps: Array = m.pathways.filter(func(q): return String(q.from) == "camp")
	if camps.is_empty():
		mark("no-camp-pathway")
		return
	var pw: Dictionary = camps[0]
	place(c, m.path_point(pw.pts, 2.0), 0.0, 0.0)
	await step(c)
	var along := 2.0
	while along < float(m.UNLOAD_M) + 4.0:
		along += 2.0
		place(c, m.path_point(pw.pts, along), 0.0, 0.0)
		await step(c)
	mark("pathway")
	if m.next_chunk.is_empty() and m.chunk.is_empty():
		mark("no-chunk")
		return
	var ch: Dictionary = m.next_chunk if not m.next_chunk.is_empty() else m.chunk
	var e := Vector3(ch.entry.x, 0, ch.entry.y)
	place(c, ch.centre + e * (m.HALF + 2.0), 0.0, 0.0)
	await step(c)
	window = 1
	place(c, ch.centre + e * (m.HALF - 0.5), 0.0, 0.0)
	await settle(c, 6)
	place(c, ch.centre + e * (m.HALF - 1.5), 0.0, 0.0)
	await settle(c, 6)
	place(c, ch.centre + e * (m.HALF - 3.5), 0.0, 0.0)
	await settle(c, 6)
	mark("entering")
	await settle(c, 240) # fade, swap, reveal (4 s)
	if screenshots: await shot("strip-%s-%s%d-fight.png" % [tag, pass_kind, pass_i])
	mark("combat")
	window = 0

# Warm: enter the field prepared while traversing the previous exit.
func rearm(c: Node3D) -> void:
	var m = c.map1
	var ch: Dictionary = m.chunk if not m.chunk.is_empty() else m.next_chunk
	if ch.is_empty():
		mark("no-chunk")
		return
	place(c, ch.centre, 0.0, 0.0)
	await settle(c, 5)
	logging = true
	if c.rules.phase == "cooldown":
		c.rules.cooldown_left = 0.0
		c.route.node(c.rules.node_id).cooldown_left = 0.0 # the tree holds each chunk's cooldown
	window = 1
	var guard := 0
	while c.rules.phase != "combat" and guard < 900:
		await step(c)
		guard += 1
	await settle(c, 240) # the reveal after the swap
	if screenshots: await shot("strip-%s-%s%d-fight.png" % [tag, pass_kind, pass_i])
	mark("combat")
	window = 0
	if guard >= 900: mark("rearm-timeout")

# The last kill's code path: objective met, field clear -> ending -> cooldown.
func fight_and_end(c: Node3D) -> void:
	c.rules.queue.clear() # nothing more to come [plan-map1-branching-route]: with the field clear, the fight ends
	c.spawning = false
	c.park_enemies()
	await settle(c, 2)
	window = 2
	mark("combat_end")
	var guard := 0
	while c.rules.phase != "cooldown" and guard < 900:
		await step(c)
		guard += 1
	await settle(c, 6)
	if screenshots: await shot("strip-%s-%s%d-reveal-start.png" % [tag, pass_kind, pass_i])
	await settle(c, 114) # 2 s after the reveal begins
	if screenshots: await shot("strip-%s-%s%d-reveal-end.png" % [tag, pass_kind, pass_i])
	mark("cooldown")
	window = 0
	if guard >= 900: mark("end-timeout")

# An exit: the next nine-tile field is built as its pathway is entered.
func take_exit(c: Node3D) -> void:
	var m = c.map1
	var exits: Array = m.pathways.filter(func(q): return q.get("exit", false))
	if exits.is_empty():
		mark("no-exit")
		return
	var ex: Dictionary = exits[0]
	place(c, m.path_point(ex.pts, 1.5), 0.0, 0.0)
	window = 3
	await settle(c, 8)
	mark("exit_taken")
	await settle(c, 30)
	place(c, m.path_point(ex.pts, 22.0), 0.0, 0.0)
	await settle(c, 30)
	if screenshots: await shot("strip-%s-%s%d-exit.png" % [tag, pass_kind, pass_i])
	mark("pathway-2")
	window = 0

# ---- evidence ------------------------------------------------------------------------

func write_evidence() -> void:
	var f := FileAccess.open(out_dir + "frames-%s.csv" % tag, FileAccess.WRITE)
	if f:
		f.store_line("frame,dt_ms,phase,phase_t,zone,fog_begin,fog_end,fog_curve,camera_far,grass_reach,next_pending,window,pass,kind,draw_calls,primitives,proc")
		for r in rows:
			var parts := PackedStringArray()
			for v in r: parts.append(str(v))
			f.store_line(",".join(parts))
		f.close()
	var marks := FileAccess.open(out_dir + "marks-%s.csv" % tag, FileAccess.WRITE)
	if marks:
		marks.store_line("frame,label")
		for mk in stage_marks: marks.store_line("%d,%s" % [mk[0], mk[1]])
		marks.close()
	var pl := FileAccess.open(out_dir + "stages-%s.csv" % tag, FileAccess.WRITE) # every stage with the process frame that paid for it [M-07]
	if pl:
		pl.store_line("process_frame,stage,usec")
		for r in World.prof_log: pl.store_line("%d,%s,%d" % r)
		pl.close()
	var pf := FileAccess.open(out_dir + "prof-%s.json" % tag, FileAccess.WRITE)
	if pf:
		pf.store_string(JSON.stringify(World.prof, "  "))
		pf.close()
	var lf := FileAccess.open(out_dir + "map1log-%s.txt" % tag, FileAccess.WRITE)
	if lf:
		lf.store_string("\n".join(main_ref.map1.log_lines))
		lf.close()
	report()

func pct(vals: Array, q: float) -> float:
	if vals.is_empty(): return 0.0
	var s := vals.duplicate()
	s.sort()
	return float(s[clampi(int(float(s.size()) * q), 0, s.size() - 1)])

func stats(rs: Array) -> Dictionary:
	var d: Array = rs.map(func(r): return float(r[1]))
	return {"frames": rs.size(), "median_ms": pct(d, 0.5), "p95_ms": pct(d, 0.95), "p99_ms": pct(d, 0.99),
		"max_ms": dv_max(d), "over_16_7": d.filter(func(v): return v > 16.7).size(), "over_33_3": d.filter(func(v): return v > 33.3).size()}

func sel(window_code: int, kind: String) -> Array:
	return rows.filter(func(r): return int(r[11]) == window_code and String(r[13]) == kind)

func report() -> void:
	var summary := {"tag": tag, "seed": seed_value, "passes": passes, "fog_off": fog_off,
		"max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
		"stage_prof_usec": World.prof,
		"windows": {}, "whole_run": {}}
	for kind in ["cold", "warm"]:
		for code in [1, 2, 3]:
			summary.windows["%s_%d" % [kind, code]] = stats(sel(code, kind))
		summary.whole_run[kind] = stats(rows.filter(func(r): return String(r[13]) == kind))
	var warm_over := 0
	for code in [1, 2, 3]:
		var measured: Dictionary = summary.windows["warm_%d" % code]
		warm_over += int(measured.over_33_3)
		if passes > 1 and measured.frames == 0: traversal_errors.append("empty warm window %d" % code)
	summary.traversal_errors = traversal_errors
	summary.warm_transition_budget = "unmeasured" if screenshots or passes < 2 or not traversal_errors.is_empty() else ("met" if warm_over == 0 else "missed")
	var sf := FileAccess.open(out_dir + "summary-%s.json" % tag, FileAccess.WRITE)
	if sf:
		sf.store_string(JSON.stringify(summary, "  "))
		sf.close()
	print("TRANSITIONS %s seed=%d passes=%d fog_off=%s max_fps=%d frames=%d adapter=%s" % [tag, seed_value, passes, fog_off, Engine.max_fps, rows.size(), RenderingServer.get_video_adapter_name()])
	for kind in ["cold", "warm"]:
		for code in [1, 2, 3]:
			var st: Dictionary = summary.windows["%s_%d" % [kind, code]]
			print("TRANSITIONS %s window%d: median %.2f p95 %.2f p99 %.2f max %.2f ms; over16.7 %d over33.3 %d (%d frames)" % [
				kind, code, st.median_ms, st.p95_ms, st.p99_ms, st.max_ms, st.over_16_7, st.over_33_3, st.frames])
		var wr: Dictionary = summary.whole_run[kind]
		print("TRANSITIONS %s whole: median %.2f p95 %.2f max %.2f ms; over16.7 %d (%d frames)" % [
			kind, wr.median_ms, wr.p95_ms, wr.max_ms, wr.over_16_7, wr.frames])
	var stages := PackedStringArray()
	for k in World.prof:
		stages.append("%s %.1fms/%d" % [k, float(World.prof[k][0]) / 1000.0, int(World.prof[k][1])])
	print("TRANSITIONS stages: %s" % ", ".join(stages))
	var worst := rows.duplicate()
	worst.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
	for i in mini(12, worst.size()):
		var r: Array = worst[i]
		print("TRANSITIONS worst %2d: %.2f ms frame %d phase %s t=%.2f zone %s fog %.2f-%.2f curve %.2f far %.1f grass %.1f pending %d window %d %s%d draws %d" % [
			i + 1, float(r[1]), int(r[0]), r[2], float(r[3]), r[4], float(r[5]), float(r[6]), float(r[7]), float(r[8]), float(r[9]), int(r[10]), int(r[11]), r[13], int(r[12]), int(r[14])])

func dv_max(vals: Array) -> float:
	var best := 0.0
	for v in vals: best = maxf(best, float(v))
	return best
