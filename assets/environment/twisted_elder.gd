@tool
class_name TwistedElder
extends StaticBody3D

## ENV_TREE_03 - Twisted Elder, 360° figurine traced from the concept card (Godot 4).
## Tree-only with surface-snapped vines & glowing mushrooms, and soft pixelated leaf texture.

const PPU := 130.0
const PITCH := 20.0
const ORIGIN := Vector2(478.0, 885.0)

const LOBES := [[[[382,185],[420,135],[530,99],[590,135],[642,145],[662,195],[640,235],[660,265],[590,300],[520,285],[450,300],[400,250]],0.05,0.85,0.56],[[[262,238],[292,192],[345,178],[385,175],[440,210],[480,255],[470,305],[430,320],[390,310],[345,325],[300,305],[270,285]],0.35,0.65,0.38],[[[545,292],[585,245],[640,225],[725,242],[752,262],[775,310],[740,350],[690,355],[640,382],[590,370],[560,340]],0.4,0.65,0.4],[[[350,200],[500,170],[640,200],[660,300],[560,350],[430,330],[340,290]],-0.8,0.55,0.2],[[[66,437],[95,385],[125,370],[122,335],[160,320],[220,292],[290,305],[325,365],[362,372],[382,420],[340,450],[300,445],[270,480],[215,465],[160,495],[130,470],[90,465]],0.85,1.0,0.46],[[[575,478],[590,445],[635,430],[660,400],[760,378],[790,400],[825,408],[830,445],[870,465],[862,520],[825,545],[780,548],[750,525],[700,540],[660,525],[640,500],[600,505]],-0.75,1.0,0.42]]
const BACK_LOBES := [[[[390,250],[430,190],[520,175],[600,220],[590,300],[500,330],[420,310]],-1.35,0.85,0.34],[[[130,390],[190,340],[290,340],[340,400],[300,450],[190,455]],-0.9,0.75,0.3],[[[630,460],[690,410],[790,420],[830,480],[780,525],[680,520]],-0.9,0.7,0.28]]
const TUFTS := [[0,378,182,370,142],[0,370,188,336,157],[0,385,182,398,150],[2,732,258,742,225],[2,742,265,778,250],[4,160,338,153,298],[4,152,342,122,316],[4,165,335,185,310],[4,155,470,142,502],[5,788,420,822,392],[5,795,430,832,425],[5,762,535,782,575]]
const MOTES := [[320,226,1,8],[538,204,0,6],[560,216,0,6],[448,265,1,5],[673,299,2,7],[132,402,4,6],[148,415,4,6],[253,364,4,6],[704,411,5,5],[771,450,5,6],[792,501,5,5],[813,488,5,6]]
const TUBES := [[[478,905,0,70],[490,830,0,55],[520,765,0,50],[540,700,0,42],[520,640,0,44],[470,595,0,45],[440,545,0,36],[455,490,0,28],[495,435,0,22],[505,375,0,18],[485,320,-0.1,13]],[[505,875,0.25,30],[470,800,0.3,22],[500,720,0.38,18],[480,650,0.3,18],[430,590,0.25,16],[420,535,0.1,11],[440,480,0,7]],[[450,590,0,32],[390,540,0.25,28],[320,515,0.55,22],[260,500,0.75,16],[215,465,0.85,9],[180,440,0.9,4]],[[345,520,0.45,14],[305,478,0.6,11],[288,435,0.65,7]],[[515,640,0,34],[560,575,-0.15,26],[630,558,-0.4,18],[690,548,-0.6,12],[735,515,-0.7,5]],[[625,558,-0.4,11],[650,520,-0.55,8],[658,500,-0.6,4]],[[495,440,0,18],[560,405,0.1,14],[600,378,0.2,10],[625,340,0.2,5]],[[462,470,-0.05,18],[425,405,0,14],[392,370,0,10],[388,322,0,5]],[[505,385,0,10],[535,345,0.1,7],[560,310,0.1,3]],[[455,500,-0.1,18],[465,420,-0.6,14],[478,340,-1.0,10],[490,270,-1.3,6]],[[400,545,0,14],[330,500,-0.35,10],[260,440,-0.8,6],[235,400,-0.9,3]],[[570,565,0.05,14],[640,530,-0.35,10],[720,480,-0.85,5]]]
const ROOTS := [[[485,825,0.65,40],[420,850,0.28,28],[345,858,0.14,18],[240,874,0,3]],[[478,830,0.6,40],[425,870,0.25,27],[375,895,0.12,16],[322,924,0,3]],[[500,830,0.6,36],[522,870,0.22,24],[560,890,0.12,15],[612,918,0,3]],[[510,825,0.55,32],[560,848,0.22,20],[620,858,0.1,13],[682,872,0,3]],[[480,835,0.55,28],[450,882,0.18,18],[420,925,0,3]],[[480,832,0.6,34],[450,842,0.22,22],[415,826,0.1,13],[382,814,0,3]],[[490,832,0.6,34],[525,838,0.22,22],[560,822,0.1,13],[592,812,0,3]],[[480,830,0.6,30],[482,826,0.25,18],[476,806,0.08,9],[470,794,0,3]]]
const VINES := [[[420,440,0.3,5],[432,495,0.45,6],[452,540,0.55,6],[425,590,0.6,6],[438,640,0.5,3]],[[385,776,0.6,4],[440,768,0.62,6],[500,748,0.66,6],[548,708,0.6,6],[575,665,0.5,5],[592,640,0.3,3]],[[208,462,0.85,5],[230,545,0.85,6],[265,572,0.85,6],[302,556,0.85,6],[325,505,0.85,6],[350,492,0.85,4]],[[495,432,0.3,5],[515,465,0.4,6],[535,470,0.45,6],[556,445,0.45,5],[568,400,0.4,4],[578,345,0.3,3]],[[660,550,-0.55,5],[678,598,-0.4,6],[708,610,-0.35,6],[728,590,-0.4,5],[745,545,-0.55,4]],[[186,490,0.6,3],[190,558,0.6,3]],[[438,640,0.5,4],[478,655,-0.15,5],[525,645,-0.48,5],[565,640,-0.15,5],[575,665,0.5,4]],[[386,776,0.6,3],[445,745,-0.15,4],[505,735,-0.62,5],[560,715,-0.3,4],[592,642,0.3,3]]]
const IVY := [[412,632,0.6],[449,598,0.68],[424,566,0.66],[446,553,0.66],[397,772,0.68],[432,792,0.72],[470,766,0.74],[531,698,0.7],[557,724,0.66],[522,750,0.7],[540,786,0.62],[597,648,0.4],[576,802,0.4],[482,662,-0.3],[530,650,-0.55],[470,745,-0.45],[510,740,-0.7],[545,724,-0.55]]
const MUSHROOMS := [[441,722,0.75,31],[588,741,0.62,17],[478,529,0.55,13],[569,543,0.12,15],[520,770,-0.66,22],[462,610,-0.55,14]]

const INK := Color("#14100c")
const DARK_TEAL := Color("#1c3e34")
const WEATHERED_ELDER := Color("#34261c")
const FUNGAL_AMBER := Color("#c47f24")
const FOLIAGE_RAMP: Array[Color] = [Color("#132b29"), Color("#1c3e37"), Color("#275247"), Color("#366654"), Color("#497d64"), Color("#629676")]
const BARK_RAMP: Array[Color] = [Color("#21160f"), Color("#342318"), Color("#4d3523"), Color("#694930"), Color("#876645")]
const MOSS_RAMP: Array[Color] = [Color("#243620"), Color("#3b522b"), Color("#546b37"), Color("#708546")]
const IVY_RAMP: Array[Color] = [Color("#204236"), Color("#315e49"), Color("#477a5e"), Color("#5f9471")]
const STEM_RAMP: Array[Color] = [Color("#b39057"), Color("#f2deab")]

## Soft pixelated low-poly shading that keeps the figurine evenly lit from all 360 angles.
const FIGURINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float pixel_density = 18.0;
uniform float brightness = 1.15;

varying vec3 v_pos;
varying vec3 v_norm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float smooth_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0,0,0)), hash3(i + vec3(1,0,0)), f.x),
			mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x),
			mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x), f.y),
		f.z
	);
}

void vertex() {
	v_pos = VERTEX;
	v_norm = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(v_norm);
	float lit = dot(n, normalize(vec3(-0.45, 0.65, 0.6)));

	// Soft 3D pixel-snapped texel mottling
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float tex = smooth_noise(q_pos * 2.6) * 0.65 + smooth_noise(q_pos * 5.4) * 0.35;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(0.80, 1.24, q_tex);

	vec3 s = clamp(COLOR.rgb * clamp(1.0 + (lit - 0.55) * 0.70, 0.62, 1.38) * tex_shade * brightness, 0.0, 1.0);
	ALBEDO = mix(pow((s + vec3(0.055)) / 1.055, vec3(2.4)), s / 12.92, lessThan(s, vec3(0.04045)));
}
"""

const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 tint : source_color;
uniform float strength = 0.5;
uniform float phase = 0.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= s;
}

void fragment() {
	float d = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = d * d * strength * (0.85 + 0.15 * sin(TIME * 2.0 + phase));
}
"""

@export var tree_seed: int = 303:
	set(v):
		tree_seed = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var tree_scale: float = 1.0:
	set(v):
		tree_scale = v
		_rebuild()
@export_range(6.0, 32.0, 1.0) var pixel_density: float = 18.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.15:
	set(v):
		brightness = v
		_rebuild()
@export var mushroom_color: Color = FUNGAL_AMBER:
	set(v):
		mushroom_color = v
		_rebuild()
@export_range(0.0, 2.0, 0.05) var mushroom_glow: float = 0.45:
	set(v):
		mushroom_glow = v
		_rebuild()
@export_range(0.0, 0.06, 0.002) var outline_width: float = 0.0:
	set(v):
		outline_width = v
		_rebuild()
@export var auto_rotate: bool = false
@export_range(-90.0, 90.0, 1.0) var turn_speed: float = 24.0
@export var studio_view: bool = false:
	set(v):
		studio_view = v
		_rebuild()

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _line: SurfaceTool
var _model: Node3D
var _wood_faces: Array = []
var _dragging := false
var _idle := 0.0


func _ready() -> void:
	_rebuild()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not studio_view or not is_instance_valid(_model):
		return
	_idle = maxf(_idle - delta, 0.0)
	if auto_rotate and not _dragging and _idle == 0.0:
		_model.rotate_y(deg_to_rad(turn_speed) * delta)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not studio_view or not is_instance_valid(_model):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_idle = 3.0
		if event.double_click:
			_model.rotation.y = 0.0
	elif event is InputEventMouseMotion and _dragging:
		_model.rotate_y(event.relative.x * 0.01)
		_idle = 3.0


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()
	_dragging = false
	_idle = 2.0
	_rng.seed = tree_seed
	_wood_faces = []

	_model = Node3D.new()
	_model.name = "_Gen_Elder"
	_model.scale = Vector3.ONE * tree_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_TrunkCollider"
	var shape := CylinderShape3D.new()
	shape.radius = 0.5 * tree_scale
	shape.height = 2.8 * tree_scale
	col.shape = shape
	col.position.y = 1.4 * tree_scale
	add_child(col)

	if studio_view:
		_add_studio()


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Build wood trunk, branches & roots FIRST so vines and mushrooms snap directly onto bark
	for tube in TUBES:
		_add_tube(tube, BARK_RAMP, 1.0, true)
	for root in ROOTS:
		var ctrl: Array = []
		for p in root:
			var up: float = (ORIGIN.y - float(p[1])) / PPU
			var z: float = (float(p[2]) * cos(deg_to_rad(PITCH)) - up) / sin(deg_to_rad(PITCH))
			ctrl.append([p[0], p[1], z, p[3]])
		_add_tube(ctrl, BARK_RAMP, 1.0, true)

	# 2. Canopy clumps (soft pixelated texel shading handles the leaf texture cleanly)
	var fronts: Array = []
	for lobe in LOBES:
		fronts.append(_add_lobe(lobe))
	for lobe in BACK_LOBES:
		_add_lobe(lobe)

	for clump in fronts:
		for i in 7:
			var f: Array = clump[_rng.randi_range(0, clump.size() - 1)]
			var at: Vector3 = (f[0] + f[1] + f[2]) / 3.0
			if f[3].z < 0.3:
				_add_cap(at + f[3] * 0.03, 0.04, 0.025, Color("#c99a52"), Color("#a87a38"), 0.3)
	for t in TUFTS:
		var lobe: Array = LOBES[int(t[0])]
		var base := Vector2(t[1], t[2])
		var dir := Vector2(t[3], t[4]) - base
		for turn in [-0.7, 0.0, 0.7]:
			var tip: Vector2 = base + dir.rotated(turn) * (1.0 if turn == 0.0 else 0.75)
			_add_blade(base, tip, float(lobe[1]), 9.0, _ramp(FOLIAGE_RAMP, float(lobe[3]) + 0.1), 0.7)
	for m in MOTES:
		var z := _surface_z(fronts[int(m[2])], Vector2(m[0], m[1]), float(LOBES[int(m[2])][1]))
		_add_cap(_w(m[0], m[1], z + 0.05), float(m[3]) / PPU, float(m[3]) * 0.6 / PPU, Color("#c99a52"), Color("#a87a38"), 0.3)

	# 3. Surface-snapped vines, ivy, moss tufts & glowing mushrooms
	for v_idx in VINES.size():
		var vine: Array = VINES[v_idx]
		var snapped_vine: Array = []
		var lowest_pt := Vector3(0.0, INF, 0.0)
		for row in vine:
			var wp: Vector3 = _w(float(row[0]), float(row[1]), float(row[2]))
			var hit: Dictionary = _snap_to_wood(wp, 0.028)
			var sp: Vector3 = hit["pos"]
			if sp.y < lowest_pt.y:
				lowest_pt = sp
			var card_p: Vector2 = _unw(sp)
			snapped_vine.append([card_p.x, card_p.y, sp.z, float(row[3])])
		_add_tube(snapped_vine, MOSS_RAMP, 0.5, false)

		# Hang moss tufts directly from the lowest snapped point of the 3 branch U-vines
		if v_idx in [2, 3, 4]:
			var dip_card := _unw(lowest_pt)
			for k: int in range(-2, 3):
				var off_x: float = float(k) * 4.5
				var drop: float = (26.0 - absf(float(k)) * 5.5) * _rng.randf_range(0.85, 1.15)
				_add_blade(
					dip_card + Vector2(off_x, 0.0),
					dip_card + Vector2(off_x * 1.1, drop),
					lowest_pt.z + _rng.randf_range(-0.03, 0.03),
					4.0,
					_ramp(MOSS_RAMP, _rng.randf_range(0.35, 0.85)),
					0.45
				)

	for leaf in IVY:
		var wp: Vector3 = _w(float(leaf[0]), float(leaf[1]), float(leaf[2]))
		var hit: Dictionary = _snap_to_wood(wp, 0.032)
		_add_ivy_3d(hit["pos"], hit["normal"])

	for m in MUSHROOMS:
		_add_mushroom(float(m[0]), float(m[1]), float(m[2]), float(m[3]))

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = FIGURINE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = INK
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_ElderMesh"
	inst.mesh = mesh
	_model.add_child(inst)


func _add_studio() -> void:
	var p := deg_to_rad(PITCH)
	var cam := Camera3D.new()
	cam.name = "_Gen_Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var up := (ORIGIN.y - 520.0) / PPU * tree_scale
	cam.position = Vector3(0.0, cos(p), -sin(p)) * up + Vector3(0.0, sin(p), cos(p)) * 30.0
	cam.rotation.x = -p
	cam.size = 920.0 / PPU * tree_scale
	add_child(cam)
	cam.current = true


# --- geometry & surface snapping -----------------------------------------

func _w(px: float, py: float, z: float) -> Vector3:
	var p := deg_to_rad(PITCH)
	return Vector3((px - ORIGIN.x) / PPU, ((ORIGIN.y - py) / PPU + z * sin(p)) / cos(p), z)


func _unw(pos: Vector3) -> Vector2:
	var p := deg_to_rad(PITCH)
	var px: float = pos.x * PPU + ORIGIN.x
	var py: float = ORIGIN.y - (pos.y * cos(p) - pos.z * sin(p)) * PPU
	return Vector2(px, py)


## Snaps a 3D point onto the nearest point on the wood mesh + outward surface normal.
func _snap_to_wood(target: Vector3, outward_offset: float) -> Dictionary:
	var best_pt := target
	var best_n := Vector3(0.0, 0.0, 1.0 if target.z >= 0.0 else -1.0)
	var best_d2 := INF
	for f: Array in _wood_faces:
		var cp: Vector3 = Geometry3D.get_closest_point_to_segment(target, f[0], f[1])
		var cp2: Vector3 = Geometry3D.get_closest_point_to_segment(target, f[1], f[2])
		var cp3: Vector3 = Geometry3D.get_closest_point_to_segment(target, f[2], f[0])
		var cent: Vector3 = (f[0] + f[1] + f[2]) / 3.0
		for cand: Vector3 in [cp, cp2, cp3, cent]:
			var d2: float = target.distance_squared_to(cand)
			if d2 < best_d2:
				best_d2 = d2
				best_pt = cand
				best_n = f[3]
	return {"pos": best_pt + best_n.normalized() * outward_offset, "normal": best_n.normalized()}


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _emit(faces: Array, colors: Array, ink: float = 1.0) -> void:
	var smooth := {}
	for f in faces:
		for k in 3:
			var key: Vector3 = f[k].snapped(Vector3.ONE * 0.001)
			smooth[key] = smooth.get(key, Vector3.ZERO) + f[3]
	for i in faces.size():
		var f: Array = faces[i]
		for k in 3:
			_st.set_normal(f[3])
			_st.set_color(colors[i])
			_st.add_vertex(f[k])
		if outline_width > 0.0:
			for k in 3:
				var n: Vector3 = smooth[f[k].snapped(Vector3.ONE * 0.001)]
				_line.add_vertex(f[k] + n.normalized() * outline_width * ink)


func _reach(pts: Array, from: Vector2, dir: Vector2) -> float:
	var best := 0.0
	for i in pts.size():
		var j := (i + 1) % pts.size()
		var hit = Geometry2D.segment_intersects_segment(from, from + dir * 2000.0,
			Vector2(pts[i][0], pts[i][1]), Vector2(pts[j][0], pts[j][1]))
		if hit != null:
			best = maxf(best, from.distance_to(hit))
	return best


func _ico() -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = []
	for p in [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]:
		v.append(Vector3(p[0], p[1], p[2]).normalized())
	var tris: Array = []
	for f in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var a: Vector3 = v[f[0]]
		var b: Vector3 = v[f[1]]
		var c: Vector3 = v[f[2]]
		var ab := (a + b).normalized()
		var bc := (b + c).normalized()
		var ca := (c + a).normalized()
		tris.append_array([[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]])
	return tris


func _add_lobe(lobe: Array) -> Array:
	var pts: Array = lobe[0]
	var z: float = lobe[1]
	var depth: float = lobe[2]
	var tone: float = lobe[3]
	var mid := Vector2.ZERO
	for q in pts:
		mid += Vector2(q[0], q[1])
	mid /= pts.size()
	var centre := _w(mid.x, mid.y, z)
	var cache := {}
	var faces: Array = []
	var colors: Array = []
	for tri in _ico():
		var v: Array[Vector3] = []
		var height := 0.0
		for u: Vector3 in tri:
			var key := u.snapped(Vector3.ONE * 0.001)
			if not cache.has(key):
				var screen := Vector2(u.x, -u.y)
				var flat := screen.length()
				var at := mid
				if flat > 0.001:
					at += screen / flat * _reach(pts, mid, screen / flat) * flat * _rng.randf_range(0.93, 1.1)
				cache[key] = _w(at.x, at.y, z + u.z * depth * _rng.randf_range(0.88, 1.12))
			v.append(cache[key])
			height += u.y / 3.0
		faces.append(_face(v[0], v[1], v[2], centre))
		colors.append(_ramp(FOLIAGE_RAMP, tone + height * 0.14 + _rng.randf_range(-0.13, 0.13)))
	_emit(faces, colors)
	return faces


func _surface_z(faces: Array, at: Vector2, fallback: float) -> float:
	var best := fallback
	var ray := _w(at.x, at.y, 0.0)
	var view := Vector3(0.0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH)))
	for f in faces:
		var hit = Geometry3D.ray_intersects_triangle(ray + view * 20.0, -view, f[0], f[1], f[2])
		if hit != null:
			best = maxf(best, hit.z)
	return best


func _add_blade(from: Vector2, to: Vector2, z: float, half: float, color: Color, ink: float) -> void:
	var dir := to - from
	var side := Vector2(-dir.y, dir.x).normalized() * half
	var m := from + dir * 0.4
	var a := _w(from.x, from.y, z)
	var t := _w(to.x, to.y, z)
	var l := _w(m.x + side.x, m.y + side.y, z)
	var r := _w(m.x - side.x, m.y - side.y, z)
	var centre := _w(m.x, m.y, z)
	var faces: Array = []
	var colors: Array = []
	for peak in [_w(m.x, m.y, z + 0.05), _w(m.x, m.y, z - 0.05)]:
		for edge in [[a, l], [l, t], [t, r], [r, a]]:
			faces.append(_face(edge[0], edge[1], peak, centre))
			colors.append(color.lightened(0.1) if edge[0] == a or edge[1] == a else color.darkened(0.15))
	_emit(faces, colors, ink)


## Three-pointed ivy leaf oriented flat against the 3D wood surface normal.
func _add_ivy_3d(pos: Vector3, out_n: Vector3) -> void:
	var up_ref := Vector3.UP if absf(out_n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var side := out_n.cross(up_ref).normalized()
	var down := -side.cross(out_n).normalized()
	var col := _ramp(IVY_RAMP, _rng.randf_range(0.25, 0.85))
	var turn := _rng.randf_range(-0.5, 0.5)
	var faces: Array = []
	var colors: Array = []

	for angle_off: float in [0.0, -1.15, 1.15]:
		var lobe_dir := (down * cos(angle_off + turn) + side * sin(angle_off + turn) + out_n * 0.15).normalized()
		var tip := pos + lobe_dir * 0.14
		var mid := pos + lobe_dir * 0.06
		var w := side.cross(out_n).cross(lobe_dir).normalized() * 0.045
		var ridge := mid + out_n * 0.02
		faces.append(_face(pos, mid + w, ridge, pos - out_n))
		colors.append(col.lightened(0.10))
		faces.append(_face(mid + w, tip, ridge, pos - out_n))
		colors.append(col)
		faces.append(_face(tip, mid - w, ridge, pos - out_n))
		colors.append(col.darkened(0.12))
		faces.append(_face(mid - w, pos, ridge, pos - out_n))
		colors.append(col)
	_emit(faces, colors, 0.45)


func _add_tube(ctrl: Array, ramp: Array[Color], ink: float, record_wood: bool = false) -> void:
	var rows := _smooth(ctrl, 3)
	var mids: Array[Vector3] = []
	for row in rows:
		mids.append(_w(row[0], row[1], row[2]))
	var rings: Array = []
	for i in rows.size():
		var fwd := (mids[mini(i + 1, rows.size() - 1)] - mids[maxi(i - 1, 0)]).normalized()
		var right := fwd.cross(Vector3.BACK).normalized()
		var front := right.cross(fwd).normalized()
		var ring: Array[Vector3] = []
		for s in 8:
			var a := TAU * s / 8.0 + i * 0.2
			var flute := 1.14 if s % 2 == 0 else 0.86
			ring.append(mids[i] + (right * cos(a) + front * sin(a)) * rows[i][3] / PPU * flute)
		rings.append(ring)
	var faces: Array = []
	var colors: Array = []
	for i in rings.size() - 1:
		var centre := (mids[i] + mids[i + 1]) * 0.5
		for s in 8:
			var t := (s + 1) % 8
			for tri in [[rings[i][s], rings[i][t], rings[i + 1][t]], [rings[i][s], rings[i + 1][t], rings[i + 1][s]]]:
				var f := _face(tri[0], tri[1], tri[2], centre)
				var shade := 0.45 + (0.18 if s % 2 == 0 else -0.1) + _rng.randf_range(-0.07, 0.07)
				faces.append(f)
				colors.append(_ramp(ramp, shade))
	if record_wood:
		_wood_faces.append_array(faces)
	_emit(faces, colors, ink)


func _smooth(rows: Array, steps: int) -> Array:
	var out: Array = []
	for i in rows.size() - 1:
		for s in steps:
			var row: Array = []
			for k in 4:
				row.append(cubic_interpolate(float(rows[i][k]), float(rows[i + 1][k]),
					float(rows[maxi(i - 1, 0)][k]), float(rows[mini(i + 2, rows.size() - 1)][k]), float(s) / steps))
			out.append(row)
	out.append(rows[-1])
	return out


func _add_cap(at: Vector3, radius: float, height: float, top: Color, under: Color, ink: float) -> void:
	var faces: Array = []
	var colors: Array = []
	for i in 8:
		var a := at + Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0)) * radius
		var b := at + Vector3(cos(TAU * (i + 1) / 8.0), 0.0, sin(TAU * (i + 1) / 8.0)) * radius
		var f := _face(a, b, at + Vector3(0, height, 0), at)
		faces.append(f)
		colors.append(top)
		faces.append(_face(a, b, at - Vector3(0, height * 0.35, 0), at))
		colors.append(under)
	_emit(faces, colors, ink)


func _add_mushroom(px: float, py: float, z: float, size: float) -> void:
	var raw_pos := _w(px, py, z)
	var hit: Dictionary = _snap_to_wood(raw_pos, 0.0)
	var surf_p: Vector3 = hit["pos"]
	var out_n: Vector3 = hit["normal"]

	var root_in := surf_p - out_n * (size * 0.45 / PPU)
	var mid_out := surf_p + out_n * (size * 0.55 / PPU) + Vector3(0.0, size * 0.20 / PPU, 0.0)
	var cap_pos := surf_p + out_n * (size * 0.85 / PPU) + Vector3(0.0, size * 0.65 / PPU, 0.0)

	var c0 := _unw(root_in)
	var c1 := _unw(mid_out)
	var c2 := _unw(cap_pos)
	_add_tube([
		[c0.x, c0.y, root_in.z, size * 0.28],
		[c1.x, c1.y, mid_out.z, size * 0.26],
		[c2.x, c2.y, cap_pos.z, size * 0.20],
	], STEM_RAMP, 0.5, false)

	_add_cap(cap_pos, size / PPU, size * 0.75 / PPU, mushroom_color, Color("#efd9a2"), 0.7)

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 4.5 / PPU
	var shader := Shader.new()
	shader.code = HALO_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", mushroom_color)
	mat.set_shader_parameter("strength", mushroom_glow)
	mat.set_shader_parameter("phase", _rng.randf_range(0.0, TAU))
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.material_override = mat
	halo.position = cap_pos + out_n * 0.06
	_model.add_child(halo)
