extends SceneTree
# QA capture (2026-11-27): page 5 ink (page_ink.gd) with a stub rig, at 1920x1080,
# plus a fog_curtain.gdshader compile check on a quad. Not a game test.
#   godot --path . -s res://production/qa/tools/capture_page5.gd -- --out=<dir>
const Ink = preload("res://scripts/ui/page_ink.gd")

class StubRig extends Node:
	var shown := 4
	func page_info(_i: int) -> Dictionary: return {}
	func status_info() -> Dictionary:
		return {"passive": "Ember Heart", "effects": [
			{"name": "Exceptionally Long Lingering Corruption Hex", "kind": "debuff", "s": 75.0, "stacks": 3},
			{"name": "Haste", "kind": "buff", "s": 95.0},
			{"name": "Burn", "kind": "debuff", "s": 200.0, "stacks": 2},
			{"name": "Ward", "kind": "buff", "s": 2e6},
			{"name": "Regeneration", "kind": "buff", "s": 130.0}]}

var vp: SubViewport
var out := "res://production/qa/evidence/2026-11-27-u01-page5"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	vp = SubViewport.new(); vp.size = Vector2i(1920, 1080) # exact size, whatever the screen allows
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	# fog_curtain compile check: draw it once in a 3D view behind the UI.
	var cam := Camera3D.new(); vp.add_child(cam)
	var quad := MeshInstance3D.new(); quad.mesh = QuadMesh.new(); quad.position = Vector3(0, 0, -3)
	var mat := ShaderMaterial.new(); mat.shader = load("res://assets/shaders/map1/fog_curtain.gdshader")
	mat.set_shader_parameter("cover", 1.0); quad.material_override = mat; vp.add_child(quad)
	var bg := ColorRect.new(); bg.color = Color("#1a1612"); bg.size = Vector2(1920, 1080); vp.add_child(bg)
	var rig := StubRig.new(); vp.add_child(rig)
	for i in 2:
		var ink: Control = Ink.new(); ink.rig = rig; ink.index_page = i == 1
		ink.size = Vector2(440, 608); ink.scale = Vector2(1.6, 1.6)
		ink.position = Vector2(960 - 704 - 10 + i * 724, 54)
		vp.add_child(ink)
	go.call_deferred()

func go() -> void:
	for i in 10: await process_frame
	var img := vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var path := ProjectSettings.globalize_path(out).path_join("page5-1920x1080.png")
	img.save_png(path)
	print("CAPTURE ", path, " ", img.get_size(), " shader_valid=", load("res://assets/shaders/map1/fog_curtain.gdshader").get_rid().is_valid())
	quit(0)
