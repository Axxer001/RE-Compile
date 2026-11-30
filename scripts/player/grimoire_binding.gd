extends RefCounted
## Exchange the skinned cover, keeping the live page textures, skeleton and clip time.
static var moon_cover: Mesh

static func _cover(book: Node, binding: String) -> MeshInstance3D:
	for node: MeshInstance3D in book.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(surface)
			if material and material.resource_name == binding:
				return node
	return null

static func select(book: Node3D, character: String) -> void:
	if not book:
		return
	var lunar := character == "wizardess"
	if lunar == bool(book.get_meta(&"moon_binding", false)):
		return
	var cover: MeshInstance3D
	if lunar:
		cover = _cover(book, "Reliquary binding")
		if not cover:
			push_error("Grimoire cover missing")
			return
		if not moon_cover:
			var scene := load("res://assets/held_grimoire/wizardess_moonbloom_grimoire.glb") as PackedScene
			var donor := scene.instantiate()
			var mesh_node := _cover(donor, "Moonbloom binding")
			if mesh_node:
				moon_cover = mesh_node.mesh
			donor.free()
		if not moon_cover:
			push_error("Wizardess cover missing")
			return
		cover.set_meta(&"compass_cover", cover.mesh)
		cover.mesh = moon_cover
	else:
		cover = _cover(book, "Moonbloom binding")
		if not cover:
			return
		cover.mesh = cover.get_meta(&"compass_cover")
		cover.remove_meta(&"compass_cover")
	book.set_meta(&"moon_binding", lunar)
