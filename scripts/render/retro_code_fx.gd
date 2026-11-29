extends Node
## Retro VFX, Phase 2 [Sir approved the Scorch and Burn style frame, 2026-11-29; plan:
## Documents/Codex/RECompile-VFX-Retro-Plan.md]. Every skill is UNIQUE [Sir]: its own pixelfx sheets
## (assets/vfx_retro/<skill>/), palette, silhouette, motion and click feel, on RetroFx's pools.
##   COUT    teal-white SONAR: a ping at the tip, concentric rings pinging off the pulse in flight,
##           a scan dome + printed glyph sigil + three expanding ping rings at the 4 m reveal, and a
##           scan line sweeping each Revealed enemy head to foot
##   INT     cyan, THIN, PRECISE, FAST: a segmented bolt beam (dashes racing down a hair-thin core,
##           two tight lightning strands), square "integer" bracket rings snapping along it,
##           staccato zap sparks and square chips on every pierce, a crisp end cap
##   DOUBLE  blue-violet, HEAVY, WIDE: a thick twin-layer beam (two cores twisting round each other:
##           the "double"), slow rolling heavy rings, a scorch line burnt along the ground under it,
##           big chunky debris and a pulse on each of its 6 ticks, a large end-cap blast and slam
##   CONST   crimson-violet, ORGANIC: a wavering tether, droplets flowing back along it, a lub-dub
##           heartbeat ring at the player on each drain tick, a vine-snap when the latch breaks
##   Clicks  INT: crisp ticks, a short sharp shake, rising pitch steps, square chips, one more seal
##           segment lit per click. DOUBLE: heavy thuds, a longer shake, DEEPER pitch steps, the
##           seal's inner ring growing by level (1.0 -> 1.35). Both: the -0.5 deg FOV squeeze per
##           click (released on fire), the wand's recoil and glow, a lock-in at 5 (the seal flashes
##           white for 60 ms, 60 ms hitstop, a heavy shake, a low thump), then a rising rumble.
## Every shake is the render camera's (LoFiView), after the aim, scaled by Settings > Screen shake.
## Reads ESpells (spell_event and its state); never writes gameplay.

const TEAL := {"core": Color("#F0FFFB"), "body": Color("#3EE8C8"), "edge": Color("#0E5C55")}
const CYAN := {"core": Color("#F2FFFF"), "body": Color("#2FD9FF"), "edge": Color("#0B3A8C")}
const VIOLET := {"core": Color("#F4EEFF"), "body": Color("#7A5CFF"), "edge": Color("#24145E")}
const CRIMSON := {"core": Color("#FFE3EC"), "body": Color("#D11E5A"), "edge": Color("#4A0A2E")}
## Click feel per skill (n = 1..5). shake: trauma at 1 and 5; pitch: base and step per click.
const CLICK := {
	"int": {"shake": [0.03, 0.16], "shake_s": 0.07, "pitch": [1.15, 0.15], "spark": "int_spark", "spark_size": [0.12, 0.2], "chips": [2, 7]},
	"double": {"shake": [0.08, 0.26], "shake_s": 0.2, "pitch": [0.8, -0.07], "spark": "double_implode", "spark_size": [0.2, 0.34], "chips": [2, 5],
		"thud": [0.62, -0.04], "thud_db": -14.0},
}
const FOV_PER_CLICK := -0.5
const LOCK := {"flash_s": 0.06, "hitstop_ms": 60, "int": {"shake": 0.3, "thump": 0.55, "db": -4.0, "sheet": "int_cap", "size": 0.3},
	"double": {"shake": 0.42, "thump": 0.4, "db": -1.0, "sheet": "double_implode", "size": 0.5}}
const RUMBLE := {"int": 0.07, "double": 0.12} # trauma at the end of the ready-up (full clicks)
const INT_BEAM := {"dash": 0.9, "gap": 0.45, "dash_speed": 42.0, "core_w": 0.035, "strand_r": 0.14, "rings": 6, "ring_r": 0.5,
	"ring_speed": 1.6, "cap": 1.3, "src": 0.35, "hitstop_ms": 40, "shake": 0.1, "zap": 0.8}
const DOUBLE_BEAM := {"twin_r": 0.55, "twin_w": 0.22, "twist": 0.55, "rings": 4, "ring_r": 1.5, "ring_speed": 0.22, "cap": 4.5,
	"slam": 6.0, "src": 0.35, "hitstop_ms": 70, "shake": 0.28, "hold_shake": 0.08, "scorch_w": 1.1, "scorch_s": 2.5}
const COUT_FX := {"ping": 0.32, "ping_every": 0.11, "ping_r": 0.55, "scan": 6.5, "glyphs": 4.2, "rings": [1.6, 2.8, 4.0],
	"ring_gap": 0.12, "marker": 0.8, "sweep_s": 0.6, "shake": 0.07}
## width: the vein's half-width per metre from the eye (a constant ~6 px on a 720 p view, all the way out).
const CONST_FX := {"width": 0.0095, "latch": 0.03, "drops": 16, "flow_s": 0.75, "beat_r": 0.06, "beat_gap": 0.13, "snap": 2.4, "whip_s": 0.32}

var fx: Node3D              # RetroFx
var es: RefCounted          # ESpells (bound on the first tick it exists)
var clicks := 0             # this initialisation's clicks (INT beams / DOUBLE level)
var click_kind := ""        # "int" | "double" | ""
var squeeze := 0.0          # degrees added to the FOV (RetroFx hands it to the player)
var locked := false
var rumble_on := false
var flash_until := -INF     # the seal's white lock-in flash, until this RetroFx clock
var _runs := {}             # "int" | "double" -> beam run
var _timers: Array = []     # [clock time, Callable]: staggered pings and heartbeats
var _sweeps: Array = []     # COUT scan lines: [enemy id, start]
var _scorch: Dictionary = {}
var _tether: Dictionary = {}
var _drain_target := ""
var _drain_pos := Vector3.ZERO
var _drained := 0.0
var _ping_t := 0.0

func setup(retro: Node3D) -> void:
	fx = retro
	_build_tether()
	_build_scorch()

func _count(k: String) -> void:
	fx.counts[k] = int(fx.counts.get(k, 0)) + 1

func _now() -> float:
	return float(fx.world.session.run.time) if fx.world.get("session") != null else 0.0

func _lofi():
	return fx.world.get("lofi")

func _wand() -> Node3D:
	var pc: Node3D = fx.world.get("pcombat")
	return pc.wand if pc != null else null

func _sfx():
	return fx.world.get("sfx")

func _after(seconds: float, f: Callable) -> void:
	_timers.append([fx.clock() + seconds, f])

func _seal(kind: String) -> Node3D:
	if es == null or es.fx == null: return null
	var n: Node3D = es.fx._one.get("int_initialized_blast" if kind == "int" else "double_initialized_strike")
	return n if n != null and is_instance_valid(n) else null

# ---- the escalating click feedback ------------------------------------------------------------------
## One INT click (beams n) or DOUBLE level n: everything scales with n, in each skill's own feel.
func click(n: int, kind: String) -> void:
	clicks = clampi(n, 0, 5)
	click_kind = kind
	var row: Dictionary = CLICK[kind]
	var u := float(clicks - 1) / 4.0
	_count("click")
	_count("click_" + kind)
	var lofi = _lofi()
	if lofi: lofi.add_shake(lerpf(row.shake[0], row.shake[1], u), float(row.shake_s))
	squeeze = FOV_PER_CLICK * clicks
	var w := _wand()
	if w:
		w.trigger(&"Attack") # the recoil kick
		w.charge_glow = clicks / 5.0
	var tip: Vector3 = fx.tip()
	fx.flip(String(row.spark), tip, lerpf(row.spark_size[0], row.spark_size[1], u), true, fx.tip)
	var pal: Dictionary = CYAN if kind == "int" else VIOLET
	fx.burst("cubes" if kind == "int" else "chunks", tip, int(lerpf(row.chips[0], row.chips[1], u)), 7001 + clicks, pal, 0.35 if kind == "int" else 0.2, 0.22 if kind == "int" else 0.12)
	var sfx = _sfx()
	if sfx:
		sfx.play("click", tip, float(row.pitch[0]) + float(row.pitch[1]) * (clicks - 1))
		if kind == "double": sfx.play("blast", tip, float(row.thud[0]) + float(row.thud[1]) * (clicks - 1), float(row.thud_db)) # the heavier thud
	if clicks >= 5 and not locked: lock_in()

## The 5th click: locked in.
func lock_in() -> void:
	locked = true
	_count("lock_in")
	var row: Dictionary = LOCK[click_kind]
	flash_until = fx.clock() + float(LOCK.flash_s)
	fx.hitstop(int(LOCK.hitstop_ms))
	var lofi = _lofi()
	if lofi: lofi.add_shake(float(row.shake), 0.25)
	var tip: Vector3 = fx.tip()
	fx.flip(String(row.sheet), tip, float(row.size), true, fx.tip, 0.25)
	var sfx = _sfx()
	if sfx: sfx.play("blast", tip, float(row.thump), float(row.db))

## The spell fired (the first INT beam, the Strike) or ended: the squeeze and rumble let go.
func _release() -> void:
	squeeze = 0.0
	clicks = 0
	click_kind = ""
	locked = false
	_stop_rumble()
	var w := _wand()
	if w: w.charge_glow = 0.0

func _stop_rumble() -> void:
	rumble_on = false
	var lofi = _lofi()
	if lofi: lofi.rumble = 0.0
	var sfx = _sfx()
	if sfx: sfx.stop_loop("ready_rumble", 0.15)

func _tick_rumble() -> void:
	var frac := -1.0
	var now := _now()
	if click_kind == "int" and not es.int_state.is_empty():
		match String(es.int_state.phase):
			"prep": frac = 1.0 - clampf((float(es.int_state.prep_until) - now) / es.PREP_S, 0.0, 1.0)
			"blast": frac = 1.0 if es.int_state.beam.is_empty() and int(es.int_state.left) == int(es.int_state.beams) else -1.0
	elif click_kind == "double" and not es.dbl.is_empty():
		match String(es.dbl.phase):
			"prep": frac = 1.0 - clampf((float(es.dbl.prep_until) - now) / es.PREP_S, 0.0, 1.0)
			"ready": frac = 1.0
	if frac < 0.0:
		if rumble_on: _stop_rumble()
		return
	var sfx = _sfx()
	if not rumble_on:
		rumble_on = true
		_count("rumble")
		if sfx: sfx.start_loop("ready_rumble", "scrape")
	var lofi = _lofi()
	if lofi: lofi.rumble = float(RUMBLE[click_kind]) * frac * (0.5 + 0.5 * clicks / 5.0)
	if sfx: sfx.set_loop_build("ready_rumble", frac * (1.0 if click_kind == "int" else 0.6)) # DOUBLE's rumble sits lower

## The seals by the shoulder: lit segments, the lock-in flash, DOUBLE's inner ring by level.
func _tick_seals() -> void:
	for kind in ["int", "double"]:
		var n := _seal(kind)
		if n == null or not ("lit" in n): continue
		var lit := 0
		if click_kind == kind: lit = clicks
		elif kind == "int" and not es.int_state.is_empty(): lit = int(es.int_state.left) + (0 if es.int_state.beam.is_empty() else 1)
		elif kind == "double" and not es.dbl.is_empty(): lit = int(es.dbl.level)
		n.lit = lit
		n.flash = 1.0 if click_kind == kind and fx.clock() < flash_until else 0.0
		if kind == "double": n.level_scale = 1.0 + 0.35 * clampf(float(maxi(lit, 1) - 1) / 4.0, 0.0, 1.0)

# ---- events -----------------------------------------------------------------------------------------
func _bind() -> void:
	if es != null: return
	var e = fx.world.get("espells")
	if e == null: return
	es = e
	es.spell_event.connect(_on_event)

func _on_event(page: StringName, ev: StringName, data: Dictionary) -> void:
	match [String(page), String(ev)]:
		["int_initialized_blast", "phase"], ["double_initialized_strike", "phase"]:
			var ph := String(data.get("phase", ""))
			if ph == "init":
				clicks = 0
				locked = false
				click_kind = "int" if String(page) == "int_initialized_blast" else "double"
				if es.fx != null: es.fx.seal_form(String(page)) # the seal is up from the first click: its segments light per click
			elif ph == "": _release()
		["int_initialized_blast", "beam_added"]: click(int(data.get("beams", 0)), "int")
		["double_initialized_strike", "level"]: click(int(data.get("level", 0)), "double")
		["int_initialized_blast", "beam"]:
			_release()
			_beam_fire("int")
		["double_initialized_strike", "strike"]:
			_release()
			_beam_fire("double")

# ---- beams ----------------------------------------------------------------------------------------------
func _strip_node() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ImmediateMesh.new()
	m.material_override = fx._unshaded(Color.WHITE, true, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(m)
	return m

func _beam_fire(kind: String) -> void:
	var row: Dictionary = INT_BEAM if kind == "int" else DOUBLE_BEAM
	_count("beam_" + kind)
	fx.hitstop(int(row.hitstop_ms))
	var lofi = _lofi()
	if lofi: lofi.add_shake(float(row.shake), 0.12 if kind == "int" else 0.4)
	_end_run(kind)
	var key := "ring_int" if kind == "int" else "ring_double"
	if not fx._kit.has(key):
		fx._kit[key] = [fx._ring_mesh(4, 0.84) if kind == "int" else fx._ring_mesh(10, 0.7), fx._unshaded((CYAN if kind == "int" else VIOLET).body, true, true)]
	var rings := []
	for i in int(row.rings):
		var r := MeshInstance3D.new()
		r.mesh = fx._kit[key][0]
		r.material_override = fx._kit[key][1]
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(r)
		rings.append(r)
	_runs[kind] = {"strip": _strip_node(), "rings": rings, "src": {}, "cap": {}, "seen": {}, "ticks": 0, "capped": false}

func _end_run(kind: String) -> void:
	var run: Dictionary = _runs.get(kind, {})
	if run.is_empty(): return
	run.strip.queue_free()
	for r in run.rings: r.queue_free()
	if not run.src.is_empty(): fx._stop_flip(run.src)
	if not run.cap.is_empty(): fx._stop_flip(run.cap)
	_runs.erase(kind)

## The beam from ESpells: {o, d, len, t, w, s, f} or {} when it is not firing.
func _beam_state(kind: String) -> Dictionary:
	var now := _now()
	if kind == "int":
		var b: Dictionary = es.int_state.get("beam", {}) if not es.int_state.is_empty() else {}
		if b.is_empty(): return {}
		return {"o": b.origin, "d": b.dir, "len": float(b.length), "t": now - float(b.start), "w": float(es.INT.windup), "s": float(es.INT.sustain), "f": float(es.INT.fade), "hit": b.hit}
	if es.dbl.is_empty() or String(es.dbl.phase) != "strike": return {}
	return {"o": es.dbl.origin, "d": es.dbl.dir, "len": float(es.dbl.length), "t": now - float(es.dbl.fire_at), "w": float(es.DOUBLE.windup), "s": float(es.DOUBLE.sustain), "f": float(es.DOUBLE.fade), "ticks": int(es.dbl.get("ticks_done", 0))}

static func _beam_basis(d: Vector3) -> Basis:
	return Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)

## A camera-facing strip quad from a to b, `w` half-wide, coloured c (into the open surface).
static func _seg(im: ImmediateMesh, a: Vector3, b: Vector3, w: float, c: Color, eye: Vector3) -> void:
	var side := (b - a).cross(eye - a).normalized() * w
	for v in [a + side, a - side, b + side, a - side, b - side, b + side]:
		im.surface_set_color(c)
		im.surface_add_vertex(v)

func _tick_beam(kind: String) -> void:
	var run: Dictionary = _runs.get(kind, {})
	if run.is_empty(): return
	var b := _beam_state(kind)
	if b.is_empty():
		_end_run(kind)
		return
	var o: Vector3 = b.o
	var d: Vector3 = b.d
	var L: float = b.len
	var t: float = b.t
	var e := smoothstep(0.0, maxf(b.w, 0.05), t) * (1.0 - smoothstep(b.w + b.s, b.w + b.s + maxf(b.f, 0.05), t))
	var end := o + d * L
	var eye: Vector3 = fx.world.player.camera.global_position
	var im: ImmediateMesh = run.strip.mesh
	im.clear_surfaces()
	var bb := _beam_basis(d)
	if kind == "int": _draw_int(im, run, o, d, L, t, e, eye, bb, b)
	else: _draw_double(im, run, o, d, L, t, e, eye, bb, b)
	var row: Dictionary = INT_BEAM if kind == "int" else DOUBLE_BEAM
	var pal: Dictionary = CYAN if kind == "int" else VIOLET
	# The source and the end caps.
	var src_sheet := "int_orb" if kind == "int" else "double_implode"
	if run.src.is_empty() and e > 0.05: run.src = fx.flip(src_sheet, o, float(row.src), true, null, -1.0 if kind == "int" else 0.8)
	if not run.src.is_empty() and run.src.alive: run.src.node.global_position = o
	if not run.capped and t >= b.w:
		run.capped = true
		_count("end_cap")
		fx.flip("int_cap" if kind == "int" else "double_cap", end, float(row.cap), true)
		fx.light_pop(end, 6.0 if kind == "int" else 12.0, float(row.cap) * 2.0, pal.body, 0.2 if kind == "int" else 0.4)
		if kind == "double":
			fx.flip("double_slam", _ground(end), float(row.slam), true)
			fx.burst("chunks", end, 10, 4242, VIOLET, 1.4, 1.8) # large chunky debris
		else: fx.burst("cubes", end, 8, 4243, CYAN, 1.2, 0.9)

func _draw_int(im: ImmediateMesh, run: Dictionary, o: Vector3, d: Vector3, L: float, t: float, e: float, eye: Vector3, bb: Basis, b: Dictionary) -> void:
	if e <= 0.01:
		for r in run.rings: r.visible = false
		return
	var row: Dictionary = INT_BEAM
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# A hair-thin core with dashes racing down it: the segmented bolt.
	_seg(im, o, o + d * L, float(row.core_w) * 0.35 * e, CYAN.body * Color(e, e, e), eye)
	var period := float(row.dash) + float(row.gap)
	var z := -fmod(t * float(row.dash_speed), period)
	while z < L:
		var za := maxf(z, 0.0)
		var zb := minf(z + float(row.dash), L)
		if zb > za: _seg(im, o + d * za, o + d * zb, float(row.core_w) * e, CYAN.core * Color(e, e, e), eye)
		z += period
	# Two tight lightning strands, re-cut 15 times a second (staccato).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(floorf(fx.clock() * 15.0))
	var n := maxi(2, int(L / 1.5))
	for k in 2:
		var prev := o
		for i in range(1, n + 1):
			var u := float(i) / n
			var ang := rng.randf() * TAU
			var p := o + d * (L * u) + (bb.x * cos(ang) + bb.y * sin(ang)) * float(row.strand_r) * e * rng.randf_range(0.3, 1.0)
			_seg(im, prev, p, 0.012, CYAN.body.lerp(CYAN.edge, u) * Color(e, e, e), eye)
			prev = p
	im.surface_end()
	# Square integer brackets snapping down the beam (stepped at 12 fps: they jump, not glide).
	var st := floorf(t * 12.0) / 12.0
	for i in run.rings.size():
		var r: MeshInstance3D = run.rings[i]
		var q := fmod(st * float(row.ring_speed) + float(i) / run.rings.size(), 1.0)
		r.visible = true
		r.global_transform = Transform3D(bb.rotated(d, PI * 0.25).scaled(Vector3.ONE * float(row.ring_r) * e), o + d * (L * (0.12 + 0.88 * q)))
	# Staccato pierce: a zap and square chips on each enemy the beam hit, once each.
	for id in (b.get("hit", {}) as Dictionary).keys():
		if run.seen.has(id): continue
		run.seen[id] = true
		_pierce(String(id), "int", 0)

func _draw_double(im: ImmediateMesh, run: Dictionary, o: Vector3, d: Vector3, L: float, t: float, e: float, eye: Vector3, bb: Basis, b: Dictionary) -> void:
	var row: Dictionary = DOUBLE_BEAM
	if e > 0.01:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		# Two thick cores twisting round each other: the "double".
		var n := 40
		for k in 2:
			var prev := Vector3.INF
			for i in n + 1:
				var u := float(i) / n
				var ang := TAU * u * 3.0 * float(row.twist) * 2.0 - t * 2.2 + PI * k
				var rad := float(row.twin_r) * e * smoothstep(0.0, 0.06, u)
				var p := o + d * (L * u) + (bb.x * cos(ang) + bb.y * sin(ang)) * rad
				if prev != Vector3.INF:
					var c: Color = (VIOLET.core if k == 0 else VIOLET.body).lerp(VIOLET.edge, u * 0.7) * Color(e, e, e)
					_seg(im, prev, p, float(row.twin_w) * e * (1.0 - 0.4 * u), c, eye)
				prev = p
		_seg(im, o, o + d * L, float(row.twin_w) * 0.45 * e, VIOLET.body * Color(e * 0.7, e * 0.7, e * 0.7), eye)
		im.surface_end()
	# Slow rolling heavy rings.
	for i in run.rings.size():
		var r: MeshInstance3D = run.rings[i]
		var q := fmod(t * float(row.ring_speed) + float(i) / run.rings.size(), 1.0)
		r.visible = e > 0.02
		var roll: float = floorf(t * 8.0) / 8.0 * 0.9 + float(i)
		r.global_transform = Transform3D(bb.rotated(d, roll).scaled(Vector3.ONE * float(row.ring_r) * e * (0.85 + 0.3 * q)), o + d * (L * (0.15 + 0.85 * q)))
	# The scorch line burnt along the ground under the beam.
	if e > 0.05: _paint_scorch(o, d, L)
	# A sustained shake while it holds; a pulse and debris on each of its 6 ticks.
	var lofi = _lofi()
	if lofi: lofi.rumble = float(row.hold_shake) * e
	var ticks: int = int(b.get("ticks", 0))
	while int(run.ticks) < ticks:
		run.ticks = int(run.ticks) + 1
		_count("double_tick")
		if lofi: lofi.add_shake(0.12, 0.18)
		for k in 2: fx.ring_pop(o + d * (L * (0.45 + 0.3 * k)), float(row.ring_r) * (1.2 + 0.4 * k), 0.4, VIOLET, "heavy")
		var g := _ground(o + d * (L * (0.3 + 0.08 * run.ticks)))
		fx.flip("double_debris", g, 3.2, false)
		fx.burst("chunks", g + Vector3(0, 0.3, 0), 5, 900 + int(run.ticks), VIOLET, 0.9, 1.4)
		for tg in es.targets():
			if tg.health.dead or es.beam_gap(o, d, L, tg) > float(es.DOUBLE.width) * 0.5 + float(tg.radius): continue
			_pierce(String(tg.id), "double", int(run.ticks))

func _ground(p: Vector3) -> Vector3:
	var hit: Dictionary = fx.world.world_ray(p + Vector3(0, 0.5, 0), p + Vector3(0, -8.0, 0)) if fx.world.has_method("world_ray") else {}
	return hit.position if not hit.is_empty() else Vector3(p.x, fx.world.player.global_position.y, p.z)

func _build_scorch() -> void:
	var m := MeshInstance3D.new()
	m.name = "DoubleScorch"
	m.mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(m)
	_scorch = {"node": m, "pts": [], "until": -INF, "side": Vector3.RIGHT, "counted": false}

## The burnt line: the ground under the beam's first 60%, dark violet, fading after it ends.
func _paint_scorch(o: Vector3, d: Vector3, L: float) -> void:
	var flat := Vector3(d.x, 0, d.z)
	if flat.length() < 0.2: return
	var pts := []
	for i in 13: pts.append(_ground(o + d * (L * 0.6 * i / 12.0)) + Vector3(0, 0.04, 0))
	_scorch.pts = pts
	_scorch.side = flat.normalized().cross(Vector3.UP)
	_scorch.until = fx.clock() + float(DOUBLE_BEAM.scorch_s)
	if not bool(_scorch.counted):
		_scorch.counted = true
		_count("scorch")

func _tick_scorch() -> void:
	var im: ImmediateMesh = _scorch.node.mesh
	im.clear_surfaces()
	var left: float = float(_scorch.until) - fx.clock()
	if left <= 0.0 or (_scorch.pts as Array).size() < 2:
		_scorch.counted = false
		return
	var a := clampf(left / float(DOUBLE_BEAM.scorch_s), 0.0, 1.0)
	var side: Vector3 = _scorch.side
	var pts: Array = _scorch.pts
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var u := float(i) / (pts.size() - 1)
		var w := float(DOUBLE_BEAM.scorch_w) * (0.4 + 0.6 * sin(u * PI * 0.9 + 0.2))
		var c: Color = VIOLET.edge.lerp(Color.BLACK, 0.4)
		c.a = 0.8 * a
		im.surface_set_color(c)
		im.surface_add_vertex(pts[i] + side * w)
		im.surface_set_color(c)
		im.surface_add_vertex(pts[i] - side * w)
	im.surface_end()

## A pierce: INT a crisp zap and square chips; DOUBLE a heavy flash and chunks.
func _pierce(id: String, kind: String, salt: int) -> void:
	var e: Node3D = fx.world.enemies.get(id)
	if e == null: return
	var at: Vector3 = e.global_position + Vector3(0, 1.0, 0)
	_count("pierce")
	if kind == "int":
		fx.flip("int_zap", at, float(INT_BEAM.zap), true)
		fx.burst("cubes", at, 6, hash(id) + salt, CYAN, 0.9, 0.8)
	else:
		fx.flip("double_cap", at, 1.6, true, null, 0.3)
		fx.burst("chunks", at, 4, hash(id) + salt, VIOLET, 0.8, 1.2)
	fx.flash_enemy(id)

# ---- COUT: sonar ---------------------------------------------------------------------------------------
## The cast: a ping at the tip with two concentric rings, a small shake.
func cout_launch() -> void:
	_count("cout_launch")
	var tip: Vector3 = fx.tip()
	fx.flip("cout_ping", tip, float(COUT_FX.ping), true, fx.tip)
	fx.ring_pop(tip, 0.12, 0.2, TEAL)
	_after(0.08, func() -> void: fx.ring_pop(fx.tip(), 0.2, 0.22, TEAL))
	var lofi = _lofi()
	if lofi: lofi.add_shake(float(COUT_FX.shake) * 0.4, 0.08)

## In flight: concentric rings ping off the pulse (RetroFx's "cout" travel draws the orb and trail).
func _tick_cout_pings(dt: float) -> void:
	_ping_t += dt
	if _ping_t < float(COUT_FX.ping_every): return
	_ping_t = 0.0
	for id in fx._shots.keys():
		var t: Dictionary = fx._shots[id]
		if String(t.kind) != "cout": continue
		if (t.shot.pos as Vector3).distance_to(fx.world.player.camera.global_position) < 3.0: continue # not in the player's face
		fx.ring_pop(t.shot.pos, float(COUT_FX.ping_r), 0.3, TEAL)
		_count("cout_ping")

## The pulse lands: the scan dome, the printed glyph sigil, three expanding ping rings, and a scan
## line sweeping each Revealed enemy.
func cout_impact(shot: Dictionary, at: Vector3, hit_ids: Array) -> void:
	_count("cout_burst")
	fx.flip("cout_scan", _ground(at), float(COUT_FX.scan), true)
	fx.flip("cout_glyphs", at + Vector3(0, 0.6, 0), float(COUT_FX.glyphs), true, null, -1.0, 34) # from the sigil's drawn frame
	var rings: Array = COUT_FX.rings
	for i in rings.size():
		var r: float = rings[i]
		_after(float(COUT_FX.ring_gap) * i, func() -> void: fx.ring_pop(at, r, 0.42, TEAL))
	fx.burst("cubes", at, 10, int(shot.get("id", 0)) * 7919, TEAL, 0.7, 0.7) # printed glyph chips
	fx.light_pop(at, 5.0, 9.0, TEAL.body, 0.25)
	var lofi = _lofi()
	if lofi: lofi.add_shake(float(COUT_FX.shake), 0.18)
	for id in hit_ids:
		var e: Node3D = fx.world.enemies.get(String(id))
		if e == null: continue
		_count("reveal_marker")
		fx.flip("cout_ping", e.global_position + Vector3(0, 2.2, 0), float(COUT_FX.marker), true)
		_sweeps.append([String(id), fx.clock(), -1])
		fx.flash_enemy(String(id))

func _tick_sweeps() -> void:
	for sw in _sweeps.duplicate():
		var u: float = (fx.clock() - float(sw[1])) / float(COUT_FX.sweep_s)
		var e: Node3D = fx.world.enemies.get(String(sw[0]))
		if u >= 1.0 or e == null:
			_sweeps.erase(sw)
			continue
		var step := int(floorf(u * 12.0))
		if step == int(sw[2]): continue # one scan line per 12 fps step
		sw[2] = step
		fx.ring_pop(e.global_position + Vector3(0, lerpf(2.1, 0.05, u), 0), 0.6, float(COUT_FX.sweep_s) / 10.0, TEAL, "round", Basis(Vector3.RIGHT, PI * 0.5), false) # a flat scan ring
		_count("scan_line")

# ---- CONST: organic [strengthened, Sir 2026-11-29: it must read at 12 m in the fog] -----------------
func _build_tether() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var dp := SphereMesh.new()
	dp.radial_segments = 6
	dp.rings = 3
	dp.radius = 0.06
	dp.height = 0.2
	mm.mesh = dp
	mm.instance_count = int(CONST_FX.drops)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = fx._unshaded(Color.WHITE, true, true)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(mmi)
	var rib := _strip_node()
	rib.name = "Tether"
	var latch := MeshInstance3D.new() # where the vein bites: a pulsing glow at the enemy's chest
	latch.name = "TetherLatch"
	var sm := SphereMesh.new()
	sm.radial_segments = 8
	sm.rings = 4
	sm.radius = 0.5
	sm.height = 1.0
	latch.mesh = sm
	latch.material_override = fx._unshaded(Color.WHITE, true, true)
	latch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	latch.visible = false
	fx.add_child(latch)
	_tether = {"rib": rib, "drops": mmi, "whip": {}, "latch": latch}
	rib.visible = false
	mmi.visible = false

## The tether's point at u (0 wand .. 1 enemy): a sagging, wavering line (smooth, organic time).
func _tether_at(a: Vector3, b: Vector3, u: float, side: Vector3, k: float, amp := 1.0) -> Vector3:
	var c: float = fx.clock()
	return a.lerp(b, u) + Vector3(0, -0.3 * sin(u * PI), 0) + side * (sin(u * 7.0 - c * 4.3 + k) * 0.09 + sin(u * 13.0 + c * 2.1) * 0.04) * sin(u * PI) * amp

## The vein: a thick crimson-violet body, a thinner strand twisting round it, a white-hot centre.
func _draw_vein(im: ImmediateMesh, a: Vector3, b: Vector3, side: Vector3, eye: Vector3, amp: float, bright: float) -> void:
	var n := 28
	var pulse := 1.0 + 0.2 * sin(fx.clock() * 9.0)
	for layer in 3:
		var k := 2.0 if layer == 1 else 0.0
		var prev := _tether_at(a, b, 0.0, side, k, amp)
		for i in range(1, n + 1):
			var u := float(i) / n
			var p := _tether_at(a, b, u, side, k, amp)
			var w: float = float(CONST_FX.width) * maxf(p.distance_to(eye), 0.6) * pulse * [1.0, 0.5, 0.36][layer] # the same on-screen width all the way to the enemy (it reads at 12 m); the centre stays >= 2 px
			var col: Color = [CRIMSON.body * Color(1.7, 1.5, 1.7), CRIMSON.core * Color(1.2, 1.1, 1.2), Color(2.4, 2.2, 2.3)][layer]
			_seg(im, prev, p, w, col * Color(bright, bright, bright), eye)
			prev = p

func _tick_const() -> void:
	var target: String = String(es.drain_target)
	var mode: String = String(es.drain_mode)
	var e: Node3D = fx.world.enemies.get(target) if target != "" else null
	if _drain_target != "" and target != _drain_target:
		var old: Node3D = fx.world.enemies.get(_drain_target)
		var died: bool = old != null and old.get("health") != null and bool(old.health.dead)
		if mode != "" or died: _snap(_drain_pos)
	_drain_target = target if mode == "drain" else ""
	var on := e != null and mode == "drain"
	var whip: Dictionary = _tether.whip
	var whipping: bool = not whip.is_empty() and fx.clock() - float(whip.start) < float(CONST_FX.whip_s)
	_tether.rib.visible = on or whipping
	_tether.drops.visible = on
	_tether.latch.visible = on
	var im: ImmediateMesh = _tether.rib.mesh
	im.clear_surfaces()
	var a: Vector3 = fx.tip()
	var eye: Vector3 = fx.world.player.camera.global_position
	if not on:
		_drained = float(es.drained)
		if whipping: # the snapped vein whips back into the wand, lashing wider as it goes
			var u: float = (fx.clock() - float(whip.start)) / float(CONST_FX.whip_s)
			var b: Vector3 = (whip.from as Vector3).lerp(a, 1.0 - pow(1.0 - u, 3.0))
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			_draw_vein(im, a, b, (whip.from - a).cross(Vector3.UP).normalized(), eye, 1.0 + 5.0 * u, 1.0 - u * 0.7)
			im.surface_end()
		return
	var b: Vector3 = e.global_position + Vector3(0, 1.0, 0)
	_drain_pos = b
	var side := (b - a).cross(Vector3.UP).normalized()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_draw_vein(im, a, b, side, eye, 1.0, 1.0)
	im.surface_end()
	var beat := 1.0 + 0.35 * maxf(0.0, sin(fx.clock() * TAU * 4.0)) # 4 beats a second, with the drain ticks
	_tether.latch.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * float(CONST_FX.latch) * b.distance_to(eye) * beat), b)
	(_tether.latch.material_override as StandardMaterial3D).albedo_color = CRIMSON.core * Color(1.6, 1.4, 1.5)
	# Droplets flow from the enemy back to the wand, stretched along their run.
	var mm: MultiMesh = _tether.drops.multimesh
	for i in mm.instance_count:
		var u := 1.0 - fmod(fx.clock() / float(CONST_FX.flow_s) + float(i) / mm.instance_count, 1.0)
		var p := _tether_at(a, b, u, side, 0.0)
		var ahead := _tether_at(a, b, maxf(u - 0.03, 0.0), side, 0.0)
		var dir := (ahead - p).normalized() if ahead.distance_to(p) > 0.001 else Vector3.UP
		var sz := (0.6 + 0.5 * sin(u * PI)) * clampf(p.distance_to(eye) * 0.11, 0.35, 2.0) # sized by distance: they read at range
		var bs := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)
		mm.set_instance_transform(i, Transform3D(bs.scaled(Vector3.ONE * sz), p))
		mm.set_instance_color(i, Color(2.2, 2.0, 2.1).lerp(CRIMSON.body * Color(1.8, 1.5, 1.8), u))
	# The heartbeat: on each drain tick (4 a second) a lub-dub ring round the player, flat at the chest.
	if float(es.drained) > _drained + 1e-6:
		_count("heal_pulse")
		fx.ring_pop(fx.tip(), float(CONST_FX.beat_r), 0.2, CRIMSON) # round the wand tip: never on the floor
		_after(float(CONST_FX.beat_gap), func() -> void: fx.ring_pop(fx.tip(), float(CONST_FX.beat_r) * 1.4, 0.24, CRIMSON))
		fx.flip("const_heart", a, 0.2, true, fx.tip, 0.35)
	_drained = float(es.drained)

## The latch breaks: the vein whips back into the wand, a white flash, the vine snap and a burst of
## shards and droplets where it tore, a light pop and a shake.
func _snap(at: Vector3) -> void:
	_count("snap")
	_tether.whip = {"from": at, "start": fx.clock()}
	var fl: Dictionary = fx.flip("const_drip", at, 1.6, true, null, 1.0 / 30.0)
	(fl.mat as StandardMaterial3D).albedo_color = Color(3, 3, 3)
	fl.white = true
	fx.flip("const_snap", at + Vector3(0, -0.8, 0), float(CONST_FX.snap), true)
	fx.flip("const_drip", at, 1.2, true)
	fx.burst("shards", at, 16, 991, CRIMSON, 1.1, 1.5)
	fx.burst("drops", at, 12, 992, CRIMSON, 0.8, 2.0)
	fx.light_pop(at, 8.0, 8.0, CRIMSON.body, 0.2)
	var lofi = _lofi()
	if lofi: lofi.add_shake(0.16, 0.2)

# ---- every frame (RetroFx calls it with its real-time step) -------------------------------------------
func tick(dt: float) -> void:
	_bind()
	if es == null: return
	for tm in _timers.duplicate():
		if fx.clock() >= float(tm[0]):
			_timers.erase(tm)
			(tm[1] as Callable).call()
	_tick_rumble()
	_tick_seals()
	for k in _runs.keys(): _tick_beam(k)
	if not _runs.has("double") and not rumble_on:
		var lofi = _lofi()
		if lofi and click_kind == "": lofi.rumble = 0.0
	_tick_scorch()
	_tick_cout_pings(dt)
	_tick_sweeps()
	_tick_const()

func reset() -> void:
	_release()
	for k in _runs.keys(): _end_run(k)
	_timers.clear()
	_sweeps.clear()
	_drain_target = ""
	_drained = 0.0
	if not _scorch.is_empty():
		_scorch.until = -INF
		(_scorch.node.mesh as ImmediateMesh).clear_surfaces()
	if not _tether.is_empty():
		_tether.rib.visible = false
		_tether.drops.visible = false
		_tether.latch.visible = false
		_tether.whip = {}
