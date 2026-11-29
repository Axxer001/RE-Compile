extends Node3D
## Retro VFX, Phase 1: CIN's Scorch (basic) and Burn (special) with all five layers
## [plan: Documents/Codex/RECompile-VFX-Retro-Plan.md; Sir approved Phases 0-1, 2026-11-29].
##   1 charge     the fire orb at the wand tip (Burn: grows with the charge, a ring of shards spins)
##   2 release    a muzzle flash, an FOV punch, a little shake (the wand's own kick stays the rig's)
##   3 travel     the orb core (fog off) + a low-poly shell + 2 ribbons + a spark stream on the shot
##   4 impact     a 1-frame white flash, the impact flipbook, a shockwave ring, gravity shards, a light
##                pop, the scorch decal (vfx.gd), a hit-flash on the enemies hit, hitstop and shake
##   5 aftermath  embers drifting up and low-poly smoke chunks, plus the smoke-puff flipbook
## Phase 2 [Sir approved the style, 2026-11-29]: COUT, INT, DOUBLE and CONST, each UNIQUE [Sir]: its own
## sheets (assets/vfx_retro/<skill>/), palette, silhouette, motion and click feel, live in RetroCodeFx
## (retro_code_fx.gd), built on the pools here. Presentation only: gameplay values never change. Sheets are pixelfx output (MIT, see the
## licence ledger), played as camera-facing flipbooks: nearest filtering, stepped at the sheet's
## fps, pivot from meta.pixelfx.pivot. Everything is pooled and built once; density follows the
## effects quality preset (Low halves counts and drops ribbons; hitstop and shake always stay).

const DIR := "res://assets/vfx_retro/scorch_and_burn/"
const SHEETS := ["core_orb", "muzzle_flash", "impact_basic", "impact_special", "smoke_puff"]
## Each skill's own pixelfx sheets, in its own folder [Sir: every skill unique].
const SKILL_SHEETS := {
	"cout": ["cout_orb", "cout_ping", "cout_scan", "cout_glyphs"],
	"int": ["int_orb", "int_zap", "int_spark", "int_cap"],
	"double": ["double_debris", "double_cap", "double_slam", "double_implode"],
	"const": ["const_heart", "const_snap", "const_drip"],
}
const FIRE := {"core": Color("#FFF6D0"), "body": Color("#FF6A00"), "edge": Color("#8A1200")}
## The four code skills read apart at a glance: COUT teal-white, INT cyan, DOUBLE blue-violet, CONST crimson-violet.
const TEAL := {"core": Color("#F0FFFB"), "body": Color("#3EE8C8"), "edge": Color("#0E5C55")}
const CYAN := {"core": Color("#F2FFFF"), "body": Color("#2FD9FF"), "edge": Color("#0B3A8C")}
const VIOLET := {"core": Color("#F4EEFF"), "body": Color("#7A5CFF"), "edge": Color("#24145E")}
const CRIMSON := {"core": Color("#FFE3EC"), "body": Color("#D11E5A"), "edge": Color("#4A0A2E")}
const RetroCodeFx = preload("res://scripts/render/retro_code_fx.gd")
const SMOKE := Color("#3a2e30")

## One row per shot kind: tuning is a number change here.
const SKILLS := {
	"basic": {"core": 0.42, "shell": 0.13, "muzzle": 0.22, "impact_sheet": "impact_basic", "impact": 2.2, "ring": 1.6,
		"shards": 8, "embers": 6, "chunks": 3, "smoke": 1.6, "hitstop_ms": 40, "shake": 0.010, "fov": -1.0,
		"light": 5.0, "light_r": 5.0, "sparks": 5, "ribbon_w": 0.10},
	"special": {"core": 0.85, "shell": 0.25, "muzzle": 0.35, "impact_sheet": "impact_special", "impact": 6.0, "ring": 5.5,
		"shards": 20, "embers": 14, "chunks": 6, "smoke": 3.6, "hitstop_ms": 80, "shake": 0.028, "fov": -2.0,
		"light": 10.0, "light_r": 12.0, "sparks": 10, "ribbon_w": 0.2},
	# COUT's pulse in flight (its reveal burst is RetroCodeFx.cout_impact).
	"cout": {"core": 0.45, "shell": 0.16, "muzzle": 0.22, "sparks": 4, "ribbon_w": 0.05, "pal": "cout", "orb": "cout_orb"},
}
const PALETTES := {"fire": FIRE, "cout": TEAL, "int": CYAN, "double": VIOLET, "const": CRIMSON}
const FOV_PUNCH_S := 0.08
const POOL := {"flip": 32, "rings": 14, "lights": 3, "bursts": 16}

var world: Node3D
var density := 1.0           # the quality preset: 0.5 on Low (and no ribbons), 1 otherwise
var ribbons_on := true
var _sheets := {}            # name -> {tex, cols, rows, frames, fw, fh, pivot, fps, loop}
var _flips: Array = []       # pooled flipbook quads: {node, mat, sheet, start, size, life, follow, alive}
var _rings: Array = []       # {node, mat, start, life, r, alive}
var _lights: Array = []      # {light, start, life, energy, alive}
var _bursts: Array = []      # MultiMesh bursts: {mmi, kind ("shards"|"chunks"|"embers"), parts: [...], start, alive}
var _shots := {}             # shot id -> {shot, kind, core, shell, ribbons: [ImmediateMesh nodes], trail: [Vector3], sparks}
var _charge := {}            # the Burn charge at the wand tip: {core, ring (mmi), start}
var _flash_mat: StandardMaterial3D
var _kit := {}               # burst kind -> [mesh, material], built once
var _hit_flash: Array = []   # [[meshes, until]]
var _hitstop_until_us := 0
var _fov_until := -INF
var _fov := 0.0
var _clock := 0.0            # presentation clock (s), real frames
var counts := {}             # tests: layer -> times played
var code: Node               # RetroCodeFx: COUT, INT, DOUBLE, CONST and the click feedback

func setup(main: Node3D) -> void:
	world = main
	name = "RetroFx"
	for s in SHEETS: _sheets[s] = _load_sheet(s)
	for sk in SKILL_SHEETS:
		for s in SKILL_SHEETS[sk]: _sheets[s] = _load_sheet(s, "res://assets/vfx_retro/%s/" % sk)
	for o in ["core_orb", "cout_orb", "int_orb"]:
		var orb: Dictionary = _sheets[o]
		orb.pivot = Vector2(orb.fw, orb.fh) * 0.5 # pixelfx pivots the orb at its base; a projectile core is centred
	for i in POOL.flip: _flips.append(_make_flip())
	for i in POOL.rings: _rings.append(_make_ring())
	for i in POOL.lights:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		add_child(l)
		_lights.append({"light": l, "alive": false})
	for i in POOL.bursts: _bursts.append(_make_burst())
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1, 1, 1, 0.85)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.disable_fog = true
	code = RetroCodeFx.new()
	code.name = "Code"
	add_child(code)
	code.setup(self)

## Effects quality: 0 Low, 1 Medium, 2 High (Settings > Graphics).
func set_quality(q: int) -> void:
	density = 0.5 if q <= 0 else 1.0
	ribbons_on = q > 0

func _count(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1

# ---- sheets and flipbooks ------------------------------------------------------------------------
func _load_sheet(nm: String, dir := DIR) -> Dictionary:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + nm + ".json"))
	var px: Dictionary = meta.meta.pixelfx
	var fs: Array = px.frameSize
	var cols := int(px.columns)
	var frames := int(px.frames)
	return {"tex": load(dir + nm + ".png"), "cols": cols, "rows": int(ceil(float(frames) / cols)), "frames": frames,
		"fw": float(fs[0]), "fh": float(fs[1]), "pivot": Vector2(float(px.pivot[0]), float(px.pivot[1])), "fps": float(px.fps), "loop": bool(px.loop)}

func _make_flip() -> Dictionary:
	var n := MeshInstance3D.new()
	n.mesh = QuadMesh.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	n.material_override = mat
	n.visible = false
	add_child(n)
	return {"node": n, "mat": mat, "alive": false}

## Plays sheet `nm` at `at` (world), `size` m tall; additive = glow (fog off), else alpha-scissor (fog on).
## `follow`: a Callable returning the position each frame (or null). `life`: -1 = the sheet's own length.
func flip(nm: String, at: Vector3, size: float, additive := true, follow = null, life := -1.0, start_frame := 0) -> Dictionary:
	var f: Dictionary = {}
	for c in _flips:
		if not c.alive:
			f = c
			break
	if f.is_empty():
		f = _flips[0] # all busy: the oldest slot is reused
	var sh: Dictionary = _sheets[nm]
	var mat: StandardMaterial3D = f.mat
	mat.albedo_texture = sh.tex
	mat.uv1_scale = Vector3(1.0 / sh.cols, 1.0 / sh.rows, 1)
	if additive:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.disable_fog = true # the hot core reads through the fog
	else:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.35
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		mat.disable_fog = false
	var w: float = size * sh.fw / sh.fh
	var q: QuadMesh = f.node.mesh
	q.size = Vector2(w, size)
	q.center_offset = Vector3((0.5 - sh.pivot.x / sh.fw) * w, (sh.pivot.y / sh.fh - 0.5) * size, 0) # the pivot on the node
	f.node.global_position = at
	f.node.visible = true
	f.sheet = nm
	f.start = _clock - start_frame / sh.fps
	f.life = life if life > 0 else (INF if sh.loop else sh.frames / sh.fps)
	f.follow = follow
	f.alive = true
	_set_frame(f, start_frame)
	return f

func _set_frame(f: Dictionary, i: int) -> void:
	var sh: Dictionary = _sheets[f.sheet]
	var k := i % int(sh.frames) if sh.loop else mini(i, int(sh.frames) - 1)
	(f.mat as StandardMaterial3D).uv1_offset = Vector3(float(k % int(sh.cols)) / sh.cols, float(k / int(sh.cols)) / sh.rows, 0)

func _stop_flip(f: Dictionary) -> void:
	if f.is_empty(): return
	f.alive = false
	f.node.visible = false

# ---- low-poly meshes, built once -----------------------------------------------------------------
static func _shard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := [Vector3(0, 0.5, 0), Vector3(-0.22, -0.2, 0.18), Vector3(0.25, -0.18, 0.12), Vector3(0.02, -0.25, -0.24)]
	for tri in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
		for k in tri: st.add_vertex(p[k])
	st.generate_normals()
	return st.commit()

static func _ring_mesh(segments := 16, inner := 0.82) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a := TAU * i / segments
		var b := TAU * (i + 1) / segments
		var o1 := Vector3(cos(a), sin(a), 0)
		var o2 := Vector3(cos(b), sin(b), 0)
		for v in [o1 * inner, o1, o2, o1 * inner, o2, o2 * inner]: st.add_vertex(v)
	return st.commit()

func _unshaded(color: Color, additive: bool, fog_off: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = fog_off
	return m

func _make_ring() -> Dictionary:
	var n := MeshInstance3D.new()
	n.mesh = _ring_mesh(16, 0.9) # a thin band
	var mat := _unshaded(FIRE.body, true, true)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return {"node": n, "mat": mat, "alive": false}

func _make_burst() -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 24
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return {"mmi": mmi, "alive": false, "parts": []}

## `pal`: the three tones (FIRE, CODE, DRAIN); `speed` scales the throw.
func _burst(kind: String, at: Vector3, n: int, rng: RandomNumberGenerator, pal := FIRE, speed := 1.0, size := 1.0) -> void:
	var b: Dictionary = {}
	for c in _bursts:
		if not c.alive:
			b = c
			break
	if b.is_empty(): b = _bursts[0]
	var mm: MultiMesh = b.mmi.multimesh
	if not _kit.has(kind):
		match kind:
			"shards": _kit[kind] = [_shard_mesh(), _unshaded(Color.WHITE, false, true)]
			"chunks":
				var s := SphereMesh.new()
				s.radial_segments = 5
				s.rings = 2
				s.radius = 0.5
				s.height = 0.8
				_kit[kind] = [s, _unshaded(Color.WHITE, false, false)]
			"embers":
				var bx := BoxMesh.new()
				bx.size = Vector3(0.06, 0.06, 0.06)
				_kit[kind] = [bx, _unshaded(Color.WHITE, true, true)]
			"cubes":
				var cb := BoxMesh.new()
				cb.size = Vector3(0.1, 0.1, 0.02) # flat square "integer" chips
				_kit[kind] = [cb, _unshaded(Color.WHITE, false, true)]
			"drops":
				var dp := SphereMesh.new()
				dp.radial_segments = 5
				dp.rings = 3
				dp.radius = 0.04
				dp.height = 0.14 # a droplet, long on its Y
				_kit[kind] = [dp, _unshaded(Color.WHITE, true, true)]
	if mm.mesh != _kit[kind][0]: mm.mesh = _kit[kind][0]
	b.mmi.material_override = _kit[kind][1]
	var parts := []
	n = mini(n, mm.instance_count)
	for i in n:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1.0), rng.randf_range(-1, 1)).normalized()
		var p := {"pos": at, "vel": dir * rng.randf_range(4.0, 9.0), "spin": Vector3(rng.randf(), rng.randf(), rng.randf()) * 12.0,
			"size": rng.randf_range(0.08, 0.2), "life": rng.randf_range(0.5, 0.9), "tone": i % 3}
		match kind:
			"chunks":
				p.vel = Vector3(rng.randf_range(-1, 1), rng.randf_range(0.6, 1.6), rng.randf_range(-1, 1)) * 1.2
				p.size = rng.randf_range(0.25, 0.5)
				p.life = rng.randf_range(0.8, 1.5)
			"embers":
				p.vel = Vector3(rng.randf_range(-1, 1), rng.randf_range(0.8, 2.2), rng.randf_range(-1, 1)) * 1.4
				p.size = rng.randf_range(0.6, 1.2)
				p.life = rng.randf_range(0.6, 1.5)
		p.vel *= speed
		p.size = float(p.size) * size
		parts.append(p)
	b.parts = parts
	b.pal = pal
	b.kind = kind
	b.start = _clock
	b.alive = true
	mm.visible_instance_count = n
	b.mmi.visible = true

func _tick_burst(b: Dictionary, dt: float) -> void:
	var mm: MultiMesh = b.mmi.multimesh
	var age: float = _clock - float(b.start)
	var live := 0
	for i in b.parts.size():
		var p: Dictionary = b.parts[i]
		var u: float = clampf(age / float(p.life), 0.0, 1.0)
		match String(b.kind):
			"shards", "cubes", "drops": p.vel += Vector3(0, -14.0 if String(b.kind) != "drops" else -6.0, 0) * dt # gravity
			"chunks": p.vel *= 1.0 - 1.5 * dt
			"embers": p.vel.x += sin(age * 6.0 + i) * dt
		p.pos += p.vel * dt
		var s: float = float(p.size) * (1.0 - u * u) if String(b.kind) != "chunks" else float(p.size) * (1.0 - u) * (0.7 + 0.6 * u)
		if u >= 1.0: s = 0.0
		else: live += 1
		var stepped := floorf(age * 12.0) / 12.0 # rotation steps at 12 fps: the crunchy look
		var rot: Vector3 = p.spin * stepped
		if String(b.kind) == "cubes": rot = (rot / (PI * 0.5)).round() * (PI * 0.5) # square chips turn in quarter steps
		var basis := Basis.from_euler(rot).scaled(Vector3.ONE * maxf(s, 0.0001))
		if String(b.kind) == "drops" and (p.vel as Vector3).length() > 0.01: basis = Basis.looking_at(p.vel, Vector3.UP if absf((p.vel as Vector3).normalized().y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * maxf(s, 0.0001)) # along its fall
		mm.set_instance_transform(i, Transform3D(basis, p.pos))
		var pal: Dictionary = b.get("pal", FIRE)
		var tone: Color = [pal.core, pal.body, pal.edge][int(p.tone)]
		if String(b.kind) == "chunks": tone = SMOKE.lerp(Color("#15101a"), u) if pal == FIRE else (pal.edge as Color).lerp(Color.BLACK, u * 0.7)
		elif String(b.kind) == "embers": tone = (pal.body as Color).lerp(pal.edge, u) if u > 0.3 else pal.core
		else: tone = tone.lerp(pal.edge, u)
		mm.set_instance_color(i, tone)
	if live == 0:
		b.alive = false
		b.mmi.visible = false
		mm.visible_instance_count = 0

# ---- the layers ----------------------------------------------------------------------------------
func _tip() -> Vector3:
	var pc: Node3D = world.pcombat
	return pc.wand.tip_rest_global() if pc != null and pc.wand != null else world.player.camera.global_position

## Layer 1 for Burn: the orb at the tip grows with the charge (0..1) and a shard ring spins round it.
func charge(frac: float) -> void:
	if frac < 0.0:
		if not _charge.is_empty():
			_stop_flip(_charge.core)
			_charge.ring.alive = false
			_charge.ring.node.visible = false
			_charge = {}
		return
	if _charge.is_empty():
		_count("charge")
		_charge = {"core": flip("core_orb", _tip(), 0.2, true, _tip), "ring": _rings[_rings.size() - 1], "start": _clock}
		_charge.ring.alive = true
		_charge.ring.node.visible = true
		_charge.ring.life = INF
		_charge.ring.start = _clock
	var size := lerpf(0.08, 0.22, frac) # first person: the tip is a metre from the eye
	var q: QuadMesh = _charge.core.node.mesh
	var sh: Dictionary = _sheets.core_orb
	q.size = Vector2(size * sh.fw / sh.fh, size)
	var rn: MeshInstance3D = _charge.ring.node
	rn.global_position = _tip()
	var spin := floorf((_clock - float(_charge.start)) * 12.0) / 12.0 * 6.0
	rn.scale = Vector3.ONE * lerpf(0.05, 0.14, frac) * (1.0 + 0.12 * sin(spin))
	(_charge.ring.mat as StandardMaterial3D).albedo_color = FIRE.body.lerp(FIRE.core, frac)

## Layer 2: the muzzle flash at the tip, a white pop, the FOV punch and a small shake.
func muzzle(kind: String) -> void:
	var row: Dictionary = SKILLS[kind]
	_count("muzzle")
	flip("muzzle_flash", _tip(), float(row.muzzle), true, _tip)
	flip("core_orb", _tip(), float(row.muzzle) * 0.5, true, _tip, 0.1) # the tip's charge pop (Scorch's 0.1 s)
	_fov = float(row.fov)
	_fov_until = _clock + FOV_PUNCH_S
	shake(float(row.shake) * 0.4)

## Layer 3: attach the travel layers to a projectile shot (`kind` basic or special; `size` 1-2 for Burn).
func travel(shot: Dictionary, kind: String, size := 1.0) -> void:
	var row: Dictionary = SKILLS[kind]
	_count("travel")
	if shot.get("node") != null and is_instance_valid(shot.node): shot.node.visible = false # the retro core is the look
	var pos_fn := func() -> Vector3: return shot.pos
	var pal: Dictionary = PALETTES[String(row.get("pal", "fire"))]
	var core := flip(String(row.get("orb", "core_orb")), shot.pos, float(row.core) * size, true, pos_fn)
	# The shell: two thin 12-sided rings crossed round the core, turning in 12 fps steps (a gyroscope).
	var shell := Node3D.new()
	var sk := "shell_" + String(row.get("pal", "fire"))
	if not _kit.has(sk): _kit[sk] = [_ring_mesh(12, 0.93), _unshaded(pal.body, true, true)]
	for k in 2:
		var rm := MeshInstance3D.new()
		rm.mesh = _kit[sk][0]
		rm.material_override = _kit[sk][1]
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rm.rotation = Vector3(0, PI * 0.5 * k, 0.6 * k)
		shell.add_child(rm)
	add_child(shell)
	shell.scale = Vector3.ONE * float(row.shell) * size * 0.9
	shell.global_position = shot.pos
	var ribbons := []
	if ribbons_on:
		for k in 2:
			var r := MeshInstance3D.new()
			r.mesh = ImmediateMesh.new()
			r.material_override = _unshaded(Color.WHITE, true, true)
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(r)
			ribbons.append(r)
	_shots[int(shot.id)] = {"shot": shot, "kind": kind, "size": size, "core": core, "shell": shell, "ribbons": ribbons, "trail": [], "spark_t": 0.0}

func _end_travel(id: int) -> void:
	var t: Dictionary = _shots.get(id, {})
	if t.is_empty(): return
	_stop_flip(t.core)
	t.shell.queue_free()
	for r in t.ribbons: r.queue_free()
	_shots.erase(id)

func _tick_travel(t: Dictionary, dt: float) -> void:
	var shot: Dictionary = t.shot
	var p: Vector3 = shot.pos
	var row: Dictionary = SKILLS[t.kind]
	var stepped := floorf(_clock * 12.0) / 12.0
	t.shell.global_position = p
	t.shell.rotation = Vector3(stepped * 3.0, stepped * 5.0, 0)
	var trail: Array = t.trail
	trail.push_front(p)
	while trail.size() > 10: trail.pop_back()
	var cam: Camera3D = world.player.camera
	var w: float = float(row.ribbon_w) * float(t.size)
	for k in t.ribbons.size():
		var im: ImmediateMesh = t.ribbons[k].mesh
		im.clear_surfaces()
		if trail.size() < 2: continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in trail.size():
			var a: Vector3 = trail[i]
			var nxt: Vector3 = trail[mini(i + 1, trail.size() - 1)] if i + 1 < trail.size() else trail[i - 1]
			var along := (a - nxt).normalized() if a.distance_to(nxt) > 0.001 else Vector3.FORWARD
			var side := along.cross(cam.global_position - a).normalized()
			var u := float(i) / float(trail.size() - 1)
			var wob := side * sin(stepped * 18.0 + k * PI + i * 0.9) * 0.12 * float(t.size)
			var tp: Dictionary = PALETTES[String(row.get("pal", "fire"))]
			var col: Color = (tp.core as Color).lerp(tp.body, u * 2.0) if u < 0.5 else (tp.body as Color).lerp(Color.BLACK, (u - 0.5) * 2.0)
			im.surface_set_color(col)
			im.surface_add_vertex(a + wob + side * w * (1.0 - u))
			im.surface_set_color(col)
			im.surface_add_vertex(a + wob - side * w * (1.0 - u))
		im.surface_end()
	# the spark stream: a few embers shed behind the core
	t.spark_t = float(t.spark_t) + dt
	if t.spark_t > 0.12 / density:
		t.spark_t = 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = int(shot.id) * 977 + int(_clock * 60.0)
		_burst("embers", p, int(maxf(1.0, float(row.sparks) * 0.3 * density)), rng, PALETTES[String(row.get("pal", "fire"))])

## Layer 4 + 5: the impact and its aftermath. `hit_ids`: enemies the blast hit (their hit-flash).
func impact(shot: Dictionary, at: Vector3, hit_ids: Array) -> void:
	var kind: String = String(shot.get("retro", "basic"))
	if kind == "cout":
		_end_travel(int(shot.id))
		code.cout_impact(shot, at, hit_ids)
		return
	var row: Dictionary = SKILLS[kind]
	var scale_r: float = clampf(float(shot.get("aoe", 3.5)) / (1.5 if kind == "basic" else 4.5), 0.6, 1.6) # Burn's charge sizes it
	_end_travel(int(shot.id))
	_count("impact")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(shot.id) * 7919
	# a 1-frame white flash
	var fl := flip("core_orb", at, float(row.impact) * 0.6 * scale_r, true, null, 1.0 / 30.0)
	(fl.mat as StandardMaterial3D).albedo_color = Color(3, 3, 3)
	fl.white = true
	flip(String(row.impact_sheet), at, float(row.impact) * scale_r, true)
	# the shockwave ring
	for r in _rings:
		if not r.alive and r != (_charge.get("ring", {}) if not _charge.is_empty() else {}):
			r.alive = true
			r.start = _clock
			r.life = 0.32
			r.r = float(row.ring) * scale_r
			r.pal = FIRE
			r.grow = true
			r.node.mesh = _rings[0].node.mesh if not _kit.has("ring_round") else _kit.ring_round
			(r.mat as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			r.node.global_transform = Transform3D(Basis.IDENTITY, at)
			r.node.visible = true
			break
	_burst("shards", at, int(float(row.shards) * density), rng)
	# the light pop
	for l in _lights:
		if not l.alive:
			l.alive = true
			l.start = _clock
			l.life = 0.15
			l.energy = float(row.light)
			var ol: OmniLight3D = l.light
			ol.light_color = FIRE.body
			ol.omni_range = float(row.light_r) * scale_r
			ol.global_position = at
			ol.visible = true
			break
	for id in hit_ids: _flash_enemy(String(id))
	hitstop(int(row.hitstop_ms))
	shake(float(row.shake))
	# layer 5: smoke puff, smoke chunks, embers
	flip("smoke_puff", at + Vector3(0, -0.2, 0), float(row.smoke) * scale_r, false)
	_burst("chunks", at, int(float(row.chunks) * density), rng)
	_burst("embers", at, int(float(row.embers) * density), rng)
	_count("aftermath")

## A shot that fizzled without contact.
func fizzle(shot: Dictionary) -> void:
	_end_travel(int(shot.id))

func _flash_enemy(id: String) -> void:
	var e: Node3D = world.enemies.get(id)
	if e == null: return
	var meshes: Array = e.get_meta("retro_meshes", [])
	if meshes.is_empty():
		var root: Node = e.get("model") if e.get("model") != null else e
		meshes = root.find_children("*", "MeshInstance3D", true, false)
		e.set_meta("retro_meshes", meshes)
	for m in meshes: if is_instance_valid(m): (m as MeshInstance3D).material_overlay = _flash_mat
	_hit_flash.append([meshes, _clock + 0.06])
	_count("hit_flash")

## Hitstop: the world freezes for `ms` of real time (presentation's cue; the simulation clock just slows).
func hitstop(ms: int) -> void:
	if ms <= 0: return
	_count("hitstop")
	_hitstop_until_us = maxi(_hitstop_until_us, Time.get_ticks_usec() + ms * 1000)
	Engine.time_scale = 0.05

## A shockwave ring growing to `radius` over `life` s (stepped), in `pal`. `shape`: "round" (16 sides),
## "square" (INT's integer bracket), "heavy" (10 thick sides: DOUBLE); camera-facing unless `basis`
## is given (a flat ring in that basis, e.g. COUT's scan line round an enemy).
func ring_pop(at: Vector3, radius: float, life := 0.32, pal := FIRE, shape := "round", basis = null, grow := true) -> void:
	if not _kit.has("ring_" + shape):
		match shape:
			"square": _kit["ring_" + shape] = _ring_mesh(4, 0.86)
			"heavy": _kit["ring_" + shape] = _ring_mesh(10, 0.72)
			_: _kit["ring_" + shape] = _ring_mesh(16, 0.9)
	for r in _rings:
		if not r.alive and r != (_charge.get("ring", {}) if not _charge.is_empty() else {}):
			r.alive = true
			r.start = _clock
			r.life = life
			r.r = radius
			r.pal = pal
			r.grow = grow
			r.node.mesh = _kit["ring_" + shape]
			var flat: bool = basis != null
			(r.mat as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED if flat else BaseMaterial3D.BILLBOARD_ENABLED
			r.node.global_transform = Transform3D(basis if flat else Basis.IDENTITY, at)
			r.node.visible = true
			return

## A short light flash (`life` s) of `color`.
func light_pop(at: Vector3, energy: float, reach: float, color: Color, life := 0.15) -> void:
	for l in _lights:
		if not l.alive:
			l.alive = true
			l.start = _clock
			l.life = life
			l.energy = energy
			var ol: OmniLight3D = l.light
			ol.light_color = color
			ol.omni_range = reach
			ol.global_position = at
			ol.visible = true
			return

## Shards / embers / chunks at `at` (seeded), scaled by the quality density.
## `size` scales each piece (0.25 for bursts at the wand tip, a metre from the eye).
func burst(kind: String, at: Vector3, n: int, seed: int, pal := FIRE, speed := 1.0, size := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_burst(kind, at, maxi(1, int(float(n) * density)), rng, pal, speed, size)

func flash_enemy(id: String) -> void:
	_flash_enemy(id)

func tip() -> Vector3:
	return _tip()

func clock() -> float:
	return _clock

## A shake of `trauma` easing out over `seconds` (the render camera only; Settings > Screen shake).
func shake_for(trauma: float, seconds: float) -> void:
	var lofi = world.get("lofi")
	if lofi != null and lofi.has_method("add_shake"): lofi.add_shake(trauma, seconds)

func shake(strength: float) -> void:
	var lofi = world.get("lofi")
	if lofi != null and lofi.has_method("add_kick"): lofi.add_kick(-strength, (randf() - 0.5) * strength)

func reset() -> void:
	for f in _flips: _stop_flip(f)
	for r in _rings:
		r.alive = false
		r.node.visible = false
	for l in _lights:
		l.alive = false
		l.light.visible = false
	for b in _bursts:
		b.alive = false
		b.mmi.visible = false
	for id in _shots.keys(): _end_travel(int(id))
	_charge = {}
	_hitstop_until_us = 0
	Engine.time_scale = 1.0
	_fov = 0.0
	if code: code.reset()

# ---- every frame --------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _hitstop_until_us > 0 and Time.get_ticks_usec() >= _hitstop_until_us:
		_hitstop_until_us = 0
		Engine.time_scale = 1.0
	var dt := delta / maxf(Engine.time_scale, 0.0001) if _hitstop_until_us > 0 else delta # the effects run on real time
	if _hitstop_until_us > 0: dt *= 0.15 # mostly frozen with the world
	_clock += dt
	for f in _flips:
		if not f.alive: continue
		if f.follow is Callable and (f.follow as Callable).is_valid(): f.node.global_position = (f.follow as Callable).call()
		var sh: Dictionary = _sheets[f.sheet]
		var age: float = _clock - float(f.start)
		if age >= float(f.life):
			if f.get("white", false):
				(f.mat as StandardMaterial3D).albedo_color = Color.WHITE
				f.white = false
			_stop_flip(f)
			continue
		_set_frame(f, int(floorf(age * float(sh.fps))))
	for r in _rings:
		if not r.alive or r.life == INF: continue
		var u: float = (_clock - float(r.start)) / float(r.life)
		if u >= 1.0:
			r.alive = false
			r.node.visible = false
			continue
		var us := floorf(u * 12.0) / 12.0 # stepped growth
		r.node.scale = Vector3.ONE * (lerpf(float(r.r) * 0.3, float(r.r), 1.0 - pow(1.0 - us, 3.0)) if r.get("grow", true) else float(r.r)) # from 30% of its own radius: a small ring never starts big
		var rp: Dictionary = r.get("pal", FIRE)
		(r.mat as StandardMaterial3D).albedo_color = (rp.core as Color).lerp(rp.body, us).lerp(Color.BLACK, us * us)
	for l in _lights:
		if not l.alive: continue
		var lu: float = (_clock - float(l.start)) / float(l.life)
		if lu >= 1.0:
			l.alive = false
			l.light.visible = false
		else: l.light.light_energy = float(l.energy) * (1.0 - lu)
	for b in _bursts:
		if b.alive: _tick_burst(b, dt)
	var ps = world.get("projectiles")
	for id in _shots.keys():
		var t: Dictionary = _shots[id]
		if ps != null and not ps.shots.has(t.shot):
			_end_travel(int(id)) # gone without our impact (reset, pool overflow)
			continue
		_tick_travel(t, dt)
	for h in _hit_flash.duplicate():
		if _clock >= float(h[1]):
			for m in h[0]: if is_instance_valid(m): (m as MeshInstance3D).material_overlay = null
			_hit_flash.erase(h)
	if code: code.tick(dt)
	var pl = world.get("player")
	if pl != null and "fov_punch" in pl: pl.fov_punch = (_fov if _clock < _fov_until else 0.0) + (code.squeeze if code else 0.0)
