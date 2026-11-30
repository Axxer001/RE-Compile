extends SceneTree
## The game's own assets for three of Astra's story panels [Sir, 2026-11-30], captured flat at full resolution:
##   player_id_card.png   the Player ID card's face (the Grimoire panel's printed card)
##   page_cout.png        COUT's spell page as view mode draws it, sealed (a new save: owned, not unlocked)
##   page_cin.png         CIN's spell page, the same
##   grimoire_open.png    the held Grimoire model, open, on a transparent ground
## tools/story_ingame/composite.py then fits them into the panels' pixel grid and palette.
##   godot --path . -s res://tools/story_ingame/capture_assets.gd -- --out=<dir>

const BOOK := preload("res://assets/held_grimoire/rose_compass_grimoire.glb")
var out_dir := "user://story_ingame/"
var c: Node3D

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	c = load("res://scenes/main.tscn").instantiate()
	c.external_driver = true
	root.add_child(c)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	await frames(3)
	var s: RefCounted = c.session
	c.park_enemies()
	# A new save's book: COUT and CIN owned but sealed.
	s.meta.unlocked.erase("cout_revelation")
	s.meta.unlocked.erase("scorch_and_burn")
	s.grimoire.find("cout_revelation")
	s.grimoire.find("scorch_and_burn")
	var gp: CanvasLayer = c.grimoire_panel
	s.handle_action("grimoire")
	var vw: Node = gp.view
	for i in int((vw.TUCK_WAIT_S + vw.OPEN_TOTAL_S) * 60.0) + 30:
		c.pcombat.rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for id in ["cout_revelation", "scorch_and_burn"]:
		gp.select_page(id)
		vw.flip = {}
		vw.rebuild()
		vw.step(0.05)
		await frames(4)
		var img: Image = (vw.left_vp as SubViewport).get_texture().get_image()
		img.save_png(out_dir + ("page_cout.png" if id == "cout_revelation" else "page_cin.png"))
		print("CAPTURE %s left page %s" % [id, img.get_size()])
	# The Player ID card's face.
	gp.show_tab("player_id")
	var stg: Node3D = gp.stage
	for i in int(vw.UNEQUIP_S * 60.0) + 2: vw.step(1.0 / 60.0)
	for i in int(stg.CARD_IN_S * 60.0) + 2: stg._process(1.0 / 60.0)
	gp.refresh()
	await frames(4)
	gp.ink.render_target_update_mode = SubViewport.UPDATE_ONCE
	await frames(3)
	var face: Control = gp.body.find_child("CardFace", true, false)
	var ink_img: Image = gp.ink.get_texture().get_image()
	var r := Rect2i(face.get_global_rect())
	ink_img.get_region(r).save_png(out_dir + "player_id_card.png")
	print("CAPTURE card %s from ink %s" % [r, ink_img.get_size()])
	s.handle_action("grimoire")
	# The Grimoire model, open, three-quarter view from above (as it lies on the ledge in panel 3).
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var book: Node3D = BOOK.instantiate()
	vp.add_child(book)
	for n in book.find_children("*", "AnimationPlayer", true, false):
		var ap := n as AnimationPlayer
		if ap.has_animation("Equip"):
			ap.play("Equip")
			ap.seek(ap.get_animation("Equip").length, true)
			ap.pause()
		break
	var aabb := AABB()
	var first := true
	for mi in book.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb: AABB = m.global_transform * m.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var centre := aabb.get_center()
	var size := aabb.size.length()
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 30.0
	cam.position = centre + Vector3(-0.35, 0.75, 1.0).normalized() * size * 1.9
	cam.look_at(centre, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 40, 0) # moonlight from the window (upper right)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.5, 0.35)
	env.environment.ambient_light_energy = 0.5
	vp.add_child(env)
	await frames(6)
	vp.get_texture().get_image().save_png(out_dir + "grimoire_open.png")
	print("CAPTURE grimoire model, aabb %s" % aabb)
	quit()
