extends RefCounted
# P7 HUD (handoff §7): Lvl | Rank, HP and MP bars (cur/max), the mission
# tracker, no action bar (the held grimoire's pages show each slot's state,
# cooldown and ready since 2026-11-20) and the notifications (refused presses,
# stacking, refresh, cap).

const DT := 1.0 / 60.0

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	s.restart()
	await tree.physics_frame
	c.park_enemies()
	var hud: CanvasLayer = c.hud
	var pc: Node3D = c.pcombat
	var h: Node = c.player.health
	s.step(DT)
	var shown_objectives := false
	for n in hud.find_children("*", "Label", true, false):
		if (n as Label).is_visible_in_tree() and (n as Label).text.contains("Defeat 20 enemies"): shown_objectives = true
	check.call(hud.progress_card.rank == "E" and hud.progress_card.level == 1 and hud.objective_card == null and not shown_objectives and not hud.mission.is_visible_in_tree() and hud.mission.text.begins_with("Defeat 20 enemies (0/20)"), "HUD: no Objectives panel [Sir, 2026-11-30]; the mission's progress still runs underneath (%s)" % hud.mission.text.replace("\n", " "))
	h.hp = 400.0
	pc.mp = 30.0
	s.step(DT)
	# The wand vitals [2026-11-29] replace the top-left bars and the Barrier meter.
	var vt: Control = hud.vitals
	var vn0: Dictionary = vt.shown_numbers()
	check.call(hud.find_child("HPBar", true, false) == null and hud.find_child("BarrierBar", true, false) == null and vn0.hp == 400 and vn0.mp == 30 and is_equal_approx(vt.hp.y, 1000.0), "the wand vitals show the live HP and MP (%d, %d); the old bars and Barrier meter are gone" % [vn0.hp, vn0.mp])
	# Pure feeds (the HUD shows only what it is given): bonuses, the shield, the break latch, resets.
	c.set_process(false)
	var feed := func(hp_v: float, mhp: float, mp_v: float, mmp: float, u: Dictionary, left := false) -> void:
		hud.refresh({"level": 1, "rank": "E", "hp": hp_v, "max_hp": mhp, "mp": mp_v, "max_mp": mmp, "mission": "", "espells": u, "wand_left": left, "move": 0.0})
	hud.reset_vitals()
	feed.call(685.0, 1000.0, 42.0, 100.0, {"extra_hp": 300.0, "extra_hp_max": 300.0, "extra_mp": 50.0, "extra_mp_max": 50.0})
	var nb: Dictionary = vt.shown_numbers()
	check.call(nb.hp == 985 and nb.mp == 92 and vt.counts.is_empty(), "685/1000 HP + 300 and 42/100 MP + 50 read 985 HP and 92 MP; the first snapshot is silent (cues %s)" % str(vt.counts))
	feed.call(685.0, 1000.0, 42.0, 100.0, {"extra_hp": 120.0, "extra_hp_max": 300.0, "extra_mp": 50.0, "extra_mp_max": 50.0})
	check.call(vt.shown_numbers().hp == 805 and int(vt.counts.get("hurt", 0)) == 1, "spending part of the bonus HP drains it with one hurt cue (805)")
	feed.call(685.0, 1000.0, 42.0, 100.0, {})
	check.call(int(vt.counts.get("hurt", 0)) == 1 and vt.shown_numbers().hp == 685, "the bonus expiring at combat's end is quiet (no damage cue)")
	feed.call(685.0, 1000.0, 42.0, 100.0, {"barrier": {"on": true, "hp": 2000.0, "max": 2000.0}})
	feed.call(685.0, 1000.0, 42.0, 100.0, {"barrier": {"on": true, "hp": 760.0, "max": 2000.0}})
	var ns: Dictionary = vt.shown_numbers()
	check.call(ns.shield == 760 and ns.hp == 685 and int(vt.counts.get("guard_up", 0)) == 1 and int(vt.counts.get("guard_hit", 0)) == 1 and int(vt.counts.get("hurt", 0)) == 1, "a 2000 shield up, then a fully absorbed hit: only the shield changes (760)")
	feed.call(685.0, 1000.0, 42.0, 100.0, {"barrier": {"on": false, "hp": 760.0, "max": 2000.0}})
	check.call(not vt.shown_numbers().shield_on and int(vt.counts.get("fracture", 0)) == 0, "switched off: the shield lane leaves quietly (no fracture)")
	# A lethal hit through ESpells: barrier_hit then barrier_broken in one barrier_absorb call; overflow reaches HP.
	feed.call(685.0, 1000.0, 42.0, 100.0, {"barrier": {"on": true, "hp": 300.0, "max": 2000.0}})
	var es: RefCounted = c.espells
	es.barrier_on = true
	es.barrier_hp = 300.0
	var through: float = es.barrier_absorb(500.0)
	es.barrier_hp = 200.0 # it regenerates before the next snapshot
	es.barrier_on = false
	feed.call(485.0, 1000.0, 42.0, 100.0, {"barrier": {"on": false, "hp": 200.0, "max": 2000.0}})
	for i in 60: vt._process(1.0 / 60.0) # 1 s of the control's own clock
	feed.call(485.0, 1000.0, 42.0, 100.0, {"barrier": {"on": false, "hp": 400.0, "max": 2000.0}})
	for i in 20: vt._process(1.0 / 60.0)
	check.call(is_equal_approx(through, 200.0) and int(vt.counts.get("fracture", 0)) == 1 and int(vt.counts.get("break", 0)) == 1 and int(vt.counts.get("hurt", 0)) == 2, "a lethal shield hit: one fracture and one break (latched from barrier_broken, not re-read after regen); the 200 overflow is one HP hurt")
	hud.reset_vitals()
	feed.call(1000.0, 1000.0, 100.0, 100.0, {})
	var after: Dictionary = vt.counts.duplicate()
	for i in 60: vt._process(1.0 / 60.0)
	check.call(after == vt.counts and vt.break_age < 0.0 and vt.death_age < 0.0, "a respawn resets silently: no gain cue from the refill, no stale break or death")
	feed.call(0.0, 0.0, 0.0, 0.0, {})
	check.call(vt.shown_numbers().hp == 0 and vt.shown_numbers().mp == 0, "zero maximums clamp safely")
	# Regression [2026-11-29, Render "triangulation failed"]: the break pieces shrink to ~1e-7 px at the
	# end of their fall; a quad under a pixel of area is skipped, not handed to the triangulator.
	check.call(not vt.quad_drawable(2, -13, 32 * 1e-8, 7 * 1e-8) and not vt.quad_drawable(2, -13, 169 * 1e-4, 10) and vt.quad_drawable(2, -13, 32, 7), "a sub-pixel quad or a sliver (the shield fill as it grows from 0) is skipped; a real one draws")
	var right_r: Rect2 = vt.panel_rect()
	feed.call(500.0, 1000.0, 50.0, 100.0, {}, true)
	var left_r: Rect2 = vt.panel_rect()
	var vw: float = vt.size.x
	check.call(right_r.get_center().x > vw * 0.5 and left_r.get_center().x < vw * 0.5 and Rect2(Vector2.ZERO, vt.size).encloses(right_r) and Rect2(Vector2.ZERO, vt.size).encloses(left_r), "the vitals sit by the wand: right of centre for a right-hand wand, mirrored left for a left-hand wand, on screen")
	c.set_process(true)
	hud.reset_vitals()
	h.reset()
	# No action bar [Sir, 2026-11-20]: the held grimoire's pages show each slot's
	# page, cooldown and ready state (rig.page_info feeds the page ink).
	var rig: Node3D = pc.rig
	pc.mp = 100.0
	s.step(DT)
	var p2: Dictionary = rig.page_info(1)
	check.call(hud.find_child("ActionBar", true, false) == null and p2.title == "COUT: Revelation" and p2.state == "ready" and not rig.page_info(2).get("empty", false), "no HUD loadout bar; the book's page 2 shows Cultivate ready, pages 3-4 empty")
	var first: String = pc.use_slot("spell_2", Vector2.ZERO, s.run.time)
	s.step(DT)
	p2 = rig.page_info(1)
	check.call(first == "ok" and p2.state == "cooldown" and p2.frac > 0.95 and absf(float(p2.left) - 10.0) < 0.1, "used: the page shows the cooldown (ring %.2f, %.1f s left)" % [p2.frac, p2.left])
	for i in 300: s.step(DT) # 5 s of COUT's 10 s cooldown
	p2 = rig.page_info(1)
	check.call(absf(float(p2.frac) - 0.5) < 0.02 and absf(float(p2.left) - 5.0) < 0.1, "half way: the ring is half (%.2f), 5 s left" % p2.frac)
	# A refused press is announced.
	pc._notify(pc.use_slot("spell_2", Vector2.ZERO, s.run.time), "spell_2")
	check.call(c.notice == "COUT: Revelation is on cooldown", "a press on cooldown: 'COUT: Revelation is on cooldown'")
	# Rank-locked and MP-short pages say so.
	pc.loadout.spell_3 = s.grimoire.page("int_initialized_blast") # 60 MP; every E-rank page is equippable at once [S-05]
	pc.mp = 10.0
	s.step(DT)
	check.call(rig.page_info(2).state == "mp", "too little MP for a 60 MP spell: the page reads 'Not enough mana'")
	pc._notify(pc.use_slot("spell_3", Vector2.ZERO, s.run.time), "spell_3")
	check.call(c.notice == "Not enough MP", "a press without the MP: 'Not enough MP'")
	pc.mp = 100.0
	s.step(DT)
	check.call(rig.page_info(2).state == "ready", "with the MP: ready")
	# Notifications stack (newest last), refresh in place, cap at 4 and expire.
	var n0: int = c.notices.size()
	c.show_notice("Not enough MP", 1.0)
	var refreshed: bool = c.notices.size() == n0
	for t in ["a", "b", "c", "d", "e"]: c.show_notice(t, 1.0)
	s.step(DT)
	check.call(refreshed and c.notices.size() == 4 and hud.notice_box.get_child_count() == 4 and (hud.notice_box.get_child(3) as Label).text == "e", "notifications: the same text refreshes, at most 4 shown, newest last")
	for i in 70: s.step(DT)
	check.call(c.notices.is_empty() and hud.notice_box.get_child_count() == 0, "notifications expire on their timers")
	# [R12] No crosshair ring; the attack page shows its special's cooldown.
	check.call(hud.find_child("SpecialRing", true, false) == null, "no crosshair cooldown ring")
	pc.mp = 100.0
	pc.cast_special(s.run.time)
	s.step(DT)
	var full: float = float(rig.page_info(0).frac)
	for i in 180: s.step(DT)
	var later: float = float(rig.page_info(0).frac)
	pc.special_ready = s.run.time
	s.step(DT)
	check.call(full > 0.9 and later < full and later > 0.0 and float(rig.page_info(0).frac) == 0.0 and rig.page_info(0).attack, "page 1 shows the special's cooldown: full after the cast (%.2f), drains (%.2f), clear when ready" % [full, later])
	c.player.health.reset()
	s.meta.reset()
	s.restart()
	await tree.physics_frame
