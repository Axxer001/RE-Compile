extends RefCounted
## The ten E-rank spells [S-05, Sir 2026-11-28; production/skills/e_rank_spells.md].
## Every spell casts with LMB/RMB on its open page (keys 1-5 only turn pages);
## player_combat.gd routes the open page's buttons here (drive) and calls tick()
## each frame for what outlives the page: INT's kept beams, the Barrier's regen,
## STRING's field, VARIABLE's reserve and MAIN FUNCTION's combat overlays.
## Numbers are the sheet's, as constants below; damage is a fraction of Magic Pow.

signal spell_event(page_id: StringName, event: StringName, data: Dictionary)

const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const CombatController = preload("res://scripts/combat/combat_controller.gd")

const COMBAT_S := 5.0 # "in combat": damage dealt or taken within the last 5 s
const MAIN := {"pow": 1.20, "hp": 0.30, "mp": 0.50}
const COUT := {"mp": 70.0, "cd": 10.0, "speed": 25.0, "range": 40.0, "aoe": 4.0, "reveal_s": 5.0, "mult": 0.30}
const CIN := {"interval": 0.5, "hit": 0.20, "aoe": 1.5, "burn": 0.03, "burn_s": 5.0,
	"mp": 50.0, "cd": 10.0, "charge_s": 5.0, "move": 0.5,
	"tap": [0.60, 3.0, 0.05], "full": [1.80, 6.0, 0.15]} # [Pow, blast m, Burn Pow/s]
const VARIABLE := {"step": 0.05, "cap": 0.50, "fill_s": 5.0}
const PREP_S := 1.0 # INT's and DOUBLE's preparation before the first beam / the Strike [playtest, 2026-11-28]
const BEAM_SLOW := 0.3 # while a beam is active: 70% slower, the camera locked [playtest, 2026-11-28]
const BEAM_DROP := 0.3 # the beam leaves the player this far below the eye, parallel to the aim line
const INT := {"mp": 60.0, "cd": 10.0, "init_s": 3.0, "max": 5, "total": 1.50, "windup": 0.5, "sustain": 1.0, "fade": 0.5,
	"gap": 0.5, "length": 30.0, "width": 1.0, "timeout": 8.0}
const DOUBLE := {"cd": 15.0, "init_s": 3.0, "base_mp": 50.0, "step_mp": 10.0, "mult": [1.0, 1.25, 1.5, 1.75, 2.0],
	"damage": 2.50, "windup": 1.5, "sustain": 3.0, "fade": 1.5, "length": 40.0, "width": 2.5, "ticks": 6}
const BOOL := {"mp_s": 5.0, "hp": 2.0, "radius": 3.0, "regen": 0.10}
const CHAR := {"mp": 30.0, "cd": 15.0, "range": 40.0, "delay": 0.5, "beam_speed": 40.0, "s": 5.0,
	"a": [0.30, 0.20, 0.15, 0.15], "z": [1.50, 0.80, 0.60, 0.50]} # [Pow, Max MP, Mov Spd, Mastery]
const STRING := {"mp": 60.0, "cd": 20.0, "radius": 6.0, "field_s": 6.0, "curse_s": 5.0, "per_char": 0.02, "cap": 0.40}
const CONST := {"range": 12.0, "drain": 0.04, "heal": 0.5, "consume": 0.02, "slow": 0.2, "tick_s": 0.25}
# The enemies' names (CHAR's first letter, STRING's length).
const NAMES := {"sprite": "Blighted Sprite", "ghoul": "Forest Ghoul", "mortus": "Kostas Mortus"}

const ID_MAIN := &"main_function"
const ID_COUT := &"cout_revelation"
const ID_CIN := &"scorch_and_burn"
const ID_VAR := &"variable_medical_reserve"
const ID_INT := &"int_initialized_blast"
const ID_DOUBLE := &"double_initialized_strike"
const ID_BOOL := &"bool_barrier"
const ID_CHAR := &"char_rune_amplification"
const ID_STRING := &"string_curse_of_ra"
const ID_CONST := &"const_life_drain"

var world: Node3D
var last_combat := -INF
var was_in_combat := false
# MAIN FUNCTION's overlays: spent before the real pools.
var extra_hp := 0.0
var extra_hp_max := 0.0
var extra_mp := 0.0
var extra_mp_max := 0.0
# VARIABLE's Medical Reserve: a fraction of max HP and MP waiting to fill in.
var reserve_pct := 0.0
var reserve_at := -INF
# CIN.
var cin_next := -INF
var cin_charge_start := -INF  # -INF: not charging
# INT: {phase "init"|"blast", slot, start, beams, left, ready_at, beam: {...} or {}, blast_start}
var int_state := {}
# DOUBLE: {phase "init"|"strike", slot, start, level, fire_at, dir, origin, ticks_done}
var dbl := {}
# BOOL.
var barrier_on := false
var barrier_hp := -1.0         # -1: not yet sized (full on first cast)
# CHAR: pending beams [{at, target, letter}] and the live buff.
var amp_pending: Array = []
var amp_letter := ""
var amp_until := -INF
# STRING: fields [{pos, until, cursed: {id: true}}]; per-enemy curse amounts.
var fields: Array = []
var curse_amt := {}
# CONST.
var drain_target := ""
var drain_mode := ""
var _drain_acc := 0.0
var drained := 0.0             # tests: damage dealt by Drain
var log: Array = []            # tests: {id, event, ...}
var root: Node3D               # visuals parent (main's Spells node); null = headless
var _gfx := {}                 # presentation: kind -> node (beam, strike, barrier, field_N, rune)

func setup(main: Node3D) -> void:
	world = main
	root = main.get_node_or_null("Spells")

func reset() -> void:
	last_combat = -INF
	was_in_combat = false
	extra_hp = 0.0; extra_hp_max = 0.0; extra_mp = 0.0; extra_mp_max = 0.0
	reserve_pct = 0.0; reserve_at = -INF
	cin_next = -INF; cin_charge_start = -INF
	int_state = {}; dbl = {}
	barrier_on = false; barrier_hp = -1.0; barrier_hits = 0; _barrier_flash = -INF
	amp_pending.clear(); amp_letter = ""; amp_until = -INF
	fields.clear(); curse_amt.clear()
	drain_target = ""; drain_mode = ""; _drain_acc = 0.0; drained = 0.0
	log.clear()
	for k in _gfx:
		if is_instance_valid(_gfx[k]): _gfx[k].visible = false
	if world != null and world.session != null:
		for id in ["entry_point", "amplify", "cin_charge", "consume", "beam_slow"]: world.session.stats.remove_sources([id])

static func is_e_page(pg: Resource) -> bool:
	return pg != null and String(pg.id) in [ID_MAIN, ID_COUT, ID_CIN, ID_VAR, ID_INT, ID_DOUBLE, ID_BOOL, ID_CHAR, ID_STRING, ID_CONST]

# ---- shared ---------------------------------------------------------------------------------
func pc() -> Node3D: return world.pcombat
func stats() -> RefCounted: return world.session.stats
func _pow(now: float) -> float: return float(stats().value("magic_pow", now))

func _emit(id: StringName, ev: StringName, data := {}) -> void:
	var d: Dictionary = data.duplicate()
	d.id = String(id); d.event = String(ev)
	log.append(d)
	spell_event.emit(id, ev, data)

func _trace(text: String) -> void:
	if world.has_signal("code_traced"): world.code_traced.emit(CombatController.next_id(), text, &"cast")

func in_combat(now: float) -> bool:
	return now - last_combat < COMBAT_S

func mark_combat(now: float) -> void:
	last_combat = now

## MP on hand: the pool plus MAIN FUNCTION's extra MP.
func mp_total() -> float:
	return pc().mp + extra_mp

## Spends MP, the extra MP first. False (nothing spent) when there is too little.
func spend(amount: float) -> bool:
	if pc().free_casting(): return true
	if amount > mp_total() + 1e-6: return false
	var from_extra := minf(extra_mp, amount)
	extra_mp -= from_extra
	pc().mp -= amount - from_extra
	return true

func _ready(slot: String, now: float) -> bool:
	return pc().remaining(slot, now) <= 0.0

func _cooldown(slot: String, pg: Resource, now: float) -> void:
	pc().start_cooldown(slot, pg, now)

func _hold(slot: String) -> void: # a phase is running: the slot waits for its end
	pc().ready_at[slot] = INF
	pc()._full_cd[slot] = 0.0

func eye() -> Vector3: return world.player.camera.global_position
func aim() -> Vector3: return pc().aim_dir()

func targets() -> Array: return world.combat_targets()

func _enemy(id: String) -> Node:
	return world.enemies.get(id)

func enemy_name(id: String) -> String:
	var e: Node = _enemy(id)
	return String(NAMES.get(String(e.kind), "Enemy")) if e != null else "Enemy"

## Pages can't turn while INT initializes.
func pages_locked() -> bool:
	return not int_state.is_empty() and int_state.phase == "init"

## An INT or DOUBLE beam is active (wind-up, sustain or fade): the camera is locked and
## the player moves 70% slower [playtest, 2026-11-28; it replaces DOUBLE's "can't move"].
func beam_active() -> bool:
	return (not int_state.is_empty() and not (int_state.beam as Dictionary).is_empty()) or (not dbl.is_empty() and dbl.phase == "strike")

## The camera is held still (main drops the look input).
func move_locked() -> bool:
	return beam_active()

## Another spell was cast: INT's kept beams end and its cooldown starts.
func on_cast(pg_id: StringName, now: float) -> void:
	if pg_id != ID_INT and not int_state.is_empty() and int_state.phase == "blast": _end_int(now)

# ---- input from the open page ----------------------------------------------------------------
## inp: {lmb, rmb, lmb_edge, rmb_edge, lmb_up, rmb_up}. Returns a refusal ("mp",
## "cooldown", "no_target", ...) or "" (player_combat announces refusals).
func drive(pg: Resource, slot: String, inp: Dictionary, now: float, delta: float) -> String:
	match pg.id:
		ID_COUT: return _cout(pg, slot, inp, now)
		ID_CIN: return _cin(pg, slot, inp, now)
		ID_INT: return _int_input(pg, slot, inp, now)
		ID_DOUBLE: return _double_input(pg, slot, inp, now)
		ID_BOOL: return _bool_input(inp, now)
		ID_CHAR: return _char(pg, slot, inp, now)
		ID_STRING: return _string(pg, slot, inp, now)
		ID_CONST: return _const_input(inp, now, delta)
	return ""

func _refuse(id: StringName, why: String) -> String:
	_emit(id, &"refused", {"why": why})
	return why

# ---- COUT: Revelation -------------------------------------------------------------------------
func _cout(pg: Resource, slot: String, inp: Dictionary, now: float) -> String:
	if not inp.lmb_edge: return ""
	if not _ready(slot, now): return _refuse(ID_COUT, "cooldown")
	if not spend(COUT.mp): return _refuse(ID_COUT, "mp")
	on_cast(ID_COUT, now)
	var o: Vector3 = pc().hand_origin()
	var at: Dictionary = pc().crosshair_point(float(COUT.range))
	var dir: Vector3 = (at.point - o).normalized() if o.distance_to(at.point) > 0.5 else aim()
	world.projectiles.launch("pulse", o, dir, {"damage": 0.0, "effect": "Reveal", "effect_s": float(COUT.reveal_s), "pow": _pow(now)})
	_cooldown(slot, pg, now)
	pc()._pose(now)
	_emit(ID_COUT, &"cast")
	_trace("cout << \"Revealed\";")
	return ""

# ---- CIN: Scorch and Burn ---------------------------------------------------------------------
func _cin(pg: Resource, slot: String, inp: Dictionary, now: float) -> String:
	var out := ""
	if inp.lmb and cin_charge_start == -INF:
		if cin_next < now - 0.05: cin_next = now
		if now + 1e-6 >= cin_next:
			scorch(now)
			cin_next += float(CIN.interval)
	if inp.rmb_edge and cin_charge_start == -INF:
		if pc().special_remaining(now) > 0.0: out = _refuse(ID_CIN, "cooldown")
		elif mp_total() + 1e-6 < float(CIN.mp) and not pc().free_casting(): out = _refuse(ID_CIN, "mp")
		else:
			cin_charge_start = now
			_emit(ID_CIN, &"phase", {"phase": "charge"})
	if cin_charge_start > -INF:
		stats().add_modifier("cin_charge", "mov_spd", float(CIN.move), 0.0, now + 0.1)
		if inp.rmb_up or not inp.rmb or charge_frac(now) >= 1.0: burn_release(slot, now)
	return out

func charge_frac(now: float) -> float:
	return -1.0 if cin_charge_start == -INF else clampf((now - cin_charge_start) / float(CIN.charge_s), 0.0, 1.0)

## One Scorch: 20% Pow, 1.5 m blast, Burn 3% Pow/s for 5 s.
func scorch(now: float) -> Dictionary:
	var o: Vector3 = pc().hand_origin()
	var at: Dictionary = pc().crosshair_point(pc().AIM_RANGE)
	var dir: Vector3 = (at.point - o).normalized() if o.distance_to(at.point) > 0.5 else aim()
	pc().basic_casts += 1
	pc()._pose(now, false, true)
	on_cast(ID_CIN, now)
	return world.projectiles.launch("basic", o, dir, {"damage": _pow(now) * float(CIN.hit), "aoe": float(CIN.aoe),
		"effect": "Burn", "effect_s": float(CIN.burn_s), "pow": burn_pow(_pow(now), float(CIN.burn))})

## Burn ticks EffectSystem's dps_pct of the pow it is given: the pow that makes `rate` of Pow per second.
static func burn_pow(pow: float, rate: float) -> float:
	return pow * rate / 0.02

## The charged Burn: values from a tap (60%, 3 m, 5%/s) to full (180%, 6 m, 15%/s); 50 MP on release.
func burn_release(slot: String, now: float) -> Dictionary:
	var f := charge_frac(now)
	cin_charge_start = -INF
	stats().remove_sources(["cin_charge"])
	if not spend(float(CIN.mp)):
		_refuse(ID_CIN, "mp")
		return {}
	var tap: Array = CIN.tap
	var full: Array = CIN.full
	var o: Vector3 = pc().hand_origin()
	var at: Dictionary = pc().crosshair_point(world.projectiles.KINDS.special.range)
	var dir: Vector3 = (at.point - o).normalized() if o.distance_to(at.point) > 0.5 else aim()
	pc().special_casts += 1
	var pg: Resource = pc().loadout.get(slot)
	var cd: float = stats().cooldown(float(CIN.cd), true, now)
	pc().special_ready = now + cd
	pc()._special_full = cd
	pc()._pose(now, true, true)
	on_cast(ID_CIN, now)
	_emit(ID_CIN, &"cast", {"charge": f})
	_trace("cin >> charge; // %.0f%%" % (f * 100.0))
	return world.projectiles.launch("special", o, dir, {"damage": _pow(now) * lerpf(tap[0], full[0], f), "aoe": lerpf(tap[1], full[1], f),
		"effect": "Burn", "effect_s": float(CIN.burn_s), "pow": burn_pow(_pow(now), lerpf(tap[2], full[2], f)), "target_point": at.point,
		"size": lerpf(1.0, 2.0, f)}) # the fireball grows with the charge; its blast is drawn at its own aoe

# ---- INT: Initialized Blast -------------------------------------------------------------------
func _int_input(pg: Resource, slot: String, inp: Dictionary, now: float) -> String:
	if int_state.is_empty():
		if not inp.lmb_edge: return ""
		if not _ready(slot, now): return _refuse(ID_INT, "cooldown")
		if not spend(INT.mp): return _refuse(ID_INT, "mp")
		on_cast(ID_INT, now)
		int_state = {"phase": "init", "slot": slot, "page": pg, "start": now, "beams": 0, "left": 0, "ready_at": now, "beam": {}, "blast_start": -INF}
		_hold(slot)
		pc()._pose(now)
		_emit(ID_INT, &"phase", {"phase": "init"})
		return ""
	if int_state.phase == "init":
		if inp.lmb_edge:
			int_state.beams += 1
			_emit(ID_INT, &"beam_added", {"beams": int_state.beams})
			if int_state.beams >= int(INT.max): _int_prep(now)
	elif int_state.phase == "blast" and inp.lmb and int_state.beam.is_empty() and int_state.left > 0 and now + 1e-6 >= float(int_state.ready_at):
		_fire_beam(now)
	return ""

## The fifth click or the end of the 3 s: the beams take PREP_S to get ready [playtest, 2026-11-28].
func _int_prep(now: float) -> void:
	int_state.phase = "prep"
	int_state.prep_until = now + PREP_S
	_emit(ID_INT, &"phase", {"phase": "prep", "beams": int_state.beams})

func _int_blast(now: float) -> void:
	int_state.phase = "blast"
	int_state.left = int_state.beams
	int_state.blast_start = now
	int_state.ready_at = now
	_emit(ID_INT, &"phase", {"phase": "blast", "beams": int_state.beams})
	_trace("int beams = %d;" % int_state.beams)

## Each beam's share of 150% Pow.
func beam_damage(now: float) -> float:
	return _pow(now) * float(INT.total) / float(maxi(1, int(int_state.get("beams", 1))))

## Where a beam leaves: the player, on a line parallel to the aim (a little below the eye) [playtest].
func beam_origin() -> Vector3:
	return eye() + Vector3(0, -BEAM_DROP, 0)

func _fire_beam(now: float) -> void:
	var o := beam_origin()
	var d := aim()
	var length := float(INT.length)
	var w: Dictionary = world.world_ray(o, o + d * length)
	if not w.is_empty(): length = o.distance_to(w.position)
	int_state.beam = {"start": now, "origin": o, "dir": d, "length": length, "hit": {}, "damage": beam_damage(now), "packet": CombatController.next_id()}
	int_state.left -= 1
	pc()._pose(now, false, true)
	_emit(ID_INT, &"beam", {"left": int_state.left})

func _tick_int(now: float) -> void:
	if int_state.is_empty(): return
	if int_state.phase == "init":
		if now - float(int_state.start) >= float(INT.init_s):
			if int(int_state.beams) == 0: # nothing initialized: the full cooldown, no refund
				_end_int(now)
			else: _int_prep(now)
		return
	if int_state.phase == "prep":
		if now + 1e-6 >= float(int_state.prep_until): _int_blast(now)
		return
	var b: Dictionary = int_state.beam
	if not b.is_empty():
		var t := now - float(b.start)
		if t >= float(INT.windup) and t < float(INT.windup) + float(INT.sustain):
			_sweep(b, float(INT.width) * 0.5, now)
		if t >= float(INT.windup) + float(INT.sustain) + float(INT.fade):
			int_state.beam = {}
			int_state.ready_at = now + float(INT.gap)
			if int(int_state.left) <= 0:
				_end_int(now)
				return
	if now - float(int_state.blast_start) >= float(INT.timeout) and int_state.beam.is_empty(): _end_int(now)

## A beam's sustain: each enemy inside it is hit once (it pierces).
func _sweep(b: Dictionary, half_w: float, now: float, packet_amount := -1.0, kind := "spell") -> Array:
	var out := []
	var amount: float = float(b.damage) if packet_amount < 0.0 else packet_amount
	for tg in targets():
		if tg.health.dead or (b.hit as Dictionary).has(tg.id): continue
		if beam_gap(b.origin, b.dir, float(b.length), tg) > half_w + float(tg.radius): continue
		b.hit[tg.id] = true
		var r: String = tg.health.apply(DamagePacket.new(int(b.packet) if packet_amount < 0.0 else CombatController.next_id(), "player", "player", amount, kind), now)
		out.append({"id": tg.id, "result": r, "amount": amount})
	return out

## How far a target's body (its capsule axis a-b, else its centre) is from a beam's centre line.
static func beam_gap(o: Vector3, d: Vector3, length: float, tg: Dictionary) -> float:
	var pts: Array = [tg.pos]
	if tg.has("a") and tg.has("b"): pts = [tg.a, (tg.a + tg.b) * 0.5, tg.b]
	var best := INF
	for q in pts:
		var along: float = clampf((q - o).dot(d), 0.0, length)
		best = minf(best, (o + d * along).distance_to(q))
	return best

func _end_int(now: float) -> void:
	var slot: String = int_state.slot
	var pg: Resource = int_state.page
	int_state = {}
	_cooldown(slot, pg, now)
	_emit(ID_INT, &"phase", {"phase": ""})

# ---- DOUBLE: Initialized Strike ---------------------------------------------------------------
func level_mp(level: int) -> float:
	return float(DOUBLE.base_mp) + float(DOUBLE.step_mp) * float(level - 1)

func _double_input(pg: Resource, slot: String, inp: Dictionary, now: float) -> String:
	if dbl.is_empty():
		if not inp.lmb_edge: return ""
		if not _ready(slot, now): return _refuse(ID_DOUBLE, "cooldown")
		on_cast(ID_DOUBLE, now)
		dbl = {"phase": "init", "slot": slot, "page": pg, "start": now, "level": 0, "spent": 0.0}
		_hold(slot)
		pc()._pose(now)
		_emit(ID_DOUBLE, &"phase", {"phase": "init"})
		return _double_level(now)
	if dbl.phase == "init":
		if inp.lmb_edge: return _double_level(now)
		if inp.rmb_edge and int(dbl.level) >= 1: _double_prep(now) # stop early at this level
	elif dbl.phase == "ready" and inp.lmb_edge:
		_double_fire(now)
	return ""

## Level 5, RMB or the end of the 3 s: the Strike readies over PREP_S, then waits for LMB [playtest].
func _double_prep(now: float) -> void:
	dbl.phase = "prep"
	dbl.prep_until = now + PREP_S
	dbl.mult = float(DOUBLE.mult[int(dbl.level) - 1])
	_emit(ID_DOUBLE, &"phase", {"phase": "prep", "level": dbl.level})

## A click: the next level for its MP (50 for level 1, then +10 each).
func _double_level(now: float) -> String:
	var next := int(dbl.level) + 1
	var cost := float(DOUBLE.base_mp) if next == 1 else float(DOUBLE.step_mp)
	if not spend(cost): return _refuse(ID_DOUBLE, "mp")
	dbl.level = next
	dbl.spent = float(dbl.spent) + cost
	_emit(ID_DOUBLE, &"level", {"level": next, "spent": dbl.spent})
	if next >= 5: _double_prep(now)
	return ""

func _double_fire(now: float) -> void:
	var lvl := int(dbl.level)
	var o := beam_origin()
	var d := aim()
	dbl.phase = "strike"
	dbl.fire_at = now
	dbl.origin = o
	dbl.dir = d
	dbl.ticks_done = 0
	dbl.mult = float(DOUBLE.mult[lvl - 1])
	dbl.damage = _pow(now) * float(DOUBLE.damage) * float(dbl.mult)
	_emit(ID_DOUBLE, &"strike", {"level": lvl, "mult": dbl.mult})
	_trace("double power = %.2f;" % float(dbl.mult))

func _tick_double(now: float) -> void:
	if dbl.is_empty(): return
	if dbl.phase == "init":
		if now - float(dbl.start) >= float(DOUBLE.init_s):
			if int(dbl.level) >= 1: _double_prep(now)
			else: _end_double(now) # too little MP for level 1: the full cooldown
		return
	if dbl.phase == "prep":
		if now + 1e-6 >= float(dbl.prep_until):
			dbl.phase = "ready"
			_emit(ID_DOUBLE, &"phase", {"phase": "ready"})
		return
	if dbl.phase == "ready": return # LMB fires it
	var t := now - float(dbl.fire_at)
	var w := float(DOUBLE.windup)
	var s := float(DOUBLE.sustain)
	var n := int(DOUBLE.ticks)
	while int(dbl.ticks_done) < n and t >= w + s * float(int(dbl.ticks_done) + 1) / float(n) - 1e-6:
		var b := {"origin": dbl.origin, "dir": dbl.dir, "length": float(DOUBLE.length), "hit": {}, "damage": 0.0, "packet": 0}
		_sweep(b, float(DOUBLE.width) * 0.5, now, float(dbl.damage) / float(n))
		dbl.ticks_done = int(dbl.ticks_done) + 1
	if t >= w + s + float(DOUBLE.fade): _end_double(now)

func _end_double(now: float) -> void:
	var slot: String = dbl.slot
	var pg: Resource = dbl.page
	dbl = {}
	_cooldown(slot, pg, now)
	_emit(ID_DOUBLE, &"phase", {"phase": ""})

## The camera's aim while the Strike runs (main points the camera along it).
func strike_dir() -> Vector3:
	return dbl.dir if move_locked() else Vector3.ZERO

# ---- BOOL: Barrier ----------------------------------------------------------------------------
## The Barrier's radius while it is up (0 when down): enemies strike and shoot at its surface.
func barrier_radius() -> float:
	return float(BOOL.radius) if barrier_on else 0.0

var barrier_hits := 0          # tests and presentation: hits the Barrier took
var _barrier_flash := -INF

func barrier_max(now: float) -> float:
	return float(stats().value("max_hp", now)) * float(BOOL.hp)

func _bool_input(inp: Dictionary, now: float) -> String:
	if not inp.lmb_edge: return ""
	if barrier_on:
		barrier_on = false
		_emit(ID_BOOL, &"barrier_off")
		_trace("barrierOn = !barrierOn; // false")
		return ""
	if barrier_hp < 0.0: barrier_hp = barrier_max(now)
	if barrier_hp <= 0.0: return _refuse(ID_BOOL, "broken")
	if mp_total() < float(BOOL.mp_s) and not pc().free_casting(): return _refuse(ID_BOOL, "mp")
	barrier_on = true
	on_cast(ID_BOOL, now)
	pc()._pose(now)
	_emit(ID_BOOL, &"barrier_on", {"hp": barrier_hp})
	_trace("barrierOn = !barrierOn; // true")
	return ""

func _tick_bool(delta: float, now: float) -> void:
	var mx := barrier_max(now)
	if barrier_hp < 0.0: return
	if barrier_on:
		if mp_total() < float(BOOL.mp_s) and not pc().free_casting():
			barrier_on = false
			_emit(ID_BOOL, &"barrier_off", {"why": "mp"})
			return
		spend(float(BOOL.mp_s) * delta)
		_push_out()
	else:
		barrier_hp = minf(mx, barrier_hp + mx * float(BOOL.regen) * delta)

## Enemy bodies stay outside the 3 m bubble.
func _push_out() -> void:
	var c: Vector3 = world.player.global_position
	for id in world.enemies:
		var e: Node3D = world.enemies[id]
		if e.get("reserve") or e.health.dead: continue
		var off := Vector3(e.global_position.x - c.x, 0, e.global_position.z - c.z)
		var r := float(BOOL.radius) + float(e.get("radius") if e.get("radius") != null else 0.4)
		if off.length() < r:
			var dir := off.normalized() if off.length() > 0.01 else Vector3.FORWARD
			e.global_position = Vector3(c.x, e.global_position.y, c.z) + dir * r

## The Barrier soaks a hit; returns what gets through (after it breaks).
func barrier_absorb(amount: float) -> float:
	if not barrier_on: return amount
	var took := minf(barrier_hp, amount)
	barrier_hp -= took
	barrier_hits += 1
	_barrier_flash = world.session.run.time
	_emit(ID_BOOL, &"barrier_hit", {"amount": took, "hp": barrier_hp})
	if barrier_hp <= 0.001:
		barrier_hp = 0.0
		barrier_on = false
		_emit(ID_BOOL, &"barrier_broken")
	return amount - took

# ---- CHAR: Rune Amplification -----------------------------------------------------------------
func _char(pg: Resource, slot: String, inp: Dictionary, now: float) -> String:
	if not inp.lmb_edge: return ""
	if not _ready(slot, now): return _refuse(ID_CHAR, "cooldown")
	var tg := lock_target(float(CHAR.range), 0.95)
	if tg.is_empty(): return _refuse(ID_CHAR, "no_target")
	if not spend(CHAR.mp): return _refuse(ID_CHAR, "mp")
	on_cast(ID_CHAR, now)
	var letter := enemy_name(String(tg.id)).substr(0, 1).to_upper()
	var dist: float = eye().distance_to(tg.pos)
	amp_pending.append({"at": now + float(CHAR.delay) + dist / float(CHAR.beam_speed), "target": String(tg.id), "letter": letter})
	_cooldown(slot, pg, now)
	pc()._pose(now)
	_emit(ID_CHAR, &"cast", {"target": String(tg.id), "letter": letter})
	_trace("char rune = '%s';" % letter)
	return ""

## The nearest-to-crosshair enemy in sight within range (cos of the cone).
func lock_target(range_m: float, min_dot: float) -> Dictionary:
	var best := {}
	var best_dot := min_dot
	var o := eye()
	var d := aim()
	for tg in targets():
		if tg.health.dead: continue
		var to: Vector3 = tg.pos - o
		if to.length() > range_m + float(tg.radius): continue
		var dot := to.normalized().dot(d)
		if dot < best_dot: continue
		if not world.clear_line(o, tg.pos): continue
		best_dot = dot
		best = tg
	return best

## Amplify by letter, rising evenly from A (+30/20/15/15%) to Z (+150/80/60/50%).
static func amplify_for(letter: String) -> Array:
	var i := clampi(letter.unicode_at(0) - 65, 0, 25) if letter != "" else 0
	var f := float(i) / 25.0
	var out := []
	for k in 4: out.append(lerpf(float(CHAR.a[k]), float(CHAR.z[k]), f))
	return out

func _tick_char(now: float) -> void:
	for p in amp_pending.duplicate():
		if now + 1e-6 < float(p.at): continue
		amp_pending.erase(p)
		var v := amplify_for(String(p.letter))
		var until := now + float(CHAR.s)
		stats().add_modifier("amplify", "magic_pow", 1.0 + v[0], 0.0, until)
		stats().add_modifier("amplify", "max_mp", 1.0 + v[1], 0.0, until)
		stats().add_modifier("amplify", "mov_spd", 1.0 + v[2], 0.0, until)
		stats().add_modifier("amplify", "spell_mastery", 1.0, v[3], until)
		amp_letter = String(p.letter)
		amp_until = until
		if world.effects != null: world.effects.apply("player", "Amplify", float(CHAR.s), now, "player")
		_emit(ID_CHAR, &"amplify", {"letter": amp_letter})

# ---- STRING: Curse of Ra ----------------------------------------------------------------------
static func curse_for(name: String) -> float:
	return minf(float(STRING.cap), float(STRING.per_char) * float(name.length()))

func _string(pg: Resource, slot: String, inp: Dictionary, now: float) -> String:
	if not inp.lmb_edge: return ""
	if not _ready(slot, now): return _refuse(ID_STRING, "cooldown")
	if not spend(STRING.mp): return _refuse(ID_STRING, "mp")
	on_cast(ID_STRING, now)
	fields.append({"pos": world.player.global_position, "until": now + float(STRING.field_s), "cursed": {}})
	_cooldown(slot, pg, now)
	pc()._pose(now)
	_emit(ID_STRING, &"cast")
	_trace("string name = \"...\"; // name.length()")
	return ""

func _tick_string(now: float) -> void:
	for f in fields.duplicate():
		if now >= float(f.until):
			fields.erase(f)
			continue
		for tg in targets():
			if tg.health.dead or (f.cursed as Dictionary).has(tg.id): continue
			if (tg.pos as Vector3).distance_to(f.pos) > float(STRING.radius) + float(tg.radius): continue
			f.cursed[tg.id] = true
			var a := curse_for(enemy_name(String(tg.id)))
			curse_amt[String(tg.id)] = a
			world.effects.apply(String(tg.id), "Curse of Ra", float(STRING.curse_s), now, "player")
			_emit(ID_STRING, &"cursed", {"target": String(tg.id), "amount": a})

func curse(id: String, now: float) -> float:
	return float(curse_amt.get(id, 0.0)) if world.effects.has(id, "Curse of Ra", now) else 0.0

# ---- CONST: Life Drain ------------------------------------------------------------------------
func _const_input(inp: Dictionary, now: float, delta: float) -> String:
	if inp.rmb:
		drain_target = ""
		if drain_mode != "consume": _emit(ID_CONST, &"phase", {"phase": "consume"})
		drain_mode = "consume"
		stats().add_modifier("consume", "mov_spd", float(CONST.slow), 0.0, now + 0.1)
		var h: Node = world.player.health
		h.hp = minf(h.max_hp, h.hp + float(stats().base_value("max_hp")) * float(CONST.consume) * delta)
		pc().mp = minf(pc().max_mp(now), pc().mp + float(stats().base_value("max_mp")) * float(CONST.consume) * delta)
		return ""
	if not inp.lmb:
		if drain_mode != "": _emit(ID_CONST, &"phase", {"phase": ""})
		drain_mode = ""
		drain_target = ""
		return ""
	var tg: Dictionary = {}
	if drain_target != "":
		for t in targets():
			if String(t.id) == drain_target: tg = t
		if tg.is_empty() or tg.health.dead or eye().distance_to(tg.pos) > float(CONST.range) + float(tg.radius) or not world.clear_line(eye(), tg.pos):
			drain_target = "" # the latch breaks
			tg = {}
	if drain_target == "":
		if drain_mode == "drain_lost": return ""
		tg = lock_target(float(CONST.range), 0.9)
		if tg.is_empty(): return _refuse(ID_CONST, "no_target") if inp.lmb_edge else ""
		drain_target = String(tg.id)
		_drain_acc = 0.0
		on_cast(ID_CONST, now)
		_trace("const double DRAIN = 0.04;")
	drain_mode = "drain"
	_drain_acc += delta
	var e: Node = _enemy(drain_target)
	var mx: float = float(e.health.max_hp) if e != null else 0.0
	while _drain_acc >= float(CONST.tick_s) - 1e-6:
		_drain_acc -= float(CONST.tick_s)
		var dmg := mx * float(CONST.drain) * float(CONST.tick_s)
		var before: float = tg.health.hp
		tg.health.apply(DamagePacket.new(CombatController.next_id(), "player", "player", dmg, "drain"), now)
		var dealt: float = before - float(tg.health.hp)
		drained += dealt
		var h: Node = world.player.health
		h.hp = minf(h.max_hp, h.hp + dealt * float(CONST.heal))
		if tg.health.dead:
			drain_target = ""
			break
	return ""

# ---- passives and the frame ------------------------------------------------------------------
func passive_id() -> StringName:
	var pg: Resource = pc().loadout.get("passive")
	return pg.id if pg != null else &""

func tick(delta: float, now: float) -> void:
	_tick_main(now)
	if beam_active(): stats().add_modifier("beam_slow", "mov_spd", BEAM_SLOW, 0.0, now + 0.1) # 70% slower while it fires
	_tick_reserve(now)
	_tick_int(now)
	_tick_double(now)
	_tick_bool(delta, now)
	_tick_char(now)
	_tick_string(now)
	var open: Resource = pc().loadout.get(pc().open_slot()) if pc().open_slot() != "" else null
	if cin_charge_start > -INF and (open == null or open.id != ID_CIN): cin_charge_start = -INF # turned away: the charge drops
	if open == null or open.id != ID_CONST:
		drain_mode = ""
		drain_target = ""

## MAIN FUNCTION: entering combat grants +20% Pow, extra HP (30% max HP) and extra MP
## (50% max MP); leaving combat takes all three away.
func _tick_main(now: float) -> void:
	var on: bool = in_combat(now) and passive_id() == ID_MAIN and not world.player.health.dead
	if on and not was_in_combat:
		stats().add_modifier("entry_point", "magic_pow", float(MAIN.pow), 0.0, INF)
		extra_hp_max = float(stats().value("max_hp", now)) * float(MAIN.hp)
		extra_mp_max = float(stats().value("max_mp", now)) * float(MAIN.mp)
		extra_hp = extra_hp_max
		extra_mp = extra_mp_max
		_emit(ID_MAIN, &"enter")
		_trace("int main() {")
	elif not on and was_in_combat:
		stats().remove_sources(["entry_point"])
		extra_hp = 0.0; extra_hp_max = 0.0; extra_mp = 0.0; extra_mp_max = 0.0
		_emit(ID_MAIN, &"exit")
		_trace("return 0; }")
	was_in_combat = on

## VARIABLE: a kill stores 5% of max HP and MP (up to 50%); 5 s after the last kill it fills in.
func on_kill(now: float) -> void:
	if passive_id() != ID_VAR: return
	reserve_pct = minf(float(VARIABLE.cap), reserve_pct + float(VARIABLE.step))
	reserve_at = now + float(VARIABLE.fill_s)
	_emit(ID_VAR, &"reserve_stored", {"pct": reserve_pct})

func _tick_reserve(now: float) -> void:
	if reserve_pct <= 0.0 or now + 1e-6 < reserve_at: return
	var h: Node = world.player.health
	if not h.dead: h.hp = minf(h.max_hp, h.hp + h.max_hp * reserve_pct)
	pc().mp = minf(pc().max_mp(now), pc().mp + pc().max_mp(now) * reserve_pct)
	_emit(ID_VAR, &"reserve_filled", {"pct": reserve_pct})
	reserve_pct = 0.0
	reserve_at = -INF

# ---- damage hooks (main wires them) ----------------------------------------------------------
## The player's incoming hit: the enemy's Reveal / Curse cut, then the Barrier, then the
## extra HP; returns the multiplier on what reaches the real HP.
func player_incoming(pk: RefCounted) -> float:
	var now: float = world.session.run.time
	mark_combat(now)
	if pk.amount <= 0.0: return 1.0
	var src: String = String(pk.source_id)
	var amount: float = pk.amount * enemy_dealt_mult(src, now)
	amount = barrier_absorb(amount)
	var soak := minf(extra_hp, amount)
	extra_hp -= soak
	amount -= soak
	return amount / pk.amount

## An enemy's outgoing damage: Reveal -30%, Curse of Ra -amount.
func enemy_dealt_mult(id: String, now: float) -> float:
	var m := 1.0
	if world.effects.has(id, "Reveal", now): m *= 1.0 - float(COUT.mult)
	m *= 1.0 - curse(id, now)
	return m

## An enemy's incoming damage: Reveal +30%. Life Drain ignores it.
func enemy_taken_mult(id: String, pk: RefCounted, now: float) -> float:
	if String(pk.kind) == "drain": return 1.0
	return 1.0 + float(COUT.mult) if world.effects.has(id, "Reveal", now) else 1.0

func enemy_speed_mult(id: String, now: float) -> float:
	var m := 1.0
	if world.effects.has(id, "Reveal", now): m *= 1.0 - float(COUT.mult)
	return m * (1.0 - curse(id, now))

func enemy_cd_mult(id: String, now: float) -> float:
	return 1.0 + curse(id, now)

# ---- the UI's view [S-06] ---------------------------------------------------------------------
func ui_state(now: float) -> Dictionary:
	var it := {"phase": "", "t_left": 0.0, "beams": 0, "beams_left": 0, "beam_ready_in": 0.0, "prep_left": 0.0}
	if not int_state.is_empty():
		it.phase = int_state.phase
		it.beams = int_state.beams
		it.beams_left = int_state.left
		it.t_left = maxf(0.0, float(INT.init_s) - (now - float(int_state.start))) if int_state.phase == "init" else maxf(0.0, float(INT.timeout) - (now - float(int_state.blast_start)))
		it.beam_ready_in = maxf(0.0, float(int_state.ready_at) - now) if int_state.beam.is_empty() else -1.0
		if int_state.phase == "prep": it.prep_left = maxf(0.0, float(int_state.prep_until) - now)
	var db := {"phase": "", "t_left": 0.0, "level": 0, "mult": 0.0, "mp_next": float(DOUBLE.base_mp), "prep_left": 0.0}
	if not dbl.is_empty():
		db.phase = dbl.phase
		db.level = dbl.level
		db.mult = float(DOUBLE.mult[int(dbl.level) - 1]) if int(dbl.level) >= 1 else 0.0
		db.mp_next = 0.0 if int(dbl.level) >= 5 else (float(DOUBLE.base_mp) if int(dbl.level) == 0 else float(DOUBLE.step_mp))
		match String(dbl.phase):
			"init": db.t_left = maxf(0.0, float(DOUBLE.init_s) - (now - float(dbl.start)))
			"prep": db.prep_left = maxf(0.0, float(dbl.prep_until) - now)
			"strike": db.t_left = maxf(0.0, float(DOUBLE.windup) + float(DOUBLE.sustain) + float(DOUBLE.fade) - (now - float(dbl.fire_at)))
	return {"in_combat": in_combat(now),
		"extra_hp": extra_hp, "extra_hp_max": extra_hp_max, "extra_mp": extra_mp, "extra_mp_max": extra_mp_max,
		"reserve": {"hp": reserve_pct * float(world.player.health.max_hp), "mp": reserve_pct * pc().max_mp(now), "pct": reserve_pct, "fills_in": maxf(0.0, reserve_at - now) if reserve_pct > 0.0 else 0.0},
		"cin_charge": charge_frac(now), "int": it, "double": db,
		"barrier": {"on": barrier_on, "hp": barrier_max(now) if barrier_hp < 0.0 else barrier_hp, "max": barrier_max(now)},
		"amplify": {"letter": amp_letter if now < amp_until else "", "left": maxf(0.0, amp_until - now)},
		"drain": {"mode": drain_mode, "target_id": drain_target},
		"locked_pages": pages_locked(), "beam_active": beam_active()}

# ---- presentation: the beams, the Barrier, the Curse field, CHAR's rune beam ------------------
# Plain unshaded meshes, nearest-lit, in the retro look; one node per kind, made on first need.
const BEAM_COLOR := Color(1.0, 0.75, 0.25)
const STRIKE_COLOR := Color(0.55, 0.85, 1.0)
const BARRIER_COLOR := Color(0.45, 0.8, 1.0)
const FIELD_COLOR := Color(0.95, 0.8, 0.2)
const RUNE_COLOR := Color(0.85, 0.5, 1.0)

func _node(kind: String, mesh: Mesh, color: Color) -> MeshInstance3D:
	var n: MeshInstance3D = _gfx.get(kind)
	if n != null and is_instance_valid(n): return n
	n = MeshInstance3D.new()
	n.name = "ESpell_" + kind
	n.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	root.add_child(n)
	_gfx[kind] = n
	return n

## A box from `o` along `d` for `length`, `width` wide; alpha by phase (wind-up dim, sustain full, fade out).
func _beam(kind: String, o: Vector3, d: Vector3, length: float, width: float, alpha: float, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(width, width * 0.6, 1.0)
	var n := _node(kind, box, color)
	n.visible = alpha > 0.0
	if not n.visible: return
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	n.global_transform = Transform3D(Basis.looking_at(d, up).scaled(Vector3(1, 1, length)), o + d * length * 0.5)
	(n.material_override as StandardMaterial3D).albedo_color = Color(color, alpha)

static func _phase_alpha(t: float, windup: float, sustain: float, fade: float) -> float:
	if t < 0.0: return 0.0
	if t < windup: return 0.25 * t / maxf(windup, 0.01)
	if t < windup + sustain: return 0.85
	if t < windup + sustain + fade: return 0.85 * (1.0 - (t - windup - sustain) / maxf(fade, 0.01))
	return 0.0

## Draws the spells' shapes for this frame (main.publish calls it).
func present(now: float) -> void:
	if root == null or not root.is_inside_tree(): return
	var b: Dictionary = int_state.get("beam", {}) if not int_state.is_empty() else {}
	# The visible core leaves the wand 1.5 m out and is narrower than the hit box (1 m / 2.5 m),
	# so the camera is never inside it: the view stays readable while it fires.
	# Drawn from the beam's own origin (the player, under the eye) along its own aim line, so it
	# always leaves the player where the hit box is [playtest, 2026-11-28: no longer the swaying wand].
	if b.is_empty(): _hide("beam")
	else: _beam("beam", (b.origin as Vector3) + (b.dir as Vector3) * 1.2, b.dir, maxf(0.1, float(b.length) - 1.2), 0.3, _phase_alpha(now - float(b.start), INT.windup, INT.sustain, INT.fade), BEAM_COLOR)
	if dbl.is_empty() or dbl.phase != "strike": _hide("strike")
	else: _beam("strike", (dbl.origin as Vector3) + (dbl.dir as Vector3) * 1.2, dbl.dir, float(DOUBLE.length) - 1.2, 0.7, _phase_alpha(now - float(dbl.fire_at), DOUBLE.windup, DOUBLE.sustain, DOUBLE.fade), STRIKE_COLOR)
	# The Barrier: a see-through bubble round the player, dimmer as it wears down.
	if not barrier_on: _hide("barrier")
	else:
		var sph := SphereMesh.new()
		sph.radius = float(BOOL.radius); sph.height = float(BOOL.radius) * 2.0
		var n := _node("barrier", sph, BARRIER_COLOR)
		n.visible = true
		n.global_position = world.player.global_position + Vector3(0, 1.0, 0)
		var flash: float = 0.08 * clampf(1.0 - (now - _barrier_flash) / 0.2, 0.0, 1.0) # a hit pulses it (light: it surrounds the camera)
		(n.material_override as StandardMaterial3D).albedo_color = Color(BARRIER_COLOR, 0.10 + 0.10 * clampf(barrier_hp / maxf(1.0, barrier_max(now)), 0.0, 1.0) + flash)
	# STRING's fields: a flat gold disc where each was cast.
	for i in 3:
		var key := "field_%d" % i
		if i >= fields.size():
			_hide(key)
			continue
		var disc := CylinderMesh.new()
		disc.top_radius = float(STRING.radius); disc.bottom_radius = float(STRING.radius); disc.height = 0.05
		var fnode := _node(key, disc, FIELD_COLOR)
		fnode.visible = true
		fnode.global_position = (fields[i].pos as Vector3) + Vector3(0, 0.05, 0)
		(fnode.material_override as StandardMaterial3D).albedo_color = Color(FIELD_COLOR, 0.15 * clampf((float(fields[i].until) - now) / float(STRING.field_s), 0.0, 1.0) + 0.08)
	# CHAR's rune beam: from the wand to the target while it flies.
	var flying: Dictionary = amp_pending[0] if not amp_pending.is_empty() else {}
	var tg: Node3D = _enemy(String(flying.get("target", ""))) as Node3D if not flying.is_empty() else null
	if tg == null: _hide("rune")
	else:
		var o: Vector3 = pc().hand_origin()
		var to: Vector3 = tg.global_position + Vector3(0, 1.0, 0)
		var left: float = float(flying.at) - now
		var travel: float = maxf(0.01, (to - o).length() / float(CHAR.beam_speed))
		var f: float = clampf(1.0 - left / travel, 0.0, 1.0) if left < travel else 0.0
		if f <= 0.0: _hide("rune")
		else: _beam("rune", o, (to - o).normalized(), (to - o).length() * f, 0.12, 0.8, RUNE_COLOR)

func _hide(kind: String) -> void:
	var n: Node3D = _gfx.get(kind)
	if n != null and is_instance_valid(n): n.visible = false
