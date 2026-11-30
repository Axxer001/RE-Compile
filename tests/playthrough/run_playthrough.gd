extends SceneTree
# Playthrough suite (handoff §7, §9; Map 1 [Sir, 2026-11-20; docs/spec-map1-dark-forest.md]):
# a bot plays a fresh run end to end, through the real game loop (main runs
# its own physics ticks; run with --fixed-fps 60 so it goes as fast as the CPU
# allows) and the real input path (keys and mouse buttons through the
# InputRouter, mouse look through the player's yaw/pitch, panels through
# their own methods), with the enemies live, on a fixed seed: a New game from
# the pause menu; from the field up the stairs to the first combat chunk;
# its first fight until a page drops, picked up and unlocked; the field
# cleared, the 2 min cooldown, the next fight's kills to rank D (the rank
# banner); an exit, a pathway, the next chunk and its page; equip them; one
# Spell Chant (the stat rises, no EXP); Reset stats refunds exactly; cast a
# found spell; then die, and check the death model (pages and rank kept,
# chant tiers back to 1; level, points, loadout lost), the camp respawn at
# full HP/MP, and a new corridor. Every step is asserted.
#   godot --headless --fixed-fps 60 --path . -s res://tests/playthrough/run_playthrough.gd
# Emits one `RESULT {json}` line.

const PortalWait = preload("res://tests/simulation/portal_wait.gd")
const SUITE := "playthrough"
const NavigationGrid = preload("res://scripts/world/navigation_grid.gd")
const World = preload("res://scripts/world/map1_world.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const SIM_LIMIT_S := 900.0
const FIGHT_R := 22.0      # the bot shoots from here (the basic fireball reaches 30 m)
const KEEP_AWAY := 10.0    # and backs off when a Sprite gets this close

var checks := 0
var failures: Array[String] = []
var fixture := ""
var c: Node3D
var keys := {}
var nav := NavigationGrid.new()
var log: Array[String] = []
var frames := 0
var deaths := 0
var lowest_hp := INF
var banners: Array = []
var hit_log: Array = []
var rng_seed := 20261112
const TEST_HP_MULT := 5.0 # test-only toughness for the bot (see run()) [Sir, 2026-11-19]
var chants := 0 # Breakthrough Chants the bot broke
const BOSS_TEST_HP := 2500.0 # test-only: Mortis starts here in this suite (see the boss fight) [2026-11-30]
var dodges := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL: ", label)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="): fixture = arg.trim_prefix("--fixture=")
		if arg.begins_with("--seed="): rng_seed = int(arg.trim_prefix("--seed="))
	c = load("res://scenes/main.tscn").instantiate()
	c.external_driver = false # the game drives itself; the bot only presses keys
	root.add_child(c)
	run.call_deferred()

func step() -> void:
	await physics_frame
	frames += 1
	if p().health.hp < lowest_hp: lowest_hp = p().health.hp

func steps(n: int) -> void:
	for i in n: await step()

func tap(k: int) -> void:
	keys[k] = true
	await step()
	keys.erase(k)
	await step()

func p() -> CharacterBody3D:
	return c.player

func out_of_time() -> bool:
	return frames / 60.0 > SIM_LIMIT_S

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

# Mouse look: turn the view to a world point.
func look_at_point(target: Vector3) -> void:
	var eye: Vector3 = p().eye_position()
	var to := target - eye
	p().yaw = atan2(-to.x, -to.z)
	p().pitch = atan2(to.y, Vector2(to.x, to.z).length())
	p().apply_look()

func release_all() -> void:
	for k in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SHIFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: keys.erase(k)

# The Sprite the bot should deal with: hunting it, or the nearest one in play.
func threat() -> CharacterBody3D:
	var best: CharacterBody3D = null
	var best_d := INF
	for id in c.enemies:
		var e: CharacterBody3D = c.enemies[id]
		if e.health.dead or e.reserve or not e.visible: continue
		var d := flat(e.global_position).distance_to(flat(p().global_position))
		if e.aggroed: d -= 100.0 # anything already on the player comes first
		if d < best_d:
			best_d = d
			best = e
	return best

func hunting_me() -> CharacterBody3D:
	var t := threat()
	if t != null and (t.aggroed or flat(t.global_position).distance_to(flat(p().global_position)) < 12.0): return t
	return null

# One tick of walking toward `target` along the bot's nav path.
var _path: Array = []
var _path_goal := Vector3.INF
var _replan := 0
func walk_toward(target: Vector3) -> bool:
	var pos := p().global_position
	_replan -= 1
	if _path.is_empty() or _replan <= 0 or _path_goal.distance_to(target) > 1.0:
		var r: Dictionary = c.nav.find_path(pos, target) # the game's own grid: it follows Map 1 as it loads
		if not r.ok: return false
		_path = _around_seals(r.path)
		_path_goal = target
		_replan = 30
	while not _path.is_empty() and flat(_path[0]).distance_to(flat(pos)) < 0.3: _path.pop_front()
	var next: Vector3 = _path[0] if not _path.is_empty() else target
	var to := next - pos
	p().yaw = atan2(-to.x, -to.z)
	p().pitch = 0.0
	keys.erase(KEY_S)
	keys[KEY_W] = true
	return true

## The game's grid doesn't know a sealed portal's 5 m dome is solid [2026-11-30: the main-chunk-5 stop, a path cut
## across the dome's edge and the bot hopped against its wall]: waypoints inside a solid dome are moved out to just
## past its edge, so the bot walks round it as a player does.
func _around_seals(path: Array) -> Array:
	var domes: Array = []
	if c.map1 != null:
		for pt in c.map1.chunk.get("portals", []):
			var n: Node3D = pt.node as Node3D
			if is_instance_valid(n) and n.get("barrier") != null and n.barrier.solid(): domes.append(n.barrier.global_position)
	if domes.is_empty(): return path
	var out: Array = []
	for w in path:
		var q: Vector3 = w
		for d in domes:
			var off := Vector2(q.x - d.x, q.z - d.z)
			var keep: float = 5.0 + 0.6
			if off.length() < keep:
				off = (off if off.length() > 0.01 else Vector2(1, 0)).normalized() * keep
				q = Vector3(d.x + off.x, q.y, d.z + off.y)
		out.append(q)
	return out

# A Sprite at the end of its pounce charge (0.5 s, telegraphed): the bot
# dodges it the way a player does, a sideways dash (i-frames, then out of the
# dive line).
func about_to_dive() -> CharacterBody3D:
	if p().dash_charges <= 0: return null
	for id in c.enemies:
		var e: CharacterBody3D = c.enemies[id]
		if e.state == e.State.CHARGE and e.timer + 0.12 >= e.CHARGE_S and flat(e.global_position).distance_to(flat(p().global_position)) < e.DIVE_MAX + 1.0:
			return e
	return null

# A Forest Ghoul's arrow about to land [2026-11-15b]: the bot sidesteps it with
# the same dash a player would (i-frames, then out of the arrow's line).
func incoming_arrow() -> Vector3:
	if p().dash_charges <= 0: return Vector3.INF
	var chest: Vector3 = p().global_position + Vector3(0, 1.0, 0)
	for a in c.arrows.arrows:
		var to: Vector3 = chest - (a.pos as Vector3)
		if to.length() < float(a.speed) * 0.3 + 1.0 and to.normalized().dot(a.dir) > 0.8: return a.pos
	return Vector3.INF

var _dodge_left := true
func dodge(from: Vector3) -> void:
	release_all()
	look_at_point(from + Vector3(0, 1.0, 0))
	var side := KEY_A if _dodge_left else KEY_D
	_dodge_left = not _dodge_left
	dodges += 1
	keys[side] = true
	keys[KEY_SHIFT] = true
	await step()
	keys.erase(KEY_SHIFT)
	await steps(10)
	keys.erase(side)

func others_on_me(foe: CharacterBody3D) -> int:
	var n := 0
	for id in c.enemies:
		var e: CharacterBody3D = c.enemies[id]
		if e != foe and e.aggroed and not e.health.dead and flat(e.global_position).distance_to(flat(p().global_position)) < 20.0: n += 1
	return n

# Fight one Sprite to the death: close in along the paths, shoot from range
# (special when ready, Cultivate when ready), back off when it gets close.
func fight(foe: CharacterBody3D) -> bool:
	var since := 0
	var last_hp: float = foe.health.hp
	var no_hit := 0          # ticks of shooting without the Sprite losing HP
	var close_in := 0        # ticks left of stepping in (shots blocked by cover)
	while not foe.health.dead and not foe.reserve:
		if out_of_time() or p().health.dead: return false
		since += 1
		if since > 60 * 60:
			var why_path: Dictionary = c.nav.find_path(p().global_position, foe.global_position)
			check(false, "a fight ran over a minute (%s at %s; the bot at %s, %.0f m, seen %s, a path %s, foe state %s)" % [foe.enemy_id, foe.global_position, p().global_position, flat(foe.global_position).distance_to(flat(p().global_position)), c.clear_line(p().eye_position(), foe.global_position + Vector3(0, 1.0, 0)), why_path.get("ok", false), foe.State.keys()[foe.state]])
			return false
		var diver := about_to_dive()
		if diver != null:
			await dodge(diver.global_position)
			continue
		var arrow := incoming_arrow()
		if arrow != Vector3.INF:
			await dodge(arrow)
			continue
		var aim: Vector3 = foe.global_position + Vector3(0, 1.0, 0)
		var d := flat(foe.global_position).distance_to(flat(p().global_position))
		var seen: bool = c.clear_line(p().eye_position(), aim)
		if foe.health.hp < last_hp:
			last_hp = foe.health.hp
			no_hit = 0
		elif no_hit > 120 and others_on_me(foe) == 0: # 2 s of shots on cover, and alone with it: step round
			no_hit = 0
			close_in = 60
		if close_in > 0: close_in -= 1
		if d > FIGHT_R or not seen or (close_in > 0 and d > 3.0):
			keys.erase(MOUSE_BUTTON_LEFT)
			if not walk_toward(foe.global_position):
				keys.erase(KEY_W)
		else:
			look_at_point(aim)
			keys.erase(KEY_W)
			if d < KEEP_AWAY: keys[KEY_S] = true
			else: keys.erase(KEY_S)
			keys[MOUSE_BUTTON_LEFT] = true
			no_hit += 1
			# CIN's Burn: a tap (press one tick, release the next) when off cooldown; a held
			# charge would stop the Scorches and halve the bot's speed for up to 5 s.
			if c.pcombat.special_remaining(c.session.run.time) <= 0.0 and d > 4.0 and not keys.has(MOUSE_BUTTON_RIGHT) and c.espells.cin_charge_start == -INF: keys[MOUSE_BUTTON_RIGHT] = true
			else: keys.erase(MOUSE_BUTTON_RIGHT)
			# (no Cultivate mid-fight since 2026-11-20: it is page 2 of the held book,
			# and turning to it would stop the basic attack for the turn)
		await step()
	release_all()
	await step()
	return true

# Walk to `target`, fighting anything that comes for the bot on the way.
func goto(target: Vector3, label: String) -> bool:
	var best := INF
	var since_progress := 0
	_path.clear()
	while true:
		if out_of_time():
			check(false, "%s: out of time" % label)
			return false
		if p().health.dead:
			check(false, "%s: died" % label)
			return false
		var arrow := incoming_arrow()
		if arrow != Vector3.INF:
			await dodge(arrow)
			continue
		var foe := hunting_me()
		if foe != null:
			if not await fight(foe):
				check(false, "%s: a fight on the way ended in death or ran out of time" % label)
				return false
			_path.clear()
			best = INF
			continue
		var pos := p().global_position
		var left := flat(target).distance_to(flat(pos))
		if left < 0.5:
			release_all()
			await steps(2)
			return true
		if left < best - 0.05:
			best = left
			since_progress = 0
		else:
			since_progress += 1
			if since_progress % 60 == 0 and p().is_on_wall(): # pressed into a trunk or rock edge for 1 s: hop and skip the corner, as a player would
				if not _path.is_empty(): _path.pop_front()
				_replan = 30
				await tap(KEY_SPACE)
			if since_progress > 360:
				check(false, "%s: stuck at %s (%.2f m left)" % [label, pos, left])
				return false
		if not walk_toward(target):
			check(false, "%s: no route from %s" % [label, pos])
			return false
		await step()
	return false

# Spend any stat points on Magic Pow, through the Player ID panel's [+].
func spend_points() -> void:
	var gp: CanvasLayer = c.grimoire_panel
	while c.session.stats.unspent > 0:
		if not gp.allocate("magic_pow"): break

# Walk up to a page lying in its chunk, look at it, press F.
func pick_up(id: String) -> bool:
	var spot: Vector3 = c.page_pickups[id].global_position - Vector3(0, 0.6, 0)
	if not await goto(spot + Vector3(0, 0, 1.6), "to the %s page" % id): return false
	spot = c.page_pickups[id].global_position - Vector3(0, 0.6, 0) # the wrap may have moved it to its nearest image
	look_at_point(spot + Vector3(0, 0.9, 0))
	await step()
	var kind: String = c.target_in_view().kind
	await tap(KEY_F)
	check(kind == "page" and c.session.grimoire.is_found(id) and c.notice.begins_with("New page"), "picked up the %s page (%s)" % [id, kind])
	return c.session.grimoire.is_found(id)

# Fight in the chunk until the rules leave `phase` (combat ends: the field is clear).
func fight_out(label: String) -> bool:
	var since := 0
	while c.rules.phase == "combat":
		if out_of_time() or p().health.dead:
			check(false, "%s: died or ran out of time" % label)
			return false
		var foe := threat()
		if foe != null:
			if not await fight(foe): return false
		else:
			await step()
			since += 1
	while c.rules.phase == "ending": await step() # the blackout: the field closes, the player is moved to its middle
	return true

func unlock(id: String) -> bool:
	while hunting_me() != null:
		if not await fight(hunting_me()): return false
	var gp: CanvasLayer = c.grimoire_panel
	c.session.handle_event(_key(KEY_TAB))
	await step()
	var opened: bool = gp.visible
	gp.select_page(id)
	var a: Dictionary = gp.start_assembly(id)
	for k in gp.attempt.order.size():
		var at: int = gp.attempt.order.find(k)
		if at != k:
			gp.pick(k)
			gp.pick(at)
	var r: Dictionary = gp.submit()
	var shown: Dictionary = gp.assembly_output() # it runs first: the page unlocks once its output is seen
	gp.finish_assembly()
	check(opened and not a.is_empty() and r.ok and String(shown.get("output", "")) != "" and c.session.grimoire.is_unlocked(id), "Tab, Code Assembly solved, run (%s), %s unlocked" % [String(shown.get("output", "")).strip_edges(), id])
	c.session.handle_event(_key(KEY_TAB))
	await step()
	return c.session.grimoire.is_unlocked(id)

# ---- the branching route [plan-map1-branching-route]: the bot reads the tree to find its way ----------

## The next node toward `target` from `from` in the tree (parents and children; never back to the camp).
func next_hop(from: int, target: int) -> int:
	var t: RefCounted = c.route
	var prev := {from: -1}
	var queue: Array = [from]
	while not queue.is_empty():
		var n: int = queue.pop_front()
		if n == target: break
		var nd: Dictionary = t.node(n)
		var near: Array = (nd.exits as Array).map(func(e): return int(e.to))
		if not (nd.back as Dictionary).is_empty() and int(nd.back.to) != 0: near.append(int(nd.back.to))
		for m in near:
			if not prev.has(m):
				prev[m] = n
				queue.append(m)
	var step_to := target
	while prev.has(step_to) and int(prev[step_to]) != from and int(prev[step_to]) != -1: step_to = int(prev[step_to])
	return step_to

## Clear the chunk the bot is in (fight while a fight runs) until its ways out stand.
func clear_here(label: String) -> bool:
	var guard := 0
	while guard < 60 * 120:
		if out_of_time() or p().health.dead:
			check(false, "%s: died or ran out of time" % label)
			return false
		if c.rules.phase == "combat":
			if not await fight_out(label): return false
			continue
		if c.rules.phase == "cooldown" and not (c.map1.chunk.get("portals", []) as Array).is_empty(): return true
		var foe := hunting_me()
		if foe != null:
			if not await fight(foe): return false
		await step()
		guard += 1
	check(false, "%s: the chunk never opened its ways out (%s)" % [label, c.rules.phase])
	return false

## Walk the tree to `target`: each hop through the cleared chunk's portal toward it [plan-map1-hills §5].
func go_to_node(target: int, label: String) -> bool:
	var hops := 0
	while c.rules.node_id != target and hops < 16:
		if not await clear_here(label): return false
		var hop := next_hop(c.rules.node_id, target)
		var pt: Dictionary = {}
		for q in c.map1.chunk.get("portals", []): if int(q.to) == hop: pt = q
		if pt.is_empty():
			check(false, "%s: no portal out of chunk %d toward %d" % [label, c.rules.node_id, hop])
			return false
		if not await enter_portal(pt.node as Node3D, func() -> bool: return c.rules.node_id == hop, label + ": through the portal"): return false
		hops += 1
	return c.rules.node_id == target

## Up the stairs from the field to the top [plan-map1-hills §3]: In-Combat in main chunk 1.
func climb_stairs() -> bool:
	var foot: Vector3 = World.STAIRS_FOOT
	for a in [2.0, 12.0, 24.0, 36.0, 48.0]:
		if not await goto(foot + Vector3(0, World.stairs_y(a), -a), "up the stairs (%.0f m)" % a): return false
	if not await goto(foot + Vector3(0, World.stairs_y(55.0), -55.0), "up the stairs (55 m)"): return false
	return await enter_portal(c.map1.stairs_portal, func() -> bool: return not c.map1.chunk.is_empty(), "the stairs' top portal") # [F] [plan-tutorial §7]

## The page lying in this chunk (if it holds one): picked up.
func take_page_here(found: Array) -> bool:
	var n: Dictionary = c.route.node(c.rules.node_id)
	if not bool(n.page) or bool(n.page_taken) or String(n.page_id) == "": return true
	var id := String(n.page_id)
	if not c.page_pickups[id].visible: return true
	if not await pick_up(id): return false
	found.append(id)
	return true

## Side chunks off main chunk `id` that hold a page not yet taken (nearest first).
func page_sides(id: int) -> Array:
	var out: Array = []
	for e in c.route.node(id).exits:
		var to: Dictionary = c.route.node(int(e.to))
		if to.kind != "side": continue
		if bool(to.page) and not bool(to.page_taken): out.append(int(to.id))
		for e2 in to.exits:
			var t2: Dictionary = c.route.node(int(e2.to))
			if bool(t2.page) and not bool(t2.page_taken): out.append(int(t2.id))
	return out

## Through a node portal [Sir, 2026-11-30]: walk up to it, press F, wait out the entry (input locked).
func enter_portal(portal: Node3D, done: Callable, label: String) -> bool:
	if not is_instance_valid(portal): return false
	var target: Vector3 = portal.global_position
	var off: Vector3 = p().global_position - target
	off.y = 0.0
	var sealed: bool = bool(portal.get("sealed")) # its 5 m barrier: chant from the barrier's edge [2026-11-30]
	var stand: float = 5.6 if sealed else 3.3
	if off.length() > stand + 0.2: # up to it from this side, outside its solid box (corners 3.2 m out) [Sir, 2026-11-30]
		if not await goto(target + off.normalized() * stand, label + ": up to it"): return false
	release_all()
	await step()
	await PortalWait.ready(c.get_tree(), portal) # it finishes building (and a seal deploying) before [F] [Sir, 2026-12-01]
	await step()
	if c.target_in_view().kind == "chant": # Breakthrough Chanting [2026-11-30]: [F], type the chant, Ctrl+Enter
		var edge: float = Vector2(p().global_position.x - target.x, p().global_position.z - target.z).length()
		check(not sealed or edge > 5.0, "%s: sealed; the bot chants from the barrier's edge (%.1f m out)" % [label, edge])
		var key := String(c.target_in_view().target.key)
		await tap(KEY_F)
		await step()
		var pr: Dictionary = c.chant.problem(key)
		check(c.chant_hud.is_open() and not pr.is_empty(), "%s: sealed; [F] opens its Breakthrough Chant (%s)" % [label, pr.get("id", "?")])
		var body: PackedStringArray = [] # the bot types only the chant, between { and return 0; (the skeleton is written)
		var inside := false
		for ln in String(pr.get("solution", "")).split("\n"):
			if ln == "  return 0;": inside = false
			if inside: body.append(ln.strip_edges())
			if ln == "int main() {": inside = true
		var ed: TextEdit = c.chant_hud.editor
		ed.set_caret_line(5)
		ed.set_caret_column(2)
		ed.insert_text_at_caret("\n  ".join(body))
		check(ed.text.begins_with("#include <iostream>") and ed.text.ends_with("  return 0;\n}"), "%s: the bot types the chant inside the written skeleton" % label)
		c.chant_hud.submitted.emit(ed.text)
		await step()
		check(not c.chant_sealed(key), "%s: the chant breaks the seal" % label)
		chants += 1
		if not await goto(target + off.normalized() * 3.3, label + ": up to it, the barrier gone"): return false
		release_all()
		await step()
	var offered: bool = c.target_in_view().kind == "portal"
	await tap(KEY_F)
	for i in 240:
		if done.call() and not c.portal_entry.active(): break
		await step()
	check(offered and done.call(), "%s: [F] near it, through it" % label)
	return done.call()

## Walks into a portal: to 3 m short of it on the grid, then straight on until `done` (it moved the player).
func walk_in(target: Vector3, done: Callable, label: String) -> bool:
	var from: Vector3 = p().global_position
	var off: Vector3 = from - target
	off.y = 0.0
	if off.length() > 3.5:
		if not await goto(target + off.normalized() * 3.0, label + ": up to it"): return false
	for i in 240:
		if done.call(): break
		look_at_point(target + Vector3(0, 1.0, 0))
		p().pitch = 0.0
		keys[KEY_W] = true
		await step()
	release_all()
	for i in 5: await step()
	check(done.call(), "%s: through it" % label)
	return done.call()

func run() -> void:
	if fixture == "hang": return
	seed(rng_seed)
	c.fixed_map_seed = rng_seed # one fixed corridor; the spawner's draws are seeded from it (main.spawn_rng)
	await step()
	await step()
	var s = c.session
	s.input.key_source = func(k: int) -> bool: return keys.get(k, false)
	s.input.mouse_source = func(b: int) -> bool: return keys.get(b, false)
	# 0. A New game from the pause menu (two clicks), as a player starts from zero.
	s.meta.unlock("const_life_drain") # a profile with something to wipe
	s.meta.set_rank("D")
	var pm: CanvasLayer = c.pause_menu
	s.handle_action("pause")
	pm.buttons.new_game.pressed.emit()
	pm.buttons.new_game.pressed.emit()
	await step()
	# [Sir, 2026-12-01] a new save begins the tutorial: COUT and CIN owned and sealed, nothing unlocked, an empty
	# loadout, MAIN on the path, the intro playing (the tutorial itself is played through in SimForest).
	check(s.meta.rank == "E" and s.meta.unlocked.is_empty() and s.meta.owned == ["cout_revelation", "scorch_and_burn"] and not s.paused() and c.story_ui.playing() and c.pcombat.loadout.values().all(func(pg): return pg == null) and c.page_pickups.main_function.visible, "New game (wipe progress): rank E, the tutorial's start (COUT and CIN sealed, an empty loadout, MAIN on the path), the intro playing")
	# The bot's run is the game after the tutorial: the tutorial set aside, a profile with the old start pages.
	c.story_ui.skip()
	await step()
	c.tutorial.stop()
	c.tutorial_after_story = false
	s.meta.tutorial = {"done": ["pages", "stat_chant", "breakthrough", "combat"], "at": "", "granted": []}
	s.meta.roster_free = true
	s.meta.unlocked = s.meta.START_PAGES.duplicate()
	s.meta.owned = []
	s.restart()
	await step()
	# The bot fights on page 1, CIN: Scorch held (every 0.5 s), the Burn tapped when ready [S-05].
	check(String(c.pcombat.loadout.spell_1.id) == "scorch_and_burn" and String(c.pcombat.loadout.passive.id) == "main_function", "the run starts on the E-rank loadout: CIN on page 1, MAIN FUNCTION the passive")
	c.banner.shown.connect(func(it) -> void: banners.append(it.kind))
	p().health.died.connect(func(_pk) -> void:
		deaths += 1
		var on := 0
		for id in c.enemies: if c.enemies[id].aggroed: on += 1
		log.append("died at %.0f s: %d enemies on the player, hits %s" % [frames / 60.0, on, str(hit_log.slice(-8))]))
	p().health.damaged.connect(func(pk, applied: float) -> void:
		if applied > 0.0: hit_log.append("%s %.0f" % [pk.kind, applied]))
	check(c.world_kind == "forest" and p().global_position.distance_to(c.spawn.at) < 0.1 and s.progression.rank == "E" and s.progression.level == 1, "a fresh run at the camp: level 1, rank E")
	check(c.alive_count() == 0 and c.rules.phase == "camp", "the camp is safe: no enemies (%d)" % c.alive_count())
	# TEST-ONLY toughness [Sir, 2026-11-19]: this suite checks the loop (pages,
	# rank, chant, death model), not balance; the bot's player gets x5 Max HP for
	# the life (the game is unchanged; lowest HP and hits are logged).
	s.stats.add_modifier("playthrough_test_hp", "max_hp", TEST_HP_MULT, 0.0, INF)
	p().health.max_hp = float(s.stats.value("max_hp", s.run.time))
	p().health.hp = p().health.max_hp
	log.append("test-only x%.0f Max HP: %.0f" % [TEST_HP_MULT, p().health.max_hp])

	# 1. From the field up the stairs, into main chunk 1 [plan-map1-hills §2-3].
	var t: RefCounted = c.route
	var line: Array = t.main_line()
	check(c.map1.camp_loaded and c.map1.find_child("Sign", true, false) != null, "the run starts in the field, the sign by the stairs")
	if not await climb_stairs(): return finish()
	check(not c.map1.camp_loaded and c.map1.stairs == null and c.rules.node_id == int(line[1].id), "up the stairs: the field and the stairs unloaded behind, main chunk 1 reached")
	var waited := 0
	while c.rules.phase != "combat" and waited < 600:
		await step()
		waited += 1
	check(c.rules.phase == "combat" and c.rules.queue.size() + c.alive_count() > 0, "In-Combat at the top (%.1f s), its hostiles from the slot budget" % (waited / 60.0))

	# 2. The main line, chunk by chunk; pages where they lie (a side branch when the line has too few).
	var found: Array = []
	var hunts := 0
	for k in range(1, 6):
		var target: int = int(line[k].id)
		if not await go_to_node(target, "main chunk %d" % k): return finish()
		if not await clear_here("main chunk %d" % k): return finish()
		if not await take_page_here(found): return finish()
		if found.size() < 2:
			for side in page_sides(target):
				if found.size() >= 2: break
				if not await go_to_node(int(side), "a page in side chunk %d" % side): return finish()
				if not await clear_here("side chunk %d" % side): return finish()
				if not await take_page_here(found): return finish()
			if c.rules.node_id != target:
				if not await go_to_node(target, "back to main chunk %d" % k): return finish()
				if not await clear_here("main chunk %d again" % k): return finish()
		spend_points()
		if k == 1:
			var cleared1: bool = bool(t.node(target).cleared)
			var exits1: Array = c.map1.chunk.get("portals", [])
			check(cleared1 and c.rules.phase == "cooldown" and exits1.size() == t.ways_out(target).size(), "main chunk 1 cleared: its %d portals out round the player" % exits1.size())
		if k == 4:
			check(not p().health.dead and s.progression.kills >= 20 and s.progression.rank == "D" and s.meta.rank == "D", "20 kills in one life: rank D (%d kills, level %d)" % [s.progression.kills, s.progression.level])
			for i in 240: await step() # [Sir, 2026-11-30] no rank-up popup: the strip shows the rank
			check(not "rank" in banners and c.hud.progress_card.rank == "D", "the rank-up shows no popup; the progression strip reads D (%s)" % str(banners))
	check(found.size() >= 2, "two pages found where they lie in their chunks (%s)" % str(found))

	# 3. Chunk 5 cleared: its portal to the Boss node, an endless field; Mortis falls, a way back [Sir, 2026-11-29].
	var c5: int = int(line[5].id)
	var bps: Array = (c.map1.chunk.get("portals", []) as Array).filter(func(q): return int(q.to) == t.boss_id)
	check(c.rules.node_id == c5 and bps.size() == 1 and String(bps[0].kind) == "boss" and bool(t.node(c5).cleared), "chunk 5 cleared: the portal to the Boss node stands among its portals")
	if bps.is_empty(): return finish()
	if not await enter_portal(bps[0].node as Node3D, func() -> bool: return c.rules.phase == "boss", "into the boss portal"): return finish()
	var arena: Dictionary = c.map1.chunk
	check(c.rules.node_id == t.boss_id and bool(arena.get("arena", false)) and bool(arena.get("wrap", false)) and (arena.portals as Array).is_empty(), "through the portal: the Boss node, one field looping without end")
	check(c.switch_block_reason() == "Not during the boss fight", "no character switch at the boss")
	check(chants >= 1, "the Boss Node's portal was sealed: the bot chanted %d seal(s) on the way" % chants)
	log.append("Breakthrough Chants broken: %d" % chants)
	# Mortis the Necromancer [plan-mortis-boss]: the bot fights him (and what he raises) to the end.
	var mortis: CharacterBody3D = c.boss()
	check(mortis != null and mortis.aggroed and c.boss_bar.visible, "Mortis the Necromancer comes at once; his HP bar shows")
	if mortis == null: return finish()
	# TEST-ONLY [2026-11-30]: this suite checks the loop, not balance: Mortis starts at BOSS_TEST_HP (his max
	# stays 30,000, so Soul Shackle comes at once). His full fight's numbers are SimForest's test_mortis.
	mortis.health.hp = BOSS_TEST_HP
	log.append("test-only Mortis HP: %.0f of %.0f" % [BOSS_TEST_HP, mortis.health.max_hp])
	var lv0: int = s.progression.level
	while not mortis.health.dead:
		if out_of_time() or p().health.dead:
			check(false, "the boss fight: died or ran out of time (Mortis %.0f HP, %s)" % [mortis.health.hp, str(mortis.events.slice(-6))])
			return finish()
		var foe := threat()
		if foe != null:
			if not await fight(foe): return finish()
		else: await step()
	log.append("Mortis: %d swings (%d hit), %d snatches, %d calls (%d raised), %d steals, %d shackle" % [mortis.swings, mortis.swing_hits, mortis.snatches, mortis.summons, mortis.raised, mortis.steals, mortis.shackles])
	check(mortis.shackles == 1 and s.progression.level > lv0, "the bot kills Mortis (Soul Shackle seen once); his XP levels the player up (%d -> %d)" % [lv0, s.progression.level])
	var boss_pid: String = c.boss_page
	await step()
	var back_portal: Node3D = c.map1.chunk.get("return_portal")
	check(is_instance_valid(back_portal) and boss_pid != "", "Mortis defeated: a page at his feet, a portal back opens")
	if not is_instance_valid(back_portal): return finish()
	if not await enter_portal(back_portal, func() -> bool: return c.rules.node_id == c5, "into the way back"): return finish()
	for i in 10: await step()
	check(c.rules.node_id == c5 and c.rules.phase == "cooldown" and (c.map1.chunk.get("portals", []) as Array).size() == t.ways_out(c5).size(), "the way back leads to chunk 5, its portals out again")
	check(boss_pid != "" and s.grimoire.is_found(boss_pid), "Mortis's page is in the Grimoire (taken on the way out)")
	for id in found:
		if not await unlock(id): return finish()

	# 5. Equip what was found: spells on pages 3 and 4, a passive on [P].
	var gp: CanvasLayer = c.grimoire_panel
	var spell_slot := ""
	var equipped := 0
	for id in found:
		var pg: Resource = s.grimoire.page(id)
		gp.select_page(id)
		var slot := "passive" if int(pg.kind) == 3 else ("spell_3" if spell_slot == "" else "spell_4")
		var res: String = gp.equip_selected(slot)
		if res == "ok":
			equipped += 1
			var aims: bool = id in ["char_rune_amplification", "const_life_drain"] # these need an enemy in sight
			if slot != "passive" and (spell_slot == "" or not aims): spell_slot = slot
	check(equipped >= 1, "at rank D the found pages are equipped (%d of %d: %s)" % [equipped, found.size(), str(found)])

	# 6. One Spell Chant: with no points left, [+] on Magic Pow starts it.
	while hunting_me() != null:
		if not await fight(hunting_me()):
			check(false, "before the chant: the fight ended in death or ran out of time (a run cut short is not a pass)")
			return finish()
	spend_points()
	s.handle_event(_key(KEY_TAB))
	await step()
	gp.show_tab("player_id")
	var pow0: float = s.stats.value("magic_pow", s.run.time)
	var exp0: int = s.progression.exp
	var lvl0: int = s.progression.level
	var started: bool = not gp.allocate("magic_pow") and gp.mode == "chant"
	var r: Dictionary = gp.submit_chant(gp.problem.answers) if started else {"ok": false}
	var chant_open: bool = gp.visible
	check(chant_open and started and r.ok and s.stats.value("magic_pow", s.run.time) > pow0 and int(s.meta.chant_tier.get("magic_pow", 0)) == 1, "a Spell Chant on Magic Pow: right answer, +%.0f Pow" % (s.stats.value("magic_pow", s.run.time) - pow0))
	check(s.progression.exp == exp0 and s.progression.level == lvl0, "the chant gives no EXP and no level [R9]")
	var st: RefCounted = s.stats
	var owed: int = st.unspent
	for k in st.points: owed += int(st.points[k])
	for k in st.chant_points: owed += int(st.chant_points[k])
	gp.reset_stats()
	var refunded: int = gp.reset_stats()
	var all_base: bool = st.points.values().all(func(v): return int(v) == 0) and st.chant_points.values().all(func(v): return int(v) == 0) and is_equal_approx(st.base_value("magic_pow"), 1000.0)
	check(st.unspent == owed and all_base and refunded >= 1, "Reset stats: every stat back to base, %d points back (allocated + chants)" % owed)
	spend_points()
	s.handle_event(_key(KEY_TAB))
	await step()

	# 7. Cast a found spell: its number key turns the held book to it, LMB casts it.
	if spell_slot != "":
		var sid: String = String(c.pcombat.loadout.get(spell_slot).id)
		var casts0: int = int(c.pcombat.casts.get(sid, 0))
		keys.clear() # nothing held from before: the key's press is a fresh one, as a player's would be
		await step()
		await tap(KEY_3 if spell_slot == "spell_3" else KEY_4)
		var turned := 0
		while c.pcombat.turning(c.session.run.time) and turned < 240:
			await step()
			turned += 1
		for i in 30: await step() # any cooldown from the equip settles
		c.pcombat.mp = c.pcombat.max_mp()
		c.pcombat.ready_at.erase(spell_slot)
		var log0: int = c.espells.log.size()
		await tap(MOUSE_BUTTON_LEFT)
		for i in 6: await step()
		var aimed_none: bool = c.espells.log.slice(log0).any(func(l): return l.id == sid and l.event == "refused" and l.get("why", "") == "no_target") # CHAR or CONST with nothing in sight
		check(int(c.pcombat.casts.get(sid, 0)) >= casts0 + 1 or aimed_none, "its key turns the book to %s; LMB casts it (or, aimed, asks for a target) (open: %s)" % [sid, c.pcombat.open_slot()])
	check(not p().health.dead and deaths == 0 and not out_of_time(), "the whole loop in one life, %.0f s of game time (lowest HP %.0f)" % [frames / 60.0, lowest_hp])
	log.append("hunts %d, kills %d, level %d, frames %d, pages %s" % [hunts, s.progression.kills, s.progression.level, frames, str(found)])
	release_all()

	# 8. Death [R5; Map 1 spec §1]: back at the camp, pages and rank kept, a new route.
	var lvl_dead: int = s.progression.level
	var seed_dead: int = c.map_seed
	c.fixed_map_seed = -1 # the respawn draws a new corridor, as in the game
	var layout_dead: String = str(c.route.state())
	for k in 900: # a killing blow (again after any i-frames: a Flight of the Phoenix just cast is invulnerable until it lands)
		if p().health.dead: break
		p().health.apply(DamagePacket.new(990001 + k, "test", "infected", 9.0e6, "bite"), s.run.time)
		await step()
	check(p().health.dead and c.death_fall.active() and not c.death_panel.visible, "death: the fall and the grimoire's light play, no panel [Sir, 2026-11-29]")
	c.death_fall.finish()
	await step()
	await step()
	var learned: Array = s.meta.START_PAGES + found
	var kept: bool = s.meta.rank == "D" and s.meta.unlocked.size() == learned.size() and learned.all(func(id): return id in s.meta.unlocked) and s.meta.chant_tier.is_empty() and found.all(func(id): return s.grimoire.is_found(id))
	var lost: bool = s.progression.level == 1 and s.progression.kills == 0 and s.stats.unspent == 0 and c.pcombat.START.keys().all(func(k): return c.pcombat.loadout[k] != null and String(c.pcombat.loadout[k].id) == c.pcombat.START[k]) # the loadout is back to the start five [S-05]
	check(kept, "after death, kept: rank D, the start pages and the 2 found; the chant tiers are back to tier 1 (rank %s, %d unlocked, tiers %s)" % [s.meta.rank, s.meta.unlocked.size(), s.meta.chant_tier])
	check(lost and lvl_dead > 1, "after death, lost: level %d -> 1, kills, stat points and the loadout [R5]" % lvl_dead)
	check(not p().health.dead and p().global_position.distance_to(c.spawn.at) < 0.1 and c.map1.camp_loaded and c.rules.phase == "camp" and is_equal_approx(p().health.hp, p().health.max_hp) and is_equal_approx(c.pcombat.mp, c.pcombat.max_mp()), "respawned at the camp with full HP and MP")
	check(c.map_seed != seed_dead and str(c.route.state()) != layout_dead and c.map1.camp_loaded, "a new seed, a new route tree; back in the field")
	finish()

func _key(k: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = true
	return e

func finish() -> void:
	if fixture == "fail": check(false, "injected fixture failure")
	if fixture == "missing-pass":
		quit(0)
		return
	var status := "PASS" if failures.is_empty() else "FAIL"
	print("RESULT ", JSON.stringify({"suite": SUITE, "status": status, "checks": checks, "failures": failures, "metrics": {"game_seconds": snappedf(frames / 60.0, 0.1), "deaths": deaths, "seed": rng_seed, "map_seed": c.map_seed, "dodges": dodges, "log": log}}))
	quit(0 if failures.is_empty() else 1)
