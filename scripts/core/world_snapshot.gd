extends RefCounted
## CH-01 [Sir, 2026-11-29; docs/plan-character-switch.md]: one character's EXACT run, captured from
## main on a switch or on quit and applied on top of a fresh run when that character comes back.
##   run        seed, the clock (paused while the character is away: it is restored, never advanced),
##              tick, code values
##   profile    level, EXP, rank, kills, stats (points, chant gains, buffs/debuffs as modifiers),
##              found pages, loadout
##   map        Map 1's seed and route journal (replayed: the same pathways, seals, borders, exits),
##              the spawn draws' rng state
##   rules      phase, the fight's spawn queue, timers, cooldown, exits, the rules' rng state
##   route      the character's route tree state [plan-map1-branching-route §5b]: explored chunks, pinned
##              pages and boss, cooldowns, the current node (the layout regrows from the run seed)
##   player     position, yaw, pitch, velocity, HP; MP, cooldowns, the open page; ESpells' kept state
##              (bonus HP/MP, reserve, the Barrier, CHAR's rune, curses); timed effects
##   enemies    every pooled enemy: kind, in play or not, position, yaw, HP (corpses go back to the
##              pool: they would have within seconds)
##   pages      dropped pages and where they lie
##   audio      the song's position and the watched layer's clock
## Every timer is an absolute time on the run clock, so restoring the clock keeps them exact.
## Projectiles are not kept: a switch waits until none is in flight (main.switch_block_reason).

const VERSION := 3 # 3: Stillmoon Heights (an older save: back to the field start [plan-map1-hills §7]); 2: the branching route (a version-1 save is an old layout: back to the camp [review #9])
const ESPELLS_KEYS := ["last_combat", "was_in_combat", "extra_hp", "extra_hp_max", "extra_mp", "extra_mp_max", "reserve_pct",
	"reserve_at", "barrier_on", "barrier_hp", "barrier_hits", "amp_pending", "amp_letter", "amp_until", "curse_amt", "drained", "cin_next"]
const PC_KEYS := ["mp", "ready_at", "_full_cd", "special_ready", "_special_full", "control_until", "active", "last_spell_slot", "book_closed"]
const RULES_KEYS := ["phase", "chunks", "node_id", "phase_t", "inside_t", "resume", "spawn_s", "queue", "group", "spawned", "kills", "cooldown_left", "exits"]
const AUDIO_KEYS := ["music_pos", "sched", "next_at", "clock", "entry_played", "entry_at", "last_seal_at", "scream_pathway"]

## True when `v` holds only plain data (no objects): safe to write with var_to_str.
static func plain(v: Variant) -> bool:
	match typeof(v):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID: return false
		TYPE_DICTIONARY:
			for k in v:
				if not plain(k) or not plain(v[k]): return false
		TYPE_ARRAY:
			for x in v:
				if not plain(x): return false
	return true

static func _pick(o: Object, keys: Array) -> Dictionary:
	var out := {}
	for k in keys:
		var v: Variant = o.get(k)
		if plain(v): out[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return out

static func _put(o: Object, d: Dictionary) -> void:
	for k in d: o.set(k, d[k].duplicate(true) if d[k] is Dictionary or d[k] is Array else d[k])

static func capture(m: Node3D) -> Dictionary:
	var s = m.session
	var p: CharacterBody3D = m.player
	var pc: Node3D = m.pcombat
	var snap := {"version": VERSION, "world_kind": m.world_kind, "saved_unix": int(Time.get_unix_time_from_system())}
	snap.run = {"seed": s.run.seed, "time": s.run.time, "tick": s.run.tick, "code_values": s.run.code_values.duplicate(true)}
	snap.progression = {"level": s.progression.level, "exp": s.progression.exp, "rank": s.progression.rank, "kills": s.progression.kills, "chant_streak": s.progression.chant_streak}
	snap.stats = {"points": s.stats.points.duplicate(true), "chant_points": s.stats.chant_points.duplicate(true), "chant_gain": s.stats.chant_gain.duplicate(true),
		"unspent": s.stats.unspent, "modifiers": s.stats.modifiers.duplicate(true).filter(func(mo): return plain(mo))}
	snap.found = s.grimoire.found.keys()
	var lo := {}
	for slot in pc.loadout: lo[slot] = String(pc.loadout[slot].id) if pc.loadout[slot] != null else ""
	snap.loadout = lo
	snap.pcombat = _pick(pc, PC_KEYS)
	snap.espells = _pick(m.espells, ESPELLS_KEYS)
	snap.effects = {"active": m.effects.active.duplicate(true), "serial": m.effects._serial}
	snap.player = {"pos": p.global_position, "yaw": p.yaw, "pitch": p.pitch, "vel": p.velocity, "crouching": p.crouching,
		"hp": p.health.hp, "max_hp": p.health.max_hp}
	if m.map1 != null:
		snap.map = {"seed": m.map_seed, "journal": m.map1.journal.duplicate(true)}
		snap.rules = _pick(m.rules, RULES_KEYS)
		snap.rules.rng = m.rules.rng.state
		snap.route = m.route.state() if m.route != null else {}
	snap.spawn_rng = m.spawn_rng.state
	var foes := []
	for id in m.enemies:
		var e: CharacterBody3D = m.enemies[id]
		foes.append({"id": String(id), "kind": String(e.kind), "out": bool(e.reserve) or bool(e.health.dead) or not e.visible,
			"pos": e.global_position, "yaw": e.rotation.y, "hp": e.health.hp, "aggroed": bool(e.aggroed)})
	snap.enemies = foes
	snap.next_spawn = m.next_spawn
	snap.spawning = m.spawning
	var pages := []
	for id in m.page_pickups:
		var pg: Node3D = m.page_pickups[id]
		if bool(pg.get_meta("dropped", false)): pages.append({"id": String(id), "pos": pg.global_position})
	snap.pages = pages
	if m.audio != null: snap.audio = _pick(m.audio, AUDIO_KEYS)
	return snap

## Checks a snapshot before anything is touched: "" if it can be applied, else why not.
static func problem(snap: Dictionary, m: Node3D) -> String:
	if int(snap.get("version", -1)) != VERSION: return "version %s (this build reads %d)" % [str(snap.get("version")), VERSION]
	if String(snap.get("world_kind", "")) != String(m.world_kind): return "world %s, not %s" % [snap.get("world_kind"), m.world_kind]
	for k in ["run", "progression", "stats", "found", "loadout", "pcombat", "espells", "effects", "player", "enemies", "pages"]:
		if not snap.has(k): return "missing " + k
	if m.map1 != null and (not snap.has("map") or not snap.has("rules") or not snap.has("route")): return "missing the map"
	if m.map1 != null:
		var t: RefCounted = m.RouteTree.make(int(snap.map.seed), String(m.session.settings.character))
		if not t.apply_state(snap.route): return "an unknown route layout"
	return ""

## The PROFILE part only (progression, stats, pages, loadout, code values): the camp fallback keeps it.
static func apply_profile(m: Node3D, snap: Dictionary) -> void:
	var s = m.session
	s.run.code_values = (snap.run.get("code_values", {}) as Dictionary).duplicate(true)
	for k in snap.progression: s.progression.set(k, snap.progression[k])
	for k in ["points", "chant_points", "chant_gain", "unspent"]: s.stats.set(k, snap.stats[k].duplicate(true) if snap.stats[k] is Dictionary else snap.stats[k])
	s.grimoire.found.clear() # this character's pages only
	for id in snap.found: s.grimoire.found[String(id)] = true
	for slot in snap.loadout:
		var id: String = snap.loadout[slot]
		m.pcombat.equip(slot, s.grimoire.page(id) if id != "" else null)
	m._sync_page_pickups()

## Applies a snapshot on top of a fresh run of the same character (main has just restarted). The
## world is rebuilt from the seed and journal, then everything else is set on top.
static func apply(m: Node3D, snap: Dictionary) -> void:
	var s = m.session
	apply_profile(m, snap)
	s.run.seed = int(snap.run.seed)
	s.run.time = float(snap.run.time)
	s.run.tick = int(snap.run.tick)
	s.stats.modifiers = (snap.stats.modifiers as Array).duplicate(true)
	if m.map1 != null:
		var seed: int = int(snap.map.seed)
		m.map_seed = seed
		m.map = {"seed": seed}
		m.route = m.RouteTree.make(seed, String(m.session.settings.character))
		m.route.apply_state(snap.route) # checked by problem()
		m.map1.replay(seed, snap.map.journal, m.route)
		_put(m.rules, _without(snap.rules, ["rng"]))
		m.rules.rng.state = int(snap.rules.rng)
		m.rules.tree = m.route
		m.nav.surface = m.map1
		m.nav_climb.surface = m.map1
		if m.training and not m.map1.camp_loaded: m.training.set_forest_portal(false)
	m.spawn_rng.state = int(snap.spawn_rng)
	var p: CharacterBody3D = m.player
	p.global_position = snap.player.pos
	p.velocity = snap.player.vel
	p.yaw = float(snap.player.yaw)
	p.pitch = float(snap.player.pitch)
	p.crouching = bool(snap.player.crouching)
	p._apply_height(p.CROUCH_HEIGHT if p.crouching else p.STAND_HEIGHT)
	p.apply_look()
	p.health.max_hp = float(snap.player.max_hp)
	p.health.hp = float(snap.player.hp)
	_put(m.pcombat, snap.pcombat)
	m.pcombat._sync_page()
	_put(m.espells, snap.espells)
	m.effects.active = (snap.effects.active as Dictionary).duplicate(true)
	m.effects._serial = int(snap.effects.serial)
	# Enemies: the pool as it was (any made since go back to it).
	var seen := {}
	for f in snap.enemies:
		var e: CharacterBody3D = m.ensure_enemy(String(f.id), String(f.kind))
		seen[String(f.id)] = true
		if bool(f.out):
			m._to_reserve(e)
			continue
		e.reserve = false
		e.set_dormant(false)
		e.visible = true
		e.get_node("Shape").disabled = false
		e.reset_to(f.pos, rad_to_deg(float(f.yaw)))
		e.health.hp = float(f.hp)
		if bool(f.aggroed): e.alert_to(p.global_position)
	for id in m.enemies:
		if not seen.has(id): m._to_reserve(m.enemies[id])
	m.dead_at.clear()
	m.next_spawn = float(snap.next_spawn)
	m.spawning = bool(snap.spawning)
	for id in m.page_pickups: m.page_pickups[id].set_meta("dropped", false)
	for pg in snap.pages:
		if m.page_pickups.has(String(pg.id)):
			m.page_pickups[String(pg.id)].global_position = pg.pos
			m.page_pickups[String(pg.id)].set_meta("dropped", true)
	m._sync_page_pickups()
	if m.audio != null and snap.has("audio"): _put(m.audio, snap.audio)
	m.director.reset()
	m.projectiles.reset()
	m._rebuild_navs()
	m.nav_dirty = false

static func _without(d: Dictionary, keys: Array) -> Dictionary:
	var out := d.duplicate(true)
	for k in keys: out.erase(k)
	return out

## A fingerprint of the built world (tests: a replay builds the same thing): every pathway's index,
## points, flags; the chunks; the camp; the world's rng state.
static func world_print(map1: Node3D) -> Dictionary:
	var pws := []
	for pw in map1.pathways:
		pws.append([int(pw.index), pw.pts.size(), (pw.pts[pw.pts.size() - 1] as Vector3).snapped(Vector3.ONE * 0.001), bool(pw.get("sealed", false)), bool(pw.get("entered", false)), bool(pw.get("exit", false)), bool(pw.get("taken", false))])
	var ch := func(c: Dictionary) -> Array:
		return [] if c.is_empty() else [int(c.index), (c.centre as Vector3).snapped(Vector3.ONE * 0.001), c.tile, bool(c.wrap), c.has("exit_job"), is_instance_valid(c.get("border"))]
	return {"pathways": pws, "chunk": ch.call(map1.chunk), "next": ch.call(map1.next_chunk), "old": ch.call(map1.old_chunk),
		"camp": bool(map1.camp_loaded), "built": int(map1.chunks_built), "rng": map1.rng.state}
