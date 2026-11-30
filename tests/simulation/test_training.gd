extends RefCounted
# The Training Field [Sir, 2026-12-01; docs/plan-tutorial.md §6]: a linear combat chunk in the Stillmoon look (it
# replaced the 200 x 200 m daylight practice ground, its drills, dummies, AoE cluster and target range, whose checks
# went with them). Reached only by the player through its portal in the field, which shuts in combat; walking up the
# path brings 3 inert Blighted Sprites (In-Combat while they stand: MAIN's passive on); after the tutorial they are
# invulnerable practice targets; the exit portal leads to the foot of the stairs, even In-Combat.

const DT := 1.0 / 60.0
const TF = preload("res://scripts/world/training_field.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const CombatController = preload("res://scripts/combat/combat_controller.gd")

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	s.restart()
	await tree.physics_frame
	c.park_enemies()
	var t: Node3D = c.training
	var p: CharacterBody3D = c.player
	check.call(t != null and not t.active and not t.field.visible and t.forest_portal.visible and not c.chant_sealed("training"), "the Training Field exists, hidden while the player is out; its portal stands in the field, never sealed outside the tutorial's Part 3")
	var f: Node3D = t.field
	var floor_box: Vector3 = ((f.get_node("training_floor").get_child(0) as CollisionShape3D).shape as BoxShape3D).size
	check.call(f.find_child("TrainingTrees", true, false) != null and f.find_child("TrainingGraves", true, false) != null and f.find_child("TrainingGrass", true, false) != null and f.find_child("training_wall_w", true, false) != null and floor_box.z >= TF.LENGTH and TF.ORIGIN.x - 150.0 > 500.0 and f.find_child("dummy_0", true, false) == null, "a linear chunk in the Stillmoon look (dead trees, graves, its grass, walled sides), far from the map; no dummies, boards or drills")

	# An enemy at the portal is never taken through; only the player is.
	var foe: CharacterBody3D = c.enemies.values()[0]
	foe.reset_to(TF.FOREST_PORTAL, 0.0)
	foe.inert = true
	steps(c, 0.2)
	check.call(not t.active and foe.global_position.distance_to(TF.FOREST_PORTAL) < 0.5, "an enemy standing in the portal stays out")
	c.park_enemies()
	# Shut in combat.
	var sh: CharacterBody3D = c.enemies.values()[1]
	sh.reset_to(c.spawn.at + Vector3(0, 0, 20), 0.0)
	sh.aggroed = true
	steps(c, 0.1)
	p.global_position = TF.FOREST_PORTAL
	p.velocity = Vector3.ZERO
	var r_locked: String = t.check_portals(s.run.time)
	check.call(c.director.in_combat and r_locked == "locked" and not t.active and t.forest_portal.get_node("Portal").primary_color == TF.LOCKED_COLOR, "in combat its portal is shut (red): the player stays out")
	c.park_enemies()
	sh.aggroed = false
	p.global_position = c.spawn.at
	steps(c, 4.0)
	# Through: the chunk, at night (no daylight any more), the map hidden.
	var env: Environment = (c.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var night_fog: float = env.fog_density
	p.global_position = TF.FOREST_PORTAL
	p.velocity = Vector3.ZERO
	steps(c, 2.0 * DT)
	check.call(t.active and p.global_position.distance_to(TF.ORIGIN + TF.ARRIVE) < 1.0 and t.field.visible and not c._forest_node.visible and is_equal_approx(env.fog_density, night_fog) and t.alive().is_empty() and not c.director.in_combat, "walking into the portal: the chunk, at Stillmoon's night; nobody yet, not in combat")
	# Up the path: the Sprites, inert, clustered inside a full Burn's 6 m blast; In-Combat (MAIN's passive).
	p.global_position = TF.ORIGIN + Vector3(0, 0, TF.TRIGGER_Z - 1.0)
	steps(c, 0.3)
	var live: Array = t.alive()
	var mid := Vector3.ZERO
	for e in live: mid += e.global_position / maxf(1.0, live.size())
	var spread := 0.0
	for e in live: spread = maxf(spread, Vector2(e.global_position.x - mid.x, e.global_position.z - mid.z).length())
	check.call(live.size() == 3 and live.all(func(e): return e.inert and e.has_meta("training")) and spread < 3.0, "past %.0f m: 3 Blighted Sprites, standing still (inert), all within %.1f m of their middle (a 6 m Burn catches all)" % [-TF.TRIGGER_Z, spread])
	check.call(c.director.in_combat and c.espells.was_in_combat, "while they stand the player is In-Combat: MAIN's passive is on %s" % str([c.director.in_combat, c.espells.was_in_combat, c.pcombat.loadout.passive != null, t.wants_combat()]))
	var hp0: float = p.health.hp
	steps(c, 2.0)
	check.call(is_equal_approx(p.health.hp, hp0) and live.all(func(e): return e.strikes == 0 and e.global_position.distance_to(TF.ORIGIN + TF.SPRITES[live.find(e)]) < 0.5), "they never attack or move")
	# Practice (after the tutorial): no hit is lethal; the hit still lands.
	var tgt: CharacterBody3D = live[0]
	var mx: float = tgt.health.max_hp
	var r1: String = tgt.health.apply(DamagePacket.new(CombatController.next_id(), "player", "player", mx * 0.4, "spell"), s.run.time)
	var hp_after: float = tgt.health.hp
	var r2: String = tgt.health.apply(DamagePacket.new(CombatController.next_id(), "player", "player", mx * 50.0, "spell"), s.run.time)
	check.call(r1 == "applied" and hp_after < mx and r2 == "revived" and not tgt.health.dead and is_equal_approx(tgt.health.hp, mx) and t.alive().size() == 3, "practice: hits land (%.0f of %.0f), but none is lethal (a killing blow refills it)" % [mx - hp_after, mx])
	# The exit works In-Combat; out to the foot of the stairs, the Sprites gone.
	p.global_position = TF.ORIGIN + TF.RETURN_PORTAL
	p.velocity = Vector3.ZERO
	var r_exit: String = t.check_portals(s.run.time + 5.0)
	check.call(r_exit == "left" and not t.active and p.global_position.distance_to(c.map1.SPAWN.at) < 1.0 and c._forest_node.visible and not t.field.visible and t.sprites.is_empty() and live.all(func(e): return e.reserve and e.health.death_guard.is_null() and not e.has_meta("training")), "the exit, even In-Combat: back at the foot of the stairs, the chunk hidden, its Sprites back in the pool as ordinary Sprites")
	# A restart in the chunk returns to the field.
	steps(c, 7.0) # out of combat, and past the portals' cooldown
	p.global_position = TF.FOREST_PORTAL
	steps(c, 2.0 * DT)
	var was_in: bool = t.active
	s.restart()
	await tree.physics_frame
	check.call(was_in and not t.active and p.global_position.distance_to(c.spawn.at) < 0.1 and c._forest_node.visible, "a restart from the chunk: back in the field")
	s.meta.reset()
	s.restart()
	await tree.physics_frame
