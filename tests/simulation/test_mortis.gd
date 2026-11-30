extends RefCounted
## Mortis the Necromancer [Sir, 2026-11-30; docs/plan-mortis-boss.md]: each skill's timing and range,
## Siphon's drain and heal, Soul Shackle once, the summon cap, Hit_React, the compass's wind-up, the
## player's death (calm, then full HP on return), and his defeat (rewards, the way back).

const Mortis = preload("res://scripts/actors/mortis.gd")
const DT := 1.0 / 60.0
const FAR := 1.0e9

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func put(c: Node3D, at: Vector3) -> void:
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	c.player.global_position = at + Vector3(0, 0.05, 0)
	c.player.velocity = Vector3.ZERO
	c.fall_speed = 0.0

## Mortis at `at`, facing the player, every skill held off (the test enables one at a time).
static func hold(c: Node3D, m: CharacterBody3D, at: Vector3) -> void:
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	m.global_position = at
	m.velocity = Vector3.ZERO
	var to: Vector3 = c.player.global_position - at
	to.y = 0.0
	m.facing = to.normalized()
	m.act = ""
	m.displace_immune = false
	m.fight_t0 = c.session.run.time
	m.swing_ready = FAR
	m.snatch_ready = FAR
	m.summon_ready = FAR
	m.steal_ready = FAR
	m.move_speed = 0.0
	m.events.clear()
	if m.state != m.State.CHASE: m._go(m.State.CHASE)
	c.player.health.hp = c.player.health.max_hp
	c.espells.extra_hp = 0.0

static func first(m: CharacterBody3D, what: String, after := -INF) -> float:
	for e in m.events:
		if String(e[1]) == what and float(e[0]) > after: return float(e[0])
	return INF

static func count(m: CharacterBody3D, what: String) -> int:
	var n := 0
	for e in m.events: if String(e[1]) == what: n += 1
	return n

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	c.fixed_map_seed = 8181
	s.restart()
	await tree.physics_frame
	var t: RefCounted = c.route
	c._m1_arrive(t.boss_id)
	steps(c, 0.1)
	await tree.physics_frame
	var m: CharacterBody3D = c.boss()
	check.call(m != null and m.kind == "mortis" and c.rules.phase == "boss", "the Boss node: Mortis the Necromancer stands there")
	if m == null: return
	var d0: float = m.distance_to_player(c.player)
	check.call(is_equal_approx(m.health.max_hp, 30000.0) and is_equal_approx(m.damage, 120.0) and m.aggroed and d0 > 15.0, "30,000 HP (10 x Kostas Mortus), a 120 staff hit (1.5 x), %.0f m ahead and already coming" % d0)
	var roles_ok := true
	for role in Mortis.ROLES: if not m.anim.has_animation(role): roles_ok = false
	check.call(roles_ok and String(m.clip_of.swing) == "Staff_Swing" and String(m.clip_of.summon) == "Summon_Charge" and String(m.clip_of.steal_release) == "SoulSteal_Release" and String(m.clip_of.shackle) == "Shackle_Cast", "every role has its clip; the GLB's own (Staff_Swing, Summon_Charge, SoulSteal_*, Hit_React, Shackle_Cast) are played (%s)" % str(m.clip_of))
	c.publish(0.0)
	check.call(c.boss_bar.visible and c.boss_bar.band == "MORTIS THE NECROMANCER" and is_equal_approx(c.boss_bar.frac, 1.0), "the boss bar: MORTIS THE NECROMANCER, full")
	var p: CharacterBody3D = c.player
	var home: Vector3 = p.global_position
	# ---- Soul Staff: 3 m reach, the hit at 0.45 s, a 1.5 s cycle; Siphon ----
	hold(c, m, home + Vector3(0, 0, -3.6))
	m.swing_ready = s.run.time
	steps(c, 0.5)
	check.call(count(m, "swing") == 0, "3.6 m away: no swing (reach 3 m)")
	hold(c, m, home + Vector3(0, 0, -2.6))
	m.swing_ready = s.run.time
	m.health.hp = 20000.0
	var hp_before: float = p.health.hp
	steps(c, 0.2)
	var amber: bool = c.route_hud.winding_up(m)
	steps(c, 1.4)
	var t_sw: float = first(m, "swing")
	var t_hit: float = first(m, "staff_hit")
	var t_sw2: float = first(m, "swing", t_sw)
	check.call(t_hit - t_sw > 0.43 and t_hit - t_sw < 0.48 and t_sw2 - t_sw > 1.48 and t_sw2 - t_sw < 1.53, "2.6 m: a swing, its hit 0.45 s in (%.3f), the next 1.5 s later (%.3f)" % [t_hit - t_sw, t_sw2 - t_sw])
	check.call(amber, "the compass turns his icon amber through the swing's wind-up")
	check.call(c.effects.has("player", "Siphon", s.run.time) and hp_before - p.health.hp >= 119.0, "a landed hit: 120 damage and Siphon on the player")
	m.swing_ready = FAR
	m.act = ""
	c.effects.active.get("player", {}).erase("Siphon")
	c.effects.apply("player", "Siphon", 4.0, s.run.time, String(m.enemy_id), p.health.max_hp)
	var hp_p: float = p.health.hp
	var hp_m: float = m.health.hp
	for i in int(4.3 / DT):
		c.espells.extra_hp = 0.0
		s.step(DT)
	var lost: float = hp_p - p.health.hp
	var healed: float = m.health.hp - hp_m
	check.call(absf(lost - 0.08 * p.health.max_hp) < 1.0 and absf(healed - lost) < 0.5 and not c.effects.has("player", "Siphon", s.run.time), "Siphon: 2%% of max HP a second for 4 s (%.0f of %.0f), Mortis heals as much (%.0f)" % [lost, p.health.max_hp, healed])
	# ---- Soul Snatch: at 10 m or more, every 4 s, a homing orb that lasts 5 s ----
	hold(c, m, home + Vector3(0, 0, -9.0))
	m.snatch_ready = s.run.time
	steps(c, 1.0)
	check.call(count(m, "snatch") == 0, "9 m: no Soul Snatch (10 m or more)")
	hold(c, m, home + Vector3(0, 0, -12.0))
	m.snatch_ready = s.run.time
	c.boss_orbs.reset()
	steps(c, 1.0)
	var t_sn: float = first(m, "snatch")
	var t_orb: float = first(m, "snatch_orb")
	var homing: bool = c.boss_orbs.orbs.size() == 1 and bool(c.boss_orbs.orbs[0].homing)
	steps(c, 3.3)
	var t_sn2: float = first(m, "snatch", t_sn)
	check.call(t_orb - t_sn > 0.88 and t_orb - t_sn < 0.93 and homing, "12 m: Soul Snatch (Cast_Plasma), its homing orb 0.9 s in")
	check.call(absf(t_sn2 - t_sn - 4.0) < 0.05, "the next Soul Snatch 4 s after the first (%.2f)" % (t_sn2 - t_sn))
	m.snatch_ready = FAR
	c.boss_orbs.reset()
	put(c, home + Vector3(0, 0, 60.0)) # one homing orb high up, the player far beyond its 35 m of flight: it runs out of life
	var hi: Vector3 = m.global_position + Vector3(0, 30.0, 0)
	var lone_h: Dictionary = c.boss_orbs.fire(hi, c.player, Mortis.c("snatch", "damage"), Mortis.c("snatch", "speed"), true, Mortis.c("snatch", "turn"), Mortis.c("snatch", "life"), 1000.0, String(m.enemy_id), s.run.time, true)
	var born_h: float = s.run.time
	steps(c, 5.5)
	var gone: Array = c.boss_orbs.log.filter(func(l): return int(l.id) == int(lone_h.id))
	check.call(not gone.is_empty() and String(gone[0].result) == "expired" and absf(float(gone[0].time) - born_h - 5.0) < 0.05, "a Soul Snatch orb ends 5 s after it leaves (%s)" % str(gone))
	put(c, home)
	# ---- Call of the Undead: 2 s charge, release at 1.85 s, CC-immune, 3 raised, 6 at most ----
	hold(c, m, home + Vector3(0, 0, -8.0))
	m.summon_ready = s.run.time
	steps(c, 0.5)
	var immune: bool = m.displace_immune and m.act == "summon" and c.route_hud.winding_up(m)
	steps(c, 1.8)
	var t_su: float = first(m, "summon")
	var t_ra: float = first(m, "raised")
	var kinds: Array = []
	for e in c.enemies.values(): if e.has_meta("raised") and not e.reserve: kinds.append(String(e.kind))
	check.call(immune and absf(t_ra - t_su - 1.85) < 0.03 and c.raised_alive() == 3 and kinds.all(func(k): return k in ["sprite", "ghoul", "mortus"]) and not m.displace_immune, "Call of the Undead: CC-immune through the charge, 3 raised at 1.85 s (%s), outside the fight's budget" % str(kinds))
	m.summon_ready = s.run.time
	steps(c, 2.2)
	check.call(c.raised_alive() == 6, "a second call: 6 raised alive (%d)" % c.raised_alive())
	m.summon_ready = s.run.time
	steps(c, 2.2)
	check.call(c.raised_alive() == 6 and count(m, "summon") == 2, "6 alive: no third call (the cap)")
	var tally := {"sprite": 0, "ghoul": 0, "mortus": 0}
	for i in 2000: tally[m.roll_kind()] += 1
	check.call(absf(tally.sprite / 20.0 - 60.0) < 4.0 and absf(tally.ghoul / 20.0 - 30.0) < 4.0 and absf(tally.mortus / 20.0 - 10.0) < 3.0, "the raised odds: 60/30/10 Sprite/Ghoul/Mortus (%s of 2000)" % str(tally))
	for e in c.enemies.values(): if e.has_meta("raised") and not e.reserve: c._to_reserve(e)
	# ---- Soul Steal: 3 s charge, 5 orbs a second apart at where the player is, 6 s or 30 m ----
	hold(c, m, home + Vector3(0, 0, -8.0))
	m.steal_ready = s.run.time
	c.boss_orbs.reset()
	steps(c, 3.0)
	var aims_ok := true
	var shots: Array = []
	for k in 5:
		var side: Vector3 = home + Vector3(-6.0 + 3.0 * k, 0, 0)
		put(c, side)
		var n0: int = m.steal_orbs
		steps(c, 1.0)
		if m.steal_orbs <= n0:
			aims_ok = false
			continue
		var o: Dictionary = m.last_orb
		var want: Vector3 = (side + Vector3(0, 1.1, 0) - m._hand()).normalized()
		if (o.dir as Vector3).angle_to(want) > 0.12 or bool(o.homing): aims_ok = false
		shots.append(o.born)
	var t_st: float = first(m, "steal_charge")
	var t_rel: float = first(m, "steal_release")
	var gaps_ok: bool = shots.size() == 5
	for k in range(1, shots.size()): if absf(float(shots[k]) - float(shots[k - 1]) - 1.0) > 0.03: gaps_ok = false
	check.call(absf(t_rel - t_st - 3.0) < 0.03 and count(m, "steal_orb") == 5 and gaps_ok, "Soul Steal: a 3 s charge, then 5 orbs a second apart")
	check.call(aims_ok, "each Soul Steal orb flies at where the player stood as it left (straight)")
	c.boss_orbs.reset()
	var from: Vector3 = m._hand()
	var lone: Dictionary = c.boss_orbs.fire(from, from + Vector3(1.0, 0.12, 0).normalized() * 100.0, 40.0, Mortis.c("steal", "speed"), false, 0.0, Mortis.c("steal", "life"), Mortis.c("steal", "range"), String(m.enemy_id), s.run.time, false)
	var fired_at: float = s.run.time
	steps(c, 3.0)
	var ended: Array = c.boss_orbs.log.filter(func(l): return int(l.id) == int(lone.id))
	check.call(not ended.is_empty() and String(ended[0].result) == "expired" and absf(float(ended[0].time) - fired_at - 30.0 / Mortis.c("steal", "speed")) < 0.1, "a Soul Steal orb ends at 30 m (%s)" % str(ended))
	c.boss_orbs.reset()
	put(c, home)
	# ---- Soul Shackle: once, at 50% HP; 1.5 s cast, the burst at 1.1 s, a 15 m field for 15 s ----
	hold(c, m, home + Vector3(0, 0, -6.0))
	m.health.hp = m.health.max_hp * 0.49
	steps(c, 1.6)
	var t_sh: float = first(m, "shackle")
	var t_fi: float = first(m, "soul_field")
	var slowed: bool = c.soul_field.inside(p.global_position, s.run.time) and float(s.stats.value("mov_spd", s.run.time)) < float(s.stats.base_value("mov_spd")) * 0.75
	var statuses: Array = c.player_statuses(s.run.time).map(func(x): return String(x.id))
	check.call(absf(t_fi - t_sh - 1.1) < 0.03 and is_equal_approx(c.soul_field.radius, 15.0) and slowed and "Soul Field" in statuses, "under half HP: Soul Shackle, the Soul Field at 1.1 s (15 m); inside it the player is slowed")
	put(c, home + Vector3(0, 0, 30.0))
	steps(c, 0.3)
	var free: bool = float(s.stats.value("mov_spd", s.run.time)) >= float(s.stats.base_value("mov_spd")) * 0.99
	var on_at_14: bool = c.soul_field.active(t_fi + 14.5)
	steps(c, 14.5)
	check.call(free and on_at_14 and not c.soul_field.active(s.run.time), "outside it: full speed (%.2f of %.2f); the field ends after 15 s" % [float(s.stats.value("mov_spd", s.run.time)), float(s.stats.base_value("mov_spd"))])
	m.health.hp = m.health.max_hp * 0.2
	m.act = ""
	steps(c, 2.0)
	check.call(m.shackles == 1 and count(m, "shackle") == 1, "Soul Shackle fires once")
	put(c, home)
	# ---- Hit_React: over idle, never over an action ----
	hold(c, m, home + Vector3(0, 0, -6.0))
	steps(c, 0.1)
	m.health.apply(load("res://scripts/combat/damage_packet.gd").new(66001, "test", "player", 50.0, "spell"), s.run.time)
	c.session.step(DT)
	var flinch_idle: bool = m.flinching() and m.anim.current_animation == "hit"
	m.swing_ready = s.run.time
	put(c, m.global_position + Vector3(0, 0, 2.4))
	steps(c, 0.1)
	m.health.apply(load("res://scripts/combat/damage_packet.gd").new(66002, "test", "player", 50.0, "spell"), s.run.time + 2.0)
	c.session.step(DT)
	check.call(flinch_idle and m.act == "swing" and not m.flinching(), "Hit_React plays over idle; a hit mid-swing never breaks the swing")
	put(c, home)
	m.act = ""
	# ---- the player dies: Mortis and his raised calm; full HP when the player returns ----
	hold(c, m, home + Vector3(0, 0, -6.0))
	m.summon_ready = s.run.time
	steps(c, 2.2)
	m.steal_ready = s.run.time
	steps(c, 3.5)
	p.health.apply(load("res://scripts/combat/damage_packet.gd").new(66003, "test", "infected", 1.0e7, "test"), s.run.time)
	steps(c, 0.3)
	var calm_all := true
	for e in c.enemies.values():
		if not e.reserve and not e.health.dead and (e.aggroed or (e.kind == "mortis" and e.act != "")): calm_all = false
	check.call(calm_all and c.boss_orbs.orbs.is_empty() and not c.soul_field.active(s.run.time), "the player falls: Mortis and his raised calm, his orbs end")
	c.death_fall.finish() # death_fall as it is: its end is the restart
	if c.player.health.dead: s.restart()
	await tree.physics_frame
	c._m1_arrive(c.route.boss_id)
	await tree.physics_frame # the arena's ground in the physics space before anyone stands on it
	steps(c, 0.1)
	m = c.boss()
	check.call(m != null and is_equal_approx(m.health.hp, m.health.max_hp) and m.aggroed and m.shackles == 0, "back in the Boss node: Mortis at full HP")
	# ---- defeat: level-up XP, a page, the way back opens, his raised fall with him ----
	hold(c, m, c.player.global_position + Vector3(0, 0, -6.0))
	m.summon_ready = s.run.time
	steps(c, 2.2)
	var raised_before: int = c.raised_alive()
	var lv: int = s.progression.level
	m.health.apply(load("res://scripts/combat/damage_packet.gd").new(66004, "test", "player", 1.0e7, "spell"), s.run.time)
	steps(c, 0.2)
	var back: Node3D = c.map1.chunk.get("return_portal")
	var pid: String = c.boss_page
	var pg: Node3D = c.page_pickups.get(pid) if pid != "" else null
	check.call(m.health.dead and m.soul != null and raised_before > 0 and c.raised_alive() == 0, "Mortis falls into the soul flame; his raised fall with him (dead %s, flame %s, raised %d -> %d)" % [m.health.dead, m.soul != null, raised_before, c.raised_alive()])
	check.call(s.progression.level == lv + 1 and s.progression.exp == 0, "level-up XP: exactly one level (%d -> %d)" % [lv, s.progression.level])
	check.call(pg != null and pg.visible and not s.grimoire.is_found(pid), "a Grimoire page lies at his feet (%s)" % pid)
	c.publish(0.0)
	check.call(is_instance_valid(back) and bool(c.route.node(c.route.boss_id).cleared) and not c.boss_bar.visible, "the way back opens; the Boss node is cleared; the boss bar is gone")
	var c5: int = int(c.route.node(c.route.boss_id).parent)
	c._m1_arrive(c5, true)
	steps(c, 0.1)
	check.call(pid != "" and s.grimoire.is_found(pid), "leaving without it: the page is taken on the way out")
	c._m1_arrive(c.route.boss_id)
	steps(c, 0.1)
	check.call(c.boss() == null and is_instance_valid(c.map1.chunk.get("return_portal")), "a later visit: no Mortis, the way back already open")
	c.fixed_map_seed = -1
