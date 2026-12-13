@tool
class_name DuskwoodPine
extends StaticBody3D

## ENV_PINE_01 - Duskwood Pine (Arcadea: The Lost Grimoire, Godot 4)
## Full 360° 3D low-poly figurine: Tiered Evergreen + Mossy Bark.

const DEEP_EVERGREEN := Color("#1b3925")
const DARK_BARK := Color("#35251c")
const MOSS_LICHEN := Color("#5d6b35")

const FOLIAGE_RAMP: Array[Color] = [
	Color("#112618"),
	Color("#1b3925"),
	Color("#254d32"),
	Color("#326341"),
	Color("#427a51"),
	Color("#559464"),
]
const BARK_RAMP: Array[Color] = [
	Color("#221711"),
	Color("#35251c"),
	Color("#4a3427"),
	Color("#614534"),
	Color("#785742"),
]
const LICHEN_RAMP: Array[Color] = [
	Color("#3e4a23"),
	Color("#5d6b35"),
	Color("#788747"),
]

const PINE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float pixel_density = 16.0;
uniform float brightness = 1.28;
uniform vec4 biome_tint : source_color = vec4(1.0);
uniform vec3 deep_col : source_color = vec3(0.06, 0.14, 0.09);
uniform vec3 tip_col : source_color = vec3(0.32, 0.56, 0.38);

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
	vec3 base = COLOR.rgb;
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float n = smooth_noise(q_pos * 2.2) * 0.65 + smooth_noise(q_pos * 4.5) * 0.35;
	float up = clamp(v_norm.y * 0.5 + 0.5, 0.0, 1.0);
	float puff = clamp(n * 0.52 + up * 0.48, 0.0, 1.0);
	puff = mix(puff, floor(puff * 5.0) / 5.0, 0.45);

	vec3 shaded = mix(deep_col, base, smoothstep(0.12, 0.65, puff));
	shaded = mix(shaded, tip_col, smoothstep(0.55, 0.92, puff) * 0.38) * brightness;
	ALBEDO = shaded * biome_tint.rgb;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""

@export_group("Variation")
@export var tree_seed: int = 401:
	set(v):
		tree_seed = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var tree_scale: float = 1.0:
	set(v):
		tree_scale = v
		_rebuild()
@export_range(4, 8, 1) var tier_count: int = 6:
	set(v):
		tier_count = v
		_rebuild()

@export_group("Shading")
@export_range(6.0, 32.0, 1.0) var pixel_density: float = 16.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.6, 2.2, 0.05) var brightness: float = 1.28:
	set(v):
		brightness = v
		_rebuild()
@export var use_game_lighting: bool = true:
	set(v):
		use_game_lighting = v
		_rebuild()
@export var biome_tint: Color = Color.WHITE:
	set(v):
		biome_tint = v
		_rebuild()

var _rng := RandomNumberGenerator.new()
var _st_foliage: SurfaceTool
var _st_wood: SurfaceTool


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

	var model := MeshInstance3D.new()
	model.name = "_Gen_DuskwoodPine"
	model.mesh = _build_mesh()
	model.scale = Vector3.ONE * tree_scale
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(model)

	var col := CollisionShape3D.new()
	col.name = "_Gen_TrunkCollider"
	var shape := CylinderShape3D.new()
	shape.radius = 0.42 * tree_scale
	shape.height = 3.4 * tree_scale
	col.shape = shape
	col.position.y = 1.7 * tree_scale
	add_child(col)


func _build_mesh() -> ArrayMesh:
	_st_foliage = SurfaceTool.new()
	_st_foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_wood = SurfaceTool.new()
	_st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Straight, sturdy dark-bark trunk with subtle moss lichen
	var trunk_pts: Array[Dictionary] = [
		{"pos": Vector3(0.0, -0.05, 0.0), "r": 0.46},
		{"pos": Vector3(0.02, 0.70, 0.01), "r": 0.34},
		{"pos": Vector3(-0.01, 1.65, -0.01), "r": 0.25},
		{"pos": Vector3(0.01, 2.75, 0.0), "r": 0.16},
		{"pos": Vector3(0.0, 3.85, 0.0), "r": 0.06},
	]
	_add_wood_chain(trunk_pts, 8, true)

	# 2. Flared 360° roots
	var root_count: int = 6
	for i: int in root_count:
		var ang: float = (TAU / float(root_count)) * float(i) + _rng.randf_range(-0.18, 0.18)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang)) * _rng.randf_range(-0.14, 0.14)
		_add_wood_chain([
			{"pos": Vector3(0.0, 0.42, 0.0) + dir * 0.18, "r": 0.17},
			{"pos": Vector3(0.0, 0.14, 0.0) + dir * 0.56 + side * 0.5, "r": 0.10},
			{"pos": Vector3(0.0, -0.05, 0.0) + dir * 0.96 + side, "r": 0.03},
		], 5, true)

	# 3. Layered, overlapping 360° evergreen bough tiers
	var bottom_y: float = 0.85
	var top_y: float = 4.25
	for t_idx: int in tier_count:
		var t: float = float(t_idx) / float(maxi(tier_count - 1, 1))
		var apex_y: float = lerpf(bottom_y + 0.85, top_y, t)
		var skirt_y: float = lerpf(bottom_y, top_y - 0.62, t)
		var radius: float = lerpf(1.48, 0.36, pow(t, 0.82))
		var points: int = 14 if t < 0.65 else 10
		var rot_offset: float = float(t_idx) * 0.52
		var shade_base: float = lerpf(0.32, 0.72, t)
		_add_pine_tier(Vector3(0.0, apex_y, 0.0), skirt_y, radius, points, rot_offset, shade_base)

	# Surface 0: Deep Evergreen Tiered Foliage
	var mesh := _st_foliage.commit()
	var pine_shader := Shader.new()
	pine_shader.code = PINE_SHADER
	var pine_mat := ShaderMaterial.new()
	pine_mat.shader = pine_shader
	pine_mat.set_shader_parameter("pixel_density", pixel_density)
	pine_mat.set_shader_parameter("brightness", brightness)
	pine_mat.set_shader_parameter("biome_tint", biome_tint)
	mesh.surface_set_material(0, pine_mat)

	# Surface 1: Dark Bark & Moss Lichen
	_st_wood.commit(mesh)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.vertex_color_is_srgb = true
	wood_mat.albedo_color = biome_tint.lightened((brightness - 1.0) * 0.25)
	if use_game_lighting:
		wood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		wood_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		wood_mat.roughness = 0.94
		wood_mat.metallic = 0.0
	else:
		wood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(1, wood_mat)

	return mesh


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _emit_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, center: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(v)


func _add_wood_chain(pts: Array[Dictionary], sides: int, allow_lichen: bool) -> void:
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
			var a: float = (TAU / float(sides)) * float(s)
			var flute: float = 1.12 if (s % 2 == 0) else 0.88
			ring.append(pos + (right * cos(a) + up * sin(a)) * rad * flute)
		rings.append(ring)

	for i: int in range(rings.size() - 1):
		var c: Vector3 = ((pts[i]["pos"] as Vector3) + (pts[i + 1]["pos"] as Vector3)) * 0.5
		for s: int in sides:
			var t: int = (s + 1) % sides
			var shade: float = 0.28 + (0.45 if s % 2 == 0 else 0.0) + _rng.randf_range(-0.06, 0.06)
			var col: Color = _ramp(BARK_RAMP, shade)
			if allow_lichen and _rng.randf() < 0.28:
				col = col.lerp(_ramp(LICHEN_RAMP, _rng.randf_range(0.3, 0.85)), 0.55)
			_emit_tri(_st_wood, rings[i][s], rings[i][t], rings[i + 1][t], col, c)
			_emit_tri(_st_wood, rings[i][s], rings[i + 1][t], rings[i + 1][s], col, c)


## Builds a 360° star-notched pine bough tier with closed underside so it looks solid from below.
func _add_pine_tier(apex: Vector3, skirt_y: float, radius: float, points: int, rot_offset: float, base_shade: float) -> void:
	var outer_ring: Array[Vector3] = []
	var inner_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []

	for i: int in points:
		var a_out: float = rot_offset + (TAU / float(points)) * float(i)
		var a_in: float = a_out + (TAU / float(points)) * 0.5

		var r_out: float = radius * _rng.randf_range(0.92, 1.10)
		var r_in: float = radius * _rng.randf_range(0.62, 0.74)
		var y_out: float = skirt_y + _rng.randf_range(-0.07, 0.05)
		var y_in: float = skirt_y + _rng.randf_range(0.06, 0.14)

		outer_ring.append(Vector3(cos(a_out) * r_out, y_out, sin(a_out) * r_out))
		inner_ring.append(Vector3(cos(a_in) * r_in, y_in, sin(a_in) * r_in))

		var mid_p := apex.lerp(outer_ring[i], 0.52) + Vector3(cos(a_out) * (radius * 0.06), 0.03, sin(a_out) * (radius * 0.06))
		mid_ring.append(mid_p)

	var under_center := Vector3(0.0, skirt_y + 0.18, 0.0)
	var inner_center := Vector3(0.0, (apex.y + skirt_y) * 0.5, 0.0)

	for i: int in points:
		var j: int = (i + 1) % points
		var o0: Vector3 = outer_ring[i]
		var in0: Vector3 = inner_ring[i]
		var o1: Vector3 = outer_ring[j]
		var m0: Vector3 = mid_ring[i]
		var m1: Vector3 = mid_ring[j]

		var col_upper: Color = _ramp(FOLIAGE_RAMP, base_shade + 0.12 + _rng.randf_range(-0.05, 0.06))
		var col_lower: Color = _ramp(FOLIAGE_RAMP, base_shade + _rng.randf_range(-0.06, 0.06))
		var col_under: Color = _ramp(FOLIAGE_RAMP, base_shade - 0.22)

		# Upper crown facets (apex -> mid ridge)
		_emit_tri(_st_foliage, apex, m0, m1, col_upper, inner_center)

		# Lower bough skirt facets (mid ridge -> notched tip & valley)
		_emit_tri(_st_foliage, m0, o0, in0, col_lower, inner_center)
		_emit_tri(_st_foliage, m0, in0, m1, col_lower.lightened(0.05), inner_center)
		_emit_tri(_st_foliage, m1, in0, o1, col_lower.darkened(0.06), inner_center)

		# Closed underside so looking up from ground never sees hollow geometry
		_emit_tri(_st_foliage, o0, under_center, in0, col_under, apex)
		_emit_tri(_st_foliage, in0, under_center, o1, col_under, apex)
