@tool
class_name TwilightSpire
extends StaticBody3D

## ENV_PINE_02 - Twilight Spire (Arcadea: The Lost Grimoire, Godot 4)
## Full 360° 3D figurine: Slender crooked spire with lush, layered Twilight Teal & Muted Lichen bough clusters.

const TWILIGHT_TEAL := Color("#163133")
const MUTED_LICHEN := Color("#3c5a5d")
const DARK_BARK := Color("#251b17")

const FOLIAGE_RAMP: Array[Color] = [
	Color("#102426"),
	Color("#163133"),
	Color("#214346"),
	Color("#305356"),
	Color("#3c5a5d"),
	Color("#527679"),
	Color("#6a9194"),
]
const BARK_RAMP: Array[Color] = [
	Color("#1c1411"),
	Color("#251b17"),
	Color("#382923"),
	Color("#4d3930"),
	Color("#634b3f"),
]

const FIGURINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float pixel_density = 18.0;
uniform float brightness = 1.18;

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

	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float tex = smooth_noise(q_pos * 2.8) * 0.65 + smooth_noise(q_pos * 5.6) * 0.35;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(0.82, 1.24, q_tex);

	vec3 s = clamp(COLOR.rgb * clamp(1.0 + (lit - 0.55) * 0.68, 0.65, 1.36) * tex_shade * brightness, 0.0, 1.0);
	ALBEDO = mix(pow((s + vec3(0.055)) / 1.055, vec3(2.4)), s / 12.92, lessThan(s, vec3(0.04045)));
}
"""

@export var tree_seed: int = 402:
	set(v):
		tree_seed = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var tree_scale: float = 1.0:
	set(v):
		tree_scale = v
		_rebuild()
@export_range(16, 36, 1) var bough_count: int = 26:
	set(v):
		bough_count = v
		_rebuild()
@export_range(0.7, 1.6, 0.05) var foliage_fullness: float = 1.2:
	set(v):
		foliage_fullness = v
		_rebuild()
@export_range(6.0, 32.0, 1.0) var pixel_density: float = 18.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.18:
	set(v):
		brightness = v
		_rebuild()
@export_range(0.0, 0.06, 0.002) var outline_width: float = 0.0:
	set(v):
		outline_width = v
		_rebuild()

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _line: SurfaceTool
var _model: Node3D
var _trunk_nodes: Array[Dictionary] = []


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
	_model.name = "_Gen_TwilightSpire"
	_model.scale = Vector3.ONE * tree_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_TrunkCollider"
	var shape := CylinderShape3D.new()
	shape.radius = 0.28 * tree_scale
	shape.height = 4.6 * tree_scale
	col.shape = shape
	col.position.y = 2.3 * tree_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Slender, crooked spire trunk matching the concept card's S-curve
	_trunk_nodes = [
		{"pos": Vector3(0.0, -0.05, 0.0), "r": 0.30},
		{"pos": Vector3(-0.07, 0.85, 0.04), "r": 0.21},
		{"pos": Vector3(0.06, 1.85, -0.04), "r": 0.16},
		{"pos": Vector3(-0.08, 2.85, 0.03), "r": 0.12},
		{"pos": Vector3(0.05, 3.85, -0.02), "r": 0.07},
		{"pos": Vector3(0.0, 4.75, 0.0), "r": 0.03},
	]
	_add_tube(_trunk_nodes, 7, BARK_RAMP, 0.18, 0.10, 0.8)

	# 2. Flared 360° roots
	var root_count: int = 6
	for i: int in root_count:
		var ang: float = (TAU / float(root_count)) * float(i) + _rng.randf_range(-0.22, 0.22)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var perp := Vector3(-sin(ang), 0.0, cos(ang)) * _rng.randf_range(-0.14, 0.14)
		_add_tube([
			{"pos": Vector3(0.0, 0.42, 0.0) + dir * 0.12, "r": 0.13},
			{"pos": Vector3(0.0, 0.14, 0.0) + dir * 0.46 + perp * 0.45, "r": 0.08},
			{"pos": Vector3(0.0, -0.04, 0.0) + dir * 0.82 + perp, "r": 0.025},
		], 5, BARK_RAMP, 0.10, 0.06, 0.6)

	# 3. Lush, overlapping 360° jagged conifer bough clusters down the trunk
	for i: int in bough_count:
		var t: float = float(i) / float(maxi(bough_count - 1, 1))
		var y: float = lerpf(0.95, 4.40, t)
		var ang: float = float(i) * 2.39996 + _rng.randf_range(-0.20, 0.20)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var perp := Vector3(-sin(ang), 0.0, cos(ang))

		var reach: float = lerpf(1.52, 0.52, pow(t, 0.76)) * foliage_fullness * _rng.randf_range(0.90, 1.14)
		var drop: float = lerpf(0.36, 0.14, t)
		var bough_w: float = lerpf(1.25, 0.48, pow(t, 0.75)) * foliage_fullness

		var p0 := _trunk_center_at(y)
		var p1 := p0 + dir * (reach * 0.48) + perp * _rng.randf_range(-0.06, 0.06) - Vector3(0.0, droop_offset(drop, 0.35), 0.0)
		var p2 := p0 + dir * (reach * 0.86) - Vector3(0.0, droop_offset(drop, 0.85), 0.0)

		_add_tube([
			{"pos": p0, "r": lerpf(0.075, 0.025, t)},
			{"pos": p1, "r": lerpf(0.048, 0.018, t)},
			{"pos": p2, "r": 0.012},
		], 4, BARK_RAMP, 0.0, 0.0, 0.4)

		var base_shade: float = lerpf(0.30, 0.78, t) + _rng.randf_range(-0.08, 0.08)
		_add_spire_bough_cluster(p0 + dir * 0.05, p1, p0 + dir * reach - Vector3(0.0, drop, 0.0), dir, bough_w, drop, base_shade)

	# 4. Fuller multi-tiered jagged spire crown tip
	var top_p := _trunk_center_at(4.35)
	_add_spire_crown(top_p, 1.25, 0.62 * foliage_fullness)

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
		ink.albedo_color = Color("#121617")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_SpireMesh"
	inst.mesh = mesh
	_model.add_child(inst)


func droop_offset(drop: float, factor: float) -> float:
	return drop * factor


# --- HELPERS -------------------------------------------------------------

func _trunk_center_at(y: float) -> Vector3:
	for i: int in range(_trunk_nodes.size() - 1):
		var p0: Vector3 = _trunk_nodes[i]["pos"]
		var p1: Vector3 = _trunk_nodes[i + 1]["pos"]
		if y <= p1.y or i == _trunk_nodes.size() - 2:
			var t: float = clampf(inverse_lerp(p0.y, p1.y, y), 0.0, 1.0)
			return p0.lerp(p1, t)
	return Vector3(0.0, y, 0.0)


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
	for f: Array in faces:
		for k: int in 3:
			var key: Vector3 = (f[k] as Vector3).snapped(Vector3.ONE * 0.001)
			smooth[key] = smooth.get(key, Vector3.ZERO) + f[3]
	for i: int in faces.size():
		var f: Array = faces[i]
		for k: int in 3:
			_st.set_normal(f[3])
			_st.set_color(colors[i])
			_st.add_vertex(f[k])
		if outline_width > 0.0:
			for k: int in 3:
				var n: Vector3 = smooth[(f[k] as Vector3).snapped(Vector3.ONE * 0.001)]
				_line.add_vertex((f[k] as Vector3) + n.normalized() * outline_width * ink)


func _add_tube(pts: Array[Dictionary], sides: int, ramp: Array[Color], twist: float, ridge: float, ink: float) -> void:
	var rings: Array = []
	for i: int in pts.size():
		var pos: Vector3 = pts[i]["pos"]
		var rad: float = pts[i]["r"]
		var fwd: Vector3
		if i < pts.size() - 1:
			fwd = ((pts[i + 1]["pos"] as Vector3) - pos).normalized()
		else:
			fwd = (pos - (pts[i - 1]["pos"] as Vector3)).normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
		var right := fwd.cross(up_ref).normalized()
		var up := right.cross(fwd).normalized()

		var ring: Array[Vector3] = []
		for s: int in sides:
			var a: float = (TAU / float(sides)) * float(s) + float(i) * twist
			var flute: float = (1.0 + ridge) if (s % 2 == 0) else (1.0 - ridge * 0.85)
			ring.append(pos + (right * cos(a) + up * sin(a)) * rad * flute)
		rings.append(ring)

	var faces: Array = []
	var colors: Array = []
	for i: int in range(rings.size() - 1):
		var c: Vector3 = ((pts[i]["pos"] as Vector3) + (pts[i + 1]["pos"] as Vector3)) * 0.5
		for s: int in sides:
			var t: int = (s + 1) % sides
			var v00: Vector3 = rings[i][s]
			var v01: Vector3 = rings[i][t]
			var v11: Vector3 = rings[i + 1][t]
			var v10: Vector3 = rings[i + 1][s]
			var quads: Array = [[v00, v01, v11], [v00, v11, v10]] if (i + s) % 2 == 0 else [[v00, v01, v10], [v01, v11, v10]]
			for tri: Array in quads:
				faces.append(_face(tri[0], tri[1], tri[2], c))
				var shade: float = 0.42 + (0.20 if s % 2 == 0 else -0.10) + _rng.randf_range(-0.07, 0.07)
				colors.append(_ramp(ramp, shade))
	_emit(faces, colors, ink)


## Builds a fuller, 3-layered outward-swept jagged pine bough cluster.
func _add_spire_bough_cluster(p_root: Vector3, p_mid: Vector3, p_tip: Vector3, out_dir: Vector3, width: float, drop: float, shade: float) -> void:
	var side := Vector3(-out_dir.z, 0.0, out_dir.x).normalized()

	var layers: Array[Dictionary] = [
		{"origin": p_root + Vector3(0.0, 0.22, 0.0), "end": p_mid + Vector3(0.0, 0.12, 0.0), "w": width * 0.72, "drop": drop * 0.40, "s": shade + 0.16},
		{"origin": p_root.lerp(p_mid, 0.35) + Vector3(0.0, 0.14, 0.0), "end": p_mid.lerp(p_tip, 0.50) + Vector3(0.0, 0.05, 0.0), "w": width * 0.90, "drop": drop * 0.65, "s": shade + 0.08},
		{"origin": p_mid + Vector3(0.0, 0.08, 0.0), "end": p_tip, "w": width * 1.05, "drop": drop, "s": shade},
	]

	for layer: Dictionary in layers:
		var orig: Vector3 = layer["origin"]
		var end_p: Vector3 = layer["end"]
		var d: float = layer["drop"]
		var s_val: float = layer["s"]

		var ridge_top := orig.lerp(end_p, 0.38) + Vector3(0.0, 0.12, 0.0)
		var under_c := orig.lerp(end_p, 0.45) - Vector3(0.0, 0.09, 0.0)

		var tip_angles: Array[float] = [-0.96, -0.48, 0.0, 0.48, 0.96]
		var tip_scales: Array[float] = [0.78, 0.94, 1.10, 0.92, 0.76]
		var outer_pts: Array[Vector3] = []
		var valley_pts: Array[Vector3] = []

		for k: int in tip_angles.size():
			var a: float = tip_angles[k]
			var b_dir: Vector3 = (out_dir * cos(a) + side * sin(a)).normalized()
			var reach_len: float = orig.distance_to(end_p) * tip_scales[k] * _rng.randf_range(0.94, 1.10)
			var y_drop: float = d * (0.45 + absf(a) * 0.25)
			outer_pts.append(orig + b_dir * reach_len - Vector3(0.0, y_drop, 0.0))

			if k < tip_angles.size() - 1:
				var va: float = (tip_angles[k] + tip_angles[k + 1]) * 0.5
				var v_dir: Vector3 = (out_dir * cos(va) + side * sin(va)).normalized()
				var v_len: float = orig.distance_to(end_p) * 0.68 * _rng.randf_range(0.92, 1.06)
				valley_pts.append(orig + v_dir * v_len - Vector3(0.0, y_drop * 0.65, 0.0))

		var faces: Array = []
		var colors: Array = []

		var col_top: Color = _ramp(FOLIAGE_RAMP, s_val + 0.14 + _rng.randf_range(-0.05, 0.06))
		var col_mid: Color = _ramp(FOLIAGE_RAMP, s_val + _rng.randf_range(-0.06, 0.06))
		var col_und: Color = _ramp(FOLIAGE_RAMP, s_val - 0.22)

		faces.append(_face(orig, ridge_top, outer_pts[0], under_c))
		colors.append(col_mid)
		faces.append(_face(orig, outer_pts[-1], ridge_top, under_c))
		colors.append(col_mid.darkened(0.05))

		for k: int in valley_pts.size():
			var o0: Vector3 = outer_pts[k]
			var v0: Vector3 = valley_pts[k]
			var o1: Vector3 = outer_pts[k + 1]
			faces.append(_face(ridge_top, o0, v0, under_c))
			colors.append(col_top if k == 1 or k == 2 else col_mid)
			faces.append(_face(ridge_top, v0, o1, under_c))
			colors.append(col_top.darkened(0.05) if k == 1 or k == 2 else col_mid.darkened(0.05))

			faces.append(_face(o0, under_c, v0, ridge_top))
			colors.append(col_und)
			faces.append(_face(v0, under_c, o1, ridge_top))
			colors.append(col_und)

		faces.append(_face(orig, outer_pts[0], under_c, ridge_top))
		colors.append(col_und)
		faces.append(_face(orig, under_c, outer_pts[-1], ridge_top))
		colors.append(col_und)

		_emit(faces, colors, 0.55)


## Builds a lush, 5-tiered jagged spire peak with overlapping outward-angled needle tips.
func _add_spire_crown(base_c: Vector3, height: float, radius: float) -> void:
	var apex := base_c + Vector3(0.02, height, -0.01)
	var tiers: int = 5
	for t_idx: int in tiers:
		var t: float = float(t_idx) / float(tiers)
		var t_apex := base_c.lerp(apex, lerpf(0.38, 1.0, t))
		var skirt_y: float = base_c.y + height * (t * 0.68)
		var r_base: float = radius * lerpf(1.28, 0.36, t)
		var pts: int = 11
		var rot: float = float(t_idx) * 0.36

		var outer: Array[Vector3] = []
		var inner: Array[Vector3] = []
		for i: int in pts:
			var a0: float = rot + (TAU / float(pts)) * float(i)
			var a1: float = a0 + (TAU / float(pts)) * 0.5
			var ro: float = r_base * _rng.randf_range(0.90, 1.16)
			var ri: float = r_base * _rng.randf_range(0.58, 0.72)
			outer.append(Vector3(base_c.x + cos(a0) * ro, skirt_y - _rng.randf_range(0.05, 0.14), base_c.z + sin(a0) * ro))
			inner.append(Vector3(base_c.x + cos(a1) * ri, skirt_y + 0.06, base_c.z + sin(a1) * ri))

		var under_c := Vector3(base_c.x, skirt_y + 0.10, base_c.z)
		var faces: Array = []
		var colors: Array = []
		for i: int in pts:
			var j: int = (i + 1) % pts
			var c_top: Color = _ramp(FOLIAGE_RAMP, lerpf(0.48, 0.86, t) + _rng.randf_range(-0.06, 0.06))
			var c_und: Color = _ramp(FOLIAGE_RAMP, 0.22)
			faces.append(_face(t_apex, outer[i], inner[i], under_c))
			colors.append(c_top)
			faces.append(_face(t_apex, inner[i], outer[j], under_c))
			colors.append(c_top.darkened(0.06))
			faces.append(_face(outer[i], under_c, inner[i], t_apex))
			colors.append(c_und)
			faces.append(_face(inner[i], under_c, outer[j], t_apex))
			colors.append(c_und)
		_emit(faces, colors, 0.6)
