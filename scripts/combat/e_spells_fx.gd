extends RefCounted
## The ten E-rank spells' looks: Sir's finalized Rank E effects [S-09, 2026-11-28;
## "RECompile - Finalized Rank E Skill Effects.md"]. Presentation only: ESpells owns
## damage, timing and targeting, and calls these hooks on its gameplay events; present()
## keeps every live effect's anchors on the player, the wand, the target or the projectile.
##   base/        field_effect.gd scenes (MAIN, COUT, CIN, VARIABLE, BOOL, CHAR, STRING, CONST)
##   beam_circles/ beam_circle.gd scenes (INT, DOUBLE): seals by the right shoulder, the same
##                ray as the damage query (ESpells.BEAM_SHOULDER, the aim), clipped where it is.
## CIN's and COUT's assets fly on their own clock; here they ride the real projectile instead
## (held at their in-flight frame on the shot), and play their burst / eye from the contact.

const BASE := "res://assets/vfx_rank_e/base/"
const SEALS := "res://assets/vfx_rank_e/beam_circles/"
const POOL_MAX := 8          # reusable instances per pooled effect (Scorch fires every 0.5 s)
const FLIGHT_T := {"scorch_and_burn": 0.55, "cout_revelation": 0.38} # the asset's own arrival time

var _es: WeakRef             # ESpells (weak: it owns this presenter, so no reference cycle)
var root: Node3D             # main's Spells node; null or out of the tree = headless, nothing drawn
var _one := {}               # page -> the single live instance (MAIN, INT, DOUBLE, BOOL, CHAR, CONST)
var _pool := {}              # page -> [instances] (CIN, COUT, VARIABLE, STRING)
var _flights: Array = []     # {shot, node, page, from}
var _one_shown := {}         # CONST's retro tether: counted once per latch (tests)
var _retro: Array = []       # CIN shots drawn by RetroFx, until they burst or fizzle
var _fields := {}            # STRING field id -> instance
var _char_target := ""
var shown := {}              # tests: page -> times shown

func setup(e: RefCounted, r: Node3D) -> void:
	_es = weakref(e)
	root = r

func es() -> RefCounted: return _es.get_ref() if _es != null else null

func reset() -> void:
	for n in _one.values(): _stop(n)
	for list in _pool.values():
		for n in list: _stop(n)
	_flights.clear()
	_retro.clear()
	_fields.clear()
	_char_target = ""

func live() -> bool: # RC_NO_RANKE_FX: off (the performance runner's "before" measurement)
	return root != null and is_instance_valid(root) and root.is_inside_tree() and not OS.has_environment("RC_NO_RANKE_FX")

func _make(page: String, seal: bool) -> Node3D:
	var path := (SEALS if seal else BASE) + page + ".tscn"
	if not live() or not ResourceLoader.exists(path): return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(n)
	return n

func one(page: String, seal := false) -> Node3D:
	var n: Node3D = _one.get(page)
	if n == null or not is_instance_valid(n):
		n = _make(page, seal)
		if n == null: return null
		_one[page] = n
	return n

func pooled(page: String) -> Node3D:
	var list: Array = _pool.get(page, [])
	_pool[page] = list
	for n in list:
		if is_instance_valid(n) and not bool(n.playing) and not _flying(n): return n
	if list.size() < POOL_MAX:
		var made := _make(page, false)
		if made != null: list.append(made)
		return made
	var oldest: Node3D = list.pop_front() # all busy: the oldest one is reused
	list.append(oldest)
	_flights = _flights.filter(func(f): return f.node != oldest)
	return oldest

func _flying(n: Node3D) -> bool:
	return _flights.any(func(f): return f.node == n)

func _show(n: Node3D, page: String, phase := "") -> void:
	shown[page] = int(shown.get(page, 0)) + 1
	if n == null: return
	n.auto_tick = true
	n.show_phase(phase)

func _stop(n: Node3D) -> void:
	if n != null and is_instance_valid(n) and bool(n.playing): n.stop()

func wand() -> Vector3: return es().pc().hand_origin()
func feet() -> Vector3: return es().world.player.global_position
func chest_of(id: String) -> Vector3:
	var e: Node3D = es().world.enemies.get(id)
	return e.global_position + Vector3(0, 1.0, 0) if e != null else Vector3.INF

# ---- hooks (ESpells calls these) ----------------------------------------------------------------
func main_enter() -> void:
	var n := one("main_function")
	if n: n.caster = feet()
	_show(n, "main_function")

## A shot that carries the asset: CIN's Scorch (charged=false) and Burn, COUT's pulse.
func ride(page: String, shot: Dictionary, phase := "") -> void:
	shown[page] = int(shown.get(page, 0)) + 1
	var rfx: Node3D = es().world.get("retro")
	if page in ["scorch_and_burn", "cout_revelation"] and rfx != null and live() and not OS.has_environment("RC_NO_RETRO_FX"): # retro VFX: the five-layer Scorch and Burn (Phase 1) and COUT (Phase 2) (RC_NO_RETRO_FX: the perf runner's "before")
		var kind := "cout" if page == "cout_revelation" else ("special" if String(shot.kind) == "special" else "basic")
		var size: float = shot.node.scale.x if shot.get("node") != null and is_instance_valid(shot.node) else 1.0
		shot.retro = kind # projectile_service leaves the old burst to it (the decal stays)
		if kind == "cout": rfx.code.cout_launch()
		else: rfx.muzzle(kind)
		rfx.travel(shot, kind, size)
		_retro.append(shot)
		return
	var n := pooled(page)
	if shot.get("node") != null and is_instance_valid(shot.node): shot.node.visible = false # the asset is the projectile's look
	if n == null: return
	n.show_phase(phase)
	n.auto_tick = false # held on the shot until contact
	n.source = shot.pos
	n.target = shot.pos
	_flights.append({"shot": shot, "node": n, "page": page, "from": shot.pos})

func variable_bank(at: Vector3) -> void:
	var n := pooled("variable_medical_reserve")
	if n:
		n.target = at + Vector3(0, 1.0, 0) # the fallen hostile
		n.source = feet() + Vector3(0, 1.0, 0) # the player-side return point
	_show(n, "variable_medical_reserve")

## The seal forms by the right shoulder: on the first INT / DOUBLE click (RetroCodeFx, so its
## segments light per click) or at the preparation; a seal already up and not closing stays.
func seal_form(page: String) -> void:
	var n := one(page, true)
	if n:
		n.aim_camera = es().world.player.camera
		n.source = wand()
		n.world_stop_distance = -1.0
		if bool(n.playing) and float(n.closing_at) < 0.0:
			return
	_show(n, page)

func seal_release(page: String) -> void:
	var n: Node3D = _one.get(page)
	if n != null and is_instance_valid(n): n.release_beam()

## The beam's own fade-out (INT at each beam's sustain end, DOUBLE at the Strike's).
func seal_end_beam(page: String) -> void:
	var n: Node3D = _one.get(page)
	if n != null and is_instance_valid(n): n.end_beam()

func seal_close(page: String) -> void:
	var n: Node3D = _one.get(page)
	if n != null and is_instance_valid(n) and bool(n.playing): n.close_circle()

func barrier(on: bool) -> void:
	if on:
		var n := one("bool_barrier")
		if n: n.caster = feet()
		_show(n, "bool_barrier")
	else: _stop(_one.get("bool_barrier"))

func rune(target_id: String, letter: String) -> void:
	var n := one("char_rune_amplification")
	_char_target = target_id
	if n:
		n.rune_letter = letter # before the trigger [handoff]
		n.source = wand()
		n.target = chest_of(target_id)
	_show(n, "char_rune_amplification")

func field_start(f: Dictionary) -> void:
	var n := pooled("string_curse_of_ra")
	if n: n.caster = f.pos
	_fields[int(f.id)] = n
	_show(n, "string_curse_of_ra")

func drain(mode: String, target_id: String) -> void:
	var rfx: Node3D = es().world.get("retro") if live() else null
	if rfx != null and not OS.has_environment("RC_NO_RETRO_FX"): # Phase 2: the retro tether (RetroCodeFx reads ESpells itself)
		_stop(_one.get("const_life_drain"))
		if mode != "" and not bool(_one_shown.get("const", false)):
			shown["const_life_drain"] = int(shown.get("const_life_drain", 0)) + 1
		_one_shown["const"] = mode != ""
		return
	if mode == "":
		_stop(_one.get("const_life_drain"))
		return
	var n := one("const_life_drain")
	if n == null:
		shown["const_life_drain"] = int(shown.get("const_life_drain", 0)) + 1
		return
	n.source = wand()
	n.target = chest_of(target_id) if mode == "drain" else wand()
	if not bool(n.playing) or String(n.phase) != ("consume" if mode == "consume" else ""): _show(n, "const_life_drain", "consume" if mode == "consume" else "")

# ---- every frame: anchors ------------------------------------------------------------------------
func present(now: float) -> void:
	if not live(): return
	var ps: RefCounted = es().world.projectiles
	var rfx: Node3D = es().world.get("retro")
	if rfx != null:
		rfx.charge(es().charge_frac(now)) # Burn's charge at the wand tip (-1: none)
		for shot in _retro.duplicate():
			if ps.shots.has(shot): continue
			_retro.erase(shot)
			var rec: Dictionary = {}
			for d in ps.detonations.slice(-12):
				if int(d.shot) == int(shot.id): rec = d
			if rec.is_empty(): rfx.fizzle(shot)
			else: rfx.impact(shot, rec.at, rec.hits.map(func(h): return h.id))
	for f in _flights.duplicate():
		var n: Node3D = f.node
		if not is_instance_valid(n):
			_flights.erase(f)
			continue
		var arrive: float = float(FLIGHT_T[f.page])
		if ps.shots.has(f.shot): # in flight: the asset's in-flight frame, on the shot
			n.source = f.from
			n.target = f.shot.pos
			n.age = arrive - 0.001
			n.render_at(n.age)
			continue
		_flights.erase(f)
		var rec: Dictionary = {}
		for d in ps.detonations.slice(-12):
			if int(d.shot) == int(f.shot.id): rec = d
		if rec.is_empty(): # it fizzled: nothing to burst
			n.stop()
			continue
		n.target = rec.at # the burst (CIN) or the eye (COUT) plays from the contact
		n.age = arrive
		n.auto_tick = true
		n.render_at(n.age)
	var mn: Node3D = _one.get("main_function")
	if mn != null and is_instance_valid(mn) and bool(mn.playing): mn.caster = feet()
	var b: Node3D = _one.get("bool_barrier")
	if b != null and is_instance_valid(b) and bool(b.playing): b.caster = feet()
	for page in ["int_initialized_blast", "double_initialized_strike"]:
		var sn: Node3D = _one.get(page)
		if sn == null or not is_instance_valid(sn) or not bool(sn.playing): continue
		sn.source = wand()
		var is_int: bool = page == "int_initialized_blast"
		sn.hit_half_width = float(es().INT.width if is_int else es().DOUBLE.width) * 0.5 # the visual matches the damage width downrange
		sn.fade_in = float(es().INT.windup if is_int else es().DOUBLE.windup)
		sn.fade_out = float(es().INT.fade if is_int else es().DOUBLE.fade)
		var pl: CharacterBody3D = es().world.player
		sn.sway_speed = clampf(pl.horizontal_speed() / maxf(pl.run_top(), 0.001), 0.0, 1.0) if es().beam_active() else 0.0
		sn.move_velocity = Vector3(pl.velocity.x, 0.0, pl.velocity.z) if es().beam_active() else Vector3.ZERO
		var beam: Dictionary = es().int_state.get("beam", {}) if page == "int_initialized_blast" and not es().int_state.is_empty() else (es().dbl if page == "double_initialized_strike" and not es().dbl.is_empty() and es().dbl.phase == "strike" else {})
		var full: float = float(es().INT.length) if page == "int_initialized_blast" else float(es().DOUBLE.length)
		sn.aim_point = (beam.origin as Vector3) + (beam.dir as Vector3) * 10.0 if not beam.is_empty() else Vector3.INF # the seal aims where the damage goes: the crosshair point
		sn.world_stop_distance = float(beam.length) if not beam.is_empty() and float(beam.get("length", full)) < full - 0.01 else -1.0 # the same clip as the damage query
	var r: Node3D = _one.get("char_rune_amplification")
	if r != null and is_instance_valid(r) and bool(r.playing):
		r.source = wand()
		var t := chest_of(_char_target)
		if t != Vector3.INF: r.target = t # if it died the rune stays where it last was
	for f2 in es().fields: # the chain follows its field (centred on the player)
		var fnode: Node3D = _fields.get(int(f2.id))
		if fnode != null and is_instance_valid(fnode): fnode.caster = f2.pos
	for fid in _fields.keys():
		if not es().fields.any(func(x): return int(x.id) == int(fid)):
			_stop(_fields[fid])
			_fields.erase(fid)
	var cn: Node3D = _one.get("const_life_drain")
	if cn != null and is_instance_valid(cn) and bool(cn.playing):
		cn.source = wand()
		if es().drain_mode == "drain" and es().drain_target != "": cn.target = chest_of(es().drain_target)
		elif es().drain_mode == "consume": cn.target = wand()
		else: cn.stop()

## The beam seal's stop distance as drawn (tests: it agrees with the damage query's clip).
func seal_stop(page: String) -> float:
	var n: Node3D = _one.get(page)
	return float(n.world_stop_distance) if n != null and is_instance_valid(n) else -2.0
