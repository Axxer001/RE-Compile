@tool
class_name AncientOak
extends StaticBody3D

## ENV_TREE_01 - Ancient Oak (Full Scattered Leaf-Bit Canopy, Godot 4)

const PPU := 220.0
const ORIGIN_X := 830.0
const GROUND_Y := 1760.0

const LOBES := [[[[305,1095],[420,1080],[520,1100],[510,1160],[450,1180],[440,1215],[410,1195],[360,1205],[300,1165]],-0.75,0.45,0.16,0],[[[330,930],[480,900],[590,940],[585,1010],[520,1070],[470,1060],[450,1095],[400,1090],[330,1040]],-0.95,0.6,0.2,0],[[[680,930],[800,900],[900,950],[880,1000],[800,995],[720,1010],[690,985]],-1.2,0.4,0.12,0.1],[[[660,1000],[740,1030],[760,1060],[720,1100],[690,1070],[650,1055]],-1.1,0.3,0.14,0.1],[[[1020,1050],[1150,1030],[1200,1075],[1130,1085],[1100,1070],[1080,1100],[1040,1080]],-0.9,0.3,0.14,0.2],[[[1200,1060],[1330,1040],[1400,1080],[1395,1165],[1310,1205],[1250,1190],[1210,1165]],-0.7,0.45,0.18,0.4],[[[605,365],[650,355],[700,340],[750,315],[915,280],[1045,360],[1100,390],[1140,465],[1155,510],[1085,590],[940,660],[750,640],[600,560],[565,480]],-0.45,1.0,0.5,0.05],[[[210,470],[320,465],[460,412],[590,440],[640,520],[560,640],[440,700],[320,720],[250,760],[180,720],[150,650],[215,620],[225,560]],-0.25,0.8,0.54,0],[[[1140,468],[1250,452],[1310,495],[1355,490],[1400,540],[1445,670],[1410,755],[1290,790],[1180,740],[1120,640],[1150,510]],-0.35,0.8,0.36,0.15],[[[1340,785],[1410,762],[1470,788],[1515,775],[1520,815],[1565,880],[1605,985],[1550,1095],[1470,1125],[1400,1100],[1300,1085],[1215,1040],[1240,900]],0.0,0.7,0.26,0.35],[[[160,757],[260,752],[370,750],[430,840],[420,960],[350,1010],[310,1120],[200,1143],[135,1085],[100,1045],[55,940],[115,850],[130,812]],0.25,0.75,0.5,0],[[[960,745],[1105,662],[1255,705],[1355,800],[1320,880],[1345,940],[1220,1030],[1090,1005],[935,990],[875,885],[900,815]],0.6,0.75,0.56,0.08],[[[495,548],[555,535],[690,522],[775,580],[840,590],[905,742],[830,880],[760,912],[690,897],[615,942],[520,912],[420,860],[370,745],[430,610],[485,592]],0.65,0.9,0.62,0],[[[420,540],[560,500],[660,600],[620,720],[480,740],[400,640]],-0.95,0.5,0.28,0],[[[640,620],[800,560],[960,640],[980,820],[860,930],[700,900],[620,760]],-1.0,0.6,0.18,0.1],[[[950,540],[1120,500],[1220,640],[1200,760],[1040,780],[940,660]],-0.9,0.55,0.24,0.15],[[[1130,740],[1280,720],[1380,820],[1350,940],[1200,960],[1120,860]],-0.8,0.5,0.18,0.3],[[[300,700],[450,680],[560,800],[520,940],[380,960],[290,840]],-0.7,0.5,0.24,0]]
const TUFTS := [[6,668,370,640,320],[6,665,372,600,362],[6,750,335,745,283],[6,745,335,772,312],[6,1050,385,1083,334],[6,1070,395,1126,356],[7,335,475,303,452],[7,285,590,240,572],[7,285,600,252,610],[9,1480,800,1522,760],[9,1500,830,1566,824],[8,1320,515,1363,476],[8,1345,540,1402,537],[10,140,830,82,808],[10,135,1060,82,1090],[10,160,1070,142,1115],[0,420,1180,428,1228],[5,1255,1175,1250,1222],[12,515,585,490,546],[11,990,765,960,724],[11,1225,740,1262,690]]
const TRUNK := [[1720,640,1040],[1640,672,1000],[1550,695,975],[1460,697,975],[1380,688,972],[1300,690,965],[1210,700,950],[1120,698,900],[1050,685,860]]
const TUBES := [[[730,1100,0,48],[690,1020,0,38],[650,930,0,34],[630,850,0,30]],[[760,1120,0.1,62],[750,1000,0,45],[738,900,0,42],[720,780,0,30]],[[855,1130,0,55],[925,1040,-0.1,48],[965,950,-0.1,42],[1000,850,-0.1,30]],[[760,1290,0,78],[660,1190,0.1,52],[560,1145,0.1,40],[475,1100,0,27],[400,1050,-0.1,15]],[[520,1130,0.1,22],[495,1075,0,16],[470,1000,-0.2,10]],[[870,1280,0,85],[950,1185,0.1,55],[1045,1145,0.1,40],[1140,1110,0.1,27],[1250,1070,0.0,19],[1300,1020,-0.1,10]],[[1060,1130,0.1,24],[1105,1070,0,17],[1140,1000,-0.1,11]],[[740,1500,0.2,55],[660,1610,0.45,52],[550,1655,0.6,42],[450,1695,0.7,26],[372,1722,0.75,6]],[[770,1540,0.45,55],[720,1650,0.85,55],[640,1720,1.15,42],[580,1772,1.35,26],[528,1808,1.5,6]],[[860,1540,0.45,55],[940,1660,0.85,55],[1030,1720,1.05,40],[1090,1755,1.2,25],[1135,1800,1.3,6]],[[920,1500,0,52],[1010,1625,0.1,50],[1120,1650,0.2,38],[1180,1693,0.25,24],[1283,1724,0.3,5]],[[800,1500,0.3,50],[805,1620,0.65,55],[810,1690,0.8,28]],[[760,1550,-0.4,45],[660,1640,-0.9,30],[560,1665,-1.2,8]],[[880,1550,-0.4,45],[1000,1640,-0.9,30],[1090,1680,-1.2,8]]]
const RIDGES := [[1,[[835,1090,4],[790,1190,13],[815,1260,17],[855,1340,18],[838,1420,14],[815,1500,19],[825,1600,15],[835,1700,5]]],[2,[[790,1130,3],[770,1230,11],[735,1330,15],[730,1400,13],[750,1470,16],[775,1550,15],[765,1640,7]]],[1,[[760,1210,3],[715,1300,10],[700,1420,11],[715,1520,13],[690,1600,6]]],[2,[[850,1200,3],[880,1280,12],[905,1360,10],[880,1470,13],[900,1570,10],[960,1660,5]]],[3,[[800,1000,4],[815,1090,11],[860,1200,8],[900,1290,3]]],[3,[[640,1185,3],[560,1155,10],[480,1105,3]]],[3,[[920,1215,3],[1000,1165,11],[1100,1130,3]]]]
const KNOT := [[803,1315],[822,1350],[826,1385],[806,1420],[787,1388],[782,1360],[793,1340]]
const MOSS := [[[495,1665],[505,1610],[540,1590],[610,1590],[640,1545],[690,1455],[715,1500],[680,1585],[640,1625],[570,1640],[520,1650]],[[625,1725],[660,1640],[710,1600],[750,1490],[785,1520],[790,1640],[730,1650],[690,1680],[660,1720]],[[890,1520],[915,1575],[960,1610],[985,1700],[1070,1710],[1080,1740],[990,1725],[930,1680],[880,1620]],[[960,1520],[1030,1585],[1080,1610],[1150,1625],[1160,1660],[1050,1645],[990,1600]]]
const FUNGI := [[[920,1403],[960,1388],[975,1367],[1032,1392],[1032,1402],[985,1420],[935,1416]],[[960,1470],[985,1437],[1028,1452],[1030,1466],[1005,1478],[970,1478]],[[870,1443],[905,1428],[950,1432],[975,1445],[935,1464],[900,1462]],[[920,1492],[945,1480],[980,1490],[960,1503],[930,1503]]]

@export_group("Variation")
@export var tree_seed: int = 101:
	set(v):
		tree_seed = v
		_rebuild()
@export_range(0.25, 3.0, 0.05) var tree_scale: float = 1.0:
	set(v):
		tree_scale = v
		_rebuild()
@export_range(0.8, 1.8, 0.05) var z_depth_scale: float = 1.15:
	set(v):
		z_depth_scale = v
		_rebuild()
@export var include_fungi: bool = true:
	set(v):
		include_fungi = v
		_rebuild()

@export_group("Foliage Shading")
@export_range(1, 4, 1) var leaf_bit_density: int = 2:
	set(v):
		leaf_bit_density = v
		_rebuild()
@export_range(0.5, 1.8, 0.05) var leaf_bit_size: float = 1.05:
	set(v):
		leaf_bit_size = v
		_rebuild()
@export_range(4.0, 32.0, 1.0) var pixel_density: float = 14.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.5, 4.0, 0.1) var brush_scale: float = 1.6:
	set(v):
		brush_scale = v
		_rebuild()
@export_range(0.0, 1.0, 0.05) var painterly_strength: float = 0.55:
	set(v):
		painterly_strength = v
		_rebuild()
@export var soft_foliage_normals: bool = true:
	set(v):
		soft_foliage_normals = v
		_rebuild()

@export_group("Game Rendering")
@export var use_game_lighting: bool = true:
	set(v):
		use_game_lighting = v
		_rebuild()
@export var biome_tint: Color = Color.WHITE:
	set(v):
		biome_tint = v
		_rebuild()
@export_range(0.0, 0.08, 0.002) var outline_width: float = 0.0:
	set(v):
		outline_width = v
		_rebuild()
@export var studio_view: bool = false:
	set(v):
		studio_view = v
		_rebuild()

const OUTLINE := Color("#10150a")
const LEAF_RAMP: Array[Color] = [Color("#0b170b"), Color("#112412"), Color("#19341a"), Color("#234723"), Color("#2f5c2b"), Color("#3d7034")]
const BARK_RAMP: Array[Color] = [Color("#1f130c"), Color("#352215"), Color("#4c3220"), Color("#6b472b"), Color("#8c613a"), Color("#a87b4b")]
const MOSS_RAMP: Array[Color] = [Color("#35481c"), Color("#526a22"), Color("#728a2c"), Color("#90a339")]

const LEAF_SHADER_CODE := """
shader_type spatial;
render_mode specular_disabled;

uniform float pixel_density = 14.0;
uniform float brush_scale = 1.6;
uniform float painterly_strength = 0.55;
uniform vec4 biome_tint : source_color = vec4(1.0);
uniform vec3 deep_green : source_color = vec3(0.04, 0.10, 0.04);
uniform vec3 soft_tip : source_color = vec3(0.18, 0.36, 0.16);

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

	float n = smooth_noise(q_pos * brush_scale) * 0.65 + smooth_noise(q_pos * brush_scale * 2.2) * 0.35;
	float sun_up = clamp(v_norm.y * 0.5 + 0.5, 0.0, 1.0);

	float puff = clamp(n * 0.55 + sun_up * 0.45, 0.0, 1.0);
	puff = mix(puff, floor(puff * 6.0) / 6.0, 0.45);

	vec3 shaded = mix(deep_green, base, smoothstep(0.12, 0.62, puff));
	shaded = mix(shaded, soft_tip, smoothstep(0.55, 0.90, puff) * 0.55);

	ALBEDO = mix(base, shaded, painterly_strength) * biome_tint.rgb;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
"""

var _rng := RandomNumberGenerator.new()
var _st_leaf: SurfaceTool
var _st_wood: SurfaceTool
var _line: SurfaceTool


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
	model.name = "_Gen_Oak"
	model.mesh = _build_mesh()
	model.scale = Vector3.ONE * tree_scale
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(model)

	var col := CollisionShape3D.new()
	col.name = "_Gen_TrunkCollider"
	var shape := CylinderShape3D.new()
	shape.radius = 0.62 * tree_scale
	shape.height = 3.2 * tree_scale
	col.shape = shape
	col.position.y = 1.6 * tree_scale
	add_child(col)

	if studio_view:
		_add_studio()


func _add_studio() -> void:
	var cam := Camera3D.new()
	cam.name = "_Gen_Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2212.0 / PPU * tree_scale
	cam.position = Vector3(0.0, (GROUND_Y - 1106.0) / PPU * tree_scale, 30.0)
	add_child(cam)
	cam.current = true

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.name = "_Gen_Environment"
	world.environment = env
	add_child(world)


func _build_mesh() -> ArrayMesh:
	_st_leaf = SurfaceTool.new()
	_st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_wood = SurfaceTool.new()
	_st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Canopy lobes + full 360-degree scattered leaf bits covering every lobe
	for lobe in LOBES:
		var lobe_faces: Array = _add_lobe(lobe)
		_scatter_lobe_leaves(lobe_faces, float(lobe[3]), float(lobe[4]))

	# Edge silhouette tufts
	for t in TUFTS:
		var lobe: Array = LOBES[int(t[0])]
		_add_leaf(_w(t[1], t[2], float(lobe[1]) * z_depth_scale), _w(t[3], t[4], float(lobe[1]) * z_depth_scale), 0.11, float(lobe[3]), float(lobe[4]), true)

	# 2. Wood, moss, fungi
	_add_trunk()
	for tube in TUBES:
		_add_tube(tube)
	for ridge in RIDGES:
		_add_ridge(int(ridge[0]), ridge[1])
	_add_knot()
	if include_fungi:
		for i in FUNGI.size():
			_add_fungus(FUNGI[i], 0.02 * i)

	var mesh := _st_leaf.commit()
	var leaf_shader := Shader.new()
	leaf_shader.code = LEAF_SHADER_CODE
	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = leaf_shader
	leaf_mat.set_shader_parameter("pixel_density", pixel_density)
	leaf_mat.set_shader_parameter("brush_scale", brush_scale)
	leaf_mat.set_shader_parameter("painterly_strength", painterly_strength)
	leaf_mat.set_shader_parameter("biome_tint", biome_tint)
	mesh.surface_set_material(0, leaf_mat)

	_st_wood.commit(mesh)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.vertex_color_is_srgb = true
	wood_mat.albedo_color = biome_tint
	if use_game_lighting:
		wood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		wood_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		wood_mat.roughness = 0.94
		wood_mat.metallic = 0.0
	else:
		wood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(1, wood_mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = OUTLINE * biome_tint
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		ink.disable_receive_shadows = true
		mesh.surface_set_material(2, ink)

	return mesh


# --- helpers -------------------------------------------------------------

func _w(px: float, py: float, z: float) -> Vector3:
	return Vector3((px - ORIGIN_X) / PPU, (GROUND_Y - py) / PPU, z)


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _light(n: Vector3) -> float:
	return n.dot(Vector3(-0.35, 0.75, 0.56).normalized())


func _normal(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (c - a).cross(b - a).normalized()


func _orient(tris: Array, centres: Array) -> Array:
	var out: Array = []
	for i in tris.size():
		var a: Vector3 = tris[i][0]
		var b: Vector3 = tris[i][1]
		var c: Vector3 = tris[i][2]
		var n := _normal(a, b, c)
		if n.dot((a + b + c) / 3.0 - centres[i]) < 0.0:
			var tmp := b
			b = c
			c = tmp
			n = -n
		out.append([a, b, c, n])
	return out


func _emit(target_st: SurfaceTool, faces: Array, colors: Array, ink: float = 1.0) -> void:
	var smooth := {}
	for f in faces:
		for k in 3:
			var key: Vector3 = f[k].snapped(Vector3.ONE * 0.001)
			smooth[key] = smooth.get(key, Vector3.ZERO) + f[3]
	for i in faces.size():
		var f: Array = faces[i]
		var n: Vector3 = f[3]
		for k in 3:
			var sn: Vector3 = smooth[f[k].snapped(Vector3.ONE * 0.001)].normalized()
			var use_smooth: bool = soft_foliage_normals and target_st == _st_leaf
			target_st.set_normal(sn if use_smooth else n)
			target_st.set_color(colors[i])
			target_st.add_vertex(f[k])
		if outline_width > 0.0:
			for k in 3:
				var sn: Vector3 = smooth[f[k].snapped(Vector3.ONE * 0.001)]
				_line.add_vertex(f[k] + sn.normalized() * outline_width * ink)


func _leaf_colour(shade: float, teal: float) -> Color:
	return _ramp(LEAF_RAMP, shade).lerp(Color("#2f5045"), teal * (1.0 - shade * 0.5))


func _add_lobe(lobe: Array) -> Array:
	var pts: Array = lobe[0]
	var z: float = float(lobe[1]) * z_depth_scale
	var depth: float = float(lobe[2]) * z_depth_scale
	var mid := Vector2.ZERO
	for p in pts:
		mid += Vector2(p[0], p[1])
	mid /= pts.size()

	var rim: Array[Vector3] = []
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	for i in pts.size():
		var p := Vector2(pts[i][0], pts[i][1])
		var q: Vector2 = mid.lerp(p, _rng.randf_range(0.52, 0.72)) + Vector2(-8, -14)
		var dz := depth * _rng.randf_range(0.62, 0.86)
		rim.append(_w(p.x, p.y, z))
		front.append(_w(q.x, q.y, z + dz))
		back.append(_w(q.x, q.y, z - dz))

	var centre := _w(mid.x, mid.y, z)
	var tris: Array = []
	for side in [front, back]:
		var apex := _w(mid.x - 25, mid.y - 35, z + (depth if side == front else -depth))
		for i in pts.size():
			var j := (i + 1) % pts.size()
			tris.append([rim[i], rim[j], side[i]])
			tris.append([rim[j], side[j], side[i]])
			tris.append([side[i], side[j], apex])
	var centres: Array = []
	centres.resize(tris.size())
	centres.fill(centre)
	var faces := _orient(tris, centres)

	var colors: Array = []
	for f in faces:
		# Slightly darker inner canopy core so the scattered leaf bits pop on top
		var shade: float = float(lobe[3]) - 0.08 + (_light(f[3]) - 0.55) * 0.75 + _rng.randf_range(-0.04, 0.04)
		colors.append(_leaf_colour(shade, float(lobe[4])))
	_emit(_st_leaf, faces, colors)
	return faces


## Scatters 3D leaf bits across every triangle of a canopy lobe (360 degrees).
func _scatter_lobe_leaves(faces: Array, base_shade: float, teal: float) -> void:
	for f in faces:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var c: Vector3 = f[2]
		var n: Vector3 = f[3]

		# Build a tangent basis on the face
		var ref_up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var t1 := n.cross(ref_up).normalized()
		var t2 := n.cross(t1).normalized()

		for _i in leaf_bit_density:
			var r1: float = sqrt(_rng.randf())
			var r2: float = _rng.randf()
			var pos: Vector3 = a * (1.0 - r1) + b * (r1 * (1.0 - r2)) + c * (r1 * r2)

			var ang: float = _rng.randf_range(0.0, TAU)
			var tangent_dir: Vector3 = (t1 * cos(ang) + t2 * sin(ang)).normalized()
			# Tilt slightly outward along the surface normal so the leaf bit catches light
			var leaf_dir: Vector3 = (tangent_dir + n * _rng.randf_range(0.18, 0.45)).normalized()

			var length: float = _rng.randf_range(0.24, 0.42) * leaf_bit_size
			var half_w: float = length * _rng.randf_range(0.32, 0.44)
			var leaf_shade: float = base_shade + 0.14 + (_light(n) - 0.50) * 0.65 + _rng.randf_range(-0.10, 0.12)

			_add_leaf_3d(pos + n * 0.02, leaf_dir, n, length, half_w, leaf_shade, teal)


func _add_leaf_3d(origin: Vector3, dir: Vector3, surf_n: Vector3, length: float, half_w: float, shade: float, teal: float) -> void:
	var base := origin - dir * (length * 0.35)
	var tip := origin + dir * (length * 0.65)
	var side := dir.cross(surf_n).normalized() * half_w
	var up := side.cross(dir).normalized()
	var mid := base + dir * (length * 0.45)
	var ridge := mid + up * (half_w * 0.38)
	var keel := mid - up * (half_w * 0.25)

	var tris: Array = []
	for peak in [ridge, keel]:
		tris.append_array([
			[base, mid + side, peak],
			[mid + side, tip, peak],
			[tip, mid - side, peak],
			[mid - side, base, peak],
		])
	var centres: Array = []
	centres.resize(8)
	centres.fill(mid)
	var faces := _orient(tris, centres)
	var colors: Array = []
	for f in faces:
		colors.append(_leaf_colour(shade + (_light(f[3]) - 0.55) * 0.25, teal))
	_emit(_st_leaf, faces, colors, 0.35)


func _add_leaf(base: Vector3, tip: Vector3, half_w: float, shade: float, teal: float, inked: bool) -> void:
	var dir := tip - base
	var side := Vector3(-dir.y, dir.x, 0.0).normalized() * half_w
	var mid := base + dir * 0.45
	var ridge := mid + Vector3(0, 0, 0.06)
	var keel := mid - Vector3(0, 0, 0.06)
	var tris: Array = []
	for peak in [ridge, keel]:
		tris.append_array([[base, mid + side, peak], [mid + side, tip, peak], [tip, mid - side, peak], [mid - side, base, peak]])
	var centres: Array = []
	centres.resize(8)
	centres.fill(mid)
	var faces := _orient(tris, centres)
	var colors: Array = []
	for f in faces:
		colors.append(_leaf_colour(shade + 0.06 + (_light(f[3]) - 0.6) * 0.3, teal))
	_emit(_st_leaf, faces, colors, 1.0 if inked else 0.4)


func _bark_colour(f: Array, streak: float) -> Color:
	var p: Vector3 = (f[0] + f[1] + f[2]) / 3.0
	var px := Vector2(p.x * PPU + ORIGIN_X, GROUND_Y - p.y * PPU)
	var shade: float = 0.36 + (_light(f[3]) - 0.45) * 0.45 + streak
	if f[3].z > -0.2:
		for patch in MOSS:
			var poly := PackedVector2Array()
			for q in patch:
				poly.append(Vector2(q[0], q[1]))
			if Geometry2D.is_point_in_polygon(px, poly):
				return _ramp(MOSS_RAMP, shade + 0.02 + _rng.randf_range(-0.15, 0.18))
	elif p.y < 1.15 and _rng.randf() < 0.35:
		return _ramp(MOSS_RAMP, shade + _rng.randf_range(-0.12, 0.12))
	return _ramp(BARK_RAMP, shade)


func _add_rings(rings: Array, mids: Array, tone: float, ink: float = 1.0) -> void:
	var tris: Array = []
	var centres: Array = []
	var streaks: Array = []
	var sides: int = rings[0].size()
	var column: Array[float] = []
	for s in sides:
		column.append(_rng.randf_range(-0.14, 0.14))
	for r in rings.size() - 1:
		var c: Vector3 = (mids[r] + mids[r + 1]) * 0.5
		for s in sides:
			var t := (s + 1) % sides
			tris.append([rings[r][s], rings[r][t], rings[r + 1][t]])
			tris.append([rings[r][s], rings[r + 1][t], rings[r + 1][s]])
			centres.append_array([c, c])
			streaks.append_array([column[s], column[s]])
	for end in [0, rings.size() - 1]:
		var inward: Vector3 = mids[1] if end == 0 else mids[-2]
		for s in sides:
			tris.append([rings[end][s], rings[end][(s + 1) % sides], mids[end]])
			centres.append(inward)
			streaks.append(0.0)
	var faces := _orient(tris, centres)
	var colors: Array = []
	for i in faces.size():
		colors.append(_bark_colour(faces[i], streaks[i] + tone + _rng.randf_range(-0.04, 0.04)))
	_emit(_st_wood, faces, colors, ink)


func _smooth(rows: Array, steps: int) -> Array:
	var out: Array = []
	for i in rows.size() - 1:
		for s in steps:
			var row: Array = []
			for k in rows[i].size():
				var p0: float = rows[maxi(i - 1, 0)][k]
				var p3: float = rows[mini(i + 2, rows.size() - 1)][k]
				row.append(cubic_interpolate(float(rows[i][k]), float(rows[i + 1][k]), p0, p3, float(s) / steps))
			out.append(row)
	out.append(rows[-1])
	return out


func _add_trunk() -> void:
	var rings: Array = []
	var mids: Array = []
	var rows := _smooth(TRUNK, 2)
	for r in rows.size():
		var y: float = rows[r][0]
		var cx: float = (rows[r][1] + rows[r][2]) * 0.5
		var rx: float = (rows[r][2] - rows[r][1]) * 0.5
		var ring: Array[Vector3] = []
		for s in 18:
			var a := TAU * s / 18.0
			var flute := 1.0 if s % 9 == 0 else (1.13 if (s + r / 4) % 2 == 0 else 0.86)
			ring.append(_w(cx + cos(a) * rx * flute, y, sin(a) * rx * 0.85 * flute / PPU))
		rings.append(ring)
		mids.append(_w(cx, y, 0.0))
	_add_rings(rings, mids, 0.0)


func _add_tube(ctrl: Array, sides: int = 8, tone: float = 0.0, ink: float = 1.0) -> void:
	var rows := _smooth(ctrl, 3)
	var rings: Array = []
	var mids: Array = []
	for i in rows.size():
		mids.append(_w(rows[i][0], rows[i][1], rows[i][2]))
	for i in rows.size():
		var fwd: Vector3 = (mids[mini(i + 1, rows.size() - 1)] - mids[maxi(i - 1, 0)]).normalized()
		var right := fwd.cross(Vector3.BACK).normalized()
		var front := right.cross(fwd).normalized()
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * s / sides
			var k := 1.0 if s % (sides / 2) == 0 else (1.1 if s % 2 == 0 else 0.92)
			ring.append(mids[i] + (right * cos(a) + front * sin(a)) * rows[i][3] / PPU * k)
		rings.append(ring)
	_add_rings(rings, mids, tone, ink)


func _trunk_front(px: float, py: float) -> float:
	var row: Array = TRUNK[0]
	var prev: Array = TRUNK[0]
	for r in TRUNK:
		prev = row
		row = r
		if py >= r[0]:
			break
	var t := clampf(inverse_lerp(prev[0], row[0], py), 0.0, 1.0) if prev[0] != row[0] else 0.0
	var l := lerpf(prev[1], row[1], t)
	var rr := lerpf(prev[2], row[2], t)
	var u := clampf((px - (l + rr) * 0.5) / ((rr - l) * 0.5), -0.9, 0.9)
	return sqrt(1.0 - u * u) * (rr - l) * 0.4 / PPU


func _add_ridge(tone: int, pts: Array) -> void:
	var ctrl: Array = []
	for p in pts:
		var z := _trunk_front(p[0], p[1])
		if tone == 3:
			z = 0.32 if p[1] < 1250 else z
		elif p[1] > 1580:
			z += 0.25
		ctrl.append([p[0], p[1], z + 0.03, p[2]])
	_add_tube(ctrl, 4, [0.0, 0.3, 0.22, 0.14][tone], 0.3)


func _add_knot() -> void:
	var z := _trunk_front(805, 1365) + 0.13
	var mid := _w(805, 1370, z - 0.06)
	var tris: Array = []
	var rim_ctrl: Array = []
	for i in KNOT.size():
		var a: Array = KNOT[i]
		var b: Array = KNOT[(i + 1) % KNOT.size()]
		tris.append([_w(a[0], a[1], z), _w(b[0], b[1], z), mid])
		rim_ctrl.append([a[0] + (a[0] - 805) * 0.35, a[1] + (a[1] - 1370) * 0.2, z, 9])
	rim_ctrl.append(rim_ctrl[0])
	_add_tube(rim_ctrl, 5, 0.28, 0.4)
	var centres: Array = []
	centres.resize(tris.size())
	centres.fill(mid - Vector3(0, 0, 1))
	var colors: Array = []
	colors.resize(tris.size())
	colors.fill(Color("#190e08"))
	_emit(_st_wood, _orient(tris, centres), colors, 0.5)


func _add_fungus(pts: Array, z_nudge: float) -> void:
	var mid := Vector2.ZERO
	for p in pts:
		mid += Vector2(p[0], p[1])
	mid /= pts.size()

	var bark_z := _trunk_front(mid.x, mid.y) + z_nudge
	var lip: Array[Vector3] = []
	for p in pts:
		var px: float = p[0]
		var py: float = p[1]
		var is_inner := px < mid.x
		var pz := (bark_z - 0.16) if is_inner else (bark_z + 0.08)
		lip.append(_w(px, py, pz))

	var top := _w(mid.x - 10.0, mid.y - 6.0, bark_z + 0.05)
	var anchor := _w(mid.x - 45.0, mid.y + 4.0, maxf(bark_z - 0.35, 0.0))

	var tris: Array = []
	for i in pts.size():
		var j := (i + 1) % pts.size()
		tris.append([lip[i], lip[j], top])
		tris.append([lip[i], lip[j], anchor])
	var centres: Array = []
	centres.resize(tris.size())
	centres.fill(_w(mid.x - 15.0, mid.y, bark_z - 0.08))
	var faces := _orient(tris, centres)
	var colors: Array = []
	for f in faces:
		var y: float = (f[0].y + f[1].y + f[2].y) / 3.0
		if y > top.y - 0.03:
			colors.append(Color("#a06d3c").lightened(_rng.randf_range(0.0, 0.14)))
		else:
			colors.append(Color("#e6c48a").darkened(_rng.randf_range(0.0, 0.14)))
	_emit(_st_wood, faces, colors)
