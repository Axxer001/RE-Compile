extends RefCounted
## Pins the 2D Wizard / Wizardess cover art onto the 3D Grimoire's front cover bone,
## hides the old raised 3D medallion, and tints the spine/back leather to match.

const COVER_WIZARD := preload("res://assets/held_grimoire/cover_wizard_red.png")
const COVER_WIZARDESS := preload("res://assets/held_grimoire/cover_wizardess_purple.png")

const COVER_BONE := "Bone_001_0"
const ART_UP_HINT := Vector3.UP
const ART_UP_HINT_IF_FLAT := Vector3(0.0, 0.0, -1.0)
const ART_ROLL_DEG := 90.0
const ART_MIRROR := false
const ART_INSET := 0.0            # 3% inset so it sits inside the leather border
const ART_OFFSET := Vector2(-0.02, 0.02) # X = right (+)/left (-), Y = up (+)/down (-) as fraction of cover size
const ART_SCALE := Vector2(1.14, 1.12) # fine-tune width/height fit
const DEBUG_PRINT := false

const MEDALLION_MATERIALS := ["Reliquary binding", "Moonbloom binding"]
const LEATHER_MATERIAL := "Gilt-tooled oxblood leather"
const MIN_BONE_WEIGHT := 0.4     # ignore spine/hinge vertices that only partially follow the cover bone

static var _mat_wizard: StandardMaterial3D
static var _mat_wizardess: StandardMaterial3D
static var _mat_hidden: StandardMaterial3D
static var _leather_wizard: StandardMaterial3D
static var _leather_wizardess: StandardMaterial3D


static func _make_cover_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	m.metallic = 0.05
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ART_MIRROR:
		m.uv1_scale = Vector3(-1.0, 1.0, 1.0)
		m.uv1_offset = Vector3(1.0, 0.0, 0.0)
	return m


static func _hidden_mat() -> StandardMaterial3D:
	if _mat_hidden == null:
		_mat_hidden = StandardMaterial3D.new()
		_mat_hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mat_hidden.alpha_scissor_threshold = 1.0
		_mat_hidden.albedo_color = Color(0, 0, 0, 0)
	return _mat_hidden


static func _leather_mat(base: Material, lunar: bool) -> StandardMaterial3D:
	if lunar:
		if _leather_wizardess == null:
			_leather_wizardess = (base.duplicate() as StandardMaterial3D) if base is StandardMaterial3D else StandardMaterial3D.new()
			_leather_wizardess.albedo_color = Color("3b185f")
		return _leather_wizardess
	if _leather_wizard == null:
		_leather_wizard = (base.duplicate() as StandardMaterial3D) if base is StandardMaterial3D else StandardMaterial3D.new()
		_leather_wizard.albedo_color = Color("6e1418")
	return _leather_wizard


static func _xform_between(node: Node3D, ancestor: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _bind_map(mi: MeshInstance3D, skel: Skeleton3D) -> PackedInt32Array:
	var map := PackedInt32Array()
	var skin := mi.skin
	if skin == null:
		for i in skel.get_bone_count():
			map.append(i)
		return map
	for i in skin.get_bind_count():
		var bname := skin.get_bind_name(i)
		map.append(skel.find_bone(bname) if bname != "" else skin.get_bind_bone(i))
	return map


static func _mesh_to_bone(mi: MeshInstance3D, skel: Skeleton3D, bone: int, map: PackedInt32Array) -> Transform3D:
	var skin := mi.skin
	if skin != null:
		for i in map.size():
			if map[i] == bone:
				return skin.get_bind_pose(i)
	return skel.get_bone_global_rest(bone).affine_inverse() * _xform_between(mi, skel)


static func _is_medallion(mesh: Mesh, s: int) -> bool:
	var mat := mesh.surface_get_material(s)
	return mat != null and mat.resource_name in MEDALLION_MATERIALS


static func _surface_skin(arrays: Array) -> Dictionary:
	var out := {"bones": PackedInt32Array(), "weights": PackedFloat32Array(), "stride": 0}
	if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
		return out
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return out
	out["bones"] = arrays[Mesh.ARRAY_BONES]
	out["weights"] = arrays[Mesh.ARRAY_WEIGHTS]
	out["stride"] = int(round(float((out["bones"] as PackedInt32Array).size()) / float(verts.size())))
	return out


static func _dominant_axis(c: Basis, seed_dir: Vector3, orth: Vector3 = Vector3.ZERO) -> Vector3:
	var v := seed_dir.normalized()
	for i in 64:
		v = c * v
		if orth != Vector3.ZERO:
			v -= orth * orth.dot(v)
		var l := v.length()
		if l < 1e-12:
			return seed_dir.normalized()
		v /= l
	return v


static func _fit_cover(book: Node3D, skel: Skeleton3D) -> Dictionary:
	var meshes: Array[MeshInstance3D] = []
	for n in book.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null and mi.name != "CustomCoverQuad":
			meshes.append(mi)

	var bone := skel.find_bone(COVER_BONE)
	if bone < 0:
		push_error("GrimoireBinding: cover bone '%s' not found." % COVER_BONE)
		return {}

	var slab := PackedVector3Array()
	var medal := PackedVector3Array()
	var all_sum := Vector3.ZERO
	var all_count := 0
	var bind_basis := Basis.IDENTITY
	var have_bind := false

	for mi in meshes:
		var map := _bind_map(mi, skel)
		var to_bone := _mesh_to_bone(mi, skel, bone, map)
		if not have_bind:
			bind_basis = to_bone.basis
			have_bind = true
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			var is_leather := mat != null and mat.resource_name == LEATHER_MATERIAL
			var is_med := _is_medallion(mi.mesh, s) or (mi.name == "Plane_0" and s == 3)
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var sk := _surface_skin(arrays)
			var bones: PackedInt32Array = sk["bones"]
			var weights: PackedFloat32Array = sk["weights"]
			var stride: int = sk["stride"]
			for v in verts.size():
				var p := to_bone * verts[v]
				all_sum += p
				all_count += 1
				if stride == 0:
					continue
				var w := 0.0
				for k in stride:
					var bi := bones[v * stride + k]
					if bi >= 0 and bi < map.size() and map[bi] == bone:
						w += weights[v * stride + k]
				if w >= MIN_BONE_WEIGHT:
					if is_med:
						medal.append(p)
					else :
						slab.append(p)

	if slab.size() < 8:
		slab.append_array(medal)
	if slab.size() < 8:
		push_error("GrimoireBinding: the cover bone has too few vertices to measure.")
		return {}

	var mean := Vector3.ZERO
	for p in slab:
		mean += p
	mean /= float(slab.size())

	var xx := 0.0; var xy := 0.0; var xz := 0.0
	var yy := 0.0; var yz := 0.0; var zz := 0.0
	for p in slab:
		var d := p - mean
		xx += d.x * d.x; xy += d.x * d.y; xz += d.x * d.z
		yy += d.y * d.y; yz += d.y * d.z; zz += d.z * d.z
	var inv := 1.0 / float(slab.size())
	var cov := Basis(Vector3(xx, xy, xz) * inv, Vector3(xy, yy, yz) * inv, Vector3(xz, yz, zz) * inv)
	var e1 := _dominant_axis(cov, Vector3(0.577, 0.31, 0.75))
	var lam1 := e1.dot(cov * e1)
	var cov2 := Basis(cov.x - e1 * (lam1 * e1.x), cov.y - e1 * (lam1 * e1.y), cov.z - e1 * (lam1 * e1.z))
	var seed2 := e1.cross(Vector3(0.3, 0.7, 0.5))
	if seed2.length() < 1e-3:
		seed2 = e1.cross(Vector3(1.0, 0.0, 0.0))
	var e2 := _dominant_axis(cov2, seed2, e1)
	var normal := e1.cross(e2).normalized()

	var away := Vector3.ZERO
	if medal.size() > 0:
		var mm := Vector3.ZERO
		for p in medal:
			mm += p
		away = mm / float(medal.size()) - mean
	elif all_count > 0:
		away = mean - all_sum / float(all_count)
	var n_out := normal if away.dot(normal) >= 0.0 else -normal

	var axis_a := e1 - n_out * e1.dot(n_out)
	if axis_a.length() < 1e-6:
		axis_a = e2
	axis_a = axis_a.normalized()
	var axis_b := n_out.cross(axis_a)

	var step := maxi(1, floori(float(slab.size()) / 800.0))
	var pa := PackedFloat32Array()
	var pb := PackedFloat32Array()
	for i in range(0, slab.size(), step):
		var d2 := slab[i] - mean
		pa.append(d2.dot(axis_a))
		pb.append(d2.dot(axis_b))
	var best_deg := 0
	var best_area := INF
	for deg in 90:
		var cs := cos(deg_to_rad(float(deg)))
		var sn := sin(deg_to_rad(float(deg)))
		var u_min := INF; var u_max := -INF
		var v_min := INF; var v_max := -INF
		for i in pa.size():
			var u := pa[i] * cs + pb[i] * sn
			var v := -pa[i] * sn + pb[i] * cs
			u_min = minf(u_min, u); u_max = maxf(u_max, u)
			v_min = minf(v_min, v); v_max = maxf(v_max, v)
		var area := (u_max - u_min) * (v_max - v_min)
		if area < best_area - 1e-12:
			best_area = area
			best_deg = deg
	var bc := cos(deg_to_rad(float(best_deg)))
	var bs := sin(deg_to_rad(float(best_deg)))
	var edge1 := axis_a * bc + axis_b * bs
	var edge2 := -axis_a * bs + axis_b * bc

	var skel_to_book := _xform_between(skel, book)
	var book_dir_to_bone := bind_basis * skel_to_book.basis.inverse()
	var up := _pick_edge(edge1, edge2, (book_dir_to_bone * ART_UP_HINT).normalized(), 0.35)
	if up == Vector3.ZERO:
		up = _pick_edge(edge1, edge2, (book_dir_to_bone * ART_UP_HINT_IF_FLAT).normalized(), 0.0)
	if up == Vector3.ZERO:
		up = edge1
	var right := up.cross(n_out).normalized()
	if ART_ROLL_DEG != 0.0:
		var roll := Basis(n_out, deg_to_rad(ART_ROLL_DEG))
		up = roll * up
		right = roll * right

	var r_min := INF; var r_max := -INF
	var u_lo := INF; var u_hi := -INF
	var n_hi := -INF
	for p in slab:
		var d3 := p - mean
		r_min = minf(r_min, d3.dot(right))
		r_max = maxf(r_max, d3.dot(right))
		u_lo = minf(u_lo, d3.dot(up))
		u_hi = maxf(u_hi, d3.dot(up))
		n_hi = maxf(n_hi, d3.dot(n_out))

	var width := r_max - r_min
	var height := u_hi - u_lo
	var lift := 0.008 * maxf(width, height)
	var center_r := (r_min + r_max) * 0.5 + width * ART_OFFSET.x
	var center_u := (u_lo + u_hi) * 0.5 + height * ART_OFFSET.y
	var origin := mean + right * center_r + up * center_u + n_out * (n_hi + lift)
	var inset := clampf(1.0 - 2.0 * ART_INSET, 0.1, 1.0)
	return {
		"bone": bone,
		"xform": Transform3D(Basis(right, up, n_out), origin),
		"size": Vector2(width * ART_SCALE.x, height * ART_SCALE.y) * inset,
	}


static func _pick_edge(edge1: Vector3, edge2: Vector3, hint: Vector3, min_dot: float) -> Vector3:
	var best := Vector3.ZERO
	var best_dot := min_dot
	for c: Vector3 in [edge1, -edge1, edge2, -edge2]:
		var dd := c.dot(hint)
		if dd > best_dot:
			best_dot = dd
			best = c
	return best


static func _ensure_cover_quad(book: Node3D) -> MeshInstance3D:
	var existing := book.find_child("CustomCoverQuad", true, false) as MeshInstance3D
	if existing != null:
		return existing
	var skel := book.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		push_error("Grimoire Skeleton3D missing")
		return null

	var fit := _fit_cover(book, skel)
	if fit.is_empty():
		return null
	var bone: int = fit["bone"]
	var size: Vector2 = fit["size"]

	var attach := BoneAttachment3D.new()
	attach.name = "CustomCoverAttach"
	attach.bone_name = skel.get_bone_name(bone)
	skel.add_child(attach)

	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.name = "CustomCoverQuad"
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = fit["xform"]
	attach.add_child(mi)

	if DEBUG_PRINT:
		print("[GrimoireBinding] cover bone '%s' | art quad %.4f x %.4f" % [skel.get_bone_name(bone), size.x, size.y])
	return mi


static func select(book: Node3D, character: String) -> void:
	if not book:
		return
	var lunar := character.to_lower() == "wizardess"
	var target_key := "wizardess" if lunar else "wizard"
	if String(book.get_meta(&"binding_character", "")) == target_key:
		return

	for node: MeshInstance3D in book.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or node.name == "CustomCoverQuad":
			continue
		for s in node.mesh.get_surface_count():
			var mat := node.get_active_material(s)
			var mname := mat.resource_name.to_lower() if mat != null else ""
			if (node.name == "Plane_0" and s == 3) or "binding" in mname or "moonbloom" in mname or "reliquary" in mname:
				node.set_surface_override_material(s, _hidden_mat())
			elif mat != null and mat.resource_name == LEATHER_MATERIAL:
				node.set_surface_override_material(s, _leather_mat(mat, lunar))

	var quad_mi := _ensure_cover_quad(book)
	if quad_mi != null:
		if lunar:
			if _mat_wizardess == null:
				_mat_wizardess = _make_cover_mat(COVER_WIZARDESS)
			quad_mi.material_override = _mat_wizardess
		else:
			if _mat_wizard == null:
				_mat_wizard = _make_cover_mat(COVER_WIZARD)
			quad_mi.material_override = _mat_wizard

	book.set_meta(&"moon_binding", lunar)
	book.set_meta(&"binding_character", target_key)
