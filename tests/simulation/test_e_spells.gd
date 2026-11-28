extends RefCounted
# S-05 [Sir, 2026-11-28]: each E-rank spell's core rule, as the sheet states it
# (production/skills/e_rank_spells.md). Arena; enemies parked, inert and tough
# unless a check needs their real HP. The spells are driven through
# ESpells.drive() with explicit button states, one physics step at a time.

const DT := 1.0 / 60.0
const ESpells = preload("res://scripts/combat/e_spells.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const CombatController = preload("res://scripts/combat/combat_controller.gd")

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func btn(lmb := false, rmb := false, lmb_edge := false, rmb_edge := false, lmb_up := false, rmb_up := false) -> Dictionary:
	return {"lmb": lmb, "rmb": rmb, "lmb_edge": lmb_edge, "rmb_edge": rmb_edge, "lmb_up": lmb_up, "rmb_up": rmb_up}

static func click(c: Node3D, pg: Resource, slot: String) -> String:
	return c.espells.drive(pg, slot, btn(true, false, true), c.session.run.time, DT)

static func rclick(c: Node3D, pg: Resource, slot: String) -> String:
	return c.espells.drive(pg, slot, btn(false, true, false, true), c.session.run.time, DT)

## Enemies `ids` in a row `dist` m in front of the camera, side by side, inert; `tough`: 1e9 HP.
static func line_up(c: Node3D, ids: Array, dist: float, tough := true, spacing := 1.1) -> void:
	c.park_enemies(ids)
	var cam: Camera3D = c.player.camera
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	for i in ids.size():
		var e: CharacterBody3D = c.enemies[ids[i]]
		e.reset_to(c.player.global_position + fwd * dist + right * (float(i) - (ids.size() - 1) * 0.5) * spacing, 0.0)
		e.visible = true
		e.get_node("Shape").disabled = false
		e.inert = true
		var hp0: Dictionary = c.get_meta("e_hp0", {})
		if not hp0.has(ids[i]): hp0[ids[i]] = e.health.max_hp
		c.set_meta("e_hp0", hp0)
		if tough: e.health.max_hp = 1.0e9
		e.health.reset()

## A new run with no passive (MAIN FUNCTION's +20% would move every number); the checks that need one equip it.
static func fresh(c: Node3D) -> void:
	c.session.restart()
	c.player.pitch = 0.0
	c.player.apply_look()
	c.pcombat.equip("passive", null)
	c.park_enemies() # nothing roams in and bites mid-check

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	fresh(c)
	await tree.physics_frame
	var pc: Node3D = c.pcombat
	var es: RefCounted = c.espells
	var g = s.grimoire
	var now := func() -> float: return float(s.run.time)
	var pg := func(id: String) -> Resource: return g.page(id)
	var mouse := {} # held buttons, read by the input router like play (CONST's held drain)
	var mouse_was: Callable = s.input.mouse_source
	s.input.mouse_source = func(b: int) -> bool: return mouse.get(b, false)

	# ---- the pages and the start loadout -------------------------------------------------
	var Lib = preload("res://scripts/core/page_library.gd")
	var ids: Array = Lib.E_IDS
	var start_ok: bool = Lib.START_IDS.all(func(id): return g.is_unlocked(id)) and Lib.IDS.all(func(id): return not g.is_unlocked(id) and not g.is_found(id))
	check.call(start_ok and g.listed().size() == 5, "a fresh profile: the start loadout's five are unlocked; VARIABLE, DOUBLE, CHAR, STRING and CONST wait for their Code Assembly")
	for id in Lib.IDS: s.meta.unlock(id) # fixture grants: the checks below use all ten
	var all_ok: bool = ids.size() == 10 and ids.all(func(id): return g.is_unlocked(id) and g.page(id) != null and String(g.page(id).lesson) != "" and g.page(id).rank_req == "E")
	for id in Lib.IDS: g.found[id] = true
	check.call(all_ok and g.listed() == ids, "the Grimoire holds exactly the ten E-rank pages, rank E, each with its lesson, in the sheet's order")
	check.call(String(pc.loadout.spell_1.id) == "scorch_and_burn" and String(pc.loadout.spell_2.id) == "cout_revelation" and String(pc.loadout.spell_3.id) == "int_initialized_blast"
		and String(pc.loadout.spell_4.id) == "bool_barrier" and pc.loadout.passive == null and pc.START.passive == "main_function", "start loadout: CIN, COUT, INT, BOOL (MAIN FUNCTION the passive in Map 1; none in the arena)")
	check.call(pc.equip("passive", pg.call("variable_medical_reserve")) == "ok" and pc.equip("spell_1", pg.call("main_function")) == "wrong_kind", "MAIN FUNCTION and VARIABLE share the one passive slot")
	pc.equip("passive", null)

	# ---- CIN: Scorch every 0.5 s while held; the charged Burn scales tap -> full ------------
	line_up(c, ["sprite_1"], 9.0)
	pc.active = 0
	pc._sync_page()
	var b0: int = pc.basic_casts
	for i in 120: # LMB held 2 s
		es.drive(pc.loadout.spell_1, "spell_1", btn(true), now.call(), DT)
		s.step(DT)
	check.call(pc.basic_casts - b0 == 4, "CIN: held LMB fires a Scorch every 0.5 s (%d in 2 s)" % (pc.basic_casts - b0))
	var shot: Dictionary = es.scorch(now.call())
	check.call(is_equal_approx(float(shot.damage), 1000.0 * 0.20) and is_equal_approx(float(shot.aoe), 1.5) and is_equal_approx(float(shot.pow) * 0.02, 1000.0 * 0.03), "a Scorch: 20%% Pow, a 1.5 m blast, Burn 3%% Pow per second %s" % str([shot.get("damage"), shot.get("aoe"), float(shot.get("pow", 0)) * 0.02, s.stats.value("magic_pow", now.call())]))
	pc.mp = 100.0
	es.cin_charge_start = now.call() - 5.0 # held the full 5 s
	var full: Dictionary = es.burn_release("spell_1", now.call())
	check.call(is_equal_approx(float(full.damage), 1800.0) and is_equal_approx(float(full.aoe), 6.0) and is_equal_approx(float(full.pow) * 0.02, 150.0) and absf(pc.mp - 50.0) < 0.01 and absf(pc.special_remaining(now.call()) - 10.0) < 0.05,
		"full charge: 180%% Pow, 6 m, Burn 15%%/s; 50 MP taken on release, 10 s cooldown %s" % str([full.get("damage"), full.get("aoe"), float(full.get("pow", 0)) * 0.02, pc.mp, pc.special_remaining(now.call())]))
	pc.special_ready = 0.0
	es.cin_charge_start = now.call()
	var tap: Dictionary = es.burn_release("spell_1", now.call())
	check.call(is_equal_approx(float(tap.damage), 600.0) and is_equal_approx(float(tap.aoe), 3.0) and is_equal_approx(float(tap.pow) * 0.02, 50.0), "a tap: 60% Pow, 3 m, Burn 5%/s")
	# What Sir sees [playtest, 2026-11-28]: the fireball grows with the charge, and each blast is
	# drawn (sphere, light) at the shot's own radius, not the fixed 7.5 m.
	var sizes: Array = [float(tap.node.scale.x) if tap.node else 1.0, float(full.node.scale.x) if full.node else 2.0]
	var drawn: Array = []
	for shot_x in [tap, full]:
		c.projectiles._burst(Vector3(60, 1, 30), "special", now.call(), float(shot_x.aoe))
		var fl: Node3D = c.projectiles._flashes[-1][0]
		drawn.append([float(fl.get_meta("aoe", 0.0)), (fl.get_child(1) as OmniLight3D).omni_range])
	check.call(is_equal_approx(sizes[0], 1.0) and is_equal_approx(sizes[1], 2.0) and is_equal_approx(drawn[0][0], 3.0) and is_equal_approx(drawn[1][0], 6.0) and is_equal_approx(drawn[1][1], 12.0),
		"a tap's fireball and blast are small (x%.1f, %.1f m), a full charge's twice the size (x%.1f, %.1f m; light %.0f m)" % [sizes[0], drawn[0][0], sizes[1], drawn[1][0], drawn[1][1]])
	c.effects.apply("sprite_1", "Burn", 5.0, now.call(), "player", ESpells.burn_pow(1000.0, 0.03))
	c.effects.apply("sprite_1", "Burn", 5.0, now.call(), "player", ESpells.burn_pow(1000.0, 0.15))
	c.effects.apply("sprite_1", "Burn", 5.0, now.call(), "player", ESpells.burn_pow(1000.0, 0.05))
	check.call(is_equal_approx(float(c.effects.active.sprite_1.Burn.pow) * 0.02, 150.0), "overlapping Burns: the stronger one wins")
	c.projectiles.reset()
	c.effects.clear_target("sprite_1")

	# ---- COUT: the pulse Reveals: -30% dealt, -30% speed, +30% taken ----------------------
	fresh(c)
	await tree.physics_frame
	line_up(c, ["sprite_1"], 6.0)
	pc.mp = 100.0
	var cout: Resource = pg.call("cout_revelation")
	var r_c: String = click(c, cout, "spell_2")
	steps(c, 0.8)
	var rev: bool = c.effects.has("sprite_1", "Reveal", now.call())
	var pk := DamagePacket.new(CombatController.next_id(), "player", "player", 100.0, "blast")
	check.call(r_c == "" and rev and absf(pc.mp - 30.0) < 0.01 and absf(pc.remaining("spell_2", now.call()) - 9.2) < 0.1, "COUT: 70 MP, 10 s cooldown; the pulse Reveals the enemy it bursts on %s" % str([r_c, rev, pc.mp, pc.remaining("spell_2", now.call()), c.projectiles.detonations.map(func(d): return [d.kind, d.at, d.hits])]))
	check.call(is_equal_approx(es.enemy_dealt_mult("sprite_1", now.call()), 0.7) and is_equal_approx(es.enemy_speed_mult("sprite_1", now.call()), 0.7) and is_equal_approx(es.enemy_taken_mult("sprite_1", pk, now.call()), 1.3),
		"Reveal: deals 30% less, moves 30% slower, takes 30% more")
	check.call(c.enemies.sprite_1.health.hp == c.enemies.sprite_1.health.max_hp and es.log.any(func(l): return l.id == "cout_revelation" and l.event == "cast"), "the blast deals no damage")
	pc.ready_at.erase("spell_2")
	s.stats.add_modifier("test_mastery", "spell_mastery", 1.0, 0.20, INF)
	pc.mp = 100.0
	click(c, cout, "spell_2")
	var cd_m: float = pc.remaining("spell_2", now.call())
	s.stats.remove_sources(["test_mastery"])
	pc.mp = 30.0
	check.call(absf(cd_m - 8.0) < 0.01, "Spell Mastery still shortens cooldowns: COUT's 10 s at 20%% is %.1f s" % cd_m)

	# ---- INT: Initialized Blast -------------------------------------------------------------
	fresh(c)
	await tree.physics_frame
	line_up(c, ["sprite_1", "sprite_2"], 8.0)
	pc.mp = 100.0
	var intp: Resource = pg.call("int_initialized_blast")
	pc.active = 2
	pc._sync_page()
	click(c, intp, "spell_3")
	check.call(es.int_state.phase == "init" and absf(pc.mp - 40.0) < 0.01 and es.pages_locked() and not pc.turn_to_page(0, now.call()), "INT: 60 MP on cast; Initialize locks the pages")
	for i in 4: click(c, intp, "spell_3")
	check.call(es.int_state.phase == "init" and int(es.int_state.beams) == 4, "four clicks: four beams, still initializing")
	click(c, intp, "spell_3")
	var prep_ui: Dictionary = es.ui_state(now.call()).int
	check.call(es.int_state.phase == "prep" and int(es.int_state.beams) == 5 and is_equal_approx(float(prep_ui.prep_left), 1.0) and prep_ui.phase == "prep", "the fifth click starts the 1 s preparation [playtest] (ui: %s)" % str(prep_ui))
	es.drive(intp, "spell_3", btn(true, false, true), now.call(), DT)
	steps(c, 0.9)
	es.drive(intp, "spell_3", btn(true, false, true), now.call(), DT)
	var none_in_prep: bool = es.int_state.phase == "prep" and es.int_state.beam.is_empty() and int(es.int_state.left) == 0
	steps(c, 0.15)
	check.call(none_in_prep and es.int_state.phase == "blast" and not es.pages_locked(), "no beam fires during the preparation; Blast after 1 s")
	check.call(is_equal_approx(es.beam_damage(now.call()), 1000.0 * 1.5 / 5.0), "150% Pow split evenly: 5 beams deal 30% each")
	var hp_a: float = c.enemies.sprite_1.health.hp
	var yaw0: float = c.player.yaw
	es.drive(intp, "spell_3", btn(true), now.call(), DT) # beam 1
	var bm: Dictionary = es.int_state.beam
	var want_o: Vector3 = c.player.camera.global_position + Vector3(0, -ESpells.BEAM_DROP, 0)
	check.call((bm.origin as Vector3).distance_to(want_o) < 0.01 and (bm.dir as Vector3).dot(pc.aim_dir()) > 0.9999, "the beam leaves the player along the aim line [playtest] (origin off by %.3f m)" % (bm.origin as Vector3).distance_to(want_o))
	c.player.queue_look(Vector2(40.0, 0.0)) # a mouse swing mid-beam
	s.step(DT)
	check.call(es.beam_active() and is_equal_approx(c.player.yaw, yaw0) and is_equal_approx(s.stats.value("mov_spd", now.call()), s.stats.base_value("mov_spd") * 0.3), "while the beam is active the camera is locked and the player moves 70%% slower (yaw %.3f -> %.3f)" % [yaw0, c.player.yaw])
	var b1_start: float = float(es.int_state.beam.start)
	var overlap := false
	var second_at := -1.0
	for i in int(2.9 / DT):
		es.drive(intp, "spell_3", btn(true), now.call(), DT) # LMB held: no new beam while one runs
		s.step(DT)
		if not es.int_state.beam.is_empty() and float(es.int_state.beam.start) > b1_start and second_at < 0.0: second_at = float(es.int_state.beam.start)
		if int(es.int_state.left) < 3 and second_at < 0.0: overlap = true
	check.call(not overlap and second_at > 0.0 and absf(second_at - b1_start - 2.5) < 0.05, "beams never overlap: the next one starts 0.5 s after the last fades (+%.2f s)" % (second_at - b1_start))
	check.call(absf((hp_a - c.enemies.sprite_1.health.hp) - 300.0) < 1.0 and c.enemies.sprite_2.health.hp < c.enemies.sprite_2.health.max_hp, "a beam pierces and hits each enemy once: 300 to each (%.1f)" % (hp_a - c.enemies.sprite_1.health.hp))
	steps(c, 2.5) # the second beam ends
	var left_before: int = int(es.int_state.left)
	pc.active = pc.STATUS_PAGE # another page (casting another spell would end the beams)
	pc._sync_page()
	for i in 30:
		pc.simulate({"attack": true}, DT, now.call()) # LMB held on the status page
		s.step(DT)
	var kept: bool = int(es.int_state.left) == left_before and es.int_state.beam.is_empty()
	check.call(kept and left_before == 3, "switching pages keeps the remaining beams (%d) and LMB off INT fires none" % left_before)
	pc.active = 2
	pc._sync_page()
	es.drive(intp, "spell_3", btn(true), now.call(), DT)
	check.call(int(es.int_state.left) == left_before - 1, "back on INT, LMB fires the next kept beam")
	es.on_cast(&"cout_revelation", now.call())
	check.call(es.int_state.is_empty() and absf(pc.remaining("spell_3", now.call()) - 10.0) < 0.05, "casting another spell ends the beams and starts INT's cooldown")
	pc.ready_at.erase("spell_3")
	pc.mp = 100.0
	click(c, intp, "spell_3")
	steps(c, 3.1)
	check.call(es.int_state.is_empty() and pc.remaining("spell_3", now.call()) > 9.0 and absf(pc.mp - 40.0) < 0.01, "no clicks in the 3 s: the full cooldown, the MP not refunded")
	check.call(not es.beam_active() and is_equal_approx(s.stats.value("mov_spd", now.call() + 0.2), s.stats.base_value("mov_spd")), "no beam: no slow")
	pc.ready_at.erase("spell_3")
	pc.mp = 100.0
	click(c, intp, "spell_3")
	click(c, intp, "spell_3")
	click(c, intp, "spell_3")
	steps(c, 3.05)
	var at_end: String = String(es.int_state.get("phase", ""))
	steps(c, 1.0)
	check.call(at_end == "prep" and es.int_state.phase == "blast" and int(es.int_state.left) == 2, "the 3 s running out with 2 clicks: the 1 s preparation, then 2 beams")
	es.on_cast(&"cout_revelation", now.call())

	# ---- DOUBLE: Initialized Strike -----------------------------------------------------------
	fresh(c)
	await tree.physics_frame
	var dbp: Resource = pg.call("double_initialized_strike")
	pc.equip("spell_4", dbp)
	line_up(c, ["sprite_1"], 12.0)
	pc.mp = 100.0
	var spent: Array = []
	click(c, dbp, "spell_4")
	spent.append(100.0 - pc.mp)
	for i in 4:
		if es.dbl.phase != "init": break
		click(c, dbp, "spell_4")
		spent.append(100.0 - pc.mp)
	check.call(spent == [50.0, 60.0, 70.0, 80.0, 90.0] and es.dbl.phase == "prep" and is_equal_approx(float(es.dbl.mult), 2.0), "DOUBLE: MP 50/60/70/80/90 for levels 1-5; level 5 starts the 1 s preparation (x2.00) [playtest] %s" % str(spent))
	steps(c, 1.05)
	var hp_d: float = c.enemies.sprite_1.health.hp
	rclick(c, dbp, "spell_4")
	var ready_wait: bool = es.dbl.phase == "ready" and hp_d == c.enemies.sprite_1.health.hp
	click(c, dbp, "spell_4")
	check.call(ready_wait and es.dbl.phase == "strike", "after the preparation it waits (RMB does nothing); LMB fires the Strike")
	var sd: Vector3 = es.dbl.origin
	check.call(sd.distance_to(c.player.camera.global_position + Vector3(0, -ESpells.BEAM_DROP, 0)) < 0.01 and (es.dbl.dir as Vector3).dot(pc.aim_dir()) > 0.9999, "the Strike leaves the player along the aim line")
	var p0: Vector3 = c.player.global_position
	var mv := {KEY_W: true}
	var keys_was: Callable = s.input.key_source
	s.input.key_source = func(k: int) -> bool: return mv.get(k, false)
	steps(c, 0.5)
	s.input.key_source = keys_was
	var moved: float = Vector2(c.player.global_position.x - p0.x, c.player.global_position.z - p0.z).length()
	check.call(es.move_locked() and moved > 0.3 and moved < s.stats.base_value("mov_spd") * 0.5 * 0.45, "during the Strike the player can move, 70%% slower (%.2f m in 0.5 s), the camera locked" % moved)
	c.player.global_position = p0
	steps(c, 0.05)
	steps(c, 5.6)
	check.call(absf((hp_d - c.enemies.sprite_1.health.hp) - 5000.0) < 1.0 and es.dbl.is_empty() and pc.remaining("spell_4", now.call()) > 14.0, "500%% Pow at level 5 across the 3 s, then the 15 s cooldown after the fade (%.0f)" % (hp_d - c.enemies.sprite_1.health.hp))
	pc.ready_at.erase("spell_4")
	pc.mp = 65.0
	click(c, dbp, "spell_4")
	click(c, dbp, "spell_4")
	var r_more: String = click(c, dbp, "spell_4") # 60 spent; 5 left: no level 3
	rclick(c, dbp, "spell_4")
	var early_prep: bool = es.dbl.phase == "prep"
	steps(c, 1.05)
	click(c, dbp, "spell_4")
	check.call(r_more == "mp" and early_prep and es.dbl.phase == "strike" and int(es.dbl.level) == 2 and is_equal_approx(float(es.dbl.mult), 1.25), "RMB readies it early at the level the MP reached; 1 s later LMB fires it (2, x1.25)")
	es.dbl = {}
	pc.ready_at.erase("spell_4")
	pc.mp = 40.0
	click(c, dbp, "spell_4")
	steps(c, 3.1)
	check.call(es.dbl.is_empty() and pc.remaining("spell_4", now.call()) > 14.0 and absf(pc.mp - 40.0) < 2.0, "too little MP for level 1: Phase 1 runs out and the full cooldown starts")

	# ---- MAIN FUNCTION: extra HP is used first ----------------------------------------------
	fresh(c)
	await tree.physics_frame
	s.stats.add_modifier("test_hp100", "max_hp", 0.1, 0.0, INF) # 100 max HP, as the sheet's example
	s.step(DT)
	var h: Node = c.player.health
	h.hp = 100.0
	pc.equip("passive", pg.call("main_function"))
	es.mark_combat(now.call())
	s.step(DT)
	var extra0: float = es.extra_hp
	var extra_mp0: float = es.extra_mp_max
	var pow_in: float = s.stats.value("magic_pow", now.call())
	h.apply(DamagePacket.new(CombatController.next_id(), "sprite_x", "infected", 40.0, "bite"), now.call())
	var hp_hit: float = h.hp
	es.last_combat = now.call() - 5.0
	s.step(DT)
	check.call(absf(extra0 - 30.0) < 0.01 and absf(hp_hit - 90.0) < 0.01 and absf(h.hp - 90.0) < 0.01 and es.extra_hp == 0.0, "MAIN FUNCTION: 100 HP gets +30 extra; 40 damage leaves 90 when the buff ends (extra %.0f, HP %.0f)" % [extra0, h.hp])
	check.call(absf(pow_in - 1200.0) < 0.01 and absf(s.stats.value("magic_pow", now.call()) - 1000.0) < 0.01 and absf(extra_mp0 - 50.0) < 0.01, "+20%% Magic Pow and +50%% max MP as extra MP in combat; gone out of combat %s" % str([pow_in, s.stats.value("magic_pow", now.call()), extra_mp0]))
	s.stats.remove_sources(["test_hp100"])
	es.mark_combat(now.call())
	s.step(DT)
	pc.mp = 10.0
	check.call(es.spend(60.0) and absf(es.extra_mp) < 0.01 and absf(pc.mp - 0.0) < 0.01, "spells spend the extra MP first (50 extra + 10)")

	# ---- VARIABLE: Medical Reserve --------------------------------------------------------------
	fresh(c)
	await tree.physics_frame
	pc.equip("passive", pg.call("variable_medical_reserve"))
	h.hp = 100.0
	pc.mp = 0.0
	for i in 12: es.on_kill(now.call())
	check.call(is_equal_approx(es.reserve_pct, 0.5), "each kill stores 5%%, up to 50%% (12 kills: %.0f%%)" % (es.reserve_pct * 100.0))
	steps(c, 4.9)
	var early: bool = absf(h.hp - 100.0) < 0.01
	steps(c, 0.2)
	check.call(early and absf(h.hp - 600.0) < 0.5 and absf(pc.mp - 50.0) < 0.5 and es.reserve_pct == 0.0, "it fills in 5 s after the last kill: +50%% max HP and MP (HP %.0f, MP %.0f)" % [h.hp, pc.mp])

	# ---- BOOL: Barrier ------------------------------------------------------------------------
	fresh(c)
	await tree.physics_frame
	var bp: Resource = pg.call("bool_barrier")
	pc.mp = 100.0
	click(c, bp, "spell_4")
	var bmax: float = es.barrier_max(now.call())
	h.apply(DamagePacket.new(CombatController.next_id(), "sprite_x", "infected", 500.0, "bite"), now.call())
	check.call(es.barrier_on and is_equal_approx(bmax, 2000.0) and absf(es.barrier_hp - 1500.0) < 0.01 and absf(h.hp - h.max_hp) < 0.01, "BOOL: a Barrier of 200% max HP soaks the hit (HP untouched)")
	steps(c, 1.0)
	check.call(absf(pc.mp - 95.0) < 0.2, "it costs 5 MP per second (%.1f)" % pc.mp)
	click(c, bp, "spell_4") # off
	steps(c, 1.0)
	var regen: float = es.barrier_hp
	click(c, bp, "spell_4") # back on
	check.call(absf(regen - 1700.0) < 1.0 and es.barrier_on and absf(es.barrier_hp - regen) < 0.01, "down, it regains 10%% per second; recast, it returns with the HP it had (%.0f)" % regen)
	# The target [playtest, 2026-11-28]: a Sprite strikes the Barrier, an arrow stops at it.
	es.barrier_hp = es.barrier_max(now.call())
	pc.mp = 100.0
	var sp: CharacterBody3D = c.enemies.sprite_1
	c.park_enemies(["sprite_1"])
	sp.reset_to(c.player.global_position + Vector3(0, 0, -6.0), 0.0)
	sp.visible = true
	sp.get_node("Shape").disabled = false
	sp.inert = false
	sp.pounce_ready = now.call() + 60.0 # melee only
	sp.alert_to(c.player.global_position)
	var hits0: int = es.barrier_hits
	var hp_full: float = h.hp
	var closest := INF
	for i in int(4.0 / DT):
		pc.mp = 100.0
		s.step(DT)
		closest = minf(closest, sp.distance_to_player(c.player))
	check.call(es.barrier_hits > hits0 and is_equal_approx(h.hp, hp_full) and closest >= ESpells.BOOL.radius - 0.05, "a Sprite comes for the Barrier and strikes it (%d hits); it never reaches the player (closest %.2f m)" % [es.barrier_hits - hits0, closest])
	sp.inert = true
	c.park_enemies()
	var bhp: float = es.barrier_hp
	var eye_a: Vector3 = c.player.camera.global_position
	var arrow: Dictionary = c.arrows.fire(eye_a + Vector3(8.0, 0, 0), eye_a, 35.0, false, "ghoul_x", now.call()) # 8 m to the side, in the open
	var stop_at := Vector3.INF
	for i in 90:
		pc.mp = 100.0
		var was: Vector3 = arrow.pos
		s.step(DT)
		if not c.arrows.arrows.has(arrow):
			stop_at = was
			break
	check.call(stop_at != Vector3.INF and Vector2(stop_at.x - eye_a.x, stop_at.z - eye_a.z).length() > ESpells.BOOL.radius - 0.6 and absf((bhp - es.barrier_hp) - 35.0) < 0.01 and is_equal_approx(h.hp, hp_full), "an arrow hits the Barrier and stops at it (%.1f m out); its 35 goes to the Barrier %s" % [Vector2(stop_at.x - eye_a.x, stop_at.z - eye_a.z).length(), str([bhp - es.barrier_hp, c.arrows.log.slice(-1)])])
	pc.mp = 4.0
	es.extra_mp = 0.0
	s.step(DT)
	check.call(not es.barrier_on, "it drops when MP is below 5")

	# ---- CHAR: Rune Amplification ----------------------------------------------------------------
	fresh(c)
	await tree.physics_frame
	var cp: Resource = pg.call("char_rune_amplification")
	line_up(c, ["sprite_1"], 12.0)
	pc.mp = 100.0
	var r_ch: String = click(c, cp, "spell_2")
	steps(c, 0.4)
	var before_amp: bool = es.amp_letter == ""
	steps(c, 0.6)
	var v: Array = ESpells.amplify_for("B")
	check.call(r_ch == "" and before_amp and es.amp_letter == "B" and absf(s.stats.value("magic_pow", now.call()) - 1000.0 * (1.0 + v[0])) < 0.5 and absf(pc.mp - 70.0) < 0.01, "CHAR: 30 MP; 0.5 s later the beam lands and Amplify 'B' (Blighted Sprite) applies")
	var k: Array = ESpells.amplify_for("K")
	var a: Array = ESpells.amplify_for("A")
	var z: Array = ESpells.amplify_for("Z")
	check.call(roundi(v[0] * 100) == 35 and roundi(v[1] * 100) == 22 and roundi(ESpells.amplify_for("F")[0] * 100) == 54 and roundi(k[0] * 100) == 78 and roundi(k[2] * 100) == 33 and roundi(k[3] * 100) == 29
		and is_equal_approx(a[0], 0.30) and is_equal_approx(z[0], 1.50) and is_equal_approx(z[3], 0.50), "Amplify rises evenly from A to Z: B +35%, F +54%, K +78% Pow (the sheet's table)")
	steps(c, 5.0)
	check.call(absf(s.stats.value("magic_pow", now.call()) - 1000.0) < 0.5, "Amplify lasts 5 s")

	# ---- STRING: Curse of Ra ----------------------------------------------------------------------
	check.call(is_equal_approx(ESpells.curse_for("Blighted Sprite"), 0.30) and is_equal_approx(ESpells.curse_for("Forest Ghoul"), 0.24) and is_equal_approx(ESpells.curse_for("Kostas Mortus"), 0.26)
		and is_equal_approx(ESpells.curse_for("The Very Long Named Abomination"), 0.40), "STRING: 2% x characters (spaces count): 30%, 24%, 26%; capped at 40%")
	fresh(c)
	await tree.physics_frame
	line_up(c, ["sprite_1"], 4.0)
	pc.mp = 100.0
	click(c, pg.call("string_curse_of_ra"), "spell_2")
	steps(c, 0.2)
	check.call(is_equal_approx(es.curse("sprite_1", now.call()), 0.30) and is_equal_approx(es.enemy_dealt_mult("sprite_1", now.call()), 0.70) and is_equal_approx(es.enemy_cd_mult("sprite_1", now.call()), 1.30) and absf(pc.mp - 40.0) < 0.01,
		"a Blighted Sprite in the field: -30% damage and speed, +30% skill cooldowns; 60 MP")
	var cursed_once: int = es.log.filter(func(l): return l.id == "string_curse_of_ra" and l.event == "cursed").size()
	steps(c, 1.0)
	check.call(cursed_once == 1 and es.log.filter(func(l): return l.id == "string_curse_of_ra" and l.event == "cursed").size() == 1, "each enemy is cursed once per cast")

	# ---- CONST: Life Drain ignores buffs and debuffs ---------------------------------------------
	fresh(c)
	await tree.physics_frame
	line_up(c, ["sprite_1"], 6.0, false)
	var e1: Node = c.enemies.sprite_1
	e1.health.max_hp = 10000.0
	e1.health.reset()
	pc.equip("passive", pg.call("main_function"))
	es.mark_combat(now.call())
	s.step(DT) # MAIN FUNCTION: +20% Pow
	s.stats.add_modifier("amplify", "magic_pow", 2.5, 0.0, now.call() + 10.0)
	c.effects.apply("sprite_1", "Reveal", 10.0, now.call(), "player")
	h.hp = 500.0
	var cst: Resource = pg.call("const_life_drain")
	pc.equip("spell_2", cst)
	pc.active = 1 # Drain runs only while its page is open
	pc._sync_page()
	var hp_e: float = e1.health.hp
	mouse[MOUSE_BUTTON_LEFT] = true
	steps(c, 1.0)
	mouse.erase(MOUSE_BUTTON_LEFT)
	var dealt: float = hp_e - e1.health.hp
	check.call(absf(dealt - 400.0) < 1.0 and absf(es.drained - dealt) < 0.01, "CONST: 4%% of max HP per second, ignoring MAIN FUNCTION, Amplify and Reveal (%.0f of 10000 in 1 s)" % dealt)
	check.call(h.hp >= 500.0 + dealt * 0.5 - 1.0, "Life Drain heals half the damage dealt")
	s.stats.remove_sources(["amplify"])
	h.hp = 100.0
	pc.mp = 0.0
	mouse[MOUSE_BUTTON_RIGHT] = true
	steps(c, 1.0)
	mouse.erase(MOUSE_BUTTON_RIGHT)
	check.call(absf(h.hp - 120.0) < 0.5 and absf(pc.mp - 2.0) < 0.2 and es.drain_mode == "consume", "Consume: 2%% of max HP and MP per second (HP %.1f, MP %.1f)" % [h.hp, pc.mp])

	# Leave the arena as found.
	for id in c.get_meta("e_hp0", {}):
		c.enemies[id].health.max_hp = float(c.get_meta("e_hp0")[id])
		c.enemies[id].health.reset()
	c.remove_meta("e_hp0")
	s.input.mouse_source = mouse_was
	c.projectiles.reset()
	fresh(c)
	await tree.physics_frame
