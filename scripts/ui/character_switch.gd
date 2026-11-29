extends Node
## CH-01 stage 4 [Sir, 2026-11-29; spec: Documents/Codex/RECompile-Character-Switch-Spec.md]: the 5 s
## character switch. Not skippable; input is blocked and the game paused throughout.
##   0.0-1.4  RISE 1     first person up to an overhead view ~12 m up (ease in-out, a slight tilt), a
##                       mild shake and a low thump; the HUD fades; a whoosh swells
##   1.4-2.4  RISE 2     up to ~30 m and a short hold; the grade desaturates and cools, vignette and
##                       grain rise
##   1.8-2.4  TO THE MAP the 3D view cross-fades into the painted map (a chromatic shift at the cut):
##                       above ~30 m only the map shows, so the void never does
##   2.4-2.9  MAP        both characters' explored route trees drawn over the painting; the marker travels
##                       from the departing character's node to the arriving one's, both icons on the map; the departing world's sounds stop; the arriving world
##                       loads BEHIND the map (if that takes long, the map holds until it is ready)
##   2.9-3.6  DESCEND 1  the map zooms to the arriving node, then cross-fades back to 3D overhead at
##                       ~30 m over the arriving character's restored world
##   3.6-4.6  DESCEND 2  down to ~12 m and in; the grade warms back; a bump as it lands
##   4.6-5.0  SNAP       into first person with a small FOV punch and a weight dip; the HUD returns
## A sub-bass thump and a shake at each stage change. Everything is presentation: the switch itself is
## main.switch_character_now(), run once, while the map covers the screen.

const DURATION := 5.0
const H1 := 12.0                 # m: the first rise
const H2 := 30.0                 # m: the second rise, the hold (the map takes over above it)
const TILT := 0.22               # the overhead's lean (back along the yaw)
const BEATS := [0.0, 1.4, 2.4, 2.9, 3.6, 4.6] # stage changes: a thump and a shake each
const MAP_IN := Vector2(1.8, 2.4)              # the 3D view fades into the map over this
const MAP_OUT := Vector2(3.45, 3.8)            # and back out over this (the 3D view opens at ~21 m, the arrival in sight)
const LOAD_AT := 2.45            # the arriving world loads now (the map fully covers the screen)
const DESCEND_AT := 3.3          # the descent (and the warm-up) begins under the map's fade-out: the world comes up closing in
const CORRIDOR := Vector2(640, 1279)           # the map's clear route zone, x (map_base.png pixels)
const CAMP_PX := Vector2(960, 945)
const ROUTE_TOP_Y := 111.0       # the Heartwood (boss)
const ROUTE_START_Y := 894.0
const MAP_TEX := preload("res://assets/ui/character_switch/map_base.png")
const ICONS := {"wizard": preload("res://assets/ui/character_switch/icon_wizard.png"), "wizardess": preload("res://assets/ui/character_switch/icon_wizardess.png")}
const NODE_ATLAS := preload("res://assets/ui/character_switch/node_icons.png")
const GRADE_SHADER := """shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear;
uniform float desat = 0.0;
uniform float cool = 0.0;
uniform float vignette = 0.0;
uniform float grain = 0.0;
uniform float chroma = 0.0;
uniform float t = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 off = vec2(chroma * 0.006, 0.0);
	vec3 c = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desat);
	c = mix(c, c * vec3(0.78, 0.92, 1.18), cool);
	float d = distance(uv, vec2(0.5));
	c *= 1.0 - vignette * smoothstep(0.35, 0.8, d);
	float n = fract(sin(dot(floor(uv * 400.0) + floor(t * 24.0), vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain * 0.18;
	COLOR = vec4(c, 1.0);
}"""

var main: Node3D
var target := ""                 # the arriving character
var from_id := ""
var t := -1.0                    # seconds into the sequence (-1: idle)
var loaded := false
var cam: Camera3D                # the cinematic camera the world view mirrors meanwhile
var grade_layer: CanvasLayer
var grade: ColorRect
var map_layer: CanvasLayer
var map_root: Control
var map_rect: TextureRect
var markers: Control
var _from_pos := Vector3.ZERO
var _to_pos := Vector3.ZERO
var _fp_from: Transform3D
var _fp_to: Transform3D
var _fov_fp := 90.0
var _beat := -1
var _node_from := 0
var _node_to := 0
var _hud_was := true
var log: Array = []              # tests: [t, what]
var heights: Array = []          # tests: [t, height, map alpha] per tick

func setup(m: Node3D) -> void:
	main = m
	name = "CharacterSwitch"
	cam = Camera3D.new()
	cam.name = "SwitchCamera"
	cam.far = 120.0
	m.add_child(cam)
	grade_layer = CanvasLayer.new()
	grade_layer.layer = 4 # over the world view and its post layer, under the map
	grade_layer.visible = false
	add_child(grade_layer)
	grade = ColorRect.new()
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRADE_SHADER
	mat.shader = sh
	grade.material = mat
	grade_layer.add_child(grade)
	map_layer = CanvasLayer.new()
	map_layer.layer = 30 # over everything, the pause menu included
	map_layer.visible = false
	add_child(map_layer)
	map_root = Control.new()
	map_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_layer.add_child(map_root)
	map_rect = TextureRect.new()
	map_rect.texture = MAP_TEX
	map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_root.add_child(map_rect)
	markers = Control.new()
	markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	markers.draw.connect(_draw_markers)
	map_rect.add_child(markers)

func active() -> bool:
	return t >= 0.0

## Starts the sequence toward `id` (main.request_switch has checked the switch is allowed).
func start(id: String) -> void:
	target = id
	from_id = String(main.session.settings.character)
	t = 0.0
	loaded = false
	_beat = -1
	log = []
	heights = []
	_fov_fp = main.player.camera.fov
	_fp_from = main.player.camera.global_transform
	_from_pos = main.player.global_position
	trees = {from_id: tree_for(from_id), id: tree_for(id)}
	_node_from = int(trees[from_id].current)
	_node_to = int(trees[id].current)
	cam.global_transform = _fp_from
	cam.fov = _fov_fp
	main.lofi.source = cam
	grade_layer.visible = true
	map_layer.visible = true
	map_root.modulate.a = 0.0
	_hud_was = main.hud.visible if main.hud else true
	if main.sfx: main.sfx.start_loop("switch_whoosh", "scrape")
	log.append([0.0, "start"])

# ---- the map's nodes: both characters' explored route trees [plan-map1-branching-route §5] -----------
## Each character's tree (route_tree.gd) is fitted into the painting's corridor: the camp at CAMP_PX, the
## northmost cell at ROUTE_TOP_Y. Only explored (seen) nodes and the pathways between them are drawn, each
## character in its own tint, a little apart where the two share a cell.
const TINT := {"wizard": Color(0.98, 0.84, 0.52), "wizardess": Color(0.78, 0.66, 1.0)}
const SPREAD := {"wizard": Vector2(-7, 0), "wizardess": Vector2(7, 0)}
var trees := {}                  # character -> RouteTree (the departing one live, the arriving one from its save)

## The arriving character's tree: from its save, or a fresh one from the shared run seed (at the camp).
func tree_for(id: String) -> RefCounted:
	if id == String(main.session.settings.character) and main.route != null: return main.route
	var RT = load("res://scripts/core/route_tree.gd")
	var snap: Dictionary = main.peek_character(id)
	if snap.has("map") and snap.has("route"):
		var t: RefCounted = RT.make(int(snap.map.seed), id)
		if t.apply_state(snap.route): return t
	return RT.make(int(main.map_seed), id)

## A tree node's centre in map pixels.
func node_px(id: String, n: int) -> Vector2:
	var t: RefCounted = trees.get(id)
	if t == null: return CAMP_PX
	var north := 1
	var wide := 1
	for tt in trees.values():
		for nd in tt.nodes:
			north = maxi(north, -int(nd.cell.y))
			wide = maxi(wide, absi(int(nd.cell.x)))
	var sy := (CAMP_PX.y - ROUTE_TOP_Y) / float(north)
	var sx := minf(sy, ((CORRIDOR.y - CORRIDOR.x) * 0.5 - 40.0) / float(wide))
	var cell: Vector2i = t.node(n).cell
	return Vector2(CAMP_PX.x + cell.x * sx, CAMP_PX.y + cell.y * sy) + (SPREAD.get(id, Vector2.ZERO) if n != 0 else Vector2.ZERO)

static func node_cell(t: RefCounted, n: int) -> int: # the atlas cell: camp, pathway, field, cleared, Last Fire, boss
	var nd: Dictionary = t.node(n)
	match String(nd.kind):
		"camp": return 0
		"boss": return 5
	return 3 if bool(nd.cleared) else 2

func _draw_tree(id: String) -> void:
	var t: RefCounted = trees.get(id)
	if t == null: return
	var tint: Color = TINT.get(id, Color.WHITE)
	for nd in t.nodes:
		if not bool(nd.seen) and int(nd.id) != 0: continue
		for e in nd.exits:
			var to: Dictionary = t.node(int(e.to))
			if not bool(to.seen): continue
			markers.draw_dashed_line(node_px(id, int(nd.id)), node_px(id, int(to.id)), Color(tint, 0.9), 4.0, 10.0)
	for nd in t.nodes:
		if not bool(nd.seen) and int(nd.id) != 0: continue
		var cell := node_cell(t, int(nd.id))
		markers.draw_texture_rect_region(NODE_ATLAS, Rect2(node_px(id, int(nd.id)) - Vector2(16, 16), Vector2(32, 32)), Rect2(cell * 32, 0, 32, 32), tint.lightened(0.3))
	drawn_trees[id] = t.nodes.filter(func(nd): return bool(nd.seen) or int(nd.id) == 0).size()

var drawn_trees := {}            # tests: character -> nodes drawn

func _draw_markers() -> void:
	drawn_trees = {}
	for id in trees: _draw_tree(id)
	var from_px := node_px(from_id, _node_from)
	var to_px := node_px(target, _node_to)
	var travel := clampf((t - 2.4) / 0.5, 0.0, 1.0) # 2.4-2.9: the marker glides to the arriving node
	var here := from_px.lerp(to_px, travel)
	var ring := 1.0 + 0.15 * sin(t * 18.0)
	markers.draw_texture_rect_region(NODE_ATLAS, Rect2(here - Vector2(24, 24) * ring, Vector2(48, 48) * ring), Rect2(192, 0, 32, 32))
	markers.draw_texture_rect(ICONS[from_id], Rect2(from_px + Vector2(-72, -32), Vector2(64, 64)), false)
	markers.draw_texture_rect(ICONS[target], Rect2(to_px + Vector2(8, -32), Vector2(64, 64)), false)

# ---- the timeline -------------------------------------------------------------------------------
static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

func _overhead(pos: Vector3, yaw: float, h: float) -> Transform3D:
	var back := Vector3(sin(yaw), 0, cos(yaw)) * h * TILT # lean back along the facing
	var eye := pos + Vector3(0, h, 0) + back
	return Transform3D(Basis.looking_at(pos - eye, Vector3(-sin(yaw), 0, -cos(yaw))), eye)

func _height() -> float:
	if t < 1.4: return lerpf(0.0, H1, _ease(t / 1.4))
	if t < 2.4: return lerpf(H1, H2, _ease((t - 1.4) / 0.6))
	if t < DESCEND_AT: return H2
	if t < 4.6: return lerpf(H2, H1 * 0.15, _ease((t - DESCEND_AT) / (4.6 - DESCEND_AT)))
	return lerpf(H1 * 0.15, 0.0, _ease((t - 4.6) / 0.4))

func map_alpha() -> float:
	if t < MAP_IN.x: return 0.0
	if t < MAP_IN.y: return (t - MAP_IN.x) / (MAP_IN.y - MAP_IN.x)
	if t < MAP_OUT.x: return 1.0
	if t < MAP_OUT.y: return 1.0 - (t - MAP_OUT.x) / (MAP_OUT.y - MAP_OUT.x)
	return 0.0

## One step of the sequence (real time; main calls it every frame while active, tests drive it).
func tick(dt: float) -> void:
	if t < 0.0: return
	dt = clampf(dt, 0.0, 1.0 / 30.0) # a slow load holds the frame, never skips a beat
	# The arriving world loads behind the map, once (the map fully up); until then the clock holds there.
	if not loaded and t >= LOAD_AT and map_alpha() >= 1.0: _arrive()
	t += dt
	if not loaded and t > LOAD_AT: t = LOAD_AT
	for i in BEATS.size():
		if i > _beat and t >= float(BEATS[i]):
			_beat = i
			_thump(i)
	var h := _height()
	var after := loaded
	var pos := _to_pos if after else _from_pos
	var yaw: float = main.player.yaw
	var fp: Transform3D = _fp_to if after else _fp_from
	if after and t >= 4.6: fp = main.player.camera.global_transform
	var over := _overhead(pos, yaw, maxf(h, 0.5))
	var w := 0.0 if h <= 0.01 else clampf(h / 2.0, 0.0, 1.0) # blend first person into the overhead near the ground
	cam.global_transform = fp.interpolate_with(over, w)
	cam.fov = lerpf(_fov_fp, 70.0, clampf(h / H1, 0.0, 1.0))
	if t > 4.6 and t < 4.75: cam.fov = _fov_fp - 3.0 # the FOV punch on landing
	# The grade: out cold and grey, in warm again; the chromatic shift at the cuts.
	var cold := clampf((t - 1.4) / 1.0, 0.0, 1.0) * (1.0 - clampf((t - DESCEND_AT) / 1.0, 0.0, 1.0))
	var mat := grade.material as ShaderMaterial
	mat.set_shader_parameter("desat", 0.8 * cold)
	mat.set_shader_parameter("cool", cold)
	mat.set_shader_parameter("vignette", 0.25 + 0.55 * cold)
	mat.set_shader_parameter("grain", 0.3 + 0.7 * cold)
	var cut := maxf(1.0 - absf(t - MAP_IN.y) / 0.25, 1.0 - absf(t - MAP_OUT.y) / 0.25)
	mat.set_shader_parameter("chroma", clampf(cut, 0.0, 1.0))
	mat.set_shader_parameter("t", t)
	# The map: cross-fades in, the marker travels, it zooms to the arriving node, cross-fades out.
	var a := map_alpha()
	map_root.modulate.a = a
	var vp: Vector2 = map_root.get_viewport_rect().size if map_root.is_inside_tree() else Vector2(1280, 720)
	var cover := maxf(vp.x / 1920.0, vp.y / 1080.0)
	var zoom := 1.0 + 1.3 * _ease((t - 2.9) / 0.6) if t > 2.9 else 1.0
	var focus := node_px(target, _node_to) if t > 2.9 else Vector2(960, 540)
	var s := cover * zoom
	map_rect.size = Vector2(1920, 1080)
	map_rect.scale = Vector2.ONE * s
	var mp := vp * 0.5 - focus * s
	map_rect.position = Vector2(clampf(mp.x, vp.x - 1920.0 * s, 0.0), clampf(mp.y, vp.y - 1080.0 * s, 0.0)) # the painting always covers the screen
	markers.size = Vector2(1920, 1080)
	markers.queue_redraw()
	if main.hud: main.hud.visible = t < 0.2 or t > 4.8 # the HUD out at the start, back on landing
	var rig: Node3D = main.pcombat.rig if main.pcombat else null
	if rig: rig.visible = t < 0.15 or t > 4.8 # the held book and wand: not hanging in the overhead shots
	if main.sfx: main.sfx.set_loop_build("switch_whoosh", clampf(t / 2.4, 0.0, 1.0) * (1.0 - clampf((t - 2.9) / 2.0, 0.0, 1.0)))
	heights.append([snappedf(t, 0.001), h, a])
	if t >= DURATION: _finish()

func _arrive() -> void:
	log.append([snappedf(t, 0.001), "load (map %.2f)" % map_alpha()])
	if main.audio: # the departing world's sounds stop at the map
		main.audio.music.stop()
		main.audio.ambience.stop()
	main.switch_character_now(target)
	loaded = true
	_to_pos = main.player.global_position
	_fp_to = main.player.camera.global_transform
	main.lofi.source = cam # the restart rebuilt nothing of ours, but keep the view on the rig

func _thump(i: int) -> void:
	log.append([snappedf(t, 0.001), "beat %d" % i])
	var lofi = main.lofi
	if lofi and lofi.has_method("add_shake"): lofi.add_shake([0.12, 0.1, 0.06, 0.06, 0.1, 0.16][i], 0.25)
	if main.sfx: main.sfx.play("blast", main.player.global_position, 0.38 + 0.04 * i, -10.0) # a sub-bass thump

func _finish() -> void:
	log.append([snappedf(t, 0.001), "end"])
	t = -1.0
	main.lofi.source = main.player.camera
	grade_layer.visible = false
	map_layer.visible = false
	if main.hud: main.hud.visible = true
	if main.pcombat and main.pcombat.rig: main.pcombat.rig.visible = true
	if main.sfx: main.sfx.stop_loop("switch_whoosh", 0.3)
	if main.retro: # the weight dip: a small FOV punch as first person returns
		main.retro._fov = -2.0
		main.retro._fov_until = main.retro.clock() + 0.12
	main.end_switch_sequence()
