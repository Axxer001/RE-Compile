extends RefCounted
# CH-01 [Sir, 2026-11-29]: the Wizard and the Wizardess. Stage 1: each character's own retro wand in
# the held rig (the Wizard by default), CastTip driving the tip (hand_origin(), the beams), the same
# length in the hand as the Ember Wand, and the character choice kept in the shared Settings.

static func run(check: Callable, c: Node3D) -> void:
	var st: RefCounted = c.session.settings
	var wand: Node3D = c.pcombat.wand
	var was: String = st.character
	st.set_value("character", "wizard")
	check.call(wand.character == "wizard" and wand.mounted != null and wand.mounted.find_child("Six-sided sapphire", true, false) != null, "the Wizard's sapphire wand is in the hand by default")
	var hidden: bool = wand.EMBER_MESHES.all(func(nm): var m = wand.asset.find_child(nm, true, false); return m == null or not m.visible)
	check.call(hidden and wand.mounted.get_parent() == wand.gesture_node, "the Ember meshes are hidden; the retro wand rides the rig's Gesture node (every clip moves it)")
	var ember_tip: Vector3 = wand.TIP
	check.call(wand.tip_local.distance_to(ember_tip) < 0.01 and wand.mounted.find_child("CastTip", true, false) != null, "CastTip lands on the Ember tip: the same length in the hand (%s vs %s)" % [str(wand.tip_local), str(ember_tip)])
	var cast_tip: Node3D = wand.mounted.find_child("CastTip", true, false)
	var rest_tip: Vector3 = wand.tip_rest_global()
	check.call(cast_tip.global_position.distance_to(rest_tip) < 0.03, "tip_rest_global() is the mounted CastTip (%.3f m apart at rest)" % cast_tip.global_position.distance_to(rest_tip))
	var origin: Vector3 = c.pcombat.hand_origin()
	check.call(origin.distance_to(rest_tip) < 0.001 or origin.distance_to(c.player.camera.global_position) < 0.001, "spells and beams leave from the CastTip (hand_origin)")
	st.set_value("character", "wizardess")
	check.call(wand.character == "wizardess" and wand.mounted.find_child("Violet pearl", true, false) != null and wand.mounted.find_child("Six-sided sapphire", true, false) == null and wand.tip_local.distance_to(ember_tip) < 0.01, "switching to the Wizardess puts her amethyst wand in the hand, the tip in the same place")
	st.set_value("character", "necromancer")
	check.call(st.character == "wizard" and wand.character == "wizard", "an unknown character falls back to the Wizard")
	st.set_value("character", "wizardess")
	var path := "user://test_character_settings.cfg"
	check.call(st.save(path) == OK, "the settings with the character save")
	var t: RefCounted = st.get_script().new()
	t.load_from(path)
	check.call(t.character == "wizardess", "the character choice round-trips through the shared settings file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	st.set_value("character", was)

# CH-01 stage 3: switching only "anywhere calm"; the menus grey the option out with the reason.
static func run_rules(check: Callable, c: Node3D) -> void:
	var s = c.session
	var es: RefCounted = c.espells
	var calm: String = c.switch_block_reason()
	check.call(calm == "", "calm: a switch is allowed (%s)" % calm)
	var blocked := {}
	var probe := func(label: String, setup: Callable, undo: Callable) -> void:
		setup.call()
		blocked[label] = c.switch_block_reason()
		undo.call()
	probe.call("dead", func(): c.died_at = s.run.time, func(): c.died_at = -1.0)
	probe.call("combat", func(): c.director.in_combat = true, func(): c.director.reset())
	probe.call("grimoire", func(): c.grimoire_panel.visible = true, func(): c.grimoire_panel.visible = false)
	probe.call("chanting", func(): c.grimoire_panel.visible = true; c.grimoire_panel.mode = "chant", func(): c.grimoire_panel.mode = "browse"; c.grimoire_panel.visible = false)
	probe.call("INT", func(): es.int_state = {"phase": "init"}, func(): es.int_state = {})
	probe.call("DOUBLE", func(): es.dbl = {"phase": "ready"}, func(): es.dbl = {})
	probe.call("charging", func(): es.cin_charge_start = s.run.time, func(): es.cin_charge_start = -INF)
	probe.call("draining", func(): es.drain_mode = "drain", func(): es.drain_mode = "")
	probe.call("shots", func(): c.projectiles.launch("basic", c.player.global_position + Vector3(0, 1, 0), Vector3.FORWARD, {}), func(): c.projectiles.reset())
	var open: Array = blocked.keys().filter(func(k): return String(blocked[k]) == "")
	check.call(open.is_empty(), "a switch is refused when dead, in combat, in the Grimoire, chanting, mid-INT/DOUBLE, charging, draining or with spells in flight (allowed: %s) %s" % [str(open), str(blocked)])
	check.call(String(blocked.chanting) == "Not while chanting" and String(blocked.dead).begins_with("Not while dead"), "each refusal says why (%s / %s)" % [blocked.chanting, blocked.dead])
	# The pause menu and the Settings tab grey it out with the reason; a refused request changes nothing.
	var pm: CanvasLayer = c.pause_menu
	c.director.in_combat = true
	pm.refresh_switch()
	var off: bool = pm.buttons.switch.disabled and pm.switch_reason.visible and pm.switch_reason.text == "Not in combat"
	var sp: CanvasLayer = pm.panel
	sp.show_tab("character")
	var sp_off: bool = sp.switch_button.disabled and sp.character_reason.text == "Not in combat" and sp.character_buttons.wizardess.disabled
	var refused: String = c.request_switch("wizardess")
	check.call(off and sp_off and refused == "Not in combat" and s.settings.character == "wizard", "in combat the pause menu's Switch and the Character tab are greyed out with \"Not in combat\"; a request is refused")
	c.director.reset()
	pm.refresh_switch()
	sp.refresh_character()
	check.call(not pm.buttons.switch.disabled and pm.buttons.switch.text == "Switch to the Wizardess" and not pm.switch_reason.visible and not sp.character_buttons.wizardess.disabled, "calm again: \"Switch to the Wizardess\" is live")
	# The pause menu's Switch does it, and back.
	c.player.health.hp = 777.0
	pm.open()
	pm._on("switch")
	var there: bool = s.settings.character == "wizardess" and c.pcombat.wand.character == "wizardess" and c.player.health.hp > 777.0
	c.request_switch("wizard")
	check.call(there and s.settings.character == "wizard" and is_equal_approx(c.player.health.hp, 777.0) and c.switch_log.size() >= 2, "the pause menu's Switch goes to the Wizardess (fresh); switching back restores the Wizard (HP %.0f)" % c.player.health.hp)
	sp.close()
	pm.close()
	c._snaps.clear()

# CH-01 stage 4: the 5 s switch sequence, driven tick by tick.
static func run_sequence(check: Callable, c: Node3D) -> void:
	var s = c.session
	var seq: Node = c.switch_seq
	var dt := 1.0 / 60.0
	c.player.health.hp = 612.0
	var t0: float = s.run.time
	c.switching = true
	seq.start("wizardess")
	var swapped_at := -1.0
	var stepped := false
	var held := 0.0
	var frames := 0
	while seq.active() and frames < 600:
		var before: float = seq.t
		seq.tick(dt if frames != 160 else 0.5) # one long frame (a slow load): the clock never jumps
		if frames == 160: held = seq.t - before
		if swapped_at < 0.0 and seq.loaded: swapped_at = before
		if frames == 100:
			c.game_step(dt)
			stepped = is_equal_approx(s.run.time, t0)
		frames += 1
	var loads: Array = seq.log.filter(func(e): return String(e[1]).begins_with("load"))
	var beats: Array = seq.log.filter(func(e): return String(e[1]).begins_with("beat"))
	var end_t: float = float(seq.log.back()[0])
	check.call(loads.size() == 1 and String(loads[0][1]) == "load (map 1.00)" and swapped_at >= 2.4 and swapped_at < 2.6, "the arriving world loads once, behind the fully opaque map (at %.2f s: %s)" % [swapped_at, str(loads)])
	var top: float = 0.0
	var bare_high := 0
	for h in seq.heights:
		top = maxf(top, float(h[1]))
		if float(h[1]) > seq.H2 + 0.01 and float(h[2]) < 1.0: bare_high += 1
	check.call(top <= seq.H2 + 0.01 and bare_high == 0, "the 3D view never rises above %.0f m (top %.1f m): above it only the map shows, so the void never does" % [seq.H2, top])
	check.call(absf(end_t - 5.0) < 0.1 and beats.size() == 6 and held <= 1.0 / 30.0 + 1e-4, "about 5 s (%.2f s), a thump at each of the 6 stage changes; a slow frame holds (+%.3f s), never skips" % [end_t, held])
	check.call(stepped, "the game is paused and input blocked during the sequence (the run clock stood still)")
	check.call(not c.switching and c.lofi.source == c.player.camera and s.settings.character == "wizardess" and c.pcombat.wand.character == "wizardess" and c.hud.visible and not seq.map_layer.visible and not seq.grade_layer.visible, "it lands in the Wizardess's first person: her wand, the HUD back, the map and grade gone")
	# And back, instantly (tests), to the Wizard as he was.
	c.request_switch("wizard")
	check.call(s.settings.character == "wizard" and is_equal_approx(c.player.health.hp, 612.0), "back to the Wizard as he was (HP %.0f)" % c.player.health.hp)
	# The map's route: both characters' trees inside the painting's corridor, camp at the bottom.
	seq.trees = {"wizard": seq.tree_for("wizard"), "wizardess": load("res://scripts/core/route_tree.gd").make(4242, "wizardess")}
	var inside := true
	var top_y := 9999.0
	for id in seq.trees:
		for nd in seq.trees[id].nodes:
			var p: Vector2 = seq.node_px(id, int(nd.id))
			if p.x < seq.CORRIDOR.x or p.x > seq.CORRIDOR.y or p.y < seq.ROUTE_TOP_Y - 0.5 or p.y > seq.CAMP_PX.y + 0.5: inside = false
			top_y = minf(top_y, p.y)
	check.call(inside and seq.node_px("wizard", 0) == seq.CAMP_PX and seq.node_px("wizardess", 0) == seq.CAMP_PX and is_equal_approx(top_y, seq.ROUTE_TOP_Y), "both route trees fit the map's corridor (x 640-1279), from the camp up to the Heartwood [plan-map1-branching-route §5]")
	c._snaps.clear()
