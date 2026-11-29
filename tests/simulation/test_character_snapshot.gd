extends RefCounted
# CH-01 stage 2 [Sir, 2026-11-29]: per-character saves and EXACT snapshots, on Map 1.
#   - a round trip in each region (camp, Pathway #0, a field in its cooldown with exits, an exit
#     pathway after the field behind sealed) rebuilds the same world (journal replay: pathways,
#     seals, borders, exits, the world's rng) and puts back the player, the timers and the rules
#   - the two progressions are fully separate; switching restores each character exactly; the
#     Wizardess's first visit starts fresh at the camp
#   - a death resets only that character; saves survive a relaunch (and a damaged file falls back to
#     its backup); an unreadable snapshot falls back to the camp, keeping the progression

const World = preload("res://scripts/world/map1_world.gd")
const Snap = preload("res://scripts/core/world_snapshot.gd")
const Slots = preload("res://scripts/core/character_slots.gd")
const DT := 1.0 / 60.0

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func put(c: Node3D, at: Vector3) -> void:
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	c.player.global_position = at + Vector3(0, 0.05, 0)
	c.player.velocity = Vector3.ZERO
	c.fall_speed = 0.0

## The fields a restore must give back, in comparable form.
static func essence(c: Node3D) -> Dictionary:
	var s: Dictionary = Snap.capture(c)
	return {"world": Snap.world_print(c.map1), "phase": s.rules.phase, "cooldown": snappedf(float(s.rules.cooldown_left), 0.001), "exits": s.rules.exits,
		"queue": s.rules.queue, "node": s.rules.node_id, "route": s.route, "time": snappedf(float(s.run.time), 0.001), "pos": (s.player.pos as Vector3).snapped(Vector3.ONE * 0.01),
		"yaw": snappedf(float(s.player.yaw), 0.001), "hp": snappedf(float(s.player.hp), 0.01), "mp": snappedf(float(s.pcombat.mp), 0.01),
		"extra_hp": s.espells.extra_hp, "barrier": [s.espells.barrier_on, s.espells.barrier_hp], "mods": s.stats.modifiers.map(func(mo): return [mo.id, snappedf(float(mo.until), 0.001)]),
		"level": s.progression.level, "found": s.found, "pages": s.pages.size()}

static func diff(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(k): return var_to_str(a[k]) != var_to_str(b.get(k)))

## Capture, wreck the world (another map, the player moved, values changed), restore: the same?
static func round_trip(check: Callable, c: Node3D, label: String) -> void:
	var before := essence(c)
	var snap: Dictionary = c.capture_character()
	c.new_map(777)
	put(c, World.SPAWN.at)
	c.player.health.hp = 1.0
	c.pcombat.mp = 3.0
	c.rules.phase = "camp"
	c.session.restart()
	var why: String = c.restore_character(snap)
	var after := essence(c)
	var d := diff(before, after)
	check.call(why == "" and d.is_empty(), "%s: a snapshot round trip rebuilds the same world and run (differs: %s)" % [label, str(d)])

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	var m: Node3D = c.map1
	check.call(c.slots.root == "", "under tests the character slots write nothing (the player's saves are never touched)")
	var st: RefCounted = s.settings
	st.set_value("character", "wizard")
	c._metas.clear()
	c._snaps.clear()
	s.meta = c.meta_for("wizard")
	c.fixed_map_seed = 5151
	s.restart()
	await tree.physics_frame
	# ---- the camp, with timed state on the run clock ----
	put(c, World.SPAWN.at + Vector3(1.5, 0, -2.0))
	c.player.yaw = 0.7
	c.player.health.hp = 640.0
	c.pcombat.mp = 37.0
	c.espells.extra_hp = 120.0
	c.espells.barrier_on = true
	c.espells.barrier_hp = 900.0
	s.stats.add_modifier("ch01_test_buff", "mov_spd", 1.2, 0.0, s.run.time + 5.0)
	steps(c, 0.2)
	round_trip(check, c, "the camp")
	var mod: Array = s.stats.modifiers.filter(func(mo): return mo.id == "ch01_test_buff")
	check.call(mod.size() == 1 and absf(float(mod[0].until) - s.run.time - 4.8) < 0.02, "a 5 s buff still has its time left after the restore (%.2f s): the clock stood still" % (float(mod[0].until) - s.run.time if mod.size() == 1 else -1.0))
	# ---- Pathway #0 ----
	var pw0: Dictionary = m.pathways[0]
	put(c, World.path_point(pw0.pts, 18.0))
	steps(c, 0.2)
	check.call(c.rules.phase == "pathway" and bool(pw0.entered), "on Pathway #0")
	round_trip(check, c, "Pathway #0")
	# ---- a field in its cooldown, exits open ----
	m.skip_to_field()
	c.rules.phase = "cooldown"
	c.rules.cooldown_left = 73.5
	c.rules.node_id = int(m.chunk.node)
	c.route.clear_chunk(int(m.chunk.node))
	var ways: Array = c.route.ways_out(int(m.chunk.node))
	c.rules.exits = ways.size()
	c.rules.queue = []
	var at: Vector3 = m.end_combat(c.player.global_position, ways)
	while m.chunk.has("exit_job"):
		m.flush_jobs()
		m._advance_exit_build(m.chunk)
	put(c, at)
	steps(c, 0.2)
	var exits: Array = m.pathways.filter(func(pw): return pw.get("exit", false))
	check.call(exits.size() == ways.size() and ways.size() >= 2 and is_instance_valid(m.chunk.get("border")), "a cleared field in its cooldown, the tree's %d ways out built" % ways.size())
	round_trip(check, c, "a field in its cooldown with exits")
	# ---- an exit taken, the field behind unloaded ----
	var ex: Dictionary = m.pathways.filter(func(pw): return pw.get("exit", false))[0]
	c.rules.phase = "cooldown"
	put(c, World.path_point(ex.pts, 3.0))
	steps(c, 0.1)
	put(c, World.path_point(ex.pts, maxf(World.UNLOAD_M, float(ex.length) * 0.5) + 4.0)) # past the midpoint [plan-map1-branching-route §2]
	steps(c, 0.2)
	check.call(bool(ex.get("taken", false)) and m.old_chunk.is_empty() and not m.next_chunk.is_empty(), "an exit taken, the field behind unloaded out of sight, the next field built ahead")
	round_trip(check, c, "an exit pathway, the field behind unloaded")
	# ---- the switch rules on Map 1 (stage 3): fights, seals, the field closing, the Training Field ----
	var why_map := {}
	for ph in ["entering", "starting", "combat", "ending"]:
		var keep: String = c.rules.phase
		c.rules.phase = ph
		why_map[ph] = c.switch_block_reason()
		c.rules.phase = keep
	m.seal_busy_until_ms = Time.get_ticks_msec() + 800
	why_map.seal = c.switch_block_reason()
	m.seal_busy_until_ms = 0
	c.training.active = true
	why_map.training = c.switch_block_reason()
	c.training.active = false
	var cool: String = c.switch_block_reason()
	check.call(why_map.values().all(func(w): return String(w) != "") and cool == "", "on Map 1 a switch is refused while a fight enters, starts, runs or ends, while the fog seals, in the Training Field; allowed in a pathway (%s) %s" % [cool, str(why_map)])
	# ---- switching: separate progressions, exact returns ----
	s.progression.level = 4
	s.meta.unlock("double_initialized_strike")
	var wiz := essence(c)
	c.switch_character_now("wizardess")
	await tree.physics_frame
	var fresh: bool = s.progression.level == 1 and c.rules.phase == "camp" and m.camp_loaded and not s.meta.unlocked.has("double_initialized_strike") and c.pcombat.wand.character == "wizardess"
	check.call(fresh and c.switch_log.back() == ["wizard", "wizardess", "fresh"], "the Wizardess's first switch: a fresh profile at the camp, her own wand (%s)" % str(c.switch_log.back()))
	s.progression.level = 2
	put(c, World.path_point(m.pathways[0].pts, 25.0))
	steps(c, 0.2)
	var wess := essence(c)
	c.switch_character_now("wizard")
	await tree.physics_frame
	var d1 := diff(wiz, essence(c))
	check.call(d1.is_empty() and c.switch_log.back() == ["wizardess", "wizard", "restored"] and s.meta.unlocked.has("double_initialized_strike"), "back to the Wizard: his run exactly as he left it, his pages his own (differs: %s)" % str(d1))
	c.switch_character_now("wizardess")
	await tree.physics_frame
	var d2 := diff(wess, essence(c))
	check.call(d2.is_empty() and s.progression.level == 2, "back to the Wizardess: her run exactly as she left it, level 2 (differs: %s)" % str(d2))
	# ---- a death resets only that character ----
	c.died_at = s.run.time
	c.show_death_panel()
	check.call(not c._snaps.has("wizardess") and c._snaps.has("wizard"), "a death drops only the Wizardess's run; the Wizard's is kept")
	c.died_at = -1.0
	if c.death_fall and c.death_fall.active():
		c.death_fall.manual = true
		c.death_fall.finish() # its return to the camp is the restart
	else: s.restart()
	c.switch_character_now("wizard")
	await tree.physics_frame
	check.call(diff(wiz, essence(c)).is_empty(), "the Wizard is untouched by her death")
	# ---- disk: saves survive a relaunch; a damaged file falls back to its backup ----
	var sl := Slots.new()
	sl.root = "user://test_ch01_slots"
	var snap: Dictionary = c.capture_character()
	sl.save("wizard", snap)
	sl.save("wizard", snap) # the second write keeps the first as the backup
	var relaunch := Slots.new()
	relaunch.root = sl.root
	var back: Dictionary = relaunch.load_slot("wizard")
	check.call(var_to_str(back) == var_to_str(snap), "a slot written to disk reads back the same (a relaunch)")
	var f := FileAccess.open(sl.slot_path("wizard"), FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	check.call(var_to_str(relaunch.load_slot("wizard")) == var_to_str(snap), "a damaged save falls back to its backup")
	sl.clear("wizard")
	check.call(relaunch.load_slot("wizard").is_empty(), "a cleared slot (after a death) reads as none")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sl.root))
	# ---- an unreadable snapshot: the camp, the progression kept ----
	var bad: Dictionary = snap.duplicate(true)
	bad.version = 99
	s.restart()
	var why: String = c.restore_character(bad)
	check.call(why.begins_with("version") and c.rules.phase == "camp" and s.progression.level == 4, "a snapshot from another version: back to the camp, the level kept (%s)" % why)
	# Leave the forest as the next tests expect it.
	c._snaps.clear()
	st.set_value("character", "wizard")
	s.meta = c.meta_for("wizard")
	s.meta.reset()
	c.fixed_map_seed = -1
	s.restart()
	await tree.physics_frame
