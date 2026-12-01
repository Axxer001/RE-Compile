extends Node
const PortalWaitR = preload("res://tests/simulation/portal_wait.gd")
const CodeAssemblyR = preload("res://scripts/core/code_assembly.gd")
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

# Map 1, Stillmoon Heights [plan-map1-hills]: main chunk 1's middle (loaded at once if it is not).
static func field(c: Node3D) -> Vector3:
	if c.map1.chunk.is_empty(): c.map1.travel(int(c.route.main_line()[1].id))
	return c.map1.chunk.centre

## Back to the start field (the sign, the stairs, the Training Field portal), if it is not loaded.
static func home(c: Node3D) -> void:
	if not c.map1.camp_loaded: c.map1.travel(0)

func frame() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func shot(name: String) -> Image:
	var img := get_viewport().get_texture().get_image()
	var path := out_dir + name
	check(img.save_png(path) == OK, "saved " + name)
	captures.append(path)
	return img

## Mean luminance of a TextEdit line's text pixels (those clearly brighter than the editor's ground) in `img`.
func text_luma(img: Image, ed: TextEdit, line: int) -> float:
	var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var r: Rect2i = ed.get_rect_at_line_column(line, 0)
	var g := ed.get_global_rect()
	var y0 := int((g.position.y + r.position.y) * k)
	var y1 := int((g.position.y + r.position.y + ed.get_line_height()) * k)
	var x0 := int((g.position.x + r.position.x) * k)
	var x1 := mini(int((g.position.x + g.size.x - 12.0) * k), x0 + int(220 * k))
	var ground := img.get_pixel(clampi(x1, 0, img.get_width() - 1), clampi(y0 + 1, 0, img.get_height() - 1)).get_luminance()
	var sum := 0.0
	var n := 0
	for y in range(maxi(y0, 0), mini(y1, img.get_height())):
		for x in range(maxi(x0, 0), mini(x1, img.get_width())):
			var l := img.get_pixel(x, y).get_luminance()
			if l > ground + 0.12:
				sum += l
				n += 1
	return sum / n if n > 0 else 0.0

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

## Samples (every 16 px) that differ; `box`, in fractions of the image, limits where.
static func changed_pixels(a: Image, b: Image, box := Rect2(0, 0, 1, 1)) -> int:
	var diff := 0
	var w := a.get_width()
	var h := a.get_height()
	for y in range(int(h * box.position.y), int(h * box.end.y), 16):
		for x in range(int(w * box.position.x), int(w * box.end.x), 16):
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
	# Stillmoon Heights from the start field, looking north up the stairs [P7; plan-map1-hills §2].
	c.park_enemies()
	place(c, c.spawn.at, 0.0)
	await frame()
	var room := shot("fp-field.png")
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
	var flicks := {} # the field's lanterns flicker: still for the stills
	for l in c.lamps:
		flicks[l] = l.get_meta("flicker", false)
		l.set_meta("flicker", false)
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
	for l in flicks: (l as Node).set_meta("flicker", flicks[l])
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
	# Round the blast only: the book's live ink and the HUD also differ from the calm shot [2026-11-30].
	var blast_box := Rect2(0.4, 0.3, 0.2, 0.2)
	check(changed_pixels(calm, full_shot, blast_box) > changed_pixels(calm, tap_shot, blast_box), "a full Burn's blast is drawn bigger than a tap's (%d vs %d samples change round it)" % [changed_pixels(calm, full_shot, blast_box), changed_pixels(calm, tap_shot, blast_box)])
	c.park_enemies()

	# The Training Field [2026-11-14]: the portal in the start field, then the daytime field.
	home(c)
	var tfield: Node3D = c.training
	var TFs = tfield.get_script()
	c.park_enemies()
	place(c, TFs.FOREST_PORTAL + Vector3(-6, 0, 0), -90.0) # in the camp, facing east at the portal
	await frame()
	await frame()
	var portal_shot := shot("fp-portal.png")
	var night_l := luma(portal_shot, 0.6)
	# [Sir, 2026-12-01] the Training Field is a linear Stillmoon chunk at night: its path, then its 3 Sprites up ahead.
	# Seen as a save right after the tutorial: MAIN, COUT and CIN unlocked, nothing else (not the default profile's
	# pre-tutorial start pages).
	var mt: RefCounted = c.session.meta
	var keep_meta := {"roster_free": mt.roster_free, "unlocked": mt.unlocked.duplicate(), "owned": mt.owned.duplicate(), "tutorial": mt.tutorial.duplicate(true)}
	mt.roster_free = false
	mt.unlocked = ["main_function", "cout_revelation", "scorch_and_burn"]
	mt.owned = []
	mt.tutorial = {"done": ["pages", "stat_chant", "breakthrough", "combat"], "at": "", "granted": ["level2"]}
	c.pcombat.reset()
	var lo_ids: Array = c.pcombat.loadout.values().filter(func(pg): return pg != null).map(func(pg): return String(pg.id))
	lo_ids.sort()
	check(lo_ids == ["cout_revelation", "main_function", "scorch_and_burn"], "the Training Field's shots use a post-tutorial save: MAIN, CIN and COUT only (%s)" % str(lo_ids))
	tfield.enter()
	place(c, TFs.ORIGIN + TFs.ARRIVE, 0.0, 0.0)
	await frame()
	await frame()
	var arrival := shot("fp-field-arrival.png")
	var field_l := luma(arrival, 0.6)
	place(c, TFs.ORIGIN + Vector3(0, 0, TFs.TRIGGER_Z - 1.0), 0.0, -4.0)
	for i in 3: c.session.step(1.0 / 60.0)
	for i in 3: await frame()
	var sprites_shot := shot("fp-field-sprites.png")
	var sprites_ok: bool = tfield.alive().size() == 3
	# Part 4's lesson [plan-tutorial §6]: a full charged Burn (CIN's RMB) into the 3, from 9 m; it takes all of them.
	tfield.reset()
	tfield.enter()
	tfield.lesson = true
	place(c, TFs.ORIGIN + Vector3(0, 0, TFs.TRIGGER_Z - 1.0), 0.0, -4.0)
	c.session.step(1.0 / 60.0)
	var mid_z: float = (TFs.SPRITES[0].z + TFs.SPRITES[1].z + TFs.SPRITES[2].z) / 3.0
	place(c, TFs.ORIGIN + Vector3(0, 0, mid_z + 9.0), 0.0, -7.0)
	c.pcombat.mp = c.pcombat.max_mp()
	c.pcombat.special_ready = 0.0
	var tnow: float = c.session.run.time
	c.espells.cin_charge_start = tnow - 5.0 # held the whole 5 s: a full charge
	c.espells.burn_release(c.pcombat.open_slot(), tnow)
	for i in 4: c.session.step(1.0 / 60.0)
	for i in 2: await frame()
	shot("fp-field-burn-flight.png")
	var bg := 0
	while c.projectiles.shots.size() > 0 and bg < 120:
		c.session.step(1.0 / 60.0)
		bg += 1
	for i in 3: c.session.step(1.0 / 60.0)
	for i in 2: await frame()
	shot("fp-field-burn-impact.png")
	var gone: bool = tfield.alive().is_empty()
	tfield.lesson = false
	check(gone, "Part 4: one full charged Burn from 9 m takes all 3 Sprites (%d left)" % tfield.alive().size())
	var lantern: OmniLight3D = tfield.field.get_node_or_null("SpriteLantern")
	check(lantern != null and lantern.light_energy > 0.0, "a lantern hangs over the Sprites' ground")
	place(c, TFs.ORIGIN + TFs.ARRIVE + Vector3(0, 0, -2.0), 180.0, 0.0)
	await frame()
	await frame()
	shot("fp-field-exit.png")
	tfield.leave()
	c.park_enemies()
	mt.roster_free = keep_meta.roster_free
	mt.unlocked = keep_meta.unlocked
	mt.owned = keep_meta.owned
	mt.tutorial = keep_meta.tutorial
	c.pcombat.reset()
	check(sprites_ok and distinct(arrival, sprites_shot) and field_l < night_l + 0.25, "the Training Field: a Stillmoon path at night (luma %.3f; the field %.3f), its 3 Sprites up ahead, its exit behind" % [field_l, night_l])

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
	check(is_equal_approx(c.player.camera.far, c.ArtDirection.FAR_CLIP) and env_r.background_color.is_equal_approx(env_r.fog_light_color) and env_r.sky != null and ((env_r.sky.sky_material as ShaderMaterial).get_shader_parameter("horizon") as Color).is_equal_approx(env_r.fog_light_color) and env_r.tonemap_mode == Environment.TONE_MAPPER_LINEAR, "far clip 40 m; the background, the night sky's horizon [Sir, 2026-11-30], = the fog colour; linear tonemap")
	# Native resolution: the pixel view and the 16-bit dither are gone; grain, desaturation, vignette stay.
	var lo: CanvasLayer = c.lofi
	var full := Vector2i(get_viewport().get_visible_rect().size)
	check(lo.viewport.size == full and not c.art.post.shader.code.contains("colour16") and not c.art.post.shader.code.contains("low_res") and c.art.post.shader.code.contains("uniform float saturation = 0.7") and not lo.grain.visible, "the world renders at native resolution %s; post = grain, 30%% desaturation, vignette" % lo.viewport.size)
	# Map 1's look [plan-map1-hills §4]: the looping chunk's rolling hills, grass, dead trees, graves and
	# rocks; near, mid and far, fading into the 60 m fog.
	field(c)
	var ch1: Dictionary = c.map1.chunk
	var tile0: Node3D = ch1.tiles[Vector2i.ZERO]
	var grass_mm: Array = tile0.find_children("*", "MultiMeshInstance3D", true, false).filter(func(g): return ch1.grass.values().has((g as MultiMeshInstance3D).multimesh))
	var cards := 0
	for g in grass_mm: cards += (g as MultiMeshInstance3D).multimesh.instance_count
	var trees_n := 0
	for mmi in tile0.find_children("DeadTrees*", "MultiMeshInstance3D", false, false): trees_n += (mmi as MultiMeshInstance3D).multimesh.instance_count
	var graves_n := 0
	for mmi in tile0.find_children("Graves*", "MultiMeshInstance3D", false, false): graves_n += (mmi as MultiMeshInstance3D).multimesh.instance_count
	var bamboo_mm: Array = c.map1.find_children("*Bamboo*", "MultiMeshInstance3D", true, false)
	check(cards > 15000 and trees_n == ch1.layout.trees.size() and trees_n >= 10 and graves_n == ch1.layout.graves.size() and ch1.layout.rocks.size() >= 8 and bamboo_mm.is_empty(), "Map 1's chunk: grass (%d cards a tile), %d dead trees, %d graves, %d rocks; no bamboo anywhere" % [cards, trees_n, graves_n, ch1.layout.rocks.size()])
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
	home(c)
	place(c, c.spawn.at, 0.0, 0.0)
	await frame()
	check(lo.camera.global_transform.is_equal_approx(c.player.camera.global_transform) and get_viewport().disable_3d, "view camera mirrors the player camera; root 3D off")
	var art_layers: Array = c.art.find_children("*", "CanvasLayer", true, false).map(func(l): return l.layer)
	check(art_layers.size() == 1 and art_layers[0] > lo.layer and art_layers[0] < c.hud.layer and c.hud.layer < c.grimoire_panel.layer, "post layer %s sits above the world (%d) and below the HUD (%d) and panels" % [art_layers, lo.layer, c.hud.layer])
	var sunl: DirectionalLight3D = c.find_children("*", "DirectionalLight3D", true, false)[0]
	check(sunl.light_energy < 0.5 and c.lamps.size() == 3 and c.lamps.all(func(l): return String(l.name).begins_with("FieldLamp")), "night grade: weak moon (%.2f), the field's three lanterns the practical lights" % sunl.light_energy)
	# The lanterns light the field: facing them, the view is brighter with them lit.
	place(c, c.spawn.at + Vector3(0, 0, 10), 180.0, -12.0) # 8 m from them
	await frame()
	var lit := shot("fp-field-lanterns.png")
	for l in c.lamps: l.visible = false
	await frame()
	var dark := shot("fp-field-lanterns-out.png")
	for l in c.lamps: l.visible = true
	check(luma(lit) > luma(dark) + 0.01, "the lanterns light the field (%.3f lit, %.3f out)" % [luma(lit), luma(dark)])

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

	# Map 1 views, as the player first sees them [plan-map1-hills §2-§3]: the field, the sign, the stairs.
	c.park_enemies()
	home(c)
	place(c, c.spawn.at + Vector3(0, 0, 8), 0.0, 4.0) # the field, facing the stairs and the sign
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var start_view := shot("fp-m1-field-start.png")
	var sign_n: Node3D = c.map1.find_child("Sign", true, false)
	place(c, c.map1.SIGN_AT + Vector3(0.3, 0, 2.6), 10.0, -6.0) # the sign close up
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var sign_view := shot("fp-m1-sign.png")
	sign_n.visible = false
	await frame()
	var no_sign := shot("fp-m1-sign-hidden.png")
	sign_n.visible = true
	check(exact_diff(sign_view, no_sign) > 200, "the weathered sign \"Stillmoon Heights\" and its warning are drawn (%d samples)" % exact_diff(sign_view, no_sign))
	place(c, c.map1.STAIRS_FOOT + Vector3(0, 0, -8), 0.0, 10.0) # on the stairs, looking up them
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var stairs_view := shot("fp-m1-stairs.png")
	place(c, c.map1.STAIRS_FOOT + Vector3(-9.0, 0, 4.0), -25.0, 8.0) # beside the stairs [Sir, 2026-11-30]: the hillside, no barrier
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	shot("fp-m1-hill-side.png")
	place(c, c.map1.STAIRS_FOOT + Vector3(6.0, 0, -14.0), -20.0, 14.0) # on a shoulder, looking up the hill
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	shot("fp-m1-hill-up.png")
	place(c, c.map1.STAIRS_FOOT + Vector3(0, 0, -(c.map1.STAIRS_UNLOAD_M + 2.0)), 180.0, -6.0) # high up, looking back down: only fog
	c._map1_step(0.0, c.session.run.time)
	for i in 6: await frame()
	var back_view := shot("fp-m1-stairs-fog-behind.png")
	check(distinct(start_view, stairs_view) and not c.map1.camp_loaded and c.map1.stairs.find_child("FogWall", false, false) != null, "the stairs climb out of the field; high up the field is gone behind and a fog wall closes the way down")
	check(luma(back_view, 0.5) < luma(start_view, 0.5) + 0.2, "looking back down the stairs: fog, no field (%.3f)" % luma(back_view, 0.5))
	place(c, c.map1.STAIRS_FOOT + Vector3(0, 0, -(c.map1.STAIRS_TOP_M - 2.0)), 0.0, 6.0) # near the top: the fog closing in
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	shot("fp-m1-stairs-top.png")
	await sky_captures(c)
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
	var phase_was: String = c.rules.phase
	c.rules.phase = "combat" # a fight's chunk (its fog banks), as the player sees it in a fight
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
	c.rules.phase = phase_was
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
	shot("hud-no-objectives.png") # [Sir, 2026-11-30] the Objectives panel is gone
	await hud3d_captures(c)
	check(c.hud.objective_card == null and not c.hud.mission.is_visible_in_tree(), "no Objectives panel at the top left [Sir, 2026-11-30]")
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
	while c.death_fall.t < c.death_fall.OPEN_AT + 0.7: c.death_fall.step(0.05)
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
	var rg := 0 # [2026-12-01] back from the idle cover to the open book first (one big step caught it mid-turn, tilted)
	while vw.mode != "view" and rg < 600:
		vw.step(1.0 / 60.0)
		rg += 1
	for i in 30: vw.step(1.0 / 60.0)
	c.grimoire_panel.select_page("scorch_and_burn")
	c.grimoire_panel.start_assembly("const_life_drain")
	for i in 3: await frame()
	var ashot := shot("fp-code-assembly.png")
	check(vw.mode == "view", "the Code Assembly opens on the open book, level (not mid-turn: %s)" % vw.mode)
	check(distinct(gshot, ashot) and vw.right_vp.find_child("line_0", true, false) != null and vw.right_vp.find_child("rule_0", true, false) != null, "the Code Assembly draws on the page, a rule above each piece")
	# [Sir, 2026-11-30] teaching patterns: assembled, it runs and shows its output before the page unlocks.
	var agp: CanvasLayer = c.grimoire_panel
	agp.attempt.order = range(agp.attempt.order.size())
	agp.submit()
	for i in 3: await frame()
	shot("fp-code-assembly-run.png")
	check(vw.right_vp.find_child("AssemblyRun", true, false) != null and vw.right_vp.find_child("Continue", true, false) != null and c.session.grimoire.is_unlocked("const_life_drain"), "assembled: Page Unlocked! at once, the program's run on the page, and Continue [Sir, 2026-12-01]")
	agp.cancel_assembly()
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
	# [Sir, 2026-11-30] teaching patterns: one blank at a time; the right pick shows its line working.
	c.session.meta.chant_tier["magic_pow"] = 1 # two blanks
	c.grimoire_panel._draw_chant()
	c.grimoire_panel.refresh()
	c.grimoire_panel.choose(String(c.grimoire_panel.problem.answers[0]))
	await frame()
	await frame()
	shot("fp-spell-chant-mid-blank.png")
	var works: Label = c.grimoire_panel.page_control("ChantWorks")
	var guide: Label = c.grimoire_panel.page_control("ChantGuide")
	check(works != null and guide != null and guide.text.begins_with("Blank 2 of 2: Line"), "mid-chant: the first blank's line working (%s); the guide for the next (%s)" % [works.text if works else "-", guide.text if guide else "-"])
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
	await mortis_captures(c)
	await compass_captures(c)
	await breakthrough_captures(c)
	await barrier_captures(c)
	await spread_captures(c)
	await tutorial_captures(c)
	await new_save_captures(c)
	await show_captures(c)
	await view_pages_captures(c)
	c.session.restart()
	finish()

## The Grimoire's spreads for kids [Sir, 2026-11-30]: all 10 pages (the spell on the left, the code inside on the
## right), one "More" view, and one spread at 1280x720 and 1920x1080.
func spread_captures(c: Node3D) -> void:
	var PL = load("res://scripts/core/page_library.gd")
	var s = c.session
	s.restart()
	await get_tree().physics_frame
	for id in PL.IDS:
		s.grimoire.find(id)
		s.meta.unlock(id)
	var gp: CanvasLayer = c.grimoire_panel
	s.handle_action("grimoire")
	var vw: Node = gp.view
	for i in int((vw.TUCK_WAIT_S + vw.OPEN_TOTAL_S) * 60.0) + 30:
		c.pcombat.rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	var fits := true
	for id in PL.E_IDS:
		gp.select_page(id)
		vw.flip = {}
		vw.rebuild()
		vw.step(0.05)
		for i in 3: await frame()
		shot("spread-%02d-%s.png" % [gp.page_number(id), id])
		for side in [vw.left_vp, vw.right_vp]:
			var body: Control = (side as SubViewport).get_child(0).get_child(0)
			if body.get_combined_minimum_size().y > body.size.y + 1.0 or (side as SubViewport).get_child(0).find_children("*", "ScrollContainer", true, false).size() > 0: fits = false
	gp.select_page("string_curse_of_ra")
	vw.flip = {}
	vw.rebuild()
	vw.toggle_more()
	vw.step(0.05)
	for i in 3: await frame()
	shot("spread-more-string_curse_of_ra.png")
	var more_ok: bool = vw.right_vp.find_child("PageStats", true, false) != null
	vw.toggle_more()
	var win := get_window()
	var size0: Vector2i = win.size
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		win.size = res
		for i in 4: await frame()
		vw.step(0.05)
		for i in 2: await frame()
		shot("spread-string_curse_of_ra-%dx%d.png" % [res.x, res.y])
	win.size = size0
	for i in 3: await frame()
	check(fits and more_ok, "the Grimoire's 10 spreads (the spell, the code inside) and the More view are drawn; nothing scrolls")
	# [Sir, 2026-11-30] teaching patterns: a sealed page's Code Assembly, each piece with its rule; then its run.
	s.meta.unlocked.erase("const_life_drain")
	gp.select_page("const_life_drain")
	gp.start_assembly("const_life_drain")
	vw.flip = {}
	vw.rebuild()
	vw.interrupt() # not the idle inspection (10 s without input): the open book
	vw.idle = 0.0
	for i in 90:
		c.pcombat.rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for i in 3: await frame()
	shot("spread-assembly-pieces.png")
	var rules_ok: bool = vw.right_vp.find_child("rule_0", true, false) != null
	gp.attempt.order = range(gp.attempt.order.size())
	gp.submit()
	vw.rebuild()
	vw.idle = 0.0
	for i in 30:
		c.pcombat.rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for i in 3: await frame()
	shot("spread-assembly-run.png")
	var rbody: Control = (vw.right_vp as SubViewport).get_child(0).get_child(0)
	check(rules_ok and vw.right_vp.find_child("AssemblyRun", true, false) != null and vw.right_vp.find_child("Continue", true, false) != null and rbody.get_combined_minimum_size().y <= rbody.size.y + 1.0, "the Code Assembly on the page: a rule above each piece; assembled, Page Unlocked! with its run and Continue, all on the page")
	gp.finish_assembly()
	s.handle_action("grimoire")

## A sealed portal's 5 m barrier [Sir, 2026-11-30]: seen at 8 m and 25 m through the open (60 m) fog, then gone once
## the seal breaks.
func barrier_captures(c: Node3D) -> void:
	var B = load("res://scripts/core/breakthrough.gd")
	c.park_enemies()
	c.session.restart()
	await get_tree().physics_frame
	var t: RefCounted = c.route
	var c2: int = int(t.main_line()[2].id)
	var c3: int = int(t.main_line()[3].id)
	t.clear_chunk(c2)
	c._m1_arrive(c2)
	await get_tree().physics_frame
	for i in 6: c.session.step(1.0 / 60.0)
	c.rules.phase = "cooldown"
	c.rules.phase_t = 30.0
	var key: String = B.key(c2, c3)
	c.chant._lock(key, "2-3")
	for i in 120: c.session.step(1.0 / 60.0) # the fog open to 60 m
	c.park_enemies()
	var mp: Node3D = c.map1.main_portal()
	var front: Vector3 = mp.global_transform.basis.z
	front.y = 0.0
	front = front.normalized()
	c.pcombat.rig.visible = false
	var yaw: float = rad_to_deg(mp.rotation.y)
	var shots := {}
	for dist in [8.0, 25.0]:
		place(c, mp.global_position + front * dist, yaw, 6.0)
		c._map1_step(0.0, c.session.run.time)
		for i in 3: await frame()
		shots[dist] = shot("barrier-sealed-%dm.png" % int(dist))
	place(c, mp.global_position + front * 8.0, yaw, 6.0)
	c.chant_unlock(key)
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var open_shot := shot("barrier-gone-8m.png")
	check(not mp.barrier.visible and exact_diff(shots[8.0], open_shot) > 500 and exact_diff(shots[25.0], open_shot) > 100, "a sealed portal's chant-blue barrier reads at 8 m and 25 m (%d / %d samples); gone once the seal breaks" % [exact_diff(shots[8.0], open_shot), exact_diff(shots[25.0], open_shot)])
	c.pcombat.rig.visible = true

## The Breakthrough Chant's window [Sir, 2026-11-30; plan-breakthrough-chanting §4, §10]: a problem (with a page
## not yet found: its chip dim), an interpreter error under the editor, the cooldown's countdown, at 1280x720 and
## 1920x1080.
## The tutorial's two dialogue styles [Sir, 2026-11-30; plan-tutorial §1, §10 phase 1] at 1280x720 and 1920x1080:
## the Grimoire talking (the world blurred, its live model above the parchment box) and a callout pointing at a
## world object (lit and outlined, the rest a little dimmed, no blur).
func tutorial_captures(c: Node3D) -> void:
	c.park_enemies()
	c.session.restart()
	await get_tree().physics_frame
	var s: RefCounted = c.session
	var ui: CanvasLayer = c.tutorial_ui
	var keep: Dictionary = s.meta.tutorial.duplicate(true)
	s.meta.tutorial = {"done": [], "at": ""}
	var keep_rf: bool = s.meta.roster_free # a tutorial's own start: MAIN not yet in the book
	var keep_un: Array = s.meta.unlocked.duplicate()
	s.meta.roster_free = false
	s.meta.unlocked = []
	s.grimoire.found.erase("main_function")
	var cam: Camera3D = get_viewport().get_camera_3d()
	var mark := Node3D.new()
	c.add_child(mark)
	mark.global_position = cam.global_position - cam.global_basis.z * 6.0 + cam.global_basis.x * 1.8 - cam.global_basis.y * 0.6
	mark.add_to_group("world:page:main_function")
	var win := get_window()
	var size0: Vector2i = win.size
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		win.size = res
		for i in 3: await frame()
		c.tutorial.start("pages")
		c.tutorial.line_i = 2 # a warning line: the model leans back
		c._tutorial_show()
		for i in 4: await frame()
		ui.space() # the whole line shown, its ▶ marker up
		for i in 20: await frame()
		var talk := shot("tutorial-talk-%dx%d.png" % [res.x, res.y])
		var box_r: Rect2 = ui.box.get_global_rect()
		var vh: float = get_viewport().get_visible_rect().size.y # the canvas (stretched to the window)
		check(ui.talking() and box_r.size.y > vh * 0.2 and box_r.end.y <= vh and ui.portrait.get_global_rect().end.y <= box_r.position.y + 30.0 and ui.marker.visible, "%dx%d: the Grimoire talks: the box along the bottom (%.0f px), its model above it, the line whole with its marker" % [res.x, res.y, box_r.size.y])
		var at0: Vector3 = c.player.global_position
		var yaw0: float = c.player.yaw
		var pitch0: float = c.player.pitch
		while c.tutorial.talking():
			ui.space()
			ui.space()
		c._walk_step(c.WALK_S) # the walk-in, played through (its goal is checked in the game) [Sir, 2026-12-01]; then back where the mark was placed
		c.player.global_position = at0
		c.player.yaw = yaw0
		c.player.pitch = pitch0
		c.player.apply_look()
		if c.page_pickups.has("main_function"): c.page_pickups.main_function.global_position = mark.global_position # the real page, in view
		for i in 6: await frame()
		var point := shot("tutorial-point-%dx%d.png" % [res.x, res.y])
		check(ui.style == "point" and ui.target_on and ui.bubble.get_global_rect().intersection(ui.target_rect).has_area() == false and distinct(talk, point), "%dx%d: a callout beside the page, not over it; the page outlined and lit" % [res.x, res.y])
		c.tutorial.stop()
		for i in 2: await frame()
		# Phase 2: a story panel with Astra's art [Sir, 2026-11-30]: panel 5 (the hands and the book at its bottom), whole and
		# sharp, above the narrator's line box; then the skip question.
		var st: CanvasLayer = c.story_ui
		c.play_story()
		while st.scene_i < 3: st.next()
		st.finish_line()
		for i in 3: await frame()
		shot("story-panel4-%dx%d.png" % [res.x, res.y]) # [Sir, 2026-12-01] panel 4: the in-game version (the game's Player ID card)
		check(String(st.scene().id) == "adventurer" and st.art.visible and st.art.texture != null and st.art.texture.resource_path.ends_with("story_04_adventurer_ingame.png"), "%dx%d: story panel 4 shows its in-game version" % [res.x, res.y])
		while st.scene_i < 4: st.next()
		st.finish_line() # the line whole for the shot
		for i in 3: await frame()
		var simg := shot("story-panel-%dx%d.png" % [res.x, res.y])
		var vs2: Vector2 = get_viewport().get_visible_rect().size
		var ar: Rect2 = st.art.get_global_rect()
		var tex: Vector2 = st.art.texture.get_size() if st.art.texture else Vector2.ZERO
		var kx: float = ar.size.x / tex.x if tex.x > 0.0 else 0.0
		var whole: bool = st.art.visible and is_equal_approx(kx, ar.size.y / tex.y) and is_equal_approx(kx, roundf(kx)) and Rect2(Vector2.ZERO, vs2).encloses(ar) and ar.end.y <= st.box.get_global_rect().position.y
		# Sharp: at 1920x1080 (window = canvas) every art pixel is a k x k block of one colour (sampled 40 blocks).
		var sharp: bool = st.art.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		if res.y == 1080 and whole:
			var r2 := RandomNumberGenerator.new()
			r2.seed = 3
			var ki := int(kx)
			for n in 40:
				var px := int(ar.position.x) + r2.randi_range(0, int(tex.x) - 1) * ki
				var py := int(ar.position.y) + r2.randi_range(0, int(tex.y) - 1) * ki
				var c0: Color = simg.get_pixel(px, py)
				for dy in ki:
					for dx in ki:
						var cc: Color = simg.get_pixel(px + dx, py + dy)
						if absf(cc.r - c0.r) + absf(cc.g - c0.g) + absf(cc.b - c0.b) > 0.03: sharp = false
		check(String(st.scene().id) == "the_find" and whole and sharp and not st.speaker_tab.visible, "%dx%d: panel 5's art whole (%.0fx%.0f at x%d, aspect kept, above the line box) and sharp" % [res.x, res.y, ar.size.x, ar.size.y, int(kx)])
		st.set_asking(true)
		for i in 3: await frame()
		shot("story-skip-ask-%dx%d.png" % [res.x, res.y])
		check(st.ask.visible and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).encloses(st.ask.get_global_rect()), "%dx%d: Skip the story? asked in the page" % [res.x, res.y])
		st.skip()
		for i in 2: await frame()
		# "Restart Tutorial" [Sir, 2026-12-01]: the pause menu's button, then its in-menu confirm.
		var pm: CanvasLayer = c.pause_menu
		s.handle_action("pause")
		pm.buttons.tutorial.grab_focus()
		for i in 3: await frame()
		shot("pause-restart-tutorial-%dx%d.png" % [res.x, res.y])
		var vs3: Rect2 = get_viewport().get_visible_rect()
		check(pm.visible and pm.buttons.tutorial.is_visible_in_tree() and vs3.encloses(pm.buttons.tutorial.get_global_rect()), "%dx%d: the pause menu shows \"Restart Tutorial\" on screen" % [res.x, res.y])
		pm._on("tutorial")
		for i in 3: await frame()
		shot("pause-restart-tutorial-confirm-%dx%d.png" % [res.x, res.y])
		check(pm.confirm.visible and pm.confirm_yes.visible and vs3.encloses(pm.confirm.get_global_rect()) and not pm.confirm.get_global_rect().intersects(pm.buttons.restart.get_global_rect()), "%dx%d: its confirm (\"%s\", Restart / Cancel) on screen, under the button" % [res.x, res.y, pm.confirm_label.text])
		pm._on("tutorial_no")
		pm._on("resume")
		for i in 2: await frame()
	win.size = size0
	mark.queue_free()
	s.meta.tutorial = keep
	s.meta.roster_free = keep_rf
	s.meta.unlocked = keep_un
	s.grimoire.found.clear()
	for id in keep_un: s.grimoire.found[id] = true
	for i in 3: await frame()

## A new save's tutorial start [Sir, 2026-12-01; plan-tutorial §1, §3, §8] at 1920x1080: the Grimoire's hello with
## its closed book (whole in its portrait), a walk-in frame, the frozen coach mark, the objective after [Space] with
## MAIN on the path, MAIN up close, the empty loadout.
func new_save_captures(c: Node3D) -> void:
	var s: RefCounted = c.session
	var ui: CanvasLayer = c.tutorial_ui
	var win := get_window()
	var size0: Vector2i = win.size
	win.size = Vector2i(1920, 1080)
	var keep := {"tutorial": s.meta.tutorial.duplicate(true), "unlocked": s.meta.unlocked.duplicate(), "roster_free": s.meta.roster_free, "owned": s.meta.owned.duplicate()}
	c.park_enemies()
	c.begin_tutorial()
	c.story_ui.skip()
	for i in 3: await frame()
	c.tutorial.line_i = 1 # a calm line
	c._tutorial_show()
	ui.space()
	for i in 20: await frame()
	shot("tutorial-portrait-closed-1920x1080.png")
	var pimg: Image = ui.viewport.get_texture().get_image()
	var used := pimg.get_used_rect() # the book's opaque pixels in the portrait
	var margin := mini(mini(used.position.x, used.position.y), mini(pimg.get_width() - used.end.x, pimg.get_height() - used.end.y))
	check(ui.talking() and used.size.x > 20 and margin >= 4 and used.size.y > used.size.x, "the Grimoire's portrait: the closed book standing cover out, whole inside its frame (%s in %dx%d, margin %d px)" % [used, pimg.get_width(), pimg.get_height(), margin])
	while c.tutorial.talking(): c._tutorial_advance()
	c._walk_step(1.6)
	for i in 3: await frame()
	var walk := shot("tutorial-walk-in-1920x1080.png")
	check(c.tutorial.scene() and not c.hud.visible and c.pcombat.rig.book.visible and not ui.point_root.visible, "a walk-in frame: carried up the road, the Grimoire and wand held, no HUD, no callout")
	c._walk_step(3.0)
	for i in 6: await frame()
	var frozen := shot("tutorial-coach-frozen-1920x1080.png")
	check(c.tutorial.frozen() and ui.frozen and ui.bubble.visible and ui.bubble_space.visible and ui.target_on and c.hud.visible and distinct(walk, frozen), "the coach mark at the MAIN page, the player frozen until [Space]")
	ui.space()
	s.step(1.0 / 60.0)
	for i in 4: await frame()
	var obj := shot("tutorial-objective-1920x1080.png")
	var vs: Rect2 = get_viewport().get_visible_rect()
	check(ui.objective.visible and not ui.point_root.visible and vs.encloses(ui.objective.get_global_rect()) and ui.objective.get_global_rect().position.y < vs.size.y * 0.3 and distinct(frozen, obj), "[Space]: \"Pick up the page\" moves to the objective, top left; MAIN lies ahead on the path")
	c.player.global_position = c.MAIN_AT + Vector3(0.4, 0, 3.5)
	c.player.pitch = deg_to_rad(-22.0)
	c.player.apply_look()
	for i in 4: await frame()
	shot("tutorial-main-on-path-1920x1080.png")
	var mp: Node3D = c.page_pickups.main_function
	check(mp.visible and not get_viewport().get_camera_3d().is_position_behind(mp.global_position), "MAIN's page on the path, in view")
	c.pick_up_page("main_function")
	ui.space() # the open-book coach mark
	s.step(1.0 / 60.0)
	s.handle_action("grimoire")
	var vw: Node = c.grimoire_panel.view
	var rig: Node3D = c.pcombat.rig
	for i in int((vw.TUCK_WAIT_S + vw.RISE_S + vw.OPEN_TOTAL_S) * 60.0) + 30:
		rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	while c.tutorial.talking(): c._tutorial_advance() # the Grimoire's lines over the book, past for the shot
	if c.tutorial.frozen(): ui.space()
	ui.visible = false # the book alone for this one
	for i in 4: await frame()
	shot("tutorial-empty-loadout-1920x1080.png")
	ui.visible = true
	check(vw.mode == "view" and c.grimoire_panel.visible, "the open Grimoire (its Loadout page on the left) %s" % str([vw.mode, c.grimoire_panel.visible, s.input.context, s.input.overlay, c.tutorial.step().get("id", ""), c.tutorial.frozen()]))
	check(c.pcombat.loadout.values().all(func(pg): return pg == null) and c.session.grimoire.is_found("cout_revelation") and not c.session.grimoire.is_unlocked("cout_revelation"), "the loadout is empty; COUT and CIN in the book, sealed")
	# [Sir, 2026-12-01] CIN's Code Assembly teaches cin: its sealed page's pieces, then its run with what was typed in.
	var gp: Node = c.grimoire_panel
	gp.select_page("scorch_and_burn")
	gp.start_assembly("scorch_and_burn")
	vw.flip = {}
	vw.rebuild()
	vw.interrupt()
	vw.idle = 0.0
	for i in 90:
		rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	ui.visible = false
	for i in 3: await frame()
	shot("tutorial-cin-puzzle-1920x1080.png")
	var cin_lines: Array = gp.attempt.variant.lines
	check(gp.mode == "assembly" and cin_lines.any(func(l): return String(l).contains("cin >>")), "CIN's Code Assembly: a cin >> line among its pieces (%s)" % str(cin_lines))
	gp.attempt.order = range(gp.attempt.order.size())
	gp.submit()
	vw.rebuild()
	for i in 30: vw.step(1.0 / 60.0)
	for i in 3: await frame()
	shot("tutorial-cin-run-1920x1080.png")
	check(bool(gp.attempt.get("ran", false)) and String(gp.attempt.variant.get("input", "")) != "" and String(gp.assembly_output().output).contains(String(gp.attempt.variant.input) + "
"), "...run: a real terminal: what was typed, echoed where cin reads it, then a new line (%s)" % String(gp.assembly_output().output).c_escape())
	# [Sir, 2026-12-01] the run box and both buttons always whole and clickable, at the longest run and the longest
	# program in any bank (STRING's "Name an enemy": 10 lines, a 4-line run) and CIN's, at both window sizes.
	var size_keep: Vector2i = get_window().size
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		get_window().size = res
		for case in [["scorch_and_burn", "scorch_and_burn", 0], ["string_curse_of_ra", "chant:string_curse_of_ra", 4]]: # (STRING's longest run: its chant set's)
			gp.cancel_assembly()
			c.session.grimoire.found[case[0]] = true
			c.session.meta.unlocked.erase(case[0]) # sealed again (a right Submit unlocks at once)
			gp.select_page(case[0])
			gp.start_assembly(case[0])
			gp.attempt.variant = CodeAssemblyR.variants(case[1])[case[2]]
			gp.attempt.order = range((gp.attempt.variant.lines as Array).size())
			gp.submit()
			vw.flip = {}
			vw.rebuild()
			vw.interrupt()
			vw.idle = 0.0
			for i in 60:
				rig.step(1.0 / 60.0)
				vw.step(1.0 / 60.0)
			for i in 4: await frame()
			shot("assembly-run-%s-%dx%d.png" % [case[0], res.x, res.y])
			var runbox: Control = vw.right_vp.find_child("AssemblyRun", true, false)
			var unb: Control = vw.right_vp.find_child("Continue", true, false)
			var page := Rect2(Vector2.ZERO, Vector2(vw.right_vp.size))
			var ok: bool = runbox != null and unb != null and unb.is_visible_in_tree()
			if ok:
				var rr: Rect2 = runbox.get_global_rect()
				var bb: Rect2 = unb.get_global_rect()
				if not page.encloses(bb) or bb.intersects(rr) or bb.position.y < rr.end.y: ok = false
				ok = ok and page.encloses(rr)
			check(ok, "%dx%d, %s's longest run: Page Unlocked!, the run box (%s) and Continue (%s) whole on the page, the button clear below it" % [res.x, res.y, case[0], runbox.get_global_rect() if runbox else "-", unb.get_global_rect() if unb else "-"])
	get_window().size = size_keep
	for i in 3: await frame()
	# [Sir, 2026-12-01] a bool's run reads true / false (its code says cout << boolalpha;).
	gp.cancel_assembly()
	c.session.grimoire.found["bool_barrier"] = true
	gp.select_page("bool_barrier")
	gp.start_assembly("bool_barrier")
	gp.attempt.order = range(gp.attempt.order.size())
	gp.submit()
	vw.flip = {}
	vw.rebuild()
	vw.interrupt()
	vw.idle = 0.0
	for i in 90:
		rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for i in 3: await frame()
	shot("bool-run-true-false-1920x1080.png")
	var bo := String(gp.assembly_output().output)
	check((bo.contains("true") or bo.contains("false")) and not bo.contains("1") and (gp.attempt.variant.lines as Array).has("  cout << boolalpha;"), "BOOL's run: the screen reads %s, as its cout << boolalpha; says" % bo.c_escape())
	gp.cancel_assembly()
	c.session.grimoire.found.erase("bool_barrier")
	ui.visible = true
	c.grimoire_panel.close()
	c.hide_overlays()
	if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
	c.tutorial.stop()
	s.meta.tutorial = keep.tutorial
	s.meta.unlocked = keep.unlocked
	s.meta.roster_free = keep.roster_free
	s.meta.owned = keep.owned
	s.grimoire.found.clear()
	s.restart()
	# Phase 6 [Sir, 2026-12-01; plan-tutorial §7, §8]: the skip prompt mid-part, the Tutorials menu, the stairs' portal.
	# The View's book closes on its own frames: let it finish (it was still sinking, closed, in front of the camera).
	var vw6: Node = c.grimoire_panel.view
	var vg := 0
	while vw6 != null and vw6.mode != "held" and vg < 600:
		await frame()
		vg += 1
	check(vw6 == null or vw6.mode == "held", "the Grimoire's View has closed before the menu shots (%s)" % (vw6.mode if vw6 else "-"))
	c.begin_tutorial()
	c.story_ui.skip()
	s.step(1.0 / 60.0)
	var pmn: CanvasLayer = c.pause_menu
	s.handle_action("pause")
	pmn._on("skip")
	for i in 3: await frame()
	shot("pause-skip-prompt-1920x1080.png")
	check(not c.tutorial_ui.visible, "paused: the Grimoire's dialogue (its portrait included) is hidden under the menu")
	var vr: Rect2 = get_viewport().get_visible_rect()
	check(pmn.skip_confirm.visible and vr.encloses(pmn.skip_confirm.get_global_rect()) and vr.encloses(pmn.box.get_global_rect()), "the skip prompt, on screen: \"%s\"" % pmn.skip_label.text)
	pmn._on("skip_no")
	pmn._on("resume")
	c.tutorial.stop()
	s.meta.tutorial = keep.tutorial
	s.meta.unlocked = keep.unlocked
	s.meta.roster_free = keep.roster_free
	s.meta.owned = keep.owned
	s.grimoire.found.clear()
	s.restart()
	var keep_tu: Dictionary = s.meta.tutorial.duplicate(true)
	s.meta.tutorial = {"done": ["pages", "stat_chant", "breakthrough", "combat"], "at": "", "granted": ["level2"]} # a save past the tutorial
	for i in 3: await frame()
	s.handle_action("pause")
	pmn._on("tutorials")
	for i in 3: await frame()
	shot("pause-tutorials-menu-1920x1080.png")
	check(not c.tutorial_ui.talk_root.visible and c.grimoire_panel.view.mode == "held", "behind the Tutorials menu: no portrait, no open book")
	var replay_on: bool = pmn.tutorial_rows.get_children().all(func(r): return not (r.get_node("Replay") as Button).disabled)
	check(pmn.tutorials.visible and vr.encloses(pmn.tutorials.get_global_rect()) and pmn.tutorial_rows.get_child_count() == 4 and replay_on, "the Tutorials menu: the 4 parts, each with Replay (in the field, calm), on screen")
	pmn._on("tutorials_back")
	pmn._on("resume")
	s.meta.tutorial = keep_tu
	var spt: Node3D = c.map1.stairs_portal
	place(c, spt.global_position + Vector3(0, 0, 5.5), 0.0, 4.0)
	await PortalWaitR.ready(get_tree(), spt) # built, as a player would see it
	for i in 3: c.session.step(1.0 / 60.0)
	c.publish(0.0)
	for i in 3: await frame()
	shot("stairs-top-portal-1920x1080.png")
	place(c, spt.global_position + Vector3(0, 0, 2.2), 0.0, 4.0)
	c.session.step(1.0 / 60.0)
	c.publish(0.0)
	check(is_instance_valid(spt) and c.target_in_view().kind == "portal" and c.hud.prompt.text == "F  Enter", "the stairs' top: an open portal, [F] Enter (%s)" % c.hud.prompt.text)
	check(c.map1.stairs.find_children("*PortalLantern*", "OmniLight3D", true, false).size() == 2, "two lanterns light the stairs' portal")
	# "Start Sandbox" [Sir, 2026-12-01]: the button and its confirm; then the Boss Node shortcut behind the spawn.
	s.restart()
	await frame()
	var me: String = s.settings.character
	var mo: RefCounted = c.meta_for("wizardess" if me == "wizard" else "wizard")
	var kp := {"tutorial": s.meta.tutorial.duplicate(true), "unlocked": s.meta.unlocked.duplicate(), "roster_free": s.meta.roster_free, "owned": s.meta.owned.duplicate()}
	var ko := {"tutorial": mo.tutorial.duplicate(true), "unlocked": mo.unlocked.duplicate(), "roster_free": mo.roster_free, "owned": mo.owned.duplicate()}
	s.handle_action("pause")
	pmn._on("sandbox")
	for i in 3: await frame()
	shot("pause-sandbox-confirm-1920x1080.png")
	check(pmn.sandbox_confirm.visible and pmn.sandbox_yes.visible and vr.encloses(pmn.sandbox_confirm.get_global_rect()) and vr.encloses(pmn.box.get_global_rect()), "the pause menu: \"Start Sandbox\" and its confirm, on screen (\"%s\")" % pmn.sandbox_label.text)
	pmn._on("sandbox_yes")
	for i in 3: await frame()
	var sbp: Node3D = c.map1.sandbox_portal
	place(c, c.spawn.at, 180.0, 4.0) # at the spawn, turned round
	await PortalWaitR.ready(get_tree(), sbp)
	c.publish(0.0)
	for i in 3: await frame()
	shot("sandbox-boss-portal-1920x1080.png")
	check(is_instance_valid(sbp) and not sbp.sealed and not get_viewport().get_camera_3d().is_position_behind(sbp.global_position) and sbp.find_children("*PortalLantern*", "OmniLight3D", true, false).size() == 2, "Sandbox: an open Boss Node portal right behind the spawn, two lanterns lighting it")
	for k in kp: s.meta.set(k, kp[k])
	s.meta.sandbox = false
	for k in ko: mo.set(k, ko[k])
	mo.sandbox = false
	s.grimoire.found.clear()
	s.restart()
	win.size = size0
	for i in 3: await frame()

## The View Grimoire's spreads to Sir's reference [Sir, 2026-12-01; docs/reference/grimoire-pages/] at 1920x1080: a
## spell with the loadout strip, a passive page, Page Unlocked!, the full rules, the contents without filter tabs.
func view_pages_captures(c: Node3D) -> void:
	var s: RefCounted = c.session
	var gp: CanvasLayer = c.grimoire_panel
	var vw: Node = gp.view
	var rig: Node3D = c.pcombat.rig
	var win := get_window()
	var size0: Vector2i = win.size
	win.size = Vector2i(1920, 1080)
	c.park_enemies()
	if not gp.visible:
		s.handle_action("grimoire")
		for i in int((vw.TUCK_WAIT_S + vw.RISE_S + vw.OPEN_TOTAL_S) * 60.0) + 30:
			rig.step(1.0 / 60.0)
			vw.step(1.0 / 60.0)
	var settle := func() -> void:
		vw.flip = {}
		vw.rebuild()
		vw.interrupt()
		vw.idle = 0.0
		for i in 60:
			rig.step(1.0 / 60.0)
			vw.step(1.0 / 60.0)
	if String(gp.tab) != "grimoire": gp.show_tab("grimoire")
	var lp := func(n: String) -> Node: return vw.left_vp.find_child(n, true, false)
	var rp := func(n: String) -> Node: return vw.right_vp.find_child(n, true, false)
	# A spell: the loadout strip under its example; the corner links.
	gp.select_page("bool_barrier")
	settle.call()
	gp.equip_selected("spell_4")
	settle.call()
	for i in 3: await frame()
	shot("view-spell-loadout-1920x1080.png")
	var row: Node = lp.call("EquipRow")
	check(row != null and row.get_child_count() == 5 and lp.call("slot_spell_1") != null and lp.call("slot_passive") != null and lp.call("unequip_spell_4") != null and gp.status_text == "Equipped BOOL: Barrier.", "a spell's spread: the loadout strip's 5 slots under its example, × on its own slot, \"%s\"" % gp.status_text)
	check(lp.call("ToContents") != null and lp.call("PrevPage") != null and rp.call("FullRules") != null and rp.call("NextPage") != null, "the corners: Table of Contents and Previous Page on the left, Full rules and Next Page on the right")
	# A passive page: its hint.
	gp.status_text = ""
	gp.select_page("main_function")
	settle.call()
	for i in 3: await frame()
	shot("view-passive-page-1920x1080.png")
	var hint_ok := false
	for l in vw.left_vp.find_children("*", "Label", true, false): if (l as Label).text == "Choose the passive slot [5].": hint_ok = true
	check(hint_ok, "a passive page: \"Choose the passive slot [5].\"")
	# The full rules.
	vw.toggle_more()
	settle.call()
	for i in 3: await frame()
	shot("view-full-rules-1920x1080.png")
	check(bool(vw.more) and rp.call("FullRules") != null, "Full rules: the precise rules on the right page")
	vw.toggle_more()
	# Page Unlocked!
	s.grimoire.found["variable_medical_reserve"] = true
	s.meta.unlocked.erase("variable_medical_reserve")
	gp.select_page("variable_medical_reserve")
	gp.start_assembly("variable_medical_reserve")
	gp.attempt.order = range(gp.attempt.order.size())
	gp.submit()
	settle.call()
	for i in 3: await frame()
	shot("view-page-unlocked-1920x1080.png")
	var head: Node = rp.call("AssemblyHeading")
	check(s.grimoire.is_unlocked("variable_medical_reserve") and head != null and (head as Label).text == "Page Unlocked!" and rp.call("Continue") != null and rp.call("AssemblyRun") != null, "a right Submit: Page Unlocked! at once, the run, and Continue")
	gp.finish_assembly()
	# The contents, no filter tabs.
	vw.jump_to(0)
	settle.call()
	for i in 3: await frame()
	shot("view-contents-1920x1080.png")
	check(vw.right_vp.find_children("*", "OptionButton", true, false).is_empty() and gp.find_children("TypeFilter", "", true, false).is_empty() and vw.right_vp.find_children("*", "LineEdit", true, false).size() >= 1, "the Table of Contents: no type tabs; the search (Trace a name) kept")
	gp.close()
	c.hide_overlays()
	if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
	win.size = size0
	var vg := 0
	while vw.mode != "held" and vg < 600:
		await frame()
		vg += 1

## Style C, "show" [Sir, 2026-12-01]: the small box over what the Grimoire explains: "sealed" over the open book, the
## chant's explanation over the Player ID, at both sizes, never overlapping its target. Then a failed Code Assembly,
## dealt again at once, reshuffled.
func show_captures(c: Node3D) -> void:
	var s: RefCounted = c.session
	var ui: CanvasLayer = c.tutorial_ui
	var gp: CanvasLayer = c.grimoire_panel
	var vw: Node = gp.view
	var rig: Node3D = c.pcombat.rig
	var win := get_window()
	var size0: Vector2i = win.size
	var keep: Dictionary = s.meta.tutorial.duplicate(true)
	c.park_enemies()
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		win.size = res
		for i in 3: await frame()
		for case in [["pages", "sealed", "grimoire", "book"], ["stat_chant", "chant_intro", "player_id", "card"]]:
			var start_profile: bool = String(case[3]) == "book" # "sealed" over a tutorial's start: MAIN found, COUT and CIN sealed, an empty loadout
			var kept_book := {"roster_free": s.meta.roster_free, "unlocked": s.meta.unlocked.duplicate(), "owned": s.meta.owned.duplicate(), "found": s.grimoire.found.duplicate(), "loadout": c.pcombat.loadout.duplicate()}
			if start_profile:
				if gp.visible:
					gp.close()
					c.hide_overlays()
					if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
					var vgb := 0
					while vw.mode != "held" and vgb < 600:
						await frame()
						vgb += 1
				s.meta.roster_free = false
				s.meta.unlocked = []
				s.meta.owned = ["cout_revelation", "scorch_and_burn"]
				s.grimoire.found.clear()
				for id in ["main_function", "cout_revelation", "scorch_and_burn"]: s.grimoire.found[id] = true
				for sl in ["spell_1", "spell_2", "spell_3", "spell_4", "passive"]: c.pcombat.equip(sl, null)
			if not gp.visible: # a fresh open: the book up, level, on its contents
				s.handle_action("grimoire")
				for i in int((vw.TUCK_WAIT_S + vw.RISE_S + vw.OPEN_TOTAL_S) * 60.0) + 30:
					rig.step(1.0 / 60.0)
					vw.step(1.0 / 60.0)
			if String(case[2]) == "player_id":
				gp.show_tab("player_id")
				for i in 120: await frame() # the card comes up on its own frames
			s.meta.tutorial = {"done": [], "at": ""}
			c.tutorial.start(String(case[0]), true)
			var steps_arr: Array = c.tutorial.data.steps
			for k in steps_arr.size():
				if String(steps_arr[k].id) == String(case[1]): c.tutorial.step_i = k
			c.tutorial.line_i = 0
			c._tutorial_show()
			ui.space() # the line whole
			vw.interrupt()
			vw.idle = 0.0
			for i in 6: await frame()
			ui._layout()
			shot("tutorial-show-%s-%dx%d.png" % [case[3], res.x, res.y])
			var vr: Rect2 = get_viewport().get_visible_rect()
			check(ui.style == "show" and not ui.blur.visible and ui.show_target.has_area() and not ui.show_rect.intersects(ui.show_target) and vr.encloses(ui.show_rect) and not ui.portrait.get_global_rect().intersects(ui.show_target) and ui.portrait.get_index() > ui.box.get_index(), "%dx%d: \"%s\" in the show box, clear of the %s (%s; it %s), its small Grimoire over the box's edge, no blur" % [res.x, res.y, case[1], case[3], ui.show_rect, ui.show_target])
			if start_profile:
				var vg_ok: bool = c.pcombat.loadout.values().all(func(pg): return pg == null) and not s.grimoire.is_unlocked("cout_revelation") and s.grimoire.is_found("main_function")
				var unlocked_n := -1
				for l in vw.right_vp.find_children("*", "Label", true, false):
					var m := RegEx.create_from_string("([0-9]+) of ([0-9]+) pages unlocked").search((l as Label).text)
					if m != null: unlocked_n = int(m.get_string(1))
				check(vg_ok and unlocked_n >= 0 and unlocked_n <= 1, "%dx%d: the book behind \"sealed\" is a tutorial's start: MAIN found, COUT and CIN sealed, the loadout empty; the Contents say %d unlocked" % [res.x, res.y, unlocked_n])
				gp.close()
				c.hide_overlays()
				if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
				var vgc := 0
				while vw.mode != "held" and vgc < 600:
					await frame()
					vgc += 1
				s.meta.roster_free = kept_book.roster_free
				s.meta.unlocked = kept_book.unlocked
				s.meta.owned = kept_book.owned
				s.grimoire.found = kept_book.found
				for sl in kept_book.loadout: c.pcombat.equip(sl, kept_book.loadout[sl])
			c.tutorial.stop()
			if String(case[2]) == "player_id": # closed again: the next size opens the book afresh
				gp.close()
				c.hide_overlays()
				if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
				var vg0 := 0
				while vw.mode != "held" and vg0 < 600:
					await frame()
					vg0 += 1
	win.size = size0
	for i in 3: await frame()
	s.handle_action("grimoire")
	for i in int((vw.TUCK_WAIT_S + vw.RISE_S + vw.OPEN_TOTAL_S) * 60.0) + 30:
		rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	# A failed Code Assembly, dealt again at once (the same puzzle, reshuffled).
	gp.show_tab("grimoire")
	s.grimoire.found["variable_medical_reserve"] = true
	s.meta.unlocked.erase("variable_medical_reserve")
	gp.select_page("variable_medical_reserve")
	gp.start_assembly("variable_medical_reserve")
	vw.flip = {}
	vw.rebuild()
	for i in 90:
		rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for i in 3: await frame()
	shot("assembly-before-submit-1920x1080.png")
	var tried: Array = (gp.attempt.order as Array).duplicate()
	var v0: Dictionary = gp.attempt.variant
	var rs: Dictionary = gp.submit()
	vw.rebuild()
	for i in 30: vw.step(1.0 / 60.0)
	for i in 3: await frame()
	shot("assembly-failed-reshuffled-1920x1080.png")
	check(not rs.ok and bool(rs.get("reshuffled", false)) and gp.attempt.variant == v0 and gp.attempt.order != tried and gp.mode == "assembly", "a failed Submit: the same puzzle at once, reshuffled (%s -> %s)" % [str(tried), str(gp.attempt.order)])
	gp.cancel_assembly()
	gp.close()
	c.hide_overlays()
	if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
	s.meta.tutorial = keep
	var vg := 0
	while vw.mode != "held" and vg < 600:
		await frame()
		vg += 1

func breakthrough_captures(c: Node3D) -> void:
	var B = load("res://scripts/core/breakthrough.gd")
	var hud: CanvasLayer = c.chant_hud
	var pr: Dictionary = B.problem_by_id("second_seal")
	var titles := {}
	for pg in pr.pages: titles[pg] = String(c.session.grimoire.page(String(pg)).title)
	var draft := "#include <iostream>
#include <string>
using namespace std;

int main() {
  string foe = \"Forest Ghoul\"; // the foe
  int beams = 4.7;
  char rune = 'K';
  cout << foe.length();
  cout << \" \"
  cout << beams;
  return 0;
}"
	var win := get_window()
	var size0: Vector2i = win.size
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		win.size = res
		for i in 3: await frame()
		hud.open(pr, "Depth 5", c.session.meta.unlocked, titles, draft)
		for i in 3: await frame()
		shot("breakthrough-problem-%dx%d.png" % [res.x, res.y])
		var unowned: int = hud.chips.get_children().filter(func(ch): return String(ch.name).begins_with("Chip_unowned")).size()
		var owned: int = hud.chips.get_children().filter(func(ch): return String(ch.name).begins_with("Chip_owned")).size()
		check(hud.is_open() and owned >= 1 and unowned >= 1 and hud.editor.text == draft and hud.vars_label.text.contains("int beams = 4.7;") and hud.expect_label.text == "12 4 K", "%dx%d: the chant's window: %d owned and %d unowned page chips, the variables, the expected output, the editor" % [res.x, res.y, owned, unowned])
		var r: Dictionary = B.check(pr, draft)
		hud.set_result(String(r.message))
		for i in 2: await frame()
		shot("breakthrough-error-%dx%d.png" % [res.x, res.y])
		check(String(r.kind) == "error" and hud.result_label.text.contains("Line 10"), "an interpreter error under the editor: %s" % r.message)
		hud.set_countdown(7.0)
		for i in 2: await frame()
		shot("breakthrough-countdown-%dx%d.png" % [res.x, res.y])
		check(hud.countdown_label.visible and hud.countdown_label.text == "Hostiles return in 7", "the countdown: %s" % hud.countdown_label.text)
		hud.close()
		# [Sir, 2026-11-30] teaching patterns: after a wrong chant, its output beside the expected one with a hint;
		# the Remember page's example code opened.
		var miss: String = String(pr.solution).replace("cout << rune;", "rune = rune;")
		var wr: Dictionary = B.check(pr, miss)
		hud.open(pr, "Depth 5", c.session.meta.unlocked, titles, miss, wr)
		hud.toggle_example()
		for i in 3: await frame()
		var wimg := shot("breakthrough-wrong-try-%dx%d.png" % [res.x, res.y])
		# [Sir, 2026-11-30] the written skeleton reads dim: its text is measurably darker than the chant's own lines.
		var skel_l := text_luma(wimg, hud.editor, 0)
		var body_l := text_luma(wimg, hud.editor, 4)
		check(hud.skeleton_line(0) and not hud.skeleton_line(4) and skel_l > 0.0 and body_l > 0.0 and skel_l < body_l * 0.75, "%dx%d: the skeleton line's text is dimmer than a chant line's (%.3f vs %.3f)" % [res.x, res.y, skel_l, body_l])
		hud.task_scroll.ensure_control_visible(hud.example_label)
		for i in 3: await frame()
		shot("breakthrough-example-code-%dx%d.png" % [res.x, res.y])
		check(hud.last_box.visible and String(hud.last_label.text).contains("Did you print rune?") and hud.example_label.get_parent().visible, "a wrong chant's output beside the expected one, with a hint; the example code open")
		hud.close()
	win.size = size0
	for i in 3: await frame()

## The compass with the full HUD [Sir, 2026-11-30: after the Objectives removal]: in the field at the start
## and in a combat chunk. (The suite hides it for its world-pixel checks; here it is shown as in play.)
func compass_captures(c: Node3D) -> void:
	c.park_enemies()
	c.session.restart()
	await get_tree().physics_frame
	c.route_hud.suppressed = false
	c.hud.visible = true
	place(c, c.spawn.at, 0.0, 4.0)
	c.publish(0.0)
	for i in 3: await frame()
	shot("hud-compass-field.png")
	var field_ok: bool = c.route_hud.visible and c.route_hud.active()
	var main1: int = int(c.route.main_line()[1].id)
	c._m1_arrive(main1)
	await get_tree().physics_frame
	for i in 300: c.session.step(1.0 / 60.0) # through the arrival's blackout: In-Combat
	c.park_enemies()
	place(c, c.player.global_position, 0.0, 4.0)
	c.publish(0.0)
	for i in 3: await frame()
	shot("hud-compass-combat.png")
	check(field_ok and c.route_hud.visible and c.rules.phase == "combat", "the compass shows in the field and in a combat chunk (%s)" % c.rules.phase)
	c.route_hud.suppressed = true

## The turned panel's numbers: the inner edge's height over the outer's, the smallest glyph unit (in screen px at a
## window `width` wide) among the bars' numbers and tags and the strip's captions and XP line, the panel's rect.
func hud3d_metrics(vt: Control, pc: Control, width: float) -> Dictionary:
	var inner_x: float = 175.0 if vt.wand_left else -2.0
	var outer_x: float = -2.0 if vt.wand_left else 175.0
	var inner_h: float = vt.point(inner_x, 34).y - vt.point(inner_x, -2).y
	var outer_h: float = vt.point(outer_x, 34).y - vt.point(outer_x, -2).y
	var px: float = width / vt.size.x
	var unit_strip: float = 177.0 / pc.size.x
	var glyphs := [ # [x, y, unit] in reference space: the bars' numbers and tags, the strip's captions and XP line
		[8.0, 1.0, 1.9], [8.0, 20.0, 1.45], [148.0, 4.0, 1.25], [148.0, 22.0, 1.25],
		[-2.0 + 9.0 * unit_strip, -32.0, pc.CAPTION_UNIT * unit_strip], [-2.0 + 96.0 * unit_strip, -32.0, pc.CAPTION_UNIT * unit_strip], [-2.0 + 120.0 * unit_strip, -19.0, pc.XP_UNIT * unit_strip]]
	var smallest := INF
	for g in glyphs:
		var a: Vector2 = vt.point(g[0], g[1])
		smallest = minf(smallest, minf(a.distance_to(vt.point(g[0] + g[2], g[1])), a.distance_to(vt.point(g[0], g[1] + g[2]))) * px)
	return {"ratio": inner_h / maxf(outer_h, 0.001), "glyph": smallest, "rect": vt.panel_rect()}

## The vitals block turned in 3D [Sir, 2026-11-30]: the variants (yaw/pitch), then the chosen one out of and
## in combat at 1280x720 and 1920x1080. The near (outer) edge is taller than the far (inner) one.
func hud3d_captures(c: Node3D) -> void:
	var vt: Control = c.hud.vitals
	var pc: Control = c.hud.progress_card
	c.pcombat.rig.visible = false
	var keep := [vt.yaw_deg, vt.pitch_deg, vt.view_d]
	var win0 := get_window()
	var size_v: Vector2i = win0.size
	win0.size = Vector2i(1280, 720) # the variants at the smaller size: readability is judged there
	for i in 3: await frame()
	for v in [[22.0, 6.0, 420.0], [30.0, 8.0, 300.0], [34.0, 9.0, 260.0]]:
		vt.yaw_deg = v[0]
		vt.pitch_deg = v[1]
		vt.view_d = v[2]
		vt.queue_redraw()
		for i in 2: await frame()
		shot("hud3d-variant-yaw%d-pitch%d-d%d.png" % [int(v[0]), int(v[1]), int(v[2])])
		var m: Dictionary = hud3d_metrics(vt, pc, 1280.0)
		print("HUD3D yaw %d pitch %d d %d: inner/outer %.2f, smallest glyph unit %.2f px at 1280x720, rect %s" % [int(v[0]), int(v[1]), int(v[2]), m.ratio, m.glyph, m.rect])
	win0.size = size_v
	for i in 3: await frame()
	vt.yaw_deg = keep[0]
	vt.pitch_deg = keep[1]
	vt.view_d = keep[2]
	vt.queue_redraw()
	var mm: Dictionary = hud3d_metrics(vt, pc, 1280.0)
	var head_scale: float = (vt.header_point(Vector2(pc.size.x * 0.5, pc.size.y)).y - vt.header_point(Vector2(pc.size.x * 0.5, 0)).y) / (pc.size.y * 177.0 / pc.size.x)
	var bar_scale: float = (vt.point(87, 34).y - vt.point(87, -2).y) / 36.0
	check(mm.ratio <= 0.85 and head_scale < bar_scale, "the vitals block is one turned panel: its inner edge %.0f%% of its outer (85%% at most); pitched back, the header above the bars recedes (%.3f vs %.3f px per unit)" % [mm.ratio * 100.0, head_scale, bar_scale])
	check(mm.glyph >= 1.5, "its smallest glyph unit stays readable at 1280x720: %.2f px (1.5 at least)" % mm.glyph)
	check(Rect2(Vector2.ZERO, vt.size).encloses(mm.rect) and (mm.rect.get_center().x > vt.size.x * 0.5) != vt.wand_left, "fully on screen, on the wand's side %s" % mm.rect)
	var win := get_window()
	var size0: Vector2i = win.size
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		win.size = res
		for i in 4: await frame()
		for combat in [false, true]:
			pc.set_combat(combat, "12 S" if combat else "") # the band as the game sets it ("12 S")
			vt.queue_redraw()
			for i in 2: await frame()
			var img := shot("hud3d-final-%dx%d-%s.png" % [res.x, res.y, "combat" if combat else "calm"])
			var ox: Array = [vt.header_point(Vector2(pc.size.x, 0)).x, vt.header_point(pc.size).x, vt.point(175, -2).x, vt.point(175, 34).x] if not vt.wand_left else [vt.header_point(Vector2.ZERO).x, vt.header_point(Vector2(0, pc.size.y)).x, vt.point(-2, -2).x, vt.point(-2, 34).x]
			var drift: float = (ox.max() - ox.min()) * float(img.get_width()) / vt.size.x
			check(drift <= 1.0, "%dx%d %s: the panel's outer edge stands vertical, from the header's top to the MP bar (%.2f px drift)" % [res.x, res.y, "combat" if combat else "calm", drift])
			check(img.get_width() == res.x or res == size0, "captured at %dx%d (%dx%d)" % [res.x, res.y, img.get_width(), img.get_height()])
	pc.set_combat(false, "")
	win.size = size0
	for i in 3: await frame()
	c.pcombat.rig.visible = true

## Mortis the Necromancer [Sir, 2026-11-30; docs/plan-mortis-boss.md]: idle, each skill's telegraph, his
## orbs, the boss HP bar and the Soul Field, from 7 m in front of him (the held book hidden).
func mortis_captures(c: Node3D) -> void:
	c.park_enemies()
	c._m1_arrive(c.route.boss_id)
	await get_tree().physics_frame
	for i in 3: c._map1_step(1.0 / 60.0, c.session.run.time)
	var m: CharacterBody3D = c.boss()
	check(m != null, "the Boss node holds Mortis")
	if m == null: return
	c.route_hud.suppressed = true
	c.hud.visible = false
	c.pcombat.rig.visible = false # the held book would cover him
	var at: Vector3 = c.player.global_position
	var mat: Vector3 = at + Vector3(0, 0, -7.0)
	mat.y = c.map1.height_at(Vector2(mat.x, mat.z))
	var hold := func() -> void:
		m.global_position = mat
		m.velocity = Vector3.ZERO
		m.facing = Vector3(0, 0, 1)
		m.act = ""
		m.fight_t0 = c.session.run.time
		for k in ["swing_ready", "snatch_ready", "summon_ready", "steal_ready"]: m.set(k, 1.0e9)
		m.move_speed = 0.0
		m.health.hp = m.health.max_hp
		m.shackled = false
		c.boss_orbs.reset()
		c.soul_field.end()
		c.player.health.hp = c.player.health.max_hp
	hold.call()
	place(c, at, 0.0, 9.0)
	for i in 30: c.session.step(1.0 / 60.0)
	place(c, at, 0.0, 9.0)
	c.publish(0.0)
	for i in 3: await frame()
	var idle := shot("mortis-idle.png")
	m.visible = false
	await frame()
	var gone := shot("mortis-hidden.png")
	m.visible = true
	check(exact_diff(idle, gone) > 400 and m.anim.current_animation == "idle", "Mortis stands, idle, 7 m off (%d samples)" % exact_diff(idle, gone))
	# Each telegraph at a moment inside it: [act, how to start it, seconds in, file].
	var tele := [["swing", "swing_ready", 0.3, "mortis-tele-staff.png", Vector3(0, 0, -2.6)],
		["snatch", "snatch_ready", 0.8, "mortis-tele-snatch.png", Vector3(0, 0, -12.0)],
		["summon", "summon_ready", 1.5, "mortis-tele-summon.png", Vector3(0, 0, -7.0)],
		["steal_charge", "steal_ready", 2.0, "mortis-tele-steal-charge.png", Vector3(0, 0, -7.0)],
		["steal_release", "steal_ready", 3.4, "mortis-tele-steal-orbs.png", Vector3(0, 0, -7.0)],
		["shackle", "", 1.0, "mortis-tele-shackle.png", Vector3(0, 0, -7.0)]]
	for tl in tele:
		hold.call()
		mat = at + (tl[4] as Vector3)
		mat.y = c.map1.height_at(Vector2(mat.x, mat.z))
		m.global_position = mat
		if String(tl[1]) != "": m.set(String(tl[1]), c.session.run.time)
		else: m.health.hp = m.health.max_hp * 0.49 # Soul Shackle at half HP
		for i in int(round(float(tl[2]) * 60.0)):
			c.session.step(1.0 / 60.0)
			place(c, at, 0.0, 9.0) # the player stands (the swing would knock nothing; the orbs would)
			c.player.health.hp = c.player.health.max_hp
		c.publish(0.0)
		for i in 3: await frame()
		var img := shot(String(tl[3]))
		if String(tl[0]) == "steal_release": check(not c.boss_orbs.orbs.is_empty(), "Soul Steal's orbs in flight")
		check(m.act == String(tl[0]) and m.anim.current_animation == String(tl[0]) and distinct(idle, img) and c.route_hud.winding_up(m) == (String(tl[0]) != "steal_release"), "%s: Mortis plays its clip (%s), the compass's amber %s" % [tl[0], m.clip_of.get(tl[0], "?"), "on" if String(tl[0]) != "steal_release" else "off (firing)"])
	# The Soul Field: the shackle's burst, looked down on from inside it.
	for i in 12: c.session.step(1.0 / 60.0)
	place(c, at, 0.0, -32.0)
	c.publish(0.0)
	for i in 3: await frame()
	var field_img := shot("mortis-soul-field.png")
	c.soul_field.node.visible = false
	await frame()
	var no_field := shot("mortis-soul-field-hidden.png")
	c.soul_field.node.visible = true
	check(c.soul_field.active(c.session.run.time) and exact_diff(field_img, no_field) > 300, "the Soul Field lies on the ground round him (%d samples)" % exact_diff(field_img, no_field))
	# The boss HP bar, with the HUD.
	c.pcombat.rig.visible = true
	c.hud.visible = true
	c.route_hud.suppressed = false
	m.health.hp = m.health.max_hp * 0.62
	place(c, at, 0.0, 9.0)
	for i in 30: c.publish(1.0 / 60.0)
	for i in 3: await frame()
	var bar := shot("mortis-hp-bar.png")
	var bb: Control = c.boss_bar
	var vw: float = get_viewport().get_visible_rect().size.x
	var k: float = bar.get_width() / vw # the capture's pixels per logical pixel
	var red: Color = bar.get_pixel(int((vw * 0.5 - bb.W * 0.5 + 20) * k), int((bb.TOP + 31) * k))
	var empty: Color = bar.get_pixel(int((vw * 0.5 + bb.W * 0.5 - 20) * k), int((bb.TOP + 31) * k))
	check(bb.visible and bb.band == "MORTIS THE NECROMANCER" and red.r > 0.8 and red.g < 0.35 and empty.r < 0.5, "the boss bar: MORTIS THE NECROMANCER over his HP (62%%: red %s, the empty end %s)" % [red, empty])
	c.boss_orbs.reset()
	c.soul_field.end()
	c.route_hud.suppressed = true

## Stillmoon Heights' night sky [Sir, 2026-11-30]: the field at the start, the stairs looking up (the
## fog's two looks: the sky over the fog, chosen, and the fog over the sky), a combat chunk, the moon.
func sky_captures(c: Node3D) -> void:
	var env: Environment = (c.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var moon: DirectionalLight3D = c.map1.find_child("Moon", false, false)
	var d: Vector3 = moon.global_transform.basis.z
	check(env.background_mode == Environment.BG_SKY and env.sky != null and (env.sky.sky_material as ShaderMaterial).shader.resource_path.ends_with("sky_env_stillmoon.gdshader"), "Map 1 has its night sky")
	home(c)
	place(c, c.spawn.at, 0.0, 14.0) # the field at the start, looking up over the stairs
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	shot("fp-m1-sky-field-start.png")
	place(c, c.map1.STAIRS_FOOT + Vector3(0, 0, -8), 0.0, 22.0) # on the stairs, looking up
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var a_look := shot("fp-m1-sky-stairs-up.png")
	var chosen: float = env.fog_sky_affect
	env.fog_sky_affect = 0.85 # the other look: the fog over the sky
	for i in 3: await frame()
	var b_look := shot("fp-m1-sky-stairs-up-fogged.png")
	env.fog_sky_affect = chosen
	check(luma(a_look, 0.9) > luma(b_look, 0.9) + 0.005 or exact_diff(a_look, b_look) > 2000, "the two looks differ: the sky over the fog, the fog over the sky")
	var yaw := rad_to_deg(atan2(-d.x, -d.z))
	place(c, c.spawn.at + Vector3(0, 0, 8), yaw, rad_to_deg(asin(d.y)) - 8.0) # the moon in frame
	c._map1_step(0.0, c.session.run.time)
	for i in 3: await frame()
	var mimg := shot("fp-m1-sky-moon.png")
	var cam: Camera3D = c.player.camera
	var at: Vector2 = cam.unproject_position(cam.global_position + d * 100.0) / cam.get_viewport().get_visible_rect().size * Vector2(mimg.get_size())
	var px := Vector2i(clampi(int(at.x), 0, mimg.get_width() - 1), clampi(int(at.y), 0, mimg.get_height() - 1))
	var disc: float = mimg.get_pixelv(px).get_luminance()
	var off: float = mimg.get_pixelv(Vector2i(px.x, clampi(px.y + mimg.get_height() / 6, 0, mimg.get_height() - 1))).get_luminance()
	check(disc > 0.45 and disc > off + 0.25, "the moon is a bright disc where the Moon light shines from (%.2f against %.2f nearby)" % [disc, off])
	place(c, field(c) + Vector3(0, 0, 10), 0.0, 14.0) # a combat chunk on its cooldown, its fog open to 60 m
	c.rules.phase = "cooldown"
	c.rules.phase_t = 30.0
	for i in 120: c._map1_step(1.0 / 60.0, c.session.run.time) # the fog settles open
	for i in 3: await frame()
	shot("fp-m1-sky-combat.png")
	check(env.fog_sky_affect < 0.4, "a combat chunk's open fog shows the sky (%.2f)" % env.fog_sky_affect)

## Entering a portal [Sir, 2026-11-30]: the [F] prompt, the light swelling, the arrival; the compass with
## the gold main-line gem, the Boss node's violet gem, and none in a fight.
func portal_entry_captures(c: Node3D) -> void:
	var rh: Control = c.route_hud
	var t: RefCounted = c.route
	c.hud.visible = true
	var mp: Node3D = c.map1.main_portal()
	check(mp != null, "chunk 1's main-line portal is out")
	if mp == null: return
	await PortalWaitR.ready(get_tree(), mp) # it builds itself first [Sir, 2026-12-01]; [F] once it is done
	# Solid [Sir, 2026-11-30]: walked at, from the front and from the side, the player stops at its edge
	# with the [F] prompt up.
	var front: Vector3 = mp.global_transform.basis.z
	front.y = 0.0
	front = front.normalized()
	var side: Vector3 = front.cross(Vector3.UP)
	for v in [["front", front, 0.0], ["side", side, -90.0]]:
		place(c, mp.global_position + (v[1] as Vector3) * 8.0, rad_to_deg(mp.rotation.y) + float(v[2]), 4.0)
		c.session.step(1.0 / 60.0)
		await get_tree().physics_frame
		for i in 150: c.simulate({"move": Vector2(0, 1)}, 1.0 / 60.0)
		c.publish(0.0)
		for i in 3: await frame()
		shot("blocked-%s.png" % v[0])
		var l: Vector3 = mp.to_local(c.player.global_position)
		check(not mp.clear_of(c.player.global_position) and (absf(l.x) > mp.SOLID.x or absf(l.z) > mp.SOLID.z) and c.hud.prompt.text == "F  Enter", "walked at from the %s: stopped at the portal's edge, the [F] prompt up (%s)" % [v[0], c.hud.prompt.text])
	shot("portal-prompt.png")
	check(c.hud.prompt.text == "F  Enter", "near the portal: the [F] Enter prompt (%s)" % c.hud.prompt.text)
	shot("compass-main-marker.png")
	check(rh.compass_marks.any(func(m): return m[0] == "portal"), "the compass's gold gem marks the main-line portal")
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	while c.portal_entry.active() and c.portal_entry.light() < 0.6:
		c.session.step(1.0 / 60.0)
	c.publish(0.0)
	await frame()
	var mid := shot("portal-brighten.png")
	check(c.portal_entry.light() >= 0.6 and luma(mid, 0.6) > 0.35, "the portal's light fills the screen (luma %.2f)" % luma(mid, 0.6))
	while c.portal_entry.active(): c.session.step(1.0 / 60.0)
	for i in 40: c.session.step(1.0 / 60.0) # the arrival: In-Combat, the fog opening from 3 m
	c.publish(0.0)
	for i in 3: await frame()
	shot("portal-arrival.png")
	check(c.rules.phase == "combat" and rh.marker_target().is_empty(), "on the other side: In-Combat at once; in a fight the compass shows no portal gem")
	shot("compass-no-marker.png")
	c.park_enemies()
	var c5: int = int(t.main_line()[5].id)
	t.clear_chunk(c5)
	c._m1_arrive(c5) # on its cooldown: its portals out, the Boss node's among them
	for i in 6: c.session.step(1.0 / 60.0)
	c.publish(0.0)
	for i in 3: await frame()
	shot("compass-boss-marker.png")
	check(rh.compass_marks.any(func(m): return m[0] == "boss"), "chunk 5's portals out: the compass shows the Boss node's violet gem")
	c.park_enemies()

## Node portals [plan-map1-hills §5, Phase 4]: each kind seen from 7 m (the arch, the roses, the nebula and
## its rings, the mist); the way back dimmer and pale.
func portal_captures(c: Node3D) -> void:
	var rh: Control = c.route_hud
	rh.suppressed = true
	var NP = load("res://scripts/world/node_portal.gd")
	var base: Vector3 = field(c) + Vector3(30, 0, 30)
	var lums := {}
	for kind in ["node", "back", "boss"]:
		var at: Vector3 = base
		at.y = c.map1.height_at(Vector2(at.x, at.z))
		var pt: Node3D = NP.make(c.map1, at, 0.0, kind)
		place(c, at + Vector3(0, 0, 7.5), 0.0, 14.0)
		c.rules._go("cooldown") # calm, the arrival's 3 m dip long over: the 60 m view
		c.rules.phase_t = 30.0
		for i in 60: c._map1_step(1.0 / 60.0, c.session.run.time) # the fog settles on it
		for i in 8: await frame()
		var img := shot("portal-%s.png" % kind)
		pt.visible = false
		await frame()
		var none := get_viewport().get_texture().get_image()
		check(exact_diff(img, none) > 1500, "a %s portal is drawn: the arch on its steps, roses, the nebula and its rings (%d samples)" % [kind, exact_diff(img, none)])
		lums[kind] = luma(img, 0.25)
		pt.free()
	check(float(lums.node) > float(lums.back), "the way back is the dimmer, paler variant (%.3f vs %.3f)" % [float(lums.back), float(lums.node)])
	rh.suppressed = false

## Map 1's compass [plan-map1-hills §5, Phase 5]: the boss guide, hostiles growing with
## closeness, a wind-up recoloured (the minimap and full map were removed [Sir, 2026-11-29]).
func route_hud_captures(c: Node3D) -> void:
	var rh: Control = c.route_hud
	rh.suppressed = false
	var t: RefCounted = c.route
	c.park_enemies()
	# Main chunk 1, cleared: its portals out round the player; the compass marks the main line's.
	var id1: int = int(t.main_line()[1].id)
	t.clear_chunk(id1)
	c._m1_arrive(id1)
	for i in 6: c._map1_step(1.0 / 60.0, c.session.run.time)
	var at: Vector3 = c.player.global_position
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
	var boss: Array = marks.filter(func(m): return m[0] == "portal")
	var sizes: Array = hostiles.map(func(m): return int(m[2]))
	var colours: Array = hostiles.map(func(m): return m[3])
	check(boss.size() == 1 and hostiles.size() == 2 and sizes.max() > sizes.min() and colours.has(rh.WINDUP) and colours.has(rh.HOSTILE), "compass: its gem marks the portal that continues the main line [plan-map1-hills §5]; two aggroed hostiles, the nearer drawn bigger (%s), the one winding up recoloured" % str(sizes))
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
	await portal_entry_captures(c)
	await portal_captures(c)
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
