extends Node3D
# The Training Field [Sir, 2026-12-01; docs/plan-tutorial.md §6]: a linear combat chunk in the Stillmoon look, far
# from the map, reached only by the player through its portal in the field before Stillmoon Heights. It replaced the
# 200 x 200 m daylight practice ground (drills, rocks, dummy yard, AoE cluster, target range) [Sir: option A].
#   - Night, as Stillmoon Heights: its ground and grass, dead trees and graves along the edges, a few lanterns.
#   - A straight path north from the arrival pad. Walking past TRIGGER_Z brings 3 Blighted Sprites out of the mist,
#     clustered inside a full Burn's 6 m blast. They stand still and never attack (inert). While they stand,
#     the player is In-Combat (MAIN's passive switches on).
#   - In the tutorial's Part 4 (`lesson`) they can be killed: their HP is set so one tapped fireball can't kill one,
#     but one full Burn kills all 3. After the tutorial (practice) they are invulnerable: every hit shows its
#     number, none is lethal.
#   - The exit portal behind the arrival pad leads to the foot of the stairs. It works even In-Combat. In Part 4 it
#     appears only when the lesson's last fight is done (`show_exit`).
# Portals are checked against the player only. The field's own portal (in the field) is closed in combat and can carry
# the tutorial's Part 3 seal (main.chant_sealed("training")).
#
# Usage (main): var t := TrainingField.new(); add_child(t); t.build(self)
#   simulate -> t.check_portals(now); effects_step -> t.tick(delta, now); director -> t.wants_combat()

const Forest = preload("res://scripts/world/dark_forest.gd")
const Map1World = preload("res://scripts/world/map1_world.gd")

const ORIGIN := Vector3(1000, 0, 0)    # the chunk's arrival end, far from the map
const HALF_W := 12.0                   # the path's walkable half width
const LENGTH := 90.0                   # metres north from the arrival pad's line
const WALL_H := 12.0                   # invisible boundary
const ARRIVE := Vector3(0, 0, -4)      # local: the arrival pad, facing north (-z)
const RETURN_PORTAL := Vector3(0, 0, 3) # local: the exit, behind the pad
const FOREST_PORTAL := Vector3(88, 0, 131) # world: in the field before Stillmoon Heights, east of its middle
const FOREST_ARRIVE := Vector3(85, 0, 131)
const PORTAL_SIZE := Vector2(2.4, 3.2)
const PORTAL_R := 1.1                  # stepping this close to a portal's centre goes through
const PORTAL_COOLDOWN := 1.0
const TRIGGER_Z := -22.0               # local: walking past this line brings the Sprites
## The Sprites (local), clustered well inside a full Burn's 6 m blast (all within 1.7 m of their middle).
const SPRITES := [Vector3(-1.6, 0, -36.0), Vector3(1.6, 0, -36.0), Vector3(0, 0, -38.6)]
const LESSON_HP_POW := 1.5             # Part 4: a Sprite's HP = this x the player's Pow (tap 0.35x; full Burn 1.8x up front)

var main: Node3D
var active := false           # the player is in the field
var field: Node3D             # everything at ORIGIN
var forest_portal: Node3D
var forest_open := true       # the field's portal is there (the tutorial hides it until Part 3; Map 1 unloads it)
var return_portal: Node3D
var lesson := false           # the tutorial's Part 4 runs: its Sprites can die
var exit_open := true         # the exit portal is there (Part 4 shows it at its end)
var sprites: Array = []       # the field's Blighted Sprites now (main's enemies)
var spawned := false          # the Sprites came out this visit
var revealed_sent := false
var cleared_sent := false
var dummies: Array = []       # (gone with the old field; main still reads it)
var log: Array = []           # (gone with the old field's dummies)
var _portal_ready_at := 0.0
var _locked_notice_at := -INF
var _night_far := 0.0

func build(world: Node3D) -> void:
	main = world
	name = "TrainingField"
	field = Node3D.new()
	field.name = "Field"
	field.position = ORIGIN
	add_child(field)
	_ground()
	_dressing()
	return_portal = _portal(field, RETURN_PORTAL, 180.0, "ReturnPortal")
	_label(return_portal, "TO THE STAIRS", Vector3(0, PORTAL_SIZE.y + 0.6, 0), 0.012)
	forest_portal = _portal(self, FOREST_PORTAL, 90.0, "ForestPortal")
	_label(forest_portal, "TRAINING FIELD", Vector3(0, PORTAL_SIZE.y + 0.6, 0), 0.012) # on the portal: it goes with it
	field.visible = false

# ---- the chunk ------------------------------------------------------------------------------

func _ground() -> void:
	var gmat: Material = main.map1.ground_mat if main.get("map1") != null and main.map1.ground_mat != null else null
	if gmat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.16, 0.18, 0.13)
		gmat = m
	_solid(field, Vector3(0, -0.2, -LENGTH * 0.5), Vector3(HALF_W * 2.0 + 60.0, 0.4, LENGTH + 60.0), gmat, "training_floor")
	# Invisible walls: either side of the path and across both ends (the fog hides them).
	var bare: Material = null
	_solid(field, Vector3(-HALF_W - 0.5, WALL_H * 0.5, -LENGTH * 0.5), Vector3(1.0, WALL_H, LENGTH + 12.0), bare, "training_wall_w")
	_solid(field, Vector3(HALF_W + 0.5, WALL_H * 0.5, -LENGTH * 0.5), Vector3(1.0, WALL_H, LENGTH + 12.0), bare, "training_wall_e")
	_solid(field, Vector3(0, WALL_H * 0.5, -LENGTH - 0.5), Vector3(HALF_W * 2.0 + 2.0, WALL_H, 1.0), bare, "training_wall_n")
	_solid(field, Vector3(0, WALL_H * 0.5, RETURN_PORTAL.z + 3.0), Vector3(HALF_W * 2.0 + 2.0, WALL_H, 1.0), bare, "training_wall_s")

## Stillmoon's look: its grass over the path, dead trees and graves along the edges, lanterns down the middle.
func _dressing() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4040
	var trees := []
	var graves := []
	for k in 18:
		var side := -1.0 if k % 2 == 0 else 1.0
		var at := Vector3(side * r.randf_range(HALF_W - 4.0, HALF_W + 6.0), 0, -r.randf_range(4.0, LENGTH))
		var h := r.randf_range(4.0, 7.5)
		trees.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * h), at))
	for k in 14:
		var side := -1.0 if k % 2 == 0 else 1.0
		var at := Vector3(side * r.randf_range(5.0, HALF_W - 1.0), 0, -r.randf_range(8.0, LENGTH - 4.0))
		if absf(at.z - SPRITES[0].z) < 6.0: continue # the Sprites' ground stays open
		graves.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * r.randf_range(0.8, 1.2)), at))
	Forest._multimesh(field, Map1World._dead_tree_mesh(1), trees, "TrainingTrees", false)
	Forest._multimesh(field, Map1World._grave_mesh(0), graves, "TrainingGraves", false)
	if main.get("map1") != null:
		var spots := []
		for k in 2200: spots.append(Vector3(r.randf_range(-HALF_W - 4.0, HALF_W + 4.0), 0, -r.randf_range(-2.0, LENGTH)))
		main.map1._grass(field, spots, "TrainingGrass", r)
	# A hanging lantern over the Sprites' ground [Sir, 2026-12-01]: they read clearly from the walk's end, still at night.
	var mid := (SPRITES[0] + SPRITES[1] + SPRITES[2]) / 3.0
	var post := MeshInstance3D.new()
	post.name = "SpriteLanternPost"
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.09
	pm.height = 4.2
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.18, 0.13, 0.09)
	pm.material = wood
	post.mesh = pm
	post.position = mid + Vector3(3.2, 2.1, 0)
	field.add_child(post)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(3.2, 0.1, 0.1)
	am.material = wood
	arm.mesh = am
	arm.position = mid + Vector3(1.6, 4.1, 0)
	field.add_child(arm)
	var glass := MeshInstance3D.new()
	glass.name = "SpriteLanternGlass"
	var gm := BoxMesh.new()
	gm.size = Vector3(0.32, 0.42, 0.32)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.82, 0.5)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.72, 0.35)
	glow.emission_energy_multiplier = 3.0
	gm.material = glow
	glass.mesh = gm
	glass.position = mid + Vector3(0, 3.75, 0)
	field.add_child(glass)
	var hang := OmniLight3D.new()
	hang.name = "SpriteLantern"
	hang.position = mid + Vector3(0, 3.4, 0)
	hang.light_color = Color(1.0, 0.8, 0.5)
	hang.light_energy = 4.0
	hang.omni_range = 9.0
	hang.shadow_enabled = false
	field.add_child(hang)
	for z in [-6.0, -28.0, -50.0, -72.0]:
		var lamp := OmniLight3D.new()
		lamp.name = "Lantern"
		lamp.position = Vector3(-3.0 if int(z) % 4 == 0 else 3.0, 2.6, z)
		lamp.light_color = Color(1.0, 0.78, 0.45)
		lamp.light_energy = 2.2
		lamp.omni_range = 11.0
		field.add_child(lamp)

const PORTAL_SCENE := "res://assets/BinbunVFX/portal_vfx/effects/simple/simple_portal_vfx.tscn"
const OPEN_COLOR := Color(0.35, 0.75, 1.0)
const LOCKED_COLOR := Color(0.85, 0.15, 0.12)
const SEALED_COLOR := Color(0.25, 0.72, 1.0)     # a Breakthrough Chant's seal [2026-11-30]

func _portal(parent: Node3D, at: Vector3, yaw: float, nm: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = nm
	holder.position = at
	holder.rotation_degrees.y = yaw
	parent.add_child(holder)
	if ResourceLoader.exists(PORTAL_SCENE):
		var p: Node3D = (load(PORTAL_SCENE) as PackedScene).instantiate()
		p.name = "Portal"
		p.position.y = PORTAL_SIZE.y * 0.5 + 0.05
		holder.add_child(p)
		if "size" in p: p.size = PORTAL_SIZE
		if "primary_color" in p: p.primary_color = OPEN_COLOR
		if "secondary_color" in p: p.secondary_color = Color(0.05, 0.12, 0.25)
		for l in p.find_children("*", "OmniLight3D", true, false): (l as OmniLight3D).omni_range = 4.0
	# A stone frame either side (solid: the portal is walked through, not round).
	for side in [-1.0, 1.0]:
		var c := Vector3(side * (PORTAL_SIZE.x * 0.5 + 0.35), PORTAL_SIZE.y * 0.5 + 0.1, 0)
		var size := Vector3(0.6, PORTAL_SIZE.y + 0.2, 0.7)
		if not _kit_rock(holder, "Rock_Medium_3", c - Vector3(0, c.y, 0), size, "frame"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.45, 0.45, 0.47)
			_solid(holder, c, size, m, "frame_col")
		else:
			_solid(holder, c, size, null, "frame_col")
	return holder

func _kit_rock(parent: Node3D, kind: String, base: Vector3, size: Vector3, nm: String) -> bool:
	if not Forest.prop_available(kind): return false
	var rock: Node3D = Forest.prop(kind, 1.0)
	rock.name = nm
	parent.add_child(rock)
	var aabb := AABB()
	for mi in rock.find_children("*", "MeshInstance3D", true, false):
		aabb = aabb.merge((mi as MeshInstance3D).get_aabb()) if aabb.size != Vector3.ZERO else (mi as MeshInstance3D).get_aabb()
	if aabb.size.x <= 0.0: return true
	rock.scale = Vector3(size.x / aabb.size.x, size.y / aabb.size.y, size.z / aabb.size.z)
	rock.position = base - Vector3(0, aabb.position.y * rock.scale.y, 0)
	return true

## The field's portal with the field [Sir, 2026-11-22]: Map 1 unloads the field behind the climber, and the tutorial
## keeps it away until Part 3 [plan-tutorial §5]. Off: hidden, not solid, not walked through.
func set_forest_portal(on: bool) -> void:
	forest_open = on
	if forest_portal == null: return
	forest_portal.visible = on
	for cs in forest_portal.find_children("*", "CollisionShape3D", true, false): (cs as CollisionShape3D).disabled = not on

## The exit portal (Part 4 shows it at its end; otherwise always there).
func set_exit(on: bool) -> void:
	exit_open = on
	if return_portal == null: return
	return_portal.visible = on
	for cs in return_portal.find_children("*", "CollisionShape3D", true, false): (cs as CollisionShape3D).disabled = not on

## The field's portal (into the Training Field) shuts in combat; the exit never does [§6].
func portal_open() -> bool:
	return not main.director.in_combat

func _tint_portals(open: bool) -> void:
	var p: Node3D = forest_portal.get_node_or_null("Portal") if forest_portal else null
	if p and "primary_color" in p:
		var want: Color = OPEN_COLOR if open else LOCKED_COLOR
		if open and main.has_method("chant_sealed") and main.chant_sealed("training"): want = SEALED_COLOR
		if p.primary_color != want: p.primary_color = want

# Called after the player moves each tick. Only the player is ever checked.
func check_portals(now: float) -> String:
	var p: CharacterBody3D = main.player
	if p.health.dead: return ""
	var open := portal_open()
	_tint_portals(open)
	var near_forest := _flat(p.global_position).distance_to(_flat(FOREST_PORTAL)) < PORTAL_R and not active and forest_open
	var near_return := _flat(p.global_position).distance_to(_flat(ORIGIN + RETURN_PORTAL)) < PORTAL_R and active and exit_open
	if not (near_forest or near_return): return ""
	if now < _portal_ready_at: return ""
	if near_forest and not open:
		if now - _locked_notice_at > 2.0:
			_locked_notice_at = now
			if main.has_method("show_notice"): main.show_notice("The portal is sealed while you are in combat", 1.5)
		return "locked"
	if near_forest and main.has_method("chant_sealed") and main.chant_sealed("training"): # Part 3's seal: a Breakthrough Chant first
		if now - _locked_notice_at > 2.0:
			_locked_notice_at = now
			main.show_notice("Sealed: press F to chant", 1.5)
		return "sealed"
	_portal_ready_at = now + PORTAL_COOLDOWN
	if near_forest:
		enter()
		return "entered"
	leave()
	return "left"

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

# ---- in and out ---------------------------------------------------------------------------

func enter() -> void:
	if active: return
	active = true
	spawned = false
	revealed_sent = false
	cleared_sent = false
	_teleport(ORIGIN + ARRIVE, 0.0)
	field.visible = true
	if main._forest_node: main._forest_node.visible = false
	if main.has_method("tutorial_event"): main.tutorial_event("training_entered")

## Out through the exit: to the foot of the stairs (the Sprites go).
func leave() -> void:
	if not active: return
	active = false
	_despawn()
	field.visible = false
	if main._forest_node: main._forest_node.visible = true
	var at: Vector3 = Map1World.SPAWN.at if main.get("map1") != null else FOREST_ARRIVE
	_teleport(at, 0.0 if main.get("map1") != null else 90.0)
	if main.has_method("tutorial_event"): main.tutorial_event("training_left")

# A run restart or death: out of the field (the caller places the player).
func reset() -> void:
	if active:
		active = false
		field.visible = false
		if main._forest_node: main._forest_node.visible = true
	_despawn()
	_portal_ready_at = 0.0
	set_exit(true)

func _teleport(at: Vector3, yaw_deg: float) -> void:
	var p: CharacterBody3D = main.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.yaw = deg_to_rad(yaw_deg)
	p.pitch = 0.0
	p.apply_look()
	if main.lofi: main.lofi.sync()

# ---- the Sprites ----------------------------------------------------------------------------

## They come out of the mist ahead: inert (no AI: they stand and never attack). In the lesson their HP is set by the
## player's Pow; in practice no hit is lethal.
func _spawn() -> void:
	spawned = true
	var pw: float = float(main.session.stats.value("magic_pow", main.session.run.time))
	for k in SPRITES.size():
		var e: CharacterBody3D = main._m1_enemy("sprite") if main.has_method("_m1_enemy") else null
		if e == null: continue
		var at: Vector3 = ORIGIN + SPRITES[k]
		e.reset_to(at, 180.0, main.noise.last_id() if main.get("noise") else 0) # facing the player, down the path
		e.inert = true
		e.set_meta("training", true)
		e.set_meta("no_exp", not lesson or (main.get("tutorial") != null and main.tutorial.replaying)) # practice and replays pay no EXP
		if lesson:
			e.hp_max = maxf(1.0, pw * LESSON_HP_POW)
			e.health.max_hp = e.hp_max
			e.health.reset()
			e.health.death_guard = Callable()
		else:
			var h: Node = e.health
			h.death_guard = func(_pk) -> bool: # invulnerable: the hit shows, the HP comes back
				h.hp = h.max_hp
				return true
		sprites.append(e)
	if main.has_method("tutorial_event"): main.tutorial_event("sprites_spawned")

func _despawn() -> void:
	for e in sprites:
		if not is_instance_valid(e): continue
		e.health.death_guard = Callable()
		e.inert = false
		if e.has_meta("training"): e.remove_meta("training")
		if e.has_meta("no_exp"): e.remove_meta("no_exp")
		if main.has_method("_to_reserve") and not e.reserve: main._to_reserve(e)
	sprites.clear()
	spawned = false

func alive() -> Array:
	return sprites.filter(func(e): return is_instance_valid(e) and not e.reserve and not e.health.dead)

## While its Sprites stand, the player is In-Combat (MAIN's passive switches on) [§6].
func wants_combat() -> bool:
	return active and not alive().is_empty()

func tick(_delta: float, now: float) -> void:
	if not active: return
	var p: CharacterBody3D = main.player
	if not spawned and p.global_position.z - ORIGIN.z < TRIGGER_Z: _spawn()
	if not spawned: return
	var live := alive()
	if not live.is_empty() and main.get("espells") != null: main.espells.mark_combat(now) # In-Combat for MAIN's passive too (it counts hits otherwise)
	if not revealed_sent and not live.is_empty() and live.all(func(e): return main.effects.has(e.enemy_id, "Reveal", now)):
		revealed_sent = true
		if main.has_method("tutorial_event"): main.tutorial_event("revealed")
	if lesson and not cleared_sent and live.is_empty():
		cleared_sent = true
		if main.has_method("tutorial_event"): main.tutorial_event("sprites_defeated")

# (the old dummies' API: nothing to hit or tally any more; main still calls these)
func targets() -> Array:
	return []

func health_of(_id: String) -> Node:
	return null

func set_statuses(_d: Dictionary, _list: Array) -> void:
	pass

# ---- helpers ------------------------------------------------------------------------------

func _solid(parent: Node3D, centre: Vector3, size: Vector3, mat: Material, nm: String, solid := true) -> Node3D:
	var node: Node3D
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		node = body
	else:
		node = Node3D.new()
	node.name = nm
	node.position = centre
	if mat:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		mi.mesh = bm
		node.add_child(mi)
	parent.add_child(node)
	return node

func _label(parent: Node3D, text: String, at: Vector3, px := 0.01) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.pixel_size = px
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 10
	l.modulate = Color(0.98, 0.96, 0.9)
	parent.add_child(l)

# The field's portal frame for the enemies' navigation grid (world AABBs).
func forest_solids() -> Array:
	var out := []
	for side in [-1.0, 1.0]:
		var c := FOREST_PORTAL + Vector3(0, 0, side * (PORTAL_SIZE.x * 0.5 + 0.35))
		out.append(AABB(c - Vector3(0.35, 0, 0.3), Vector3(0.7, PORTAL_SIZE.y + 0.2, 0.6)))
	return out
