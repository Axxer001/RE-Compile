extends Node3D
# The player's spellcaster: the held grimoire and the Ember Wand (held_rig.gd).
# Since S-05 [Sir, 2026-11-28; production/skills/e_rank_spells.md] every spell is
# one of the ten E-rank pages and casts with LMB/RMB on its open page; keys 1-4
# only turn the book to a spell page, 5 to the status page. The spells' rules run
# in scripts/combat/e_spells.gd (world.espells): this file keeps the loadout, the
# page turns, MP, cooldowns (Spell Mastery shortens them) and the cast origin.
# Loadout: 4 spell slots + 1 passive slot (MAIN FUNCTION or VARIABLE). No casting
# while mantling or climbing, or under a control effect.

const CombatController = preload("res://scripts/combat/combat_controller.gd")
const HeldRig = preload("res://scripts/player/held_rig.gd")
const AbilityPage = preload("res://scripts/core/ability_page.gd")
const PageLibrary = preload("res://scripts/core/page_library.gd")

const SPELL_SLOTS := ["spell_1", "spell_2", "spell_3", "spell_4"]
const SLOTS := ["spell_1", "spell_2", "spell_3", "spell_4", "passive"]
## The start loadout of every run [S-05]: CIN, COUT, INT and BOOL, MAIN FUNCTION the passive.
const START := {"spell_1": "scorch_and_burn", "spell_2": "cout_revelation", "spell_3": "int_initialized_blast", "spell_4": "bool_barrier", "passive": "main_function"}
const STATUS_PAGE := 4         # page index of the status page (key 5)
const TURN_S := 0.5            # seconds per leaf crossed
# Old slot names (before 2026-11-20) in fill order (migrate_loadout).
const OLD_ORDER := ["attack", "skill_1", "skill_2", "spell_1", "spell_2", "spell_3"]

const CAST_POSE_S := 0.15  # the tip glows this long after any cast [design]
const AIM_RANGE := 100.0   # crosshair ray for the fireball's convergence point

var world: Node3D          # main (session, player, enemies, projectiles, effects, espells)
var combat: CombatController
var rig: Node3D            # HeldRig on the camera: the book and the Ember Wand
var wand: Node3D           # rig.wand
var page: Resource         # the open page when it is CIN (LMB Scorch, RMB Burn), else null
var active := 0            # open page: 0-3 the spell slots, STATUS_PAGE the status page
var book_closed := false
var last_spell_slot := 0
var queued_page := -1
var turn_from := 0         # the running turn (the held book reads it too)
var turn_to := 0
var turn_start := -INF
var turns := 0             # turns finished (tests)
var _page_was := {}
var loadout := {}          # slot -> AbilityPage or null
var ready_at := {}         # slot -> sim time it is off cooldown (INF while a phase runs)
var casts := {}            # page id -> casts (tests)
var _btn_was := {}
var mp := 100.0
var special_ready := 0.0   # CIN's charged Burn: sim time it is off cooldown (the crosshair ring)
var basic_casts := 0       # Scorches
var special_casts := 0     # charged Burns
var pose_until := -INF     # the wand's tip glows until (presentation)
var _special_full := 0.0
# Knockback, stun or another control effect: no casting until it ends.
var control_until := -INF
# Opt-in profiler (tests/performance/baseline.gd sets it to {}): per substage
# {calls, total_us, max_us}. Null in play: one null check per section.
var prof = null
func _prof(key: String, t0: int) -> void:
	var dt := Time.get_ticks_usec() - t0
	var e: Dictionary = prof.get(key, {"calls": 0, "total_us": 0, "max_us": 0})
	e.calls += 1
	e.total_us += dt
	e.max_us = maxi(e.max_us, dt)
	prof[key] = e

func setup(main: Node3D) -> void:
	world = main
	var p: CharacterBody3D = world.player
	combat = CombatController.new(p.health, p.endurance)
	combat.origin_fn = func() -> Vector3: return p.eye_position()
	combat.targets_fn = world.combat_targets
	combat.los_fn = world.clear_line
	p.health.died.connect(func(_pk) -> void: combat.on_death())
	rig = HeldRig.new()
	rig.pc = self
	rig.book_right = _book_right()
	p.camera.add_child(rig)
	wand = rig.wand
	p.health.damaged.connect(func(_pk, applied: float) -> void:
		if applied > 0.0 and rig != null: rig.damage(applied >= 100.0))
	p.health.died.connect(func(_pk) -> void:
		# dead: the death sequence drops the book and wand to the ground [plan-death-animations §2];
		# without one (a test world), they are stowed as before
		if rig != null and not ("death_fall" in world and world.death_fall != null): rig.equip(false))
	var st = world.session.settings if world.session != null else null
	if st != null: st.changed.connect(_apply_hand)
	_default_loadout()

func rank() -> String:
	return String(world.session.progression.rank)

func _default_loadout() -> void:
	for slot in SLOTS: loadout[slot] = null
	var g: RefCounted = world.session.grimoire if world != null and world.session != null else null
	# A profile in the tutorial starts empty: the first spells are equipped in Part 4; after it, only the start
	# pages it has unlocked [plan-tutorial §3, §6].
	var free: bool = world == null or not world.has_method("loadout_free") or world.loadout_free()
	for slot in START:
		if g and (not free or not g.is_unlocked(START[slot])): continue
		loadout[slot] = g.page(START[slot]) if g else PageLibrary.make(START[slot])
	if world != null and String(world.get("world_kind")) != "forest": loadout.passive = null # the movement arena (tests, dev): no passive, so its suites see raw numbers
	active = 0
	book_closed = false
	last_spell_slot = 0
	queued_page = -1
	turn_from = 0
	turn_to = 0
	turn_start = -INF
	_sync_page()

# A pre-2026-11-20 loadout {attack, skill_1, skill_2, spell_1..3, passive} as the
# held grimoire's: the first four in their old order; the passive is kept.
static func migrate_loadout(old: Dictionary) -> Dictionary:
	var out := {}
	for slot in SLOTS: out[slot] = null
	var i := 0
	for key in OLD_ORDER:
		var pg = old.get(key)
		if pg == null: continue
		if i < SPELL_SLOTS.size(): out[SPELL_SLOTS[i]] = pg
		i += 1
	out.passive = old.get("passive")
	return out

# Which slots a page fits: a passive in the passive slot, a spell in a spell slot.
static func fits(slot: String, pg: Resource) -> bool:
	if slot == "passive": return pg.kind == AbilityPage.Kind.PASSIVE
	return slot in SPELL_SLOTS and pg.kind != AbilityPage.Kind.PASSIVE

func open_slot() -> String:
	return SPELL_SLOTS[active] if active < SPELL_SLOTS.size() else ""

# `page` follows the open page: CIN there (its Scorch and charged Burn) [S-05].
func _sync_page() -> void:
	var pg: Resource = loadout.get(open_slot()) if open_slot() != "" else null
	page = pg if pg != null and String(pg.id) == "scorch_and_burn" else null

# The active spell changes after the turn completes. Redirect at a leaf boundary.
func turning(now: float) -> bool:
	return now < turn_start + TURN_S * flips()

func flips() -> int:
	return absi(turn_to - turn_from)

func turn_to_page(i: int, now: float) -> bool:
	if book_closed or i < 0 or i > STATUS_PAGE: return false
	if world != null and world.get("espells") != null and world.espells.pages_locked(): return false # INT initializing [S-05]
	_advance_turn(now)
	if turning(now):
		var dir := signi(turn_to - turn_from)
		var landed := floori((now - turn_start) / TURN_S)
		turn_to = turn_from + dir * (landed + 1)
		queued_page = i if i != turn_to else -1
		return true
	if i == active: return false
	turn_from = active
	turn_to = i
	turn_start = now
	return true

func _advance_turn(now: float) -> void:
	while turn_start > -INF and not turning(now):
		var end_time := turn_start + TURN_S * flips()
		active = turn_to
		if active < STATUS_PAGE: last_spell_slot = active
		turns += 1
		_sync_page()
		if queued_page < 0:
			turn_start = -INF
		else:
			turn_from = active
			turn_to = queued_page
			queued_page = -1
			turn_start = end_time

func toggle_book(now: float) -> void:
	_advance_turn(now)
	book_closed = not book_closed
	if book_closed:
		# An unfinished selection never replaces the equipped spell.
		active = last_spell_slot
		turn_from = active
		turn_to = active
		turn_start = -INF
		queued_page = -1
		_sync_page()

# Equip rules: only unlocked pages, slot kind must match, the rank must allow
# it, no page twice. Returns "ok", "unknown_slot", "locked", "wrong_kind",
# "rank" or "duplicate"; null empties the slot.
func equip(slot: String, pg: Resource) -> String:
	if not slot in SLOTS: return "unknown_slot"
	if pg == null:
		loadout[slot] = null
		_sync_page()
		return "ok"
	if not world.session.grimoire.is_unlocked(String(pg.id)): return "locked"
	if not fits(slot, pg): return "wrong_kind"
	if not pg.rank_ok(rank()): return "rank"
	for other in SLOTS:
		if other != slot and loadout[other] != null and loadout[other].id == pg.id: return "duplicate"
	loadout[slot] = pg
	_sync_page()
	return "ok"

func remaining(slot: String, now: float) -> float:
	if free_casting(): return 0.0
	return maxf(0.0, float(ready_at.get(slot, 0.0)) - now)

# Cooldown left as a fraction of the slot's last full cooldown (HUD overlays).
func fraction(slot: String, now: float) -> float:
	var full: float = float(_full_cd.get(slot, 0.0))
	return 0.0 if full <= 0.0 else clampf(remaining(slot, now) / full, 0.0, 1.0)
var _full_cd := {}

func stats() -> RefCounted:
	return world.session.stats

func max_mp(now := 0.0) -> float:
	return float(stats().value("max_mp", now))

func reset() -> void:
	combat.reset()
	mp = max_mp()
	special_ready = 0.0
	_special_full = 0.0
	basic_casts = 0
	special_casts = 0
	pose_until = -INF
	ready_at.clear()
	_full_cd.clear()
	casts.clear()
	_btn_was.clear()
	control_until = -INF
	_default_loadout()
	if rig != null:
		rig.clear_tuck()
		rig.equip(true) # a new run: book and wand back out
	turns = 0
	_page_was.clear()

func aim_dir() -> Vector3:
	return -world.player.camera.global_transform.basis.z

# Settings > "Infinite Mana + No Cooldown" (testing): MP is never spent or
# required and every cooldown is 0. Scorch keeps its 0.5 s rate (a fire rate).
func free_casting() -> bool:
	var ss = world.get("session")
	return ss != null and ss.settings != null and bool(ss.settings.infinite_mana)

func spend_mp(amount: float) -> bool:
	return world.espells.spend(amount)

func special_remaining(now: float) -> float:
	if free_casting(): return 0.0
	return maxf(0.0, special_ready - now)

# Free to cast (not dead, not mantling, hanging or climbing).
func hands_free() -> bool:
	var p: CharacterBody3D = world.player
	return not p.health.dead and p.state != p.Move.MANTLE and p.state != p.Move.WALLCLIMB

func controlled() -> bool:
	return world.session.run.time < control_until

func can_cast() -> bool:
	return hands_free() and not controlled()

func simulate(intent: Dictionary, delta: float, now: float) -> void:
	var t0 := Time.get_ticks_usec() if prof != null else 0
	combat.advance(delta, now)
	var h: Node = world.player.health
	h.max_hp = float(stats().value("max_hp", now)) # Max HP stat sizes the player's pool
	h.hp = minf(h.hp, h.max_hp)
	mp = minf(mp, max_mp(now))
	if prof != null:
		_prof("resources", t0)
		t0 = Time.get_ticks_usec()
	var q_down: bool = intent.get("toggle_book", false)
	if q_down and not _page_was.get("toggle_book", false): toggle_book(now)
	_page_was["toggle_book"] = q_down
	for i in STATUS_PAGE + 1: # keys 1-5: turn the held book
		var key := "page_%d" % (i + 1)
		var pdown: bool = intent.get(key, false)
		if pdown and not _page_was.get(key, false): turn_to_page(i, now)
		_page_was[key] = pdown
	_advance_turn(now)
	var lmb: bool = intent.get("attack", false)
	var rmb: bool = intent.get("special", false)
	var inp := {"lmb": lmb, "rmb": rmb, "lmb_edge": lmb and not _btn_was.get("lmb", false), "rmb_edge": rmb and not _btn_was.get("rmb", false),
		"lmb_up": not lmb and _btn_was.get("lmb", false), "rmb_up": not rmb and _btn_was.get("rmb", false)}
	_btn_was["lmb"] = lmb
	_btn_was["rmb"] = rmb
	if turning(now) or active == STATUS_PAGE: # mid-turn, or on the status page: nothing casts
		if prof != null: _prof("slots", t0)
		return
	var open: Resource = loadout.get(open_slot())
	if open == null or open.kind == AbilityPage.Kind.PASSIVE or not can_cast():
		if prof != null: _prof("slots", t0)
		return
	var why: String = world.espells.drive(open, open_slot(), inp, now, delta)
	if why != "": _notify(why, open_slot())
	elif inp.lmb_edge or inp.rmb_edge: casts[String(open.id)] = int(casts.get(String(open.id), 0)) + (1 if inp.lmb_edge else 0)
	if prof != null: _prof("schedule_and_casts", t0)

## One LMB press on a slot's page, as if it were open (tests and bots). Returns "ok" or the refusal.
func use_slot(slot: String, _move: Vector2, now: float) -> String:
	var pg: Resource = loadout.get(slot)
	if pg == null: return "empty"
	if controlled(): return "controlled"
	if remaining(slot, now) > 0.0 and String(pg.id) != "scorch_and_burn": return "cooldown"
	var why: String = world.espells.drive(pg, slot, {"lmb": true, "rmb": false, "lmb_edge": true, "rmb_edge": false, "lmb_up": false, "rmb_up": false}, now, 0.0)
	if why != "": return why
	casts[String(pg.id)] = int(casts.get(String(pg.id), 0)) + 1
	return "ok"

func start_cooldown(slot: String, pg: Resource, now: float) -> void:
	var cd: float = stats().cooldown(pg.cooldown_s, pg.mastery_applies, now)
	ready_at[slot] = now + cd
	_full_cd[slot] = cd

func _pow(now: float) -> float:
	return float(stats().value("magic_pow", now))

# Book hand from Settings [Sir, 2026-11-20]: right by default, the wand in the other.
func _book_right() -> bool:
	var st = world.session.settings if world != null and world.session != null else null
	return st != null and String(st.book_hand) == "right"

func _apply_hand() -> void:
	if rig != null and rig.book_right != _book_right(): rig.set_book_right(_book_right())

# Where spells leave from: the wand's tip at its rest pose (lower right of the
# view), so the sway and bob never move a shot.
func hand_origin() -> Vector3:
	var cam: Camera3D = world.player.camera
	var eye: Vector3 = cam.global_position
	var at: Vector3 = wand.tip_rest_global() if wand != null else eye
	return at if world.clear_line(eye, at) else eye # never from inside a wall

# Where the crosshair points: the first world surface or enemy, else AIM_RANGE out.
func crosshair_point(reach: float) -> Dictionary:
	var eye: Vector3 = world.player.camera.global_position
	var dir := aim_dir()
	var to := eye + dir * reach
	var best := reach
	var w: Dictionary = world.world_ray(eye, to)
	if not w.is_empty(): best = eye.distance_to(w.position)
	var on_enemy := false
	for t in world.combat_targets():
		var d: float = world.projectiles.target_along(eye, dir, best, t)
		if d >= 0.0 and d < best:
			best = d
			on_enemy = true
	return {"point": eye + dir * best, "hit": best < reach - 1e-3, "enemy": on_enemy}

## One Scorch now (tests and bots): CIN's LMB fireball.
func cast_basic(now: float) -> Dictionary:
	return world.espells.scorch(now)

## A tap of CIN's charged Burn now (tests and bots), on its cooldown.
func cast_special(now: float) -> Dictionary:
	if special_remaining(now) > 0.0: return {}
	world.espells.cin_charge_start = now
	var slot := "spell_1"
	for s in SPELL_SLOTS:
		if loadout.get(s) != null and String(loadout[s].id) == "scorch_and_burn": slot = s
	return world.espells.burn_release(slot, now)

# A cast was accepted: the wand's kick and the book's snap; the tip stays lit CAST_POSE_S.
func _pose(now: float, special := false, attack := false) -> void:
	pose_until = now + CAST_POSE_S
	if rig != null: rig.cast(special, attack)

# A refused key press is announced.
func _notify(result: String, slot: String) -> void:
	if not world.has_method("show_notice"): return
	match result:
		"mp": world.show_notice("Not enough MP", 1.0, true)
		"cooldown": world.show_notice("%s is on cooldown" % loadout[slot].title, 1.0, true)
		"no_target": world.show_notice("No enemy in sight to lock on to", 1.2, true)
		"broken": world.show_notice("The Barrier is still mending", 1.0, true)

# Special cooldown left as a fraction (0 = ready), for the crosshair ring.
func special_fraction(now: float) -> float:
	return 0.0 if _special_full <= 0.0 else clampf(special_remaining(now) / _special_full, 0.0, 1.0)

# The HUD's view of each slot: {id, title, rank_req, state, cd_frac, cd_s}; state is
# empty, ready, cooldown, channel (a phase running) or mp. "basic" and "special"
# are CIN's two casts when it is open.
func slot_view(now: float) -> Dictionary:
	var out := {}
	if page == null:
		out.basic = {"state": "empty"}
		out.special = {"state": "empty"}
	else:
		var b_left := maxf(0.0, float(world.espells.cin_next) - now)
		out.basic = {"id": String(page.id), "title": "Scorch", "state": "cooldown" if b_left > 0.0 else "ready", "cd_frac": clampf(b_left / 0.5, 0.0, 1.0), "cd_s": b_left}
		out.special = {"id": String(page.id), "title": "Burn", "state": "cooldown" if special_remaining(now) > 0.0 else "ready", "cd_frac": special_fraction(now), "cd_s": special_remaining(now)}
	for slot in SLOTS:
		var pg: Resource = loadout.get(slot)
		if pg == null:
			out[slot] = {"state": "empty"}
			continue
		var st := "ready"
		if remaining(slot, now) == INF: st = "channel"
		elif remaining(slot, now) > 0.0: st = "cooldown"
		elif pg.kind == AbilityPage.Kind.SPELL and world.espells.mp_total() < pg.mp_cost and not free_casting(): st = "mp"
		out[slot] = {"id": String(pg.id), "title": pg.title, "rank_req": pg.rank_req, "state": st, "cd_frac": fraction(slot, now), "cd_s": remaining(slot, now) if remaining(slot, now) < INF else 0.0}
	return out

func hud_text(now: float) -> String:
	var sp := "ready" if special_remaining(now) <= 0.0 else "%.1f s" % special_remaining(now)
	return "MP %d/%d     RMB Burn: %s" % [roundi(mp), roundi(max_mp(now)), sp]

# The loadout as text (debug): key, page, and its state.
func action_bar_text(now: float) -> String:
	var parts := []
	for pair in [["1", "spell_1"], ["2", "spell_2"], ["3", "spell_3"], ["4", "spell_4"], ["P", "passive"]]:
		var pg: Resource = loadout.get(pair[1])
		var state := "-"
		if pg != null:
			state = pg.title
			if remaining(pair[1], now) > 0.0 and remaining(pair[1], now) < INF: state += " %.0fs" % ceilf(remaining(pair[1], now))
			elif pg.kind == AbilityPage.Kind.SPELL and mp < pg.mp_cost: state += " (MP)"
		parts.append("[%s] %s" % [pair[0], state])
	return "   ".join(parts)

# Presentation: the wand's tip held lit while a phase runs (INT, DOUBLE, the charge).
func _sync_wand() -> void:
	if wand == null or world.get("espells") == null: return
	var e: RefCounted = world.espells
	var busy: bool = e.cin_charge_start > -INF or not e.int_state.is_empty() or not e.dbl.is_empty() or e.drain_mode != ""
	if busy and not wand.channeling: wand.trigger(&"Channel")
	elif not busy and wand.channeling: wand.end_channel()

func publish() -> void:
	_sync_wand()
