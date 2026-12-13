@tool
class_name ArcaneWillow
extends StaticBody3D

## ENV_TREE_02 - Arcane Willow (Godot 4)
## Back-to-back 3D layout traced from the concept card; tree-only with
## glowing hanging leaves, soft-pixelated shading, and wind sway.

const PPU := 130.0
const PITCH := 22.0
const ORIGIN := Vector2(448.0, 945.0)

const LOBES := [[[[545,292],[600,270],[650,285],[712,345],[722,385],[690,370],[660,420],[600,400],[560,370]],-0.7,0.55,0.28],[[[198,345],[215,312],[265,270],[318,262],[340,330],[320,420],[270,440],[240,400],[205,388]],-0.6,0.55,0.34],[[[300,330],[420,300],[520,330],[540,420],[480,470],[440,400],[400,410],[350,450],[300,420]],-0.8,0.5,0.14],[[[275,325],[292,285],[335,232],[390,205],[465,207],[520,240],[552,290],[548,345],[510,330],[495,400],[455,385],[420,440],[380,400],[345,455],[305,425],[270,400]],0.1,0.9,0.62],[[[82,585],[92,490],[125,430],[165,397],[225,395],[285,440],[305,500],[297,560],[270,540],[250,590],[215,555],[185,610],[150,560],[115,600],[105,540]],0.45,0.75,0.5],[[[668,450],[720,430],[775,455],[808,515],[828,600],[795,575],[775,640],[745,590],[720,625],[695,560],[660,540]],0.15,0.7,0.3],[[[475,455],[490,405],[530,362],[580,352],[640,378],[668,430],[675,510],[655,490],[640,545],[605,500],[575,530],[540,480],[510,520],[490,495]],0.75,0.7,0.6]]
const STRANDS := [[[[112,520],[108,620],[108,715]],0.6,20,0.4,1],[[[140,500],[140,570],[140,628]],0.9,18,0.48,1],[[[175,510],[182,640],[188,720],[183,800]],0.8,26,0.45,1],[[[248,500],[250,560],[244,615]],0.75,22,0.42,1],[[[200,520],[205,600],[210,660]],0.0,20,0.16,0],[[[285,450],[296,530],[300,570]],0.2,18,0.3,0],[[[312,330],[310,420],[314,478]],1.05,24,0.66,1],[[[362,320],[356,450],[355,520],[362,572]],1.15,30,0.62,1],[[[405,330],[402,420],[392,490]],0.8,22,0.44,0],[[[448,300],[452,400],[440,460]],0.9,24,0.52,0],[[[478,255],[482,310],[479,345]],1.15,18,0.5,2],[[[330,560],[335,700],[338,770]],-0.7,18,0.04,0],[[[532,470],[534,560],[532,622]],1.3,22,0.5,2],[[[588,450],[588,600],[580,665],[583,710]],1.45,30,0.6,1],[[[630,440],[634,500],[636,515]],1.4,18,0.55,1],[[[525,520],[535,640],[540,710]],-0.5,20,0.08,0],[[[660,480],[655,580],[650,640]],0.5,20,0.24,0],[[[705,500],[708,630],[706,695]],0.7,22,0.32,2],[[[752,480],[760,510],[764,560]],0.95,22,0.42,2],[[[745,560],[752,680],[740,760],[746,808]],0.75,27,0.3,2],[[[790,540],[795,650],[794,718]],0.45,20,0.24,1],[[[230,540],[228,650],[222,700]],-0.5,18,0.08,0]]
const TUBES := [[[440,905,0,52],[470,840,0.05,34],[462,790,0.1,30],[420,725,0.05,28],[418,665,0,27],[445,610,-0.05,21],[440,540,-0.1,16],[415,480,-0.1,12],[405,420,-0.1,8]],[[455,880,0.25,22],[492,820,0.3,17],[450,750,0.33,15],[405,690,0.28,13],[415,630,0.2,10],[450,575,0.1,7]],[[420,870,0.1,18],[450,815,0.3,12],[490,770,0.3,11],[455,700,0.25,9],[430,650,0.2,7]],[[415,690,0,20],[370,640,0.1,15],[320,615,0.2,11],[290,560,0.3,8],[230,500,0.4,5]],[[440,650,0,18],[480,605,0.2,13],[540,585,0.4,10],[610,560,0.6,7],[660,520,0.6,4]],[[445,610,-0.1,14],[430,550,0.1,10],[440,500,0.3,7],[470,430,0.4,4]],[[520,590,0.3,6],[575,620,0.1,5],[660,600,0.2,4],[740,520,0.3,3]]]
const ROOTS := [[[440,845,0.55,32],[410,900,0.22,22],[350,915,0.08,15],[288,928,0,3]],[[445,850,0.55,30],[400,915,0.2,19],[370,945,0.08,12],[335,972,0,3]],[[455,850,0.55,30],[478,915,0.2,20],[520,940,0.08,12],[558,972,0,3]],[[465,840,0.55,28],[520,900,0.2,18],[575,912,0.08,11],[635,935,0,3]],[[448,850,0.5,22],[435,920,0.15,15],[428,955,0,3]],[[430,850,0.4,18],[370,885,0.1,10],[320,880,0,3]],[[470,850,0.4,18],[540,880,0.1,10],[585,878,0,3]]]
const MOSSDRAPE := [[[212,632],[245,655],[290,650],[318,635],[306,665],[286,668],[281,715],[270,778],[262,720],[250,735],[240,690],[228,700]],[[622,615],[650,645],[675,650],[697,632],[690,668],[668,672],[662,715],[645,752],[640,690],[630,665]],[[390,440],[408,420],[412,460],[405,505],[396,470],[388,490]]]
const MOSSZ := [0.25,0.45,0.35]

const INK := Color("#120c1c")
const LEAF_RAMP: Array[Color] = [Color("#2d2659"), Color("#423378"), Color("#5d4299"), Color("#7a55bd"), Color("#9972db"), Color("#b794f2"), Color("#d2b8ff")]
const BARK_RAMP: Array[Color] = [Color("#291c30"), Color("#3f2b47"), Color("#593e61"), Color("#75537d"), Color("#946c9e")]
const GRASS_RAMP: Array[Color] = [Color("#26423e"), Color("#395c46"), Color("#547347"), Color("#748c4d")]

const FOLIAGE_SHADER := """
shader_type spatial;
render_mode %s, %s;

uniform float pixel_density = 16.0;
uniform float brightness = 1.35;
uniform float sway_speed = 1.1;
uniform float sway_amount = 0.04;
uniform vec3 cyan_glow : source_color = vec3(0.36, 0.88, 0.90);
uniform vec3 violet_glow : source_color = vec3(0.75, 0.49, 0.94);
uniform float glow_strength = 0.85;
uniform float glow_mode = 0.0; // 0.0 = none, 1.0 = violet, 2.0 = cyan
uniform bool is_ink = false;
uniform vec3 ink : source_color;

varying vec3 v_pos;
varying float v_tip;
varying float v_glow_mode;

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
	v_tip = UV.y;
	v_glow_mode = glow_mode;
	float w = v_tip * v_tip;
	VERTEX.x += sin(TIME * sway_speed + UV.x) * w * sway_amount;
	v_pos = VERTEX;
}

void fragment() {
	vec3 c = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	if (is_ink) {
		ALBEDO = ink;
	} else {
		vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
		float n = smooth_noise(q_pos * 2.2) * 0.65 + smooth_noise(q_pos * 4.5) * 0.35;
		float q_step = mix(1.0, floor(n * 6.0) / 6.0, 0.45);
		vec3 pixel_shaded = c * mix(1.05, 1.48, q_step) * brightness;

		float tip_mask = smoothstep(0.35, 1.0, v_tip);
		vec3 g_col = v_glow_mode > 1.5 ? cyan_glow : violet_glow;
		float g_amt = (v_glow_mode > 0.5) ? (tip_mask * tip_mask * glow_strength) : 0.0;
		ALBEDO = mix(pixel_shaded, g_col, g_amt * 0.45);
		EMISSION = g_col * g_amt;
	}
}
"""

@export var tree_seed: int = 202:
	set(v):
		tree_seed = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var tree_scale: float = 1.0:
	set(v):
		tree_scale = v
		_rebuild()
@export var back_to_back: bool = true:
	set(v):
		back_to_back = v
		_rebuild()
@export_range(6.0, 32.0, 1.0) var pixel_density: float = 16.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.5, 2.5, 0.05) var brightness: float = 1.35:
	set(v):
		brightness = v
		_rebuild()
@export var cyan_glow_color: Color = Color("#5ce1e6"):
	set(v):
		cyan_glow_color = v
		_rebuild()
@export var violet_glow_color: Color = Color("#c07cf0"):
	set(v):
		violet_glow_color = v
		_rebuild()
@export_range(0.0, 2.5, 0.05) var glow_strength: float = 0.85:
	set(v):
		glow_strength = v
		_rebuild()
@export_range(0.0, 3.0, 0.1) var sway_speed: float = 1.1:
	set(v):
		sway_speed = v
		_rebuild()
@export_range(0.0, 0.2, 0.005) var sway_amount: float = 0.04:
	set(v):
		sway_amount = v
		_rebuild()
@export var use_game_lighting: bool = true:
	set(v):
		use_game_lighting = v
		_rebuild()
@export_range(0.0, 0.06, 0.002) var outline_width: float = 0.0:
	set(v):
		outline_width = v
		_rebuild()
@export var studio_view: bool = false:
	set(v):
		studio_view = v
		_rebuild()

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _line: SurfaceTool
var _model: Node3D
var _sway := Vector2.ZERO
var _glow_mode: float = 0.0


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()
	_rng.seed = tree_seed

	_model = Node3D.new()
	_model.name = "_Gen_Willow"
	_model.scale = Vector3.ONE * tree_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_TrunkCollider"
	var shape := CylinderShape3D.new()
	shape.radius = 0.4 * tree_scale
	shape.height = 2.6 * tree_scale
	col.shape = shape
	col.position.y = 1.3 * tree_scale
	add_child(col)

	if studio_view:
		_add_studio()


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sway = Vector2.ZERO
	_glow_mode = 0.0

	var active_lobes: Array = LOBES.duplicate()
	var active_strands: Array = STRANDS.duplicate()
	var active_tubes: Array = TUBES.duplicate()
	var active_drapes: Array = MOSSDRAPE.duplicate()
	var active_moss_z: Array = MOSSZ.duplicate()

	if back_to_back:
		# Wrap lobes behind the crown (-Z) with subtle X centering so they stay cohesive
		for lobe in LOBES:
			var pts_out: Array = []
			for q in lobe[0]:
				var cx_shift: float = lerpf(float(q[0]), ORIGIN.x, 0.25)
				pts_out.append([cx_shift, float(q[1])])
			var back_z: float = -absf(float(lobe[1])) - 0.55
			active_lobes.append([pts_out, back_z, float(lobe[2]), float(lobe[3]) * 0.90])

		# Add back-side hanging strands beneath the back lobes
		for strand in STRANDS:
			var pts_out: Array = []
			for q in strand[0]:
				var cx_shift: float = lerpf(float(q[0]), ORIGIN.x, 0.22)
				pts_out.append([cx_shift, float(q[1])])
			var back_z: float = -absf(float(strand[1])) - 0.45
			active_strands.append([pts_out, back_z, float(strand[2]) * 0.90, float(strand[3]) * 0.90, int(strand[4])])

		# Add back-side branches behind the trunk
		for i in range(1, TUBES.size()):
			var back_tube: Array = []
			for row in TUBES[i]:
				var cx_shift: float = lerpf(float(row[0]), ORIGIN.x, 0.25)
				back_tube.append([cx_shift, float(row[1]), -absf(float(row[2])) - 0.28, float(row[3]) * 0.85])
			active_tubes.append(back_tube)

		for i in MOSSDRAPE.size():
			var drape_out: Array = []
			for q in MOSSDRAPE[i]:
				drape_out.append([lerpf(float(q[0]), ORIGIN.x, 0.25), float(q[1])])
			active_drapes.append(drape_out)
			active_moss_z.append(-absf(float(MOSSZ[i])) - 0.45)

	# Surface 0: Canopy lobes + violet/non-glowing hanging strands
	for lobe in active_lobes:
		_add_lobe(lobe)
	for strand in active_strands:
		if int(strand[4]) != 2:
			_add_strand(strand)

	var mesh := _st.commit()
	var shade_mode := "diffuse_toon, specular_disabled" if use_game_lighting else "unshaded"
	mesh.surface_set_material(0, _foliage_material(shade_mode, "cull_disabled", false, 1.0))

	# Surface 1: Cyan-glowing strands + bark, roots, and moss drapes
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sway = Vector2.ZERO
	_glow_mode = 2.0
	for strand in active_strands:
		if int(strand[4]) == 2:
			_add_strand(strand)

	_sway = Vector2.ZERO
	_glow_mode = 0.0
	for tube in active_tubes:
		_add_tube(tube)
	for root in ROOTS:
		var ctrl: Array = []
		for p in root:
			var up: float = (ORIGIN.y - p[1]) / PPU
			var z: float = (p[2] * cos(deg_to_rad(PITCH)) - up) / sin(deg_to_rad(PITCH))
			ctrl.append([p[0], p[1], z, p[3]])
		_add_tube(ctrl)
	for i in active_drapes.size():
		_add_drape(active_drapes[i], active_moss_z[i])

	_st.commit(mesh)
	mesh.surface_set_material(1, _foliage_material(shade_mode, "cull_disabled", false, 2.0))

	if outline_width > 0.0:
		_line.commit(mesh)
		mesh.surface_set_material(2 if mesh.get_surface_count() > 2 else 1, _foliage_material("unshaded", "cull_front", true, 0.0))

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_WillowMesh"
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_model.add_child(inst)


func _foliage_material(shade_mode: String, cull: String, ink: bool, mode_val: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = FOLIAGE_SHADER % [shade_mode, cull]
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("sway_amount", sway_amount)
	mat.set_shader_parameter("cyan_glow", cyan_glow_color)
	mat.set_shader_parameter("violet_glow", violet_glow_color)
	mat.set_shader_parameter("glow_strength", glow_strength)
	mat.set_shader_parameter("glow_mode", mode_val)
	mat.set_shader_parameter("is_ink", ink)
	mat.set_shader_parameter("ink", INK)
	return mat


func _add_studio() -> void:
	var p := deg_to_rad(PITCH)
	var cam := Camera3D.new()
	cam.name = "_Gen_Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var up := (ORIGIN.y - 666.5) / PPU * tree_scale
	cam.position = Vector3(0.0, cos(p), -sin(p)) * up + Vector3(0.0, sin(p), cos(p)) * 30.0
	cam.rotation.x = -p
	cam.size = 1333.0 / PPU * tree_scale
	add_child(cam)
	cam.current = true


# --- geometry ------------------------------------------------------------

func _w(px: float, py: float, z: float) -> Vector3:
	var p := deg_to_rad(PITCH)
	return Vector3((px - ORIGIN.x) / PPU, ((ORIGIN.y - py) / PPU + z * sin(p)) / cos(p), z)


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _light(n: Vector3) -> float:
	return n.dot(Vector3(-0.35, 0.75, 0.56).normalized())


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _emit(faces: Array, colors: Array, weights: Array = [], ink: float = 1.0) -> void:
	var smooth := {}
	for f in faces:
		for k in 3:
			var key: Vector3 = f[k].snapped(Vector3.ONE * 0.001)
			smooth[key] = smooth.get(key, Vector3.ZERO) + f[3]
	for i in faces.size():
		var f: Array = faces[i]
		for k in 3:
			var uv := Vector2(_sway.x, _sway.y if weights.is_empty() else weights[i][k])
			_st.set_normal(f[3])
			_st.set_color(colors[i])
			_st.set_uv(uv)
			_st.add_vertex(f[k])
		if outline_width > 0.0:
			for k in 3:
				var uv := Vector2(_sway.x, _sway.y if weights.is_empty() else weights[i][k])
				var n: Vector3 = smooth[f[k].snapped(Vector3.ONE * 0.001)]
				_line.set_uv(uv)
				_line.add_vertex(f[k] + n.normalized() * outline_width * ink)


func _add_lobe(lobe: Array) -> void:
	_glow_mode = 0.0
	var pts: Array = lobe[0]
	var z: float = lobe[1]
	var depth: float = lobe[2]
	var tone: float = lobe[3]
	var mid := Vector2.ZERO
	for q in pts:
		mid += Vector2(q[0], q[1])
	mid /= pts.size()
	var centre := _w(mid.x, mid.y, z)
	var faces: Array = []
	var front: Array = []
	for side in [1.0, -1.0]:
		var apex := _w(mid.x - 12, mid.y - 28, z + depth * side)
		var inner: Array[Vector3] = []
		for q in pts:
			var v: Vector2 = mid.lerp(Vector2(q[0], q[1]), _rng.randf_range(0.5, 0.72)) + Vector2(-4, -10)
			inner.append(_w(v.x, v.y, z + depth * side * _rng.randf_range(0.6, 0.88)))
		for i in pts.size():
			var j := (i + 1) % pts.size()
			var a := _w(pts[i][0], pts[i][1], z)
			var b := _w(pts[j][0], pts[j][1], z)
			var made := [_face(a, b, inner[i], centre), _face(b, inner[j], inner[i], centre), _face(inner[i], inner[j], apex, centre)]
			faces.append_array(made)
			if side > 0.0:
				front.append_array(made)
	var colors: Array = []
	for f in faces:
		colors.append(_ramp(LEAF_RAMP, tone + 0.14 + (_light(f[3]) - 0.5) * 0.55 + _rng.randf_range(-0.06, 0.08)))
	_emit(faces, colors)

	var poly := PackedVector2Array()
	for q in pts:
		poly.append(Vector2(q[0], q[1]))
	var placed := 0
	for attempt in 200:
		if placed >= 22:
			break
		var at := mid + Vector2(_rng.randf_range(-75, 75), _rng.randf_range(-60, 50))
		if not Geometry2D.is_point_in_polygon(at, poly):
			continue
		var height := z
		var ray := _w(at.x, at.y, 0.0)
		var view := Vector3(0.0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH)))
		for f in front:
			var hit: Variant = Geometry3D.ray_intersects_triangle(ray + view * 20.0, -view, f[0], f[1], f[2])
			if hit != null:
				height = maxf(height, (hit as Vector3).z)
		var lean := (at.x - mid.x) * 0.10
		var shade := tone + 0.12 + (mid.y - at.y) / 420.0 + _rng.randf_range(-0.06, 0.14)
		_add_blade(Vector2(at.x, at.y - 14), Vector2(at.x + lean, at.y + _rng.randf_range(34, 52)), height + 0.07, 9.0, _ramp(LEAF_RAMP, shade), [], 0.45)
		placed += 1


func _add_blade(from: Vector2, to: Vector2, z: float, half: float, color: Color, weights: Array, ink: float) -> void:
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
	var uvs: Array = []
	for peak in [_w(m.x, m.y, z + 0.06), _w(m.x, m.y, z - 0.06)]:
		for edge in [[a, l], [l, t], [t, r], [r, a]]:
			var f := _face(edge[0], edge[1], peak, centre)
			faces.append(f)
			colors.append(color.lightened(0.1) if edge[0] == a or edge[1] == a else color.darkened(0.12))
			if not weights.is_empty():
				var w: Array = []
				for k in 3:
					w.append(lerpf(weights[0], weights[1], clampf((f[k] - a).length() / (t - a).length(), 0.0, 1.0)))
				uvs.append(w)
	_emit(faces, colors, uvs, ink)


func _add_strand(strand: Array) -> void:
	var pts: Array = strand[0]
	var z: float = strand[1]
	var width: float = strand[2]
	var tone: float = strand[3]
	var glow: int = int(strand[4])
	_glow_mode = float(glow)

	var line := PackedVector2Array()
	var total := 0.0
	for i in pts.size():
		line.append(Vector2(pts[i][0], pts[i][1]))
		if i > 0:
			total += line[i].distance_to(line[i - 1])
	_sway = Vector2(_rng.randf_range(0.0, TAU), 0.0)

	var walked := 0.0
	for i in line.size() - 1:
		var seg := line[i + 1] - line[i]
		var steps := maxi(1, roundi(seg.length() / 19.0))
		for s in steps:
			var at := line[i] + seg * (float(s) / steps)
			var t0 := (walked + seg.length() * s / steps) / total
			var t1 := minf(1.0, t0 + 24.0 / total)
			var w := width * lerpf(1.0, 0.55, t0)
			var color := _ramp(LEAF_RAMP, tone + _rng.randf_range(-0.07, 0.07))
			if glow == 2:
				color = color.lerp(Color("#22687c"), t0 * 0.8)
			for side in [-1.0, 1.0]:
				_add_blade(at, at + Vector2(side * w * 0.8, w * 1.25), z + side * 0.02, w * 0.3, color, [t0, t1], 0.6)
		walked += seg.length()
	var tip := line[line.size() - 1]
	_add_blade(tip, tip + Vector2(0, width * 1.3), z, width * 0.3, _ramp(LEAF_RAMP, tone + 0.08), [1.0, 1.0], 0.6)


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


func _add_tube(ctrl: Array) -> void:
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
			var a := TAU * s / 8.0 + i * 0.16
			var flute := 1.12 if s % 2 == 0 else 0.86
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
				var shade := 0.36 + (_light(f[3]) - 0.45) * 0.5 + (0.2 if s % 2 == 0 else -0.08) + _rng.randf_range(-0.07, 0.07)
				var color := _ramp(BARK_RAMP, shade)
				if _rng.randf() < 0.05:
					color = color.lerp(Color("#56642f"), 0.7)
				faces.append(f)
				colors.append(color)
	_emit(faces, colors, [], 0.8)


func _add_drape(pts: Array, z: float) -> void:
	var poly := PackedVector2Array()
	for q in pts:
		poly.append(Vector2(q[0], q[1]))
	var ids := Geometry2D.triangulate_polygon(poly)
	var faces: Array = []
	var colors: Array = []
	for i in range(0, ids.size(), 3):
		var v: Array[Vector3] = []
		for k in 3:
			v.append(_w(poly[ids[i + k]].x, poly[ids[i + k]].y, z))
		faces.append(_face(v[0], v[1], v[2], (v[0] + v[1] + v[2]) / 3.0 - Vector3.BACK))
		colors.append(_ramp(GRASS_RAMP, _rng.randf_range(0.15, 0.75)))
	_emit(faces, colors, [], 0.5)
