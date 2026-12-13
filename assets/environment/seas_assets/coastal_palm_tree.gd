@tool
class_name CoastalPalmTree
extends StaticBody3D

## ENV_TREE_COASTAL - Low-Poly Palm & Coconut Tree (Arcadea: The Lost Grimoire, Godot 4)
## Standalone 360° 3D figurine (no base island):
## - PALM_TREE: Slender curving trunk with ringed bark & long arched fronds.
## - COCONUT_TREE: Curved trunk, V-ridged fronds, and crown-tucked coconut clusters.

enum TreeKind {
	PALM_TREE,
	COCONUT_TREE,
}

const BARK_DARK := Color("#3b281c")
const BARK_MID := Color("#543b29")
const BARK_LIGHT := Color("#6e4f37")
const BARK_RING := Color("#291b12")

const FROND_DEEP := Color("#1e4224")
const FROND_GREEN := Color("#2e6132")
const FROND_BRIGHT := Color("#45823e")

const COCONUT_BROWN := Color("#5c3a21")
const COCONUT_LIGHT := Color("#7a4f2e")

const PALM_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 20.0;
uniform float brightness = 1.20;
uniform float texture_contrast = 0.34;
uniform float sway_speed = 1.10;
uniform float sway_amount = 0.035;

varying vec3 v_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.29, 0.47));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float value_noise(vec3 x) {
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
	// UV.x stores height sway weight (0 at root base, 1 at crown/frond tips)
	float w = UV.x * UV.x;
	VERTEX.x += sin(TIME * sway_speed + VERTEX.y * 0.8 + VERTEX.z * 0.5) * w * sway_amount;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + VERTEX.y * 0.7 + VERTEX.x * 0.5) * w * sway_amount * 0.8;
	v_pos = VERTEX;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float n1 = value_noise(q_pos * 2.4);
	float n2 = hash3(q_pos * 11.0);
	float tex = n1 * 0.72 + n2 * 0.28;
	float stepped = mix(tex, floor(tex * 5.0) / 5.0, 0.55);
	float shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, stepped);

	ALBEDO = clamp(COLOR.rgb * shade * brightness, 0.0, 1.0);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
"""

@export var tree_kind: TreeKind = TreeKind.COCONUT_TREE:
	set(v):
		tree_kind = v
		_rebuild()
@export var tree_seed: int = 905:
	set(v):
		tree_seed = v
		_rebuild()
@export var randomize_on_ready: bool = false
@export_range(0.5, 2.5, 0.05) var tree_scale: float = 1.0:
	set(v):
		tree_scale = v
		_rebuild()
@export_range(1.6, 5.5, 0.1) var trunk_height: float = 3.2:
	set(v):
		trunk_height = v
		_rebuild()
@export_range(0.05, 1.4, 0.05) var trunk_lean: float = 0.55:
	set(v):
		trunk_lean = v
		_rebuild()

@export_group("Crown & Coconuts")
@export_range(5, 14, 1) var frond_count: int = 9:
	set(v):
		frond_count = v
		_rebuild()
@export_range(0.6, 2.2, 0.05) var frond_length: float = 1.35:
	set(v):
		frond_length = v
		_rebuild()
@export_range(0, 8, 1) var coconut_count: int = 4:
	set(v):
		coconut_count = v
		_rebuild()

@export_group("Wind & Retro Shading")
@export_range(0.0, 3.0, 0.1) var sway_speed: float = 1.10:
	set(v):
		sway_speed = v
		_rebuild()
@export_range(0.0, 0.12, 0.005) var sway_amount: float = 0.035:
	set(v):
		sway_amount = v
		_rebuild()
@export_range(8.0, 36.0, 1.0) var pixel_density: float = 20.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.7, 0.02) var texture_contrast: float = 0.34:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.20:
	set(v):
		brightness = v
		_rebuild()

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _model: Node3D


func _ready() -> void:
	if not Engine.is_editor_hint() and randomize_on_ready:
		tree_seed = randi()
	else:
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
	_model.name = "_Gen_CoastalTree"
	_model.scale = Vector3.ONE * tree_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_TrunkCollider"
	var cyl := CylinderShape3D.new()
	cyl.radius = (0.20 if tree_kind == TreeKind.COCONUT_TREE else 0.15) * tree_scale
	cyl.height = trunk_height * 0.85 * tree_scale
	col.shape = cyl
	col.position.y = (trunk_height * 0.42) * tree_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var is_coconut: bool = (tree_kind == TreeKind.COCONUT_TREE)
	var lean_yaw: float = _rng.randf_range(0.0, TAU)
	var lean_dir := Vector3(cos(lean_yaw), 0.0, sin(lean_yaw))

	var segs: int = 9
	var r_base: float = 0.24 if is_coconut else 0.18
	var r_top: float = 0.11 if is_coconut else 0.08

	var spine: Array[Vector3] = []
	var radii: Array[float] = []

	for i: int in segs:
		var t: float = float(i) / float(segs - 1)
		var curve_offset: Vector3 = lean_dir * (pow(t, 1.45) * trunk_lean)
		var y: float = t * trunk_height
		spine.append(Vector3(curve_offset.x, y, curve_offset.z))
		# Slight root flare at bottom, tapering smoothly toward crown
		var flare: float = 1.25 if i == 0 else (1.06 if i == 1 else 1.0)
		radii.append(lerpf(r_base, r_top, pow(t, 0.85)) * flare)

	_add_trunk(spine, radii, is_coconut)

	var crown_pos: Vector3 = spine[spine.size() - 1]
	var crown_dir: Vector3 = (spine[spine.size() - 1] - spine[spine.size() - 2]).normalized()

	# Add fronds in two staggered tiers (upper rising fronds + lower arching fronds)
	for f: int in frond_count:
		var frac: float = float(f) / float(maxi(frond_count, 1))
		var yaw: float = frac * TAU + _rng.randf_range(-0.22, 0.22)
		var is_upper: bool = (f % 2 == 0)
		var pitch_out: float = _rng.randf_range(0.32, 0.55) if is_upper else _rng.randf_range(0.68, 0.98)
		var f_len: float = frond_length * _rng.randf_range(0.86, 1.14) * (0.90 if is_upper else 1.05)
		var start_p: Vector3 = crown_pos + crown_dir * (0.04 if is_upper else -0.02)
		_add_frond(start_p, yaw, pitch_out, f_len, is_coconut)

	# Add coconuts tucked right into the crown base for COCONUT_TREE
	if is_coconut and coconut_count > 0:
		for c_i: int in coconut_count:
			var c_ang: float = (TAU / float(coconut_count)) * float(c_i) + _rng.randf_range(-0.35, 0.35)
			var c_dir := Vector3(cos(c_ang), -0.25, sin(c_ang)).normalized()
			var c_pos: Vector3 = crown_pos + c_dir * (r_top * 1.15) - Vector3(0.0, 0.04, 0.0)
			_add_coconut(c_pos, _rng.randf_range(0.085, 0.115))

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = PALM_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("sway_amount", sway_amount)
	mesh.surface_set_material(0, mat)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_CoastalTreeMesh"
	inst.mesh = mesh
	_model.add_child(inst)


func _add_trunk(spine: Array[Vector3], radii: Array[float], is_coconut: bool) -> void:
	var sides: int = 7 if is_coconut else 6
	var rings: Array = []

	for i: int in spine.size():
		var pos: Vector3 = spine[i]
		var rad: float = radii[i]
		var fwd: Vector3 = (spine[mini(i + 1, spine.size() - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var up_ref := Vector3.RIGHT if absf(fwd.dot(Vector3.UP)) > 0.94 else Vector3.UP
		var right := fwd.cross(up_ref).normalized()
		var up := right.cross(fwd).normalized()

		var ring: Array[Vector3] = []
		for s: int in sides:
			var a: float = (TAU / float(sides)) * float(s) + float(i) * 0.25
			var notch: float = 0.90 if (is_coconut and i % 2 == 1) else 1.0
			ring.append(pos + (right * cos(a) + up * sin(a)) * (rad * notch))
		rings.append(ring)

	for i: int in range(rings.size() - 1):
		var c: Vector3 = (spine[i] + spine[i + 1]) * 0.5
		var w0: float = float(i) / float(spine.size() - 1)
		var w1: float = float(i + 1) / float(spine.size() - 1)
		var is_scar: bool = (is_coconut and i % 2 == 1)

		for s: int in sides:
			var t: int = (s + 1) % sides
			var p00: Vector3 = rings[i][s]
			var p01: Vector3 = rings[i][t]
			var p11: Vector3 = rings[i + 1][t]
			var p10: Vector3 = rings[i + 1][s]

			var f1 := _face(p00, p01, p11, c)
			var f2 := _face(p00, p11, p10, c)

			var shade_t: float = 0.35 + (0.20 if s % 2 == 0 else -0.10) + _rng.randf_range(-0.05, 0.05)
			var col: Color = BARK_RING if is_scar else _ramp([BARK_DARK, BARK_MID, BARK_LIGHT], shade_t)

			for v: Vector3 in [f1[0], f1[1], f1[2]]:
				_st.set_normal(f1[3])
				_st.set_color(col)
				_st.set_uv(Vector2(w0, 0.0))
				_st.add_vertex(v)

			for v: Vector3 in [f2[0], f2[1], f2[2]]:
				_st.set_normal(f2[3])
				_st.set_color(col.darkened(0.05))
				_st.set_uv(Vector2(w1, 0.0))
				_st.add_vertex(v)


func _add_frond(origin: Vector3, yaw: float, pitch_out: float, length: float, is_coconut: bool) -> void:
	var horiz_dir := Vector3(cos(yaw), 0.0, sin(yaw))
	var side_dir := Vector3(-sin(yaw), 0.0, cos(yaw))

	# Arching frond spine: rises initially, then droops gracefully at the tip
	var lift: float = length * (0.34 if is_coconut else 0.28)
	var droop: float = length * (0.48 if is_coconut else 0.56)
	var half_w: float = length * (0.24 if is_coconut else 0.19)

	var p0 := origin
	var p1 := origin + horiz_dir * (length * 0.35) + Vector3(0.0, lift * (1.0 - pitch_out * 0.45), 0.0)
	var p2 := origin + horiz_dir * (length * 0.70) + Vector3(0.0, lift * 0.25 - droop * 0.25, 0.0)
	var p3 := origin + horiz_dir * length + Vector3(0.0, -droop, 0.0)

	var pts: Array[Vector3] = [p0, p1, p2, p3]
	var widths: Array[float] = [0.04, half_w * 0.95, half_w * 0.72, 0.015]
	var ridges: Array[float] = [0.01, 0.045, 0.025, 0.0]

	for i: int in range(pts.size() - 1):
		var a0: Vector3 = pts[i]
		var a1: Vector3 = pts[i + 1]
		var w0: float = widths[i]
		var w1: float = widths[i + 1]
		var r0: float = ridges[i]
		var r1: float = ridges[i + 1]

		var l0: Vector3 = a0 - side_dir * w0
		var m0: Vector3 = a0 + Vector3(0.0, r0, 0.0)
		var ri0: Vector3 = a0 + side_dir * w0

		var l1: Vector3 = a1 - side_dir * w1
		var m1: Vector3 = a1 + Vector3(0.0, r1, 0.0)
		var ri1: Vector3 = a1 + side_dir * w1

		var w_uv0: float = clampf(a0.y / maxf(trunk_height + 0.8, 1.0), 0.0, 1.0)
		var w_uv1: float = clampf(a1.y / maxf(trunk_height + 0.8, 1.0), 0.0, 1.0)

		var col_l: Color = _ramp([FROND_DEEP, FROND_GREEN, FROND_BRIGHT], 0.45 + float(i) * 0.16)
		var col_r: Color = col_l.darkened(0.08)

		var under_ref: Vector3 = (a0 + a1) * 0.5 - Vector3(0.0, 0.25, 0.0)
		var quads: Array = [
			[l0, m0, m1, l1, col_l],
			[m0, ri0, ri1, m1, col_r],
		]

		for q: Array in quads:
			var f1 := _face(q[0], q[1], q[2], under_ref)
			var f2 := _face(q[0], q[2], q[3], under_ref)
			var q_col: Color = q[4]

			for v: Vector3 in [f1[0], f1[1], f1[2]]:
				_st.set_normal(f1[3])
				_st.set_color(q_col)
				_st.set_uv(Vector2(w_uv0, 0.0))
				_st.add_vertex(v)

			for v: Vector3 in [f2[0], f2[1], f2[2]]:
				_st.set_normal(f2[3])
				_st.set_color(q_col.lightened(0.04))
				_st.set_uv(Vector2(w_uv1, 0.0))
				_st.add_vertex(v)


func _add_coconut(center: Vector3, radius: float) -> void:
	var top := center + Vector3(0.0, radius * 1.1, 0.0)
	var bot := center - Vector3(0.0, radius * 1.15, 0.0)
	var ring: Array[Vector3] = [
		center + Vector3( radius, 0.0,  0.0),
		center + Vector3( 0.0,    0.0,  radius),
		center + Vector3(-radius, 0.0,  0.0),
		center + Vector3( 0.0,    0.0, -radius),
	]
	var w_uv: float = clampf(center.y / maxf(trunk_height + 0.5, 1.0), 0.0, 1.0)
	var col: Color = COCONUT_BROWN.lerp(COCONUT_LIGHT, _rng.randf_range(0.0, 0.65))

	for k: int in 4:
		var nk: int = (k + 1) % 4
		var fn := (ring[k] - top).cross(ring[nk] - top).normalized()
		if fn.dot((top + ring[k] + ring[nk]) / 3.0 - center) < 0.0:
			fn = -fn
		for v: Vector3 in [top, ring[k], ring[nk]]:
			_st.set_normal(fn)
			_st.set_color(col)
			_st.set_uv(Vector2(w_uv, 0.0))
			_st.add_vertex(v)

		var bn := (ring[nk] - bot).cross(ring[k] - bot).normalized()
		if bn.dot((bot + ring[nk] + ring[k]) / 3.0 - center) < 0.0:
			bn = -bn
		for v: Vector3 in [bot, ring[nk], ring[k]]:
			_st.set_normal(bn)
			_st.set_color(col.darkened(0.10))
			_st.set_uv(Vector2(w_uv, 0.0))
			_st.add_vertex(v)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)
