extends Node
# GPU render suite (needs a real renderer, not --headless).
#   godot --path . res://tests/render/baseline.tscn -- --out=<dir>
# Captures the first-person view and checks it changes for the right reasons.
# Emits one `RESULT {json}` line.

const OutfitBuilderRef = preload("res://scripts/actors/outfit_builder.gd")
const SUITE := "render"
var checks := 0
var failures: Array[String] = []
var captures: Array[String] = []
var out_dir := "res://"
var fixture := ""

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL: ", label)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
		elif arg.begins_with("--fixture="):
			fixture = arg.trim_prefix("--fixture=")
	if DisplayServer.get_name() == "headless":
		failures.append("render suite requires a GPU display server, got headless")
		finish()
		return
	if fixture == "hang":
		return
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.fixed_map_seed = 7 # captures compare views: one fixed forest [R11]
	add_child(main)
	run.call_deferred(main)

# Map 1 [2026-11-20]: the first combat chunk's centre (an open field in the fog).
static func field(c: Node3D) -> Vector3:
	var ch: Dictionary = c.map1.chunk if not c.map1.chunk.is_empty() else c.map1.next_chunk
	return ch.centre

func frame() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func shot(name: String) -> Image:
	var img := get_viewport().get_texture().get_image()
	var path := out_dir + name
	check(img.save_png(path) == OK, "saved " + name)
	captures.append(path)
	return img

# Mean luminance over a centred box (fraction of the image).
static func luma(img: Image, frac := 0.3) -> float:
	var w := img.get_width(); var h := img.get_height()
	var x0 := int(w * (0.5 - frac / 2)); var y0 := int(h * (0.5 - frac / 2))
	var total := 0.0; var n := 0
	for y in range(y0, int(h * (0.5 + frac / 2)), 8):
		for x in range(x0, int(w * (0.5 + frac / 2)), 8):
			total += img.get_pixel(x, y).get_luminance(); n += 1
	return total / maxf(1.0, n)

# Two captures differ for a real reason: at least 20 sampled pixels change
# luminance by more than 0.06. (Exact comparison is useless since M3: the lo-fi
# film grain changes every frame, which made every such check pass.)
const DISTINCT_LUMA := 0.025
static func distinct(a: Image, b: Image) -> bool:
	return changed_pixels(a, b) > 20

# Samples (every 4 px) whose colour differs at all: the 16-bit step is below DISTINCT_LUMA.
static func exact_diff(a: Image, b: Image) -> int:
	var diff := 0
	for y in range(0, a.get_height(), 4):
		for x in range(0, a.get_width(), 4):
			if a.get_pixel(x, y) != b.get_pixel(x, y): diff += 1
	return diff

static func changed_pixels(a: Image, b: Image) -> int:
	var diff := 0
	for y in range(0, a.get_height(), 16):
		for x in range(0, a.get_width(), 16):
			if absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance()) > DISTINCT_LUMA: diff += 1
	return diff

func place(c: Node3D, at: Vector3, yaw_deg: float, pitch_deg := 0.0) -> void:
	if c.map1 and not (c.training and c.training.active) and at.distance_to(c.training.ORIGIN) > 400.0: at.y = c.map1.height_at(Vector2(at.x, at.z)) # Map 1 has hills: stand on them
	c.player.global_position = at
	c.player.velocity = Vector3.ZERO
	c.player.yaw = deg_to_rad(yaw_deg)
	c.player.pitch = deg_to_rad(pitch_deg)
	c.player.apply_look()
	c.publish(0.0)
	var gf: Node3D = c.find_child("GrassField", true, false)
	if gf: gf.update(999) # the grass round the new spot, built at once (in play it grows in over a few frames)

func _esc_event() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE; e.keycode = KEY_ESCAPE; e.pressed = true
	return e

func run(c: Node3D) -> void:
	c.route_hud.suppressed = true # the world's pixels only; route_hud_captures shows it
	c.art.set_grain(0.0) # deterministic captures (grain is checked on its own below)
	var env_r: Environment = (c.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	if env_r.sky and env_r.sky.sky_material is ShaderMaterial: (env_r.sky.sky_material as ShaderMaterial).set_shader_parameter("wind_speed", Vector2.ZERO) # still clouds: deterministic captures
	await frame()
	# The Dark Forest from the camp, looking north up the path [P7].
	c.park_enemies()
	place(c, c.spawn.at, 0.0)
	await frame()
	var room := shot("fp-camp.png")
	var stats := {"min": 1.0, "max": 0.0}
	for y in range(0, room.get_height(), 24):
		for x in range(0, room.get_width(), 24):
			var l := room.get_pixel(x, y).get_luminance()
			stats.min = minf(stats.min, l); stats.max = maxf(stats.max, l)
	# Film grain animates every frame, so comparisons run with it off (set in
	# run() below). Here: grain on -> consecutive frames differ; grain off ->
	# two captures of the same view are identical (distinct() is meaningful).
	c.art.set_grain(0.05)
	await frame()
	var g1 := shot("fp-grain-1.png")
	await frame()
	await frame()
	var g2 := shot("fp-grain-2.png")
	check(changed_pixels(g1, g2) > 20, "film grain animates when on (%d changed samples)" % changed_pixels(g1, g2))
	c.art.set_grain(0.0)
	var flames: Node3D = c.find_child("CampFlames", true, false)
	if flames: flames.visible = false # its flames animate every frame; the stills test the screen pipeline
	c.pcombat.rig.visible = false # and the held book and wand move
	var still_fire: OmniLight3D = c.find_child("CampFire", true, false)
	var flick: Variant = still_fire.get_meta("flicker", false) if still_fire else false
	if still_fire: still_fire.set_meta("flicker", false) # and its light flickers (the fire stones show it)
	# The bamboo sways (assets/shaders/map1/bamboo.gdshader, TIME): sway_speed 0
	# freezes it in place, so the stills test only the screen pipeline.
	var sway_mats: Array = [] # [material, its sway_speed]
	for mi in c.find_children("*", "MultiMeshInstance3D", true, false):
		var sm := (mi as MultiMeshInstance3D).material_override as ShaderMaterial
		if sm and sm.shader and String(sm.shader.resource_path).ends_with("bamboo.gdshader"):
			sway_mats.append([sm, sm.get_shader_parameter("sway_speed")])
			sm.set_shader_parameter("sway_speed", 0.0)
	await frame()
	var still1 := shot("fp-still-1.png")
	await frame()
	var still2 := shot("fp-still-2.png")
	if flames: flames.visible = true
	c.pcombat.rig.visible = true
	if still_fire: still_fire.set_meta("flicker", flick)
	for e in sway_mats: (e[0] as ShaderMaterial).set_shader_parameter("sway_speed", e[1])
	check(changed_pixels(still1, still2) == 0, "grain off: an unchanged view captures identically (%d changed)" % changed_pixels(still1, still2))
	check(stats.max - stats.min > 0.15, "first-person view has real contrast (%.2f..%.2f)" % [stats.min, stats.max])
	# The E-rank spells with the finalized Rank E effects [S-09]: each page's effect from its own
	# gameplay hook, the INT and DOUBLE seals by the right shoulder, and a beam that follows the
	# player (seen from a side camera after a 3 m step). Burn: a tap's blast against a full one's.
	var pcs: Node3D = c.pcombat
	var es: RefCounted = c.espells
	var fxp: RefCounted = es.fx
	c.park_enemies()
	place(c, field(c), 0.0)
	await frame()
	var calm := shot("fp-spell-calm.png")
	var now_r: float = c.session.run.time
	var settle := func(n: int) -> void:
		for i in n:
			c.publish(1.0 / 60.0)
			await frame()
	# A Sprite 9 m ahead to aim at (COUT, CIN, CHAR, CONST, VARIABLE).
	var foe: CharacterBody3D = c.enemies["sprite_1"]
	c.park_enemies(["sprite_1"])
	foe.reset_to(c.player.global_position + pcs.aim_dir() * 9.0, 180.0)
	foe.inert = true
	foe.visible = true
	await settle.call(2)
	var ref := shot("fp-rank-e-ref.png") # the target in view, no effect: each effect is judged against this
	var shots := {}
	# CH-01: each character's wand in first person [Sir, 2026-11-29]. Mounted directly: a settings
	# change would re-apply the graphics this runner set up (the setting's path is a Simulation check).
	for who in ["wizard", "wizardess"]:
		pcs.wand.set_character(who)
		await settle.call(3)
		shot("fp-wand-%s.png" % who)
	check(pcs.wand.character == "wizardess" and pcs.wand.mounted.find_child("Violet pearl", true, false) != null, "each character's wand renders in first person")
	pcs.wand.set_character(c.session.settings.character)
	await settle.call(2)
	# CH-01 stage 3: the pause menu's Switch, live and greyed out with the reason; the Character tab.
	var swm: CanvasLayer = c.pause_menu
	swm.open()
	await frame()
	shot("ui-pause-switch.png")
	c.director.in_combat = true
	swm.refresh_switch()
	await frame()
	shot("ui-pause-switch-blocked.png")
	swm._on("settings")
	swm.panel.show_tab("character")
	await frame()
	shot("ui-settings-character-blocked.png")
	check(swm.buttons.switch.disabled and swm.panel.switch_button.disabled, "the Switch options render greyed out in combat")
	c.director.reset()
	swm.panel.close()
	swm.close()
	await frame()
	# MAIN FUNCTION: rings and spires rise round the player's feet on combat entry (looking down at them).
	c.player.pitch = deg_to_rad(-50.0)
	c.player.apply_look()
	await settle.call(2)
	var ref_down := shot("fp-rank-e-ref-down.png")
	fxp.main_enter()
	await settle.call(30)
	shots["main_function"] = shot("fp-rank-e-main.png")
	var main_drawn: bool = distinct(ref_down, shots["main_function"])
	c.player.pitch = 0.0
	c.player.apply_look()
	await settle.call(2)
	# COUT: the pulse rides the real shot, then the eye opens where it lands.
	es._cout(pcs.loadout.spell_2, "spell_2", {"lmb": true, "rmb": false, "lmb_edge": true, "rmb_edge": false, "lmb_up": false, "rmb_up": false}, now_r)
	for i in 50:
		c.projectiles.tick(1.0 / 60.0, now_r + i / 60.0, {"targets": c.combat_targets(), "ray": c.world_ray, "los": c.clear_line})
		c.publish(1.0 / 60.0)
		await frame()
	shots["cout_revelation"] = shot("fp-rank-e-cout.png")
	# CIN: a Scorch in flight, held on its projectile.
	var sc: Dictionary = es.scorch(now_r)
	for i in 30:
		c.projectiles.tick(1.0 / 60.0, now_r + i / 60.0, {"targets": [], "ray": c.world_ray, "los": c.clear_line})
		c.publish(1.0 / 60.0)
		await frame()
	shots["scorch_and_burn"] = shot("fp-rank-e-cin.png")
	c.projectiles.reset()
	# Retro VFX Phase 1 [2026-11-29]: the Scorch and the charged Burn hitting the Sprite in the fog,
	# every frame captured (retro-cin-###.png, made into the GIF), real-time so hitstop shows.
	var tg := func() -> Dictionary: return {"targets": c.combat_targets(), "ray": c.world_ray, "los": c.clear_line}
	var rseq := {"n": 0} # a dict: lambdas capture ints by value
	var rgrab := func(n: int, fly: bool) -> void:
		for i in n:
			var t: float = c.session.run.time
			if fly: c.projectiles.tick(1.0 / 60.0, t, tg.call())
			c.session.run.time = t + 1.0 / 60.0 * Engine.time_scale
			c.publish(1.0 / 60.0)
			await frame()
			rseq.f = int(rseq.get("f", 0)) + 1
			if rseq.f % 2 == 0: # every other frame: the Render suite's 120 s budget
				shot("retro-cin-%03d.png" % rseq.n)
				rseq.n += 1
	c.retro.reset() # COUT's earlier pulse (its sigil and scan dome) does not linger into this capture
	c.retro.counts.clear()
	foe.inert = true
	var foe_hp0: float = foe.health.max_hp
	foe.health.max_hp = 1e6 # it stands through both blasts and the Burn
	foe.health.reset()
	es.scorch(c.session.run.time)
	await rgrab.call(50, true)
	es.cin_charge_start = c.session.run.time - 0.6 * float(es.CIN.charge_s) # a 60% charge building at the tip
	await rgrab.call(16, false)
	es.cin_charge_start = c.session.run.time - float(es.CIN.charge_s)
	await rgrab.call(4, false)
	pcs.mp = 100.0
	pcs.special_ready = 0.0
	es.burn_release("spell_1", c.session.run.time)
	await rgrab.call(70, true)
	var rcnt: Dictionary = c.retro.counts
	check(int(rcnt.get("impact", 0)) == 2 and int(rcnt.get("charge", 0)) == 1 and int(rcnt.get("hit_flash", 0)) >= 1, "retro Scorch and Burn in the fog: both hit, the charge shown, the Sprite flashes %s (%d frames)" % [str(rcnt), rseq.n])
	c.retro.reset()
	c.projectiles.reset()
	c.vfx.reset() # its scorch decals would sit in the later shots
	foe.health.max_hp = foe_hp0
	foe.health.reset()
	if c.effects.has_method("clear_target"): c.effects.clear_target("sprite_1")
	# Retro VFX Phase 2 [2026-11-29]: COUT, INT (clicks 1-5, the lock-in, the ready-up, a beam),
	# DOUBLE (levels 1-5, the Strike) and CONST (the tether, then the latch snapping), driven through
	# ESpells.drive frame by frame in the fog; every frame captured as retro2-<spell>-###.png.
	var gpages = c.session.grimoire
	var unlocked_was: Array = c.session.meta.unlocked.duplicate() # restored after: later checks read the locks
	for id in ["double_initialized_strike", "const_life_drain"]: c.session.meta.unlock(id)
	var st2: RefCounted = c.session.settings
	var inf_was: bool = st2.infinite_mana
	st2.infinite_mana = true # no MP or cooldown gates between the captures
	var hp2: float = foe.health.max_hp
	foe.health.max_hp = 1e7
	foe.health.reset()
	foe.inert = true
	c.retro.reset()
	c.retro.counts.clear()
	var seq2 := {"n": 0, "tag": ""}
	# The seals sit off to the side [Sir, 2026-11-29]: the crosshair (the screen centre) stays outside
	# each circle in every phase. margins: "<kind>:<phase>" -> the smallest gap in px (circle edge to centre).
	var margins := {}
	var probe := func() -> void:
		var cam: Camera3D = c.player.camera
		var mid: Vector2 = cam.get_viewport().get_visible_rect().size * 0.5
		for page in ["int_initialized_blast", "double_initialized_strike"]:
			var sn: Node3D = fxp._one.get(page)
			if sn == null or not bool(sn.playing) or sn.last_center == Vector3.INF or cam.is_position_behind(sn.last_center): continue
			var spx: Vector2 = cam.unproject_position(sn.last_center)
			var rpx: float = spx.distance_to(cam.unproject_position(sn.last_center + cam.global_basis.x * float(sn.last_radius)))
			var ph: String = String(es.int_state.get("phase", "")) if page.begins_with("int") else String(es.dbl.get("phase", ""))
			var key := "%s:%s" % [page.substr(0, 3), ph if ph != "" else "outro"]
			margins[key] = minf(float(margins.get(key, INF)), spx.distance_to(mid) - rpx)
	var inp := func(l: bool, edge: bool) -> Dictionary: return {"lmb": l, "rmb": false, "lmb_edge": edge, "rmb_edge": false, "lmb_up": false, "rmb_up": false}
	var drive := func(slot: String, n: int, press: Callable, every := 1) -> void:
		for i in n:
			var t: float = c.session.run.time
			var pr: Array = press.call(i)
			es.drive(pcs.loadout.get(slot), slot, inp.call(bool(pr[0]), bool(pr[1])), t, 1.0 / 60.0)
			es.tick(1.0 / 60.0, t)
			c.projectiles.tick(1.0 / 60.0, t, tg.call())
			c.session.run.time = t + 1.0 / 60.0
			c.publish(1.0 / 60.0)
			await frame()
			probe.call()
			if i % every == 0:
				shot("retro2-%s-%03d.png" % [seq2.tag, seq2.n])
				seq2.n += 1
	var open := func(slot: String, id: String) -> void:
		pcs.equip(slot, gpages.page(id))
		pcs.active = ["spell_1", "spell_2", "spell_3", "spell_4"].find(slot)
		pcs._sync_page()
	# COUT: the pulse to the Sprite, the 4 m reveal and its marker.
	open.call("spell_2", "cout_revelation")
	seq2.tag = "cout"; seq2.n = 0
	await drive.call("spell_2", 60, func(i): return [i == 0, i == 0], 2)
	# INT: the opening click, five beam clicks (8 frames apart), the 1 s ready-up, then one beam.
	open.call("spell_3", "int_initialized_blast")
	seq2.tag = "int"; seq2.n = 0
	await drive.call("spell_3", 104, func(i): return [i % 8 == 0 and i <= 40, i % 8 == 0 and i <= 40], 2)
	await drive.call("spell_3", 130, func(i): return [i < 6, i == 0], 3)
	es.int_state = {}
	fxp.seal_close("int_initialized_blast")
	await settle.call(30)
	# DOUBLE: levels 1-5, the ready-up, the Strike (every 2nd frame of its 6 s).
	open.call("spell_4", "double_initialized_strike")
	seq2.tag = "double"; seq2.n = 0
	await drive.call("spell_4", 104, func(i): return [i % 8 == 0 and i <= 32, i % 8 == 0 and i <= 32], 2)
	await drive.call("spell_4", 380, func(i): return [i < 6, i == 0], 4)
	es.dbl = {}
	fxp.seal_close("double_initialized_strike")
	await settle.call(30)
	# CONST: the drain held on the Sprite, then the Sprite pulled out of range: the latch snaps.
	var clear := ["int:init", "int:prep", "int:blast", "dou:init", "dou:prep", "dou:ready", "dou:strike"].all(func(k): return margins.has(k) and float(margins[k]) > 0.0)
	check(clear, "the INT and DOUBLE circles never cover the crosshair: smallest gap per phase (px) %s" % str(margins))
	open.call("spell_4", "const_life_drain")
	var foe_home: Vector3 = foe.global_position
	foe.global_position = c.player.global_position + pcs.aim_dir() * 11.5 # CONST must read at 12 m in the fog [Sir]
	await settle.call(2)
	seq2.tag = "const"; seq2.n = 0
	await drive.call("spell_4", 80, func(i): return [true, i == 0], 2)
	# The vein reaches the enemy's chest at 12 m, at least 4 px wide on screen [Sir, 2026-11-29].
	var cfx: Node = c.retro.code
	var chest: Vector3 = foe.global_position + Vector3(0, 1.0, 0)
	var cam3: Camera3D = c.player.camera
	var cdist: float = chest.distance_to(cam3.global_position)
	var px_per_m: float = cam3.get_viewport().get_visible_rect().size.y / (2.0 * cdist * tan(deg_to_rad(cam3.fov) * 0.5))
	var vein_px: float = 2.0 * float(cfx.CONST_FX.width) * cdist * px_per_m
	check(bool(cfx._tether.latch.visible) and (cfx._tether.latch.global_position as Vector3).distance_to(chest) < 0.05 and vein_px >= 4.0 and cdist > 10.5, "CONST vein runs wand to chest at %.1f m, %.1f px wide at the enemy, with the latch glow on its chest" % [cdist, vein_px])
	var foe_at: Vector3 = foe.global_position
	foe.global_position = foe_at + pcs.aim_dir() * 20.0 # out of CONST's 12 m: the latch breaks
	await drive.call("spell_4", 24, func(i): return [true, false], 2)
	foe.global_position = foe_home
	var rc2: Dictionary = c.retro.counts
	check(int(rc2.get("cout_burst", 0)) == 1 and int(rc2.get("reveal_marker", 0)) >= 1 and int(rc2.get("click", 0)) == 10 and int(rc2.get("lock_in", 0)) == 2 and int(rc2.get("beam_int", 0)) >= 1 and int(rc2.get("beam_double", 0)) == 1 and int(rc2.get("end_cap", 0)) >= 2 and int(rc2.get("double_tick", 0)) == 6 and int(rc2.get("pierce", 0)) >= 2 and int(rc2.get("heal_pulse", 0)) >= 4 and int(rc2.get("snap", 0)) == 1,
		"retro Phase 2 in the fog: COUT's reveal and marker, 10 clicks and 2 lock-ins, the INT beam and the Strike (6 pulses) with end caps and pierce sparks, CONST's heal pulses and snap %s" % str(rc2))
	es.drain_target = ""
	es.drain_mode = ""
	open.call("spell_2", "cout_revelation")
	open.call("spell_3", "int_initialized_blast")
	pcs.equip("spell_4", null)
	pcs.active = 0
	pcs._sync_page()
	st2.infinite_mana = inf_was
	c.session.meta.unlocked = unlocked_was
	c.session.meta.save()
	foe.health.max_hp = hp2
	foe.health.reset()
	c.retro.reset()
	c.projectiles.reset()
	c.vfx.reset()
	if c.effects.has_method("clear_target"): c.effects.clear_target("sprite_1")
	# VARIABLE: motes from the fallen hostile to the player.
	fxp.variable_bank(foe.global_position)
	await settle.call(25)
	shots["variable_medical_reserve"] = shot("fp-rank-e-variable.png")
	# BOOL: the lattice dome round the player.
	es.barrier_hp = es.barrier_max(now_r)
	es.barrier_on = true
	fxp.barrier(true)
	await settle.call(20)
	shots["bool_barrier"] = shot("fp-rank-e-bool.png")
	es.barrier_on = false
	fxp.barrier(false)
	# CHAR: the rune with the target's initial.
	fxp.rune("sprite_1", "B")
	await settle.call(50)
	shots["char_rune_amplification"] = shot("fp-rank-e-char.png")
	# STRING: the chain round the field's 6 m.
	es._field_ids += 1
	es.fields.append({"id": es._field_ids, "pos": c.player.global_position, "until": now_r + 60.0, "cursed": {}})
	fxp.field_start(es.fields[-1])
	await settle.call(30)
	shots["string_curse_of_ra"] = shot("fp-rank-e-string.png")
	# [playtest S-09] the field is centred on the player and moves with them: 5 m to the right, looking down at it.
	var go_r: Vector3 = pcs.aim_dir().cross(Vector3.UP).normalized()
	var p_before: Vector3 = c.player.global_position
	c.player.global_position += go_r * 5.0
	c.player.pitch = deg_to_rad(-55.0)
	c.player.apply_look()
	es._tick_string(now_r)
	await settle.call(10)
	var moved_shot := shot("fp-string-moved.png")
	check((es.fields[0].pos as Vector3).distance_to(c.player.global_position) < 0.01 and distinct(shots["string_curse_of_ra"], moved_shot), "the Curse of Ra field moved with the player (captured 5 m on)")
	c.player.global_position = p_before
	c.player.pitch = 0.0
	c.player.apply_look()
	es.fields.clear()
	# CONST: the tether from the target to the wand.
	es.drain_mode = "drain" # the latch the presenter follows
	es.drain_target = "sprite_1"
	fxp.drain("drain", "sprite_1")
	await settle.call(20)
	shots["const_life_drain"] = shot("fp-rank-e-const.png")
	es.drain_mode = ""
	es.drain_target = ""
	fxp.drain("", "")
	await settle.call(2)
	var drawn: Array = shots.keys().filter(func(k): return (main_drawn if k == "main_function" else distinct(ref, shots[k])))
	check(drawn.size() == 8, "all eight base Rank E effects are drawn from their gameplay hooks (%d of 8: %s)" % [drawn.size(), str(shots.keys().filter(func(k): return not k in drawn))])

	# INT and DOUBLE: the seal forms by the right shoulder (0.55 s), then the beam.
	c.park_enemies()
	await frame()
	fxp.seal_form("int_initialized_blast")
	await settle.call(10)
	var formed := func(page: String) -> void: # the seal takes 0.55 s of its own clock to form; a release before that is ignored
		for i in 240:
			var sn: Node3D = fxp._one.get(page)
			if sn == null or float(sn.age) >= 0.65: return
			await settle.call(1)
	await formed.call("int_initialized_blast")
	var int_seal := shot("fp-int-seal.png")
	es.int_state = {"phase": "blast", "slot": "spell_3", "page": pcs.loadout.spell_3, "start": now_r, "beams": 3, "left": 3, "ready_at": now_r, "blast_start": now_r, "beam": {}}
	es._fire_beam(now_r)
	fxp.seal_release("int_initialized_blast")
	await settle.call(4)
	var int_shot := shot("fp-int-beam.png")
	var int_o: Vector3 = es.int_state.beam.origin
	es.int_state = {}
	fxp.seal_close("int_initialized_blast")
	await settle.call(25)
	es.dbl = {"phase": "ready", "slot": "spell_4", "page": pcs.loadout.spell_3, "start": now_r, "level": 5, "spent": 90.0}
	fxp.seal_form("double_initialized_strike")
	await formed.call("double_initialized_strike")
	var dbl_seal := shot("fp-double-seal.png")
	es._double_fire(now_r)
	await settle.call(10)
	var dbl_shot := shot("fp-double-strike.png")
	var sh_o: Vector3 = c.player.camera.global_transform * es.BEAM_SHOULDER
	check(int_o.distance_to(sh_o) < 0.01 and (es.dbl.origin as Vector3).distance_to(sh_o) < 0.01, "INT's beam and DOUBLE's Strike leave beside the right shoulder along the aim (captured)")
	check(distinct(calm, int_seal) and distinct(int_seal, int_shot) and distinct(calm, dbl_seal) and distinct(dbl_seal, dbl_shot), "the INT and DOUBLE seals form by the shoulder and their beams fire")
	# The beam follows the player [Sir's playtest]: step 3 m right mid-Strike; a side camera sees it.
	var side: Vector3 = pcs.aim_dir().cross(Vector3.UP).normalized()
	c.player.global_position += side * 3.0
	es._follow(es.dbl, float(es.DOUBLE.length))
	await settle.call(3)
	# The game draws through a low-res layer that copies the player camera each frame, so the side
	# view moves the player camera itself for this one shot (the beam keeps the shoulder ray it had).
	var side_cam: Camera3D = c.player.camera
	var side_local: Transform3D = side_cam.transform
	var keep_o: Vector3 = es.dbl.origin
	var keep_d: Vector3 = es.dbl.dir
	var from_side: Vector3 = c.player.global_position + side * 9.0 + pcs.aim_dir() * 6.0 + Vector3(0, 3.0, 0)
	side_cam.global_transform = Transform3D(Basis.looking_at((c.player.global_position + pcs.aim_dir() * 6.0 + Vector3(0, 1.4, 0)) - from_side, Vector3.UP), from_side)
	var seal_n: Node3D = fxp._one.get("double_initialized_strike")
	if seal_n: seal_n.auto_tick = false # held as it was: its centre follows the aim camera, which is moved for the view
	es.dbl.origin = keep_o
	es.dbl.dir = keep_d
	await frame()
	await frame()
	var follow_shot := shot("fp-beam-follow-side.png")
	side_cam.transform = side_local
	if seal_n: seal_n.auto_tick = true
	check((es.dbl.origin as Vector3).distance_to(sh_o + side * 3.0) < 0.05 and distinct(dbl_shot, follow_shot), "after a 3 m step the Strike leaves the new shoulder position (side view)")
	es.dbl = {}
	fxp.seal_close("double_initialized_strike")
	c.player.global_position -= side * 3.0
	await settle.call(25)
	for i in 90: # the seal's outro (0.5 s, beam polish) plays out before the Burn shots
		if seal_n == null or not is_instance_valid(seal_n) or not bool(seal_n.playing): break
		await settle.call(1)

	# CIN's Burn [playtest, 2026-11-28]: a tap's blast (3 m) against a full charge's (6 m), 20 m ahead.
	var ahead: Vector3 = c.player.global_position + pcs.aim_dir() * 20.0 + Vector3(0, 1.0, 0)
	c.projectiles._burst(ahead, "special", c.session.run.time, 3.0)
	for i in 6: await frame()
	var tap_shot := shot("fp-burn-tap.png")
	c.vfx.reset()
	c.projectiles.reset()
	c.publish(0.0)
	await frame()
	c.projectiles._burst(ahead, "special", c.session.run.time, 6.0)
	for i in 6: await frame()
	var full_shot := shot("fp-burn-full.png")
	c.vfx.reset()
	c.projectiles.reset()
	c.publish(0.0)
	check(changed_pixels(calm, full_shot) > changed_pixels(calm, tap_shot), "a full Burn's blast is drawn bigger than a tap's (%d vs %d samples change)" % [changed_pixels(calm, full_shot), changed_pixels(calm, tap_shot)])
	c.park_enemies()

	# The Training Field [2026-11-14]: the portal beside the camp, then the daytime field.
	var tfield: Node3D = c.training
	var TFs = tfield.get_script()
	c.park_enemies()
	place(c, TFs.FOREST_PORTAL + Vector3(-6, 0, 0), -90.0) # in the camp, facing east at the portal
	await frame()
	await frame()
	var portal_shot := shot("fp-portal.png")
	var night_l := luma(portal_shot, 0.6)
	tfield.enter()
	var views := [["fp-field-arrival.png", TFs.ARRIVE, 0.0, 0.0], ["fp-field-dummies.png", Vector3(50, 0, 188), 0.0, -3.0],
		["fp-field-range.png", Vector3(150, 0, 192), 0.0, 2.0], ["fp-field-rocks.png", Vector3(165, 0, 60), 0.0, 8.0],
		["fp-field-drills.png", Vector3(65, 0, 100), 0.0, 5.0], ["fp-field-cluster.png", TFs.CLUSTER_AT + Vector3(0, 0, 13), 0.0, -6.0]]
	var day_l := 0.0
	for v in views:
		place(c, TFs.ORIGIN + v[1], v[2], v[3])
		await frame()
		await frame()
		var img := shot(v[0])
		if v[0] == "fp-field-arrival.png": day_l = luma(img, 0.6)
	tfield.leave()
	c.park_enemies()
	check(day_l > night_l + 0.1, "the Training Field is in daylight (view luma %.3f, the forest at night %.3f)" % [day_l, night_l])

	# Phase 4: a lost page is a Fantasy Props scroll, glowing on the forest floor (Map 1: lying in its chunk).
	var qs: Vector3 = field(c) + Vector3(0, 0, -6)
	var dropped_id: String = c.drop_page(qs)
	place(c, qs + Vector3(0, 0, 1.6), 0.0, -30.0)
	await frame()
	var page_shot := shot("fp-page-scroll.png")
	var pg_node: Node3D = c.page_pickups[dropped_id]
	pg_node.visible = false
	await frame()
	var no_page := shot("fp-page-hidden.png")
	pg_node.visible = true
	check(distinct(page_shot, no_page), "a lost page (the scroll) is visible on the forest floor")
	c.notices.clear() # the sky check below reads the screen
	# The Silent Hill 2 night [graphics direction 2026-11-20]: no sky; looking up shows
	# only the fog's colour (no void, no band, no stars).
	place(c, field(c), 0.0, 80.0)
	c.pcombat.rig.visible = false # the held book's parchment is not the sky
	await frame()
	var sky_shot := shot("fp-sky.png")
	c.pcombat.rig.visible = true
	var lo_l := 1.0
	var hi_l := 0.0
	var bright := 0
	for y in range(sky_shot.get_height() / 9, sky_shot.get_height() / 2, 4): # overhead, below the HUD bars
		for x in range(sky_shot.get_width() / 3, sky_shot.get_width() * 2 / 3, 4):
			var lm: float = sky_shot.get_pixel(x, y).get_luminance()
			lo_l = minf(lo_l, lm)
			hi_l = maxf(hi_l, lm)
			if lm > 0.5: bright += 1
	check(bright == 0 and hi_l - lo_l < 0.06 and luma(sky_shot, 0.3) > 0.03 and luma(sky_shot, 0.3) < 0.2, "overhead: one flat fog colour, no stars or void (luma %.3f, spread %.3f)" % [luma(sky_shot, 0.3), hi_l - lo_l])
	# Fog and background are one colour: a wall at 35 m (past the 30 m fog end, inside the 40 m far clip) vanishes.
	place(c, field(c), 0.0, 0.0)
	var flames_f: Node3D = c.find_child("CampFlames", true, false)
	if flames_f: flames_f.visible = false # the flames and the book's live ink animate between shots
	c.pcombat.rig.visible = false
	await frame()
	var no_wall := shot("fp-fog-open.png")
	await frame()
	var still_base: int = changed_pixels(no_wall, shot("fp-fog-open-2.png")) # the grass sways between frames
	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(60, 30, 1)
	wall.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.9, 0.85, 0.7)
	wall.material_override = wmat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # its shadow on the near ground is not what is measured
	c.add_child(wall)
	wall.global_position = c.player.camera.global_position + (-c.player.camera.global_transform.basis.z) * 35.0
	await frame()
	var with_wall := shot("fp-fog-wall.png")
	wall.global_position = c.player.camera.global_position + (-c.player.camera.global_transform.basis.z) * 12.0
	await frame()
	var near_wall := shot("fp-fog-wall-near.png")
	wall.queue_free()
	if flames_f: flames_f.visible = true
	c.pcombat.rig.visible = true
	check(changed_pixels(no_wall, with_wall) <= still_base + changed_pixels(no_wall, near_wall) / 16 and changed_pixels(no_wall, near_wall) > still_base + 40, "the fog is opaque by 30 m and matches the background: a wall at 35 m changes no more than two still frames do (%d vs %d), at 12 m it shows (%d)" % [changed_pixels(no_wall, with_wall), still_base, changed_pixels(no_wall, near_wall)])
	check(is_equal_approx(c.player.camera.far, c.ArtDirection.FAR_CLIP) and env_r.background_color.is_equal_approx(env_r.fog_light_color) and env_r.sky == null and env_r.tonemap_mode == Environment.TONE_MAPPER_LINEAR, "far clip 40 m, background = fog colour, no sky, linear tonemap")
	# Native resolution: the pixel view and the 16-bit dither are gone; grain, desaturation, vignette stay.
	var lo: CanvasLayer = c.lofi
	var full := Vector2i(get_viewport().get_visible_rect().size)
	check(lo.viewport.size == full and not c.art.post.shader.code.contains("colour16") and not c.art.post.shader.code.contains("low_res") and c.art.post.shader.code.contains("uniform float saturation = 0.7") and not lo.grain.visible, "the world renders at native resolution %s; post = grain, 30%% desaturation, vignette" % lo.viewport.size)
	# Map 1's look [layout pass §1-§3]: the field all grass and a few rocks, bamboo
	# culms along the pathways; near, mid and far, fading into the fog.
	var ch1: Dictionary = c.map1.chunk if not c.map1.chunk.is_empty() else c.map1.next_chunk
	var tile0: Node3D = ch1.tiles[Vector2i.ZERO]
	var grass_mm: Array = tile0.find_children("*", "MultiMeshInstance3D", true, false).filter(func(g): return ch1.grass.values().has((g as MultiMeshInstance3D).multimesh))
	var bamboo_mm: Array = c.map1.find_children("*Bamboo*", "MultiMeshInstance3D", true, false)
	var cards := 0
	for g in grass_mm: cards += (g as MultiMeshInstance3D).multimesh.instance_count
	check(ch1.layout.trees.is_empty() and cards > 15000 and not bamboo_mm.is_empty() and ch1.layout.rocks.size() >= 6, "Map 1: the field is grass (%d cards a tile) and %d rocks, no trees; bamboo culms along the pathways" % [cards, ch1.layout.rocks.size()])
	var rk0: Array = ch1.layout.rocks[0]
	var tree_at: Vector3 = (ch1.centre as Vector3) + Vector3(rk0[0], 0, rk0[1]) # a rock: the field's only cover
	var lums := []
	for dist in [4.0, 14.0, 26.0]:
		var stand: Vector3 = tree_at + Vector3(0, 0, dist)
		stand.y = c.map1.height_at(Vector2(stand.x, stand.z))
		place(c, stand, 0.0, 8.0)
		c.pcombat.rig.visible = false
		await frame()
		var img := shot("fp-forest-%s.png" % ("near" if dist < 5.0 else ("mid" if dist < 20.0 else "far")))
		c.pcombat.rig.visible = true
		lums.append(luma(img, 0.4))
	check(lums.size() == 3 and lums[0] != lums[2], "the forest near / mid / far, the trees fading into the fog (luma %s)" % str(lums))
	for checked_hostile in c.enemies.values():
		check(checked_hostile.find_child("EyeL", true, false) == null and checked_hostile.find_child("EyeR", true, false) == null, "%s uses model eyes only" % checked_hostile.enemy_id)
	# The wand light: a warm ~15 m cone ahead and a soft glow at the tip.
	var lamp: SpotLight3D = c.pcombat.wand.lamp
	place(c, tree_at + Vector3(0, 0, 1.8 + float(rk0[3]) * 0.5), 0.0, -12.0) # Map 1: a rock close ahead
	await frame()
	var lamp_on := shot("fp-wand-light.png")
	lamp.visible = false
	c.pcombat.wand.glow.visible = false
	await frame()
	var lamp_off := shot("fp-wand-light-off.png")
	lamp.visible = true
	c.pcombat.wand.glow.visible = true
	check(lamp != null and is_equal_approx(lamp.spot_range, 15.0) and lamp.light_color.r > lamp.light_color.b and luma(lamp_on, 0.5) > luma(lamp_off, 0.5) + 0.004, "the wand light: a warm 15 m cone and tip glow light the trees ahead (%.3f lit, %.3f off)" % [luma(lamp_on, 0.5), luma(lamp_off, 0.5)])
	c.park_enemies()
	place(c, c.spawn.at, 0.0, 0.0)
	await frame()
	check(lo.camera.global_transform.is_equal_approx(c.player.camera.global_transform) and get_viewport().disable_3d, "view camera mirrors the player camera; root 3D off")
	var art_layers: Array = c.art.find_children("*", "CanvasLayer", true, false).map(func(l): return l.layer)
	check(art_layers.size() == 1 and art_layers[0] > lo.layer and art_layers[0] < c.hud.layer and c.hud.layer < c.grimoire_panel.layer, "post layer %s sits above the world (%d) and below the HUD (%d) and panels" % [art_layers, lo.layer, c.hud.layer])
	var sunl: DirectionalLight3D = c.find_children("*", "DirectionalLight3D", true, false)[0]
	check(sunl.light_energy < 0.5 and c.lamps.size() == 1 and c.lamps[0].name == "CampFire", "night grade: weak moon (%.2f), the campfire the one practical light" % sunl.light_energy)
	# The campfire lights the camp: facing it, the view is brighter with it lit.
	var fire_l: OmniLight3D = c.lamps[0]
	place(c, c.spawn.at, 0.0, -12.0)
	await frame()
	var lit := shot("fp-campfire.png")
	fire_l.visible = false
	await frame()
	var dark := shot("fp-campfire-out.png")
	fire_l.visible = true
	check(luma(lit) > luma(dark) + 0.01, "the campfire lights the camp (%.3f lit, %.3f out)" % [luma(lit), luma(dark)])

	# Crouch lowers the eye: the same view shifts.
	place(c, c.spawn.at, 0.0)
	await frame()
	var stand := shot("fp-stand.png")
	c.player.crouching = true
	c.player._apply_height(c.player.CROUCH_HEIGHT)
	await frame()
	var low := shot("fp-crouch.png")
	check(absf(c.player.eye_position().y - 0.78) < 0.02 and distinct(stand, low), "crouched eye at 0.78 m (0.9 m hitbox [spec]) and the view drops")
	c.session.restart()

	# P3: the Blighted Sprite is a realistic-proportion body that animates (not a T-pose).
	c.park_enemies(["sprite_1"]) # one still Sprite in front of the camera
	var sh: CharacterBody3D = c.enemies["sprite_1"]
	place(c, sh.global_position + Vector3(0, 0, -2.4), 180.0, -8.0) # 2.4 m north of it, facing it
	await frame()
	var with_enemy := shot("fp-sprite.png")
	sh.visible = false
	await frame()
	var without := shot("fp-sprite-hidden.png")
	sh.visible = true
	check(distinct(with_enemy, without), "Blighted Sprite visible in the forest")
	# Its HP bar shows once it is hurt [spec P3].
	sh.health.apply(preload("res://scripts/combat/damage_packet.gd").new(95001, "test", "player", 40.0, "blast"), c.session.run.time)
	await frame()
	var hurt := shot("fp-sprite-hp-bar.png")
	check(sh.hp_bar.visible and changed_pixels(with_enemy, hurt) >= 4, "a hurt Sprite shows its HP bar (%d changed samples)" % changed_pixels(with_enemy, hurt))
	sh.health.reset()
	var sk: Skeleton3D = sh.model.find_children("*", "Skeleton3D", true, false)[0]
	var bone := sk.find_bone("pelvis")
	sh.anim.play("walk")
	sh.anim.seek(0.1, true)
	var p1 := sk.get_bone_pose_position(bone)
	sh.anim.seek(0.4, true)
	var p2 := sk.get_bone_pose_position(bone)
	check(bone >= 0 and not p1.is_equal_approx(p2), "the approved walk clip drives the body skeleton")
	# Asset swap 2026-11-24: the approved GLB replaces the Quaternius body and its
	# violet skin tint; every surface is nearest-filtered like the rest of the game.
	var skin: BaseMaterial3D = OutfitBuilderRef.body_mesh(sh.model).get_surface_override_material(0)
	check(skin != null and skin.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST, "the Sprite wears the approved model's nearest-filtered skin (%s)" % sh.model.name)
	await frame()
	shot("fp-sprite-run.png")
	c.session.restart()

	# Map 1 views, as the player first sees them [spec §1-§3].
	c.park_enemies()
	place(c, c.spawn.at, 0.0, 0.0) # the camp, facing the forest entrance
	c._map1_step(0.0, c.session.run.time) # the camp's own light fog (the runner does not step the world)
	for i in 3: await frame()
	var to_forest := shot("fp-m1-camp-forest.png")
	place(c, c.spawn.at, 180.0, -6.0) # behind the camp: the path down to the town in the valley
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var to_town := shot("fp-m1-camp-town.png")
	var town_n: Node3D = c.map1.get_node_or_null("Town")
	var houses: Array = (town_n.find_children("house_*", "Node3D", false, false) + town_n.find_children("Keep", "Node3D", false, false)) if town_n else []
	for h in houses: h.visible = false
	await frame()
	var no_town := shot("fp-m1-camp-town-hidden.png")
	for h in houses: h.visible = true
	check(distinct(to_forest, to_town) and exact_diff(to_town, no_town) > 20, "the camp: the forest entrance ahead, the town's houses in view in the valley behind (%d samples)" % exact_diff(to_town, no_town))
	var pw0: Dictionary = c.map1.pathways[0]
	var pw_at: Vector3 = c.map1.path_point(pw0.pts, 12.0)
	place(c, pw_at, 0.0, 0.0) # Pathway #0, lined with bamboo
	for i in 3: await frame()
	c._map1_step(0.0, c.session.run.time)
	shot("fp-m1-pathway.png")
	# The sharpest seeded bend of Pathway #0: no sky through the bamboo, no stems in the lane.
	var bend_i := 1
	var bend_x := 0.0
	var in_fog: float = c.map1.CAMP_FOG_BLEND_M + 3.0 # past the camp's long view: in the pathway's own 20 m fog
	for i in range(1, pw0.pts.size()):
		var dl: Vector3 = pw0.pts[i] - pw0.pts[i - 1]
		if float(c.map1.path_project(pw0.pts, pw0.pts[i - 1]).along) < in_fog: continue
		if absf(dl.x) > bend_x:
			bend_x = absf(dl.x)
			bend_i = i
	var bd: Vector3 = pw0.pts[bend_i] - pw0.pts[bend_i - 1]
	place(c, pw0.pts[bend_i - 1], rad_to_deg(atan2(-bd.x, -bd.z)), 2.0)
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var bend_shot := shot("fp-m1-bend.png")
	var top_l := luma(bend_shot.get_region(Rect2i(0, 0, bend_shot.get_width(), bend_shot.get_height() / 6)), 1.0)
	check(top_l < 0.2, "the sharpest bend: dark bamboo overhead, no bright sky or curtain through it (top luma %.3f)" % top_l)
	var lane_clear := true
	for st in c.map1.find_children("Bamboo", "MultiMeshInstance3D", true, false):
		var mmb: MultiMesh = (st as MultiMeshInstance3D).multimesh
		for k in range(0, mmb.instance_count, 7):
			var xf: Transform3D = mmb.get_instance_transform(k)
			var up: Vector3 = xf.basis.y # the culm's axis (its length)
			var o: Vector3 = xf.origin - up.normalized() * (up.length() * 0.5 - 0.3 - 1.6) # the stem at eye height
			if float(c.map1.path_project(pw0.pts, o).gap) < c.map1.WALL_OFF: lane_clear = false
	check(lane_clear, "no bamboo stems inside the lane")
	place(c, field(c) + Vector3(0, 0, 20), 0.0, 2.0) # the combat chunk: grass, hills, a few rocks
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	shot("fp-m1-field.png")
	# A crest and a hollow, then the fog moving while standing still [layout pass §4-§5].
	var crest_at: Vector3 = field(c)
	var hollow_at: Vector3 = field(c) + (ch1.hollows[0] as Vector3) * Vector3(1, 0, 1)
	var best := -INF
	for k in 30:
		var q: Vector3 = field(c) + Vector3(-15.0 + k, 0, 0)
		var hq: float = c.map1.height_at(Vector2(q.x, q.z))
		if hq > best:
			best = hq
			crest_at = q
	place(c, crest_at, 90.0, -4.0)
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	shot("fp-m1-crest.png")
	place(c, hollow_at + Vector3(0, 0, 7), 0.0, -2.0)
	c.pcombat.rig.visible = false # the held book's live ink and the wand sway: only the fog may change
	for i in 30:
		c._map1_step(1.0 / 60.0, c.session.run.time)
		await RenderingServer.frame_post_draw
	var fog_a := shot("fp-m1-hollow.png")
	for i in 300:
		c._map1_step(1.0 / 60.0, c.session.run.time)
		await RenderingServer.frame_post_draw
	var fog_b := shot("fp-m1-fog-moved.png")
	c.pcombat.rig.visible = true
	check(changed_pixels(fog_a, fog_b) > 30 and c.map1.fog.sheets_live() > 0, "the fog moves while standing still (%d samples change in 5 s; %d sheets drifting)" % [changed_pixels(fog_a, fog_b), c.map1.fog.sheets_live()])
	# Settings menu: the pause menu and the settings panel draw above the art post layer.
	var pm: CanvasLayer = c.pause_menu
	c._unhandled_key_input(_esc_event())
	await frame()
	var menu_shot := shot("fp-pause-menu.png")
	pm.buttons.settings.pressed.emit()
	await frame()
	var settings_shot := shot("fp-settings.png")
	pm.panel.show_tab("graphics")
	await frame()
	var gfx_shot := shot("fp-settings-graphics.png")
	check(distinct(settings_shot, gfx_shot), "the Settings panel's Graphics tab is drawn")
	pm.panel.show_tab("controls")
	var post_layers: Array = c.art.find_children("*", "CanvasLayer", true, false).map(func(l): return l.layer)
	check(pm.visible and pm.layer > post_layers.max() and pm.panel.layer > pm.layer and distinct(menu_shot, settings_shot), "pause menu (layer %d) and settings panel (%d) drawn above the post layer %s" % [pm.layer, pm.panel.layer, post_layers])
	pm.back(); pm.back()
	await frame()
	c.session.restart()

	# P7 HUD: bars, action bar and mission drawn over the world; the death panel centred.
	c.park_enemies()
	place(c, c.spawn.at, 0.0)
	c.hud.visible = false
	await frame()
	var no_hud := shot("fp-no-hud.png")
	c.hud.visible = true
	c.player.health.hp = 55.0
	c.publish(0.0)
	await frame()
	var with_hud := shot("fp-hud.png")
	var screen := get_viewport().get_visible_rect().size
	var bar_r: Rect2 = c.hud.vitals.panel_rect()
	check(changed_pixels(no_hud, with_hud) >= 10 and Rect2(Vector2.ZERO, screen).encloses(bar_r) and c.hud.find_child("ActionBar", true, false) == null, "the HUD draws on screen: the wand vitals by the wand %s; no loadout bar [2026-11-20]" % bar_r)
	# The wand vitals in each hand [2026-11-29]: reduced resources, both bonuses, the reserve and the shield.
	c.espells.extra_hp = 300.0; c.espells.extra_hp_max = 300.0; c.espells.extra_mp = 50.0; c.espells.extra_mp_max = 50.0
	c.espells.reserve_pct = 0.1
	c.espells.barrier_on = true
	c.espells.barrier_hp = 1400.0
	c.player.health.hp = 685.0
	c.pcombat.mp = 42.0
	for hand in ["right", "left"]:
		c.session.settings.set_value("book_hand", hand)
		c.hud.reset_vitals()
		c.publish(0.0)
		for i in 30: await frame()
		shot("fp-vitals-book-%s.png" % hand)
	var vn: Dictionary = c.hud.vitals.shown_numbers()
	check(vn.hp == 985 and vn.mp == 92 and vn.shield == 1400, "wand vitals in first person: 985 HP, 92 MP and a 1400 shield (%s)" % str(vn))
	# The shield sequence, captured in real time: generation, a surviving hit, a lethal fracture, the break.
	c.espells.extra_hp = 0.0; c.espells.extra_hp_max = 0.0; c.espells.extra_mp = 0.0; c.espells.extra_mp_max = 0.0
	c.espells.reserve_pct = 0.0
	c.espells.barrier_on = false
	c.session.settings.set_value("book_hand", "left") # the wand on the right
	c.player.health.hp = 1000.0
	c.pcombat.mp = 100.0
	c.hud.reset_vitals()
	c.publish(0.0)
	await frame()
	var seq := {"n": 0} # a dictionary: the lambda shares it (a plain int would be copied)
	var grab := func(n: int) -> void:
		for i in n:
			c.publish(0.0)
			await frame()
			shot("vitals-seq-%03d.png" % int(seq.n))
			seq.n = int(seq.n) + 1
	c.espells.barrier_hp = 2000.0
	c.espells.barrier_on = true # generated
	await grab.call(20)
	c.espells.barrier_absorb(760.0) # a surviving hit
	await grab.call(16)
	c.espells.barrier_absorb(5000.0) # lethal: the fracture, then the pieces fall
	await grab.call(34)
	check(int(c.hud.vitals.counts.get("fracture", 0)) == 1, "the shield sequence: one fracture from the lethal hit (%d frames)" % int(seq.n))
	c.player.health.reset()
	c.player.health.reset()
	c.show_death_panel()
	c.death_fall.manual = true
	while c.death_fall.t < 2.3: c.death_fall.step(0.05)
	await frame()
	shot("fp-death-grimoire.png")
	check(c.death_fall.active() and not c.death_panel.visible, "death: the grimoire lies open on the ground, no panel")
	c.death_fall.finish()

	# Fire zones (the base for fireball AOE and Burn) light the floor.
	c.park_enemies()
	place(c, field(c), 0.0)
	c.player.pitch = deg_to_rad(-25.0) # looking down at the floor where the fire goes
	c.player.apply_look()
	await frame()
	var bare := shot("fp-unarmed.png")
	var fire_at: Vector3 = field(c) + Vector3(0, 0, -2)
	fire_at.y = c.map1.height_at(Vector2(fire_at.x, fire_at.z))
	c.hazards._ignite(fire_at, c.session.run.time, {"targets": []})
	c.publish(0.0)
	await frame()
	var fire := shot("fp-fire.png")
	check(luma(fire) > luma(bare) + 0.01, "a fire zone lights the floor (%.3f -> %.3f)" % [luma(bare), luma(fire)])
	c.session.restart()

	# P2: a fireball in flight is drawn and lights its surroundings; a special's burst too.
	c.park_enemies()
	place(c, field(c), 0.0)
	await frame()
	var clear_view := shot("fp-no-fireball.png")
	var cam: Camera3D = c.player.camera
	var fwd := -cam.global_transform.basis.z
	c.projectiles.launch("basic", cam.global_position + fwd * 3.0, fwd, {"damage": 0.0})
	await frame()
	var fb := shot("fp-fireball.png")
	check(distinct(clear_view, fb) and luma(fb) > luma(clear_view) + 0.005, "a basic fireball is drawn ahead (%.3f -> %.3f)" % [luma(clear_view), luma(fb)])
	await frame()
	await frame()
	shot("fp-fireball-trail.png") # the trail behind it
	c.projectiles.reset()
	c.projectiles._burst(cam.global_position + fwd * 6.0 + Vector3(0, -1.2, 0), "special", c.session.run.time)
	await frame()
	var burst := shot("fp-special-burst.png")
	c.projectiles.tick(0.0, c.session.run.time + 0.3, {"targets": []}) # the light flash is over
	c.vfx.tick(c.session.run.time + 0.3)
	await frame()
	var scorch := shot("fp-scorch.png")
	check(c.vfx.live_decals() >= 1 and distinct(clear_view, scorch), "a blast leaves a scorch mark on the ground")
	check(luma(burst) > luma(clear_view) + 0.02, "a special's burst lights the scene (%.3f -> %.3f)" % [luma(clear_view), luma(burst)])
	c.projectiles.reset()
	# The held grimoire [Sir, 2026-11-20]: the book in the right hand and the Ember
	# Wand in the left (default), mirrored by Settings; page 5 is the status page.
	var rig: Node3D = c.pcombat.rig
	c.session.settings.set_value("book_hand", "right")
	c.session.restart() # no spell left in view
	c.park_enemies()
	c.art.set_grain(0.0)
	place(c, field(c), 0.0, 0.0)
	for i in 50: await frame() # the equip lift (0.72 s) settles
	var with_rig := shot("fp-held-right.png")
	rig.visible = false
	await frame()
	var no_rig := shot("fp-held-hidden.png")
	rig.visible = true
	var halves := func(a: Image, b: Image) -> Vector2i: # changed samples in the left and right halves of the lower view
		var out := Vector2i.ZERO
		for y in range(a.get_height() / 3, a.get_height(), 3):
			for x in range(0, a.get_width(), 3):
				if absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance()) < 0.08: continue
				if x < a.get_width() / 2: out.x += 1
				else: out.y += 1
		return out
	var rh: Vector2i = halves.call(with_rig, no_rig)
	var book_px := 0
	for y in range(with_rig.get_height() / 3, with_rig.get_height(), 3):
		for x in range(with_rig.get_width() / 2, with_rig.get_width(), 3):
			var px: Color = with_rig.get_pixel(x, y)
			if px.r > 0.55 and px.g > 0.45 and px.b > 0.3 and px.r > px.b: book_px += 1 # the parchment
	check(rh.x > 30 and rh.y > 30 and book_px > 40 and rig.book.position.x > 0.0 and rig.wand.position.x < 0.0, "the held book is drawn on the right (%d parchment samples), the wand on the left (%d / %d changed samples left / right)" % [book_px, rh.x, rh.y])
	c.session.settings.set_value("book_hand", "left")
	for i in 3: await frame()
	var with_left := shot("fp-held-left.png")
	var left_book := 0
	for y in range(with_left.get_height() / 3, with_left.get_height(), 3):
		for x in range(0, with_left.get_width() / 2, 3):
			var px: Color = with_left.get_pixel(x, y)
			if px.r > 0.55 and px.g > 0.45 and px.b > 0.3 and px.r > px.b: left_book += 1
	check(left_book > 40 and rig.book.position.x < 0.0 and distinct(with_rig, with_left), "Settings mirrors the pair: the book on the left (%d parchment samples)" % left_book)
	c.session.settings.set_value("book_hand", "right")
	c.pcombat.turn_to_page(c.pcombat.STATUS_PAGE, c.session.run.time)
	c.session.run.time += c.pcombat.TURN_S * c.pcombat.flips() + 0.01
	c.pcombat.simulate({}, 0.0, c.session.run.time)
	for i in 4: await frame()
	var status_shot := shot("fp-held-status.png")
	check(c.pcombat.active == c.pcombat.STATUS_PAGE and rig.shown == c.pcombat.STATUS_PAGE and distinct(with_rig, status_shot), "key 5: the book shows the status page")
	c.pcombat.reset()
	for i in 3: await frame()
	c.pcombat.turn_to_page(1, c.session.run.time) # page 1 -> 2: one flip (the leaf over PageFlip1)
	c.session.run.time += c.pcombat.TURN_S * 0.4
	for i in 3: await frame()
	var turn_shot := shot("fp-held-turn.png")
	check(rig.openness == 1.0 and rig.leaf.visible and distinct(with_rig, turn_shot), "mid-turn: the leaf is drawn while the covers remain open")
	c.session.run.time += c.pcombat.TURN_S
	c.pcombat.simulate({}, 0.0, c.session.run.time)
	c.pcombat.reset()
	if c.pcombat.page == null: c.pcombat.equip("spell_1", c.session.grimoire.page("scorch_and_burn")) # Map 1 starts on roster pages [S-01b]: the cast pose needs an attack page
	c.pcombat.cast_basic(c.session.run.time)
	await frame()
	shot("fp-held-cast.png")
	check(rig.wand.glowing(), "a cast lights the wand's tip")
	c.projectiles.reset()
	place(c, field(c), 0.0, -75.0)
	await frame()
	shot("fp-look-down.png")
	check(c.player.get_node_or_null("Body") == null and (rig.wand.find_children("*", "GeometryInstance3D", true, false) + rig.book.find_children("*", "GeometryInstance3D", true, false)).all(func(m): return (m as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF), "no player body; the book and wand cast no shadow")
	c.player.pitch = 0.0
	c.player.apply_look()
	# P5: the Grimoire's View mode [Sir, 2026-11-20]: the held book opened, centred,
	# on the contents; ability pages with their lesson; a jump mid-flip; the lean
	# toward the cursor; the idle inspection's front cover; the Code Assembly.
	c.session.grimoire.find("const_life_drain")
	c.session.handle_action("grimoire")
	var vw: Node = c.grimoire_panel.view
	# Tab [Sir, 2026-11-20]: the held book tucks away, then the View's rises closed
	# from the bottom middle and opens.
	for i in int((vw.TUCK_WAIT_S + vw.RISE_S * 0.3) * 60.0):
		rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for i in 2: await frame()
	shot("fp-grimoire-rise.png")
	check(vw.mode == "equip" and vw.openness < 0.05 and rig.reveal <= 0.0, "Tab: the held book is tucked away and the View's rises closed (openness %.2f)" % vw.openness)
	for i in int(vw.OPEN_TOTAL_S * 60.0): vw.step(1.0 / 60.0)
	for i in 3: await frame()
	var vshot := shot("fp-grimoire-contents.png")
	var scr := Vector2(get_viewport().get_visible_rect().size)
	var parchment := func(img: Image, rect: Rect2i) -> int: # parchment-coloured samples in a screen box
		var n := 0
		for y in range(rect.position.y, rect.end.y, 6):
			for x in range(rect.position.x, rect.end.x, 6):
				var px: Color = img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1))
				if px.r > 0.6 and px.g > 0.5 and px.b > 0.35 and px.r > px.b + 0.1: n += 1
		return n
	var k := Vector2(vshot.get_width(), vshot.get_height()) / scr
	var book_box := Rect2i(Vector2i(scr * Vector2(0.3, 0.25) * k), Vector2i(scr * Vector2(0.4, 0.5) * k))
	check(vw.mode == "view" and c.grimoire_panel.selected == "" and parchment.call(vshot, book_box) > 200 and vw.right_vp.find_child("Contents", true, false) != null, "View mode: the open book, centred, on the Table of Contents (%d parchment samples)" % parchment.call(vshot, book_box))
	check(distinct(clear_view, vshot) and vw.blur_amount > 0.99, "the world behind is blurred and darkened")
	var book_r: Rect2 = vw.book_screen_rect()
	var title_r: Rect2 = c.grimoire_panel.view_rect("ViewTitle")
	var close_r: Rect2 = c.grimoire_panel.view_rect("Close")
	check(title_r.size.y > 0.0 and close_r.size.y > 0.0 and title_r.end.y <= book_r.position.y and close_r.position.y >= book_r.end.y and close_r.end.y <= scr.y, "the panel's title sits above the open book and Close below it, both on screen (title to %.0f, book %.0f-%.0f, Close %.0f-%.0f of %.0f)" % [title_r.end.y, book_r.position.y, book_r.end.y, close_r.position.y, close_r.end.y, scr.y])
	c.grimoire_panel.select_page("scorch_and_burn")
	for i in 3: await frame()
	var gshot := shot("fp-grimoire.png")
	for lp in ["variable_medical_reserve", "const_life_drain"]: # the lesson and its breakdown, scrolled into view
		c.grimoire_panel.select_page(lp)
		for i in 2: await frame()
		var pb: ScrollContainer = c.grimoire_panel.page_control("PageBody")
		if pb: pb.scroll_vertical = int(pb.get_v_scroll_bar().max_value)
		for i in 2: await frame()
		shot("fp-lesson-%s.png" % lp)
	c.grimoire_panel.show_contents()
	vw.step(0.1)
	c.grimoire_panel._jump_to("const_life_drain")
	vw.step(0.45)
	for i in 2: await frame()
	var jshot := shot("fp-grimoire-jump.png")
	check(vw.leaf.visible and distinct(gshot, jshot), "a contents jump draws its turning leaves")
	vw.step(1.0)
	vw.cursor_override = scr * Vector2(0.95, 0.15)
	for i in 90: vw.step(1.0 / 60.0)
	for i in 2: await frame()
	var lean_shot := shot("fp-grimoire-lean.png")
	vw.cursor_override = scr * 0.5 # the cursor at the centre: level
	for i in 120: vw.step(1.0 / 60.0)
	for i in 2: await frame()
	var level_shot := shot("fp-grimoire-level.png")
	vw.cursor_override = Vector2(-1, -1)
	check(distinct(lean_shot, level_shot), "the book leans toward the cursor (top right)")
	vw.idle = vw.IDLE_AFTER_S
	vw.step(1.0 / 60.0)
	for i in int((vw.IN_CLOSE + vw.IN_FRONT) * 60.0): vw.step(1.0 / 60.0)
	for i in 2: await frame()
	var cover := shot("fp-grimoire-idle-cover.png")
	check(vw.mode == "inspect" and vw.openness < 0.05 and distinct(gshot, cover), "the idle inspection shows the closed book's front cover")
	vw.interrupt()
	vw.step(1.0)
	c.grimoire_panel.select_page("scorch_and_burn")
	c.grimoire_panel.start_assembly("const_life_drain")
	for i in 3: await frame()
	var ashot := shot("fp-code-assembly.png")
	check(distinct(gshot, ashot) and vw.right_vp.find_child("line_0", true, false) != null, "the Code Assembly draws on the page")
	var gpn: Control = c.grimoire_panel.panel
	var grect := Rect2(gpn.position, gpn.size)
	c.grimoire_panel.show_tab("player_id")
	var stg: Node3D = c.grimoire_panel.stage
	for i in int(vw.UNEQUIP_S * 60.0) + 2: vw.step(1.0 / 60.0)
	for i in int(stg.CARD_IN_S * 30.0): stg._process(1.0 / 60.0)
	await frame()
	await frame()
	shot("fp-player-id-rise.png") # the card halfway up, flipping up
	for i in int(stg.CARD_IN_S * 30.0) + 2: stg._process(1.0 / 60.0)
	await frame()
	await frame()
	var id_front := shot("fp-player-id.png")
	c.grimoire_panel.flip_card()
	await frame()
	await frame()
	var id_back := shot("fp-player-id-back.png")
	var cf: Control = c.grimoire_panel.panel.find_child("CardFace", true, false)
	check(cf != null and distinct(id_front, id_back) and Rect2(Vector2.ZERO, scr).encloses(Rect2(cf.global_position, cf.size)) and c.grimoire_panel.panel.find_child("StatTable", true, false) != null, "the Player ID card flips: front (portrait, records) and back (the stats table), on screen")
	c.grimoire_panel.flip_card()
	# Player ID -> Grimoire: the card goes down showing itself, not the ink's
	# Grimoire tab (the black card [Sir, 2026-11-20]).
	await frame()
	await frame()
	var card_r: Rect2 = stg.regions.get("IDFront", Rect2())
	var luma_of := func(tex: Texture2D) -> float:
		var im: Image = tex.get_image()
		var sum := 0.0
		var n := 0
		for y in range(int(card_r.position.y), int(card_r.end.y), 8):
			for x in range(int(card_r.position.x), int(card_r.end.x), 8):
				sum += im.get_pixel(clampi(x, 0, im.get_width() - 1), clampi(y, 0, im.get_height() - 1)).get_luminance()
				n += 1
		return sum / maxf(n, 1)
	var card_luma: float = luma_of.call(stg.ink.get_texture())
	c.grimoire_panel.show_tab("grimoire")
	for i in 3: await frame()
	shot("fp-player-id-going.png") # on its way down: still the card, not black
	var going: float = luma_of.call(stg.prints["IDFront"].albedo_texture)
	var ink_now: float = luma_of.call(stg.ink.get_texture())
	check(card_r.size.x > 0.0 and absf(going - card_luma) < 0.02 and stg.card_in > 0.0, "Player ID -> Grimoire: the card goes down with its own face (luma %.3f, as shown %.3f; the ink now draws the Grimoire at %.3f)" % [going, card_luma, ink_now])
	for i in int(stg.CARD_IN_S * 60.0) + 2: stg._process(1.0 / 60.0)
	for i in int(vw.EQUIP_S * 60.0) + 2: vw.step(1.0 / 60.0)
	check(vw.mode == "view" and stg.card_gone(), "then the book comes up and opens")
	c.grimoire_panel.show_tab("player_id")
	for i in int(vw.UNEQUIP_S * 60.0) + 2: vw.step(1.0 / 60.0)
	for i in int(stg.CARD_IN_S * 60.0) + 2: stg._process(1.0 / 60.0)
	c.session.stats.unspent = 0
	c.grimoire_panel.start_chant("magic_pow")
	await frame()
	await frame()
	var cshot := shot("fp-spell-chant.png")
	grect = Rect2(gpn.position, gpn.size)
	check(c.grimoire_panel.mode == "chant" and distinct(ashot, cshot) and Rect2(Vector2.ZERO, scr).encloses(grect), "the Spell Chant view draws on screen (%s)" % grect)
	c.session.handle_action("grimoire")
	c.session.restart()
	c.session.restart()

	# The Dark Forest roster [docs/plan-dark-forest-roster.md]: a Forest Ghoul with
	# its bow, Kostas Mortus, and both kinds of arrow in flight.
	var ghouls: Array = c.enemies.values().filter(func(e): return e.kind == "ghoul")
	var morti: Array = c.enemies.values().filter(func(e): return e.kind == "mortus")
	check(not ghouls.is_empty() and not morti.is_empty(), "the forest has Forest Ghouls (%d) and Kostas Mortus (%d)" % [ghouls.size(), morti.size()])
	if not ghouls.is_empty() and not morti.is_empty():
		c.park_enemies([ghouls[0].enemy_id, morti[0].enemy_id])
		var rs_at: Vector3 = field(c) + Vector3(0, 0, 17)
		place(c, rs_at, 0.0, -4.0)
		ghouls[0].visible = false
		morti[0].visible = false
		await frame()
		var roster_none := shot("fp-roster-none.png")
		ghouls[0].reset_to(rs_at + Vector3(-2.5, 0, -8), 180.0)
		morti[0].reset_to(rs_at + Vector3(3.0, 0, -10), 180.0)
		for f in [ghouls[0], morti[0]]:
			f.inert = true
			f.visible = true
		for i in 6: await frame()
		var roster_shot := shot("fp-roster-ghoul-mortus.png")
		# Asset swap 2026-11-24: the bow is a bone of the approved model, not a node built in code.
		var ghoul_sk: Skeleton3D = ghouls[0].model.find_children("*", "Skeleton3D", true, false)[0]
		var bow: int = ghoul_sk.find_bone("Bow")
		check(bow >= 0 and exact_diff(roster_none, roster_shot) > roster_shot.get_width() * roster_shot.get_height() / 20000, "a Forest Ghoul (bow in hand) and Kostas Mortus are drawn (%d px changed, bow bone %d)" % [exact_diff(roster_none, roster_shot), bow])
		ghouls[0].visible = false
		morti[0].visible = false
		var eye_r: Vector3 = c.player.camera.global_position
		var fwd_r: Vector3 = -c.player.camera.global_transform.basis.z
		var plain_a: Dictionary = c.arrows.fire(eye_r + fwd_r * 4.0 + Vector3(-0.6, -0.2, 0), eye_r + fwd_r * 4.0 + Vector3(0.6, -0.2, 0), 70.0, false, "render", c.session.run.time)
		var burst_a: Dictionary = c.arrows.fire(eye_r + fwd_r * 5.0 + Vector3(0.6, 0.3, 0), eye_r + fwd_r * 5.0 + Vector3(-0.6, 0.3, 0), 35.0, true, "render", c.session.run.time)
		for i in 4: await frame()
		var arrows_shot := shot("fp-ghoul-arrows.png")
		check(plain_a.node != null and burst_a.node != null and not plain_a.node.has_node("Trail") and not burst_a.node.has_node("Trail") and exact_diff(roster_none, arrows_shot) > 60, "the Ghoul's arrow and the green-headed Burst arrow are drawn in flight, no trails [15b] (%d px changed)" % exact_diff(roster_none, arrows_shot))
		c.arrows.reset()
		c.session.restart()

	# The Sprites are posed at level start (never a T-pose).
	check(c.enemies.values().all(func(e): return e.anim.is_playing()), "every Sprite starts the level posed by an animation")
	c.session.restart()
	await route_hud_captures(c)
	c.session.restart()
	finish()

## Map 1's compass [plan-map1-branching-route §5, Phase 5]: the boss guide, hostiles growing with
## closeness, a wind-up recoloured (the minimap and full map were removed [Sir, 2026-11-29]).
func route_hud_captures(c: Node3D) -> void:
	var rh: Control = c.route_hud
	rh.suppressed = false
	var t: RefCounted = c.route
	c.park_enemies()
	var pw0: Dictionary = c.map1.pathways[0]
	var at: Vector3 = c.map1.path_point(pw0.pts, 8.0)
	place(c, at, 0.0, 0.0)
	var near_e: CharacterBody3D = c._m1_place("sprite", at + Vector3(4, 0, -6))
	var far_e: CharacterBody3D = c._m1_place("sprite", at + Vector3(-14, 0, -24))
	for e in [near_e, far_e]:
		e.inert = true
		e.aggroed = true
		c._m1_set_fade(e, 0.0)
		if e.has_meta("m1_fade"): e.remove_meta("m1_fade")
	near_e.state = near_e.State.CHARGE # its pounce wind-up
	c.publish(0.0)
	await frame()
	await frame()
	var with_hud := shot("hud-compass.png")
	var marks: Array = rh.compass_marks
	var hostiles: Array = marks.filter(func(m): return m[0] == "hostile")
	var boss: Array = marks.filter(func(m): return m[0] == "boss")
	var sizes: Array = hostiles.map(func(m): return int(m[2]))
	var colours: Array = hostiles.map(func(m): return m[3])
	check(boss.size() == 1 and hostiles.size() == 2 and sizes.max() > sizes.min() and colours.has(rh.WINDUP) and colours.has(rh.HOSTILE), "compass: the boss marker from the start, two aggroed hostiles, the nearer drawn bigger (%s), the one winding up recoloured" % str(sizes))
	rh.visible = false
	await frame()
	await frame()
	var no_hud := get_viewport().get_texture().get_image()
	rh.visible = true
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var strip := Rect2i(int(vp.x * 0.5 - 140), 8, 280, 40)
	var strip_diff := 0
	for y in range(strip.position.y, strip.end.y, 2):
		for x in range(strip.position.x, strip.end.x, 2):
			if with_hud.get_pixel(x, y) != no_hud.get_pixel(x, y): strip_diff += 1
	check(strip_diff > 400, "the compass strip is drawn top middle (%d px)" % strip_diff)
	c.park_enemies()
	# The switch cinematic [Phase 7]: both characters' explored trees on the painted map, no void frame.
	var seq: Node = c.switch_seq
	t.mark_explored(int(t.main_line()[1].id))
	c.switching = true
	seq.start("wizardess")
	var map_shot: Image = null
	var bare_high := 0
	var guard := 0
	while seq.active() and guard < 900:
		seq.tick(1.0 / 30.0) # the sequence's own longest step: 150 frames, every one drawn
		await frame()
		var h: Array = seq.heights.back()
		if float(h[1]) > seq.H2 + 0.01 and float(h[2]) < 1.0: bare_high += 1
		if map_shot == null and seq.t >= 2.7: map_shot = shot("switch-map-trees.png")
		guard += 1
	var drawn: Dictionary = seq.drawn_trees
	check(map_shot != null and bare_high == 0 and drawn.has("wizard") and drawn.has("wizardess") and int(drawn.wizard) >= 2, "the switch map draws both characters' explored trees (%s) and never shows the void above %.0f m" % [str(drawn), seq.H2])
	c.request_switch("wizard")
	c._snaps.clear()

func finish() -> void:
	if fixture == "missing-pass":
		get_tree().quit(0)
		return
	if fixture == "fail":
		check(false, "injected fixture failure")
	var status := "PASS" if failures.is_empty() else "FAIL"
	print("RESULT ", JSON.stringify({"suite": SUITE, "status": status, "checks": checks, "failures": failures, "captures": captures}))
	get_tree().quit(0 if failures.is_empty() else 1)
