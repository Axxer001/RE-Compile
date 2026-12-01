extends Node3D
# Composition root for the first-person build. Owns the session (tick order),
# the world geometry (the Dark Forest, or the movement arena for the rule
# tests), the player body, the enemies, the spells and the HUD. All gameplay state changes happen inside
# simulate(); publish() only updates presentation.

const GameSession = preload("res://scripts/core/game_session.gd")
const Greybox = preload("res://scripts/world/greybox.gd")       # the movement arena (tests)
const DarkForest = preload("res://scripts/world/dark_forest.gd") # the forest's kit and props library
const Map1World = preload("res://scripts/world/map1_world.gd")   # the game world: Map 1, the Dark Forest [Sir, 2026-11-20]
const Map1Rules = preload("res://scripts/core/map1_rules.gd")
const RouteTree = preload("res://scripts/core/route_tree.gd") # Map 1's branching route, one tree per character [plan-map1-branching-route]
const GrassFieldScript = preload("res://scripts/world/grass_field.gd")
const ESpells = preload("res://scripts/combat/e_spells.gd") # the ten E-rank spells [S-05]
## A cast's code trace [S-01/S-02 contract]: one line per step, tone step|true|false|error;
## lines with the same cast_id update it in place (the HUD's trace line reads them).
signal code_traced(cast_id: int, text: String, tone: StringName)
const TrainingField = preload("res://scripts/world/training_field.gd")
const NoiseService = preload("res://scripts/world/noise_service.gd")
const PlayerScene = preload("res://scenes/player/player.tscn")
const NavigationGrid = preload("res://scripts/world/navigation_grid.gd")
const BlightedSprite = preload("res://scripts/actors/blighted_sprite.gd")
const ForestGhoul = preload("res://scripts/actors/forest_ghoul.gd")   # the Dark Forest roster [Sir, 2026-11-15]
const KostasMortus = preload("res://scripts/actors/kostas_mortus.gd")
const Mortis = preload("res://scripts/actors/mortis.gd")             # the Boss node's boss [Sir, 2026-11-30; docs/plan-mortis-boss.md]
const SoulOrbs = preload("res://scripts/combat/soul_orbs.gd")         # Mortis's orbs
const SoulField = preload("res://scripts/combat/soul_field.gd")       # Soul Shackle's field
const BossBar = preload("res://scripts/ui/boss_bar.gd")
const Breakthrough = preload("res://scripts/core/breakthrough.gd")      # Breakthrough Chanting [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md]
const SealBarrier = preload("res://scripts/world/seal_barrier.gd")      # a sealed portal's 5 m dome
const BreakthroughHud = preload("res://scripts/ui/breakthrough_hud.gd")
const EnemyArrows = preload("res://scripts/combat/enemy_arrows.gd")
const CombatDirector = preload("res://scripts/core/combat_director.gd")
const DeathPanel = preload("res://scripts/ui/death_panel.gd")
const DeathFall = preload("res://scripts/player/death_fall.gd")
const PortalEntry = preload("res://scripts/world/portal_entry.gd") # [F] into a node portal [Sir, 2026-11-30]
const LoFiView = preload("res://scripts/render/lofi_view.gd")
const Interactable3D = preload("res://scripts/world/interactable3d.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const DamageNumbers = preload("res://scripts/ui/damage_numbers.gd")
const Banner = preload("res://scripts/ui/banner.gd")
const Vfx = preload("res://scripts/render/vfx.gd")
const RetroFx = preload("res://scripts/render/retro_fx.gd")
const PageLibrary = preload("res://scripts/core/page_library.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const PlayerCombat = preload("res://scripts/combat/player_combat.gd")
const Hazards = preload("res://scripts/combat/hazards.gd")
const ProjectileService = preload("res://scripts/combat/projectile_service.gd")
const EffectSystem = preload("res://scripts/core/effect_system.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const CombatController = preload("res://scripts/combat/combat_controller.gd")
const GROUND_MAT := "res://assets/BinbunGrass/src/materials/grass_01/grass_ground_01.tres"
const GROUND_SHADER := "res://assets/BinbunGrass/src/shader/ground_lit.gdshader"
const LOFI_SHRINK := 1        # native resolution [Sir, 2026-11-20: the pixel look is removed]; the view's SubViewport stays for the camera kicks
const ArtDirection = preload("res://scripts/render/art_direction.gd")
const Map1Presentation = preload("res://scripts/render/map1_presentation.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const GrimoirePanel = preload("res://scripts/ui/grimoire_panel.gd")
const AudioMix = preload("res://scripts/audio/audio_mix.gd")
const CharacterSlots = preload("res://scripts/core/character_slots.gd") # CH-01: per-character saves
const WorldSnapshot = preload("res://scripts/core/world_snapshot.gd")   # CH-01: a character's exact run
const CharacterSwitch = preload("res://scripts/ui/character_switch.gd") # CH-01: the 5 s switch sequence

const STEP_INTERVAL := 0.45   # s between footstep noises while moving
const WALK_NOISE := 6.0       # metres heard while running (crouching makes none)
const DASH_NOISE := 10.0      # dashing or sliding

var session: GameSession
var noise := NoiseService.new()
var player: CharacterBody3D
# Which world to build, set before entering the tree: "forest" (the game) or
# "arena" (the movement sandbox the rule tests run in).
var world_kind := "forest"
var level: Script            # DarkForest or Greybox
var spawn := {}
# The map [Sir R11]: in the forest every run draws a new seed (trees, rocks,
# ledges, page spots, spawn zones); the arena's are fixed. `fixed_map_seed`
# >= 0 pins the seed (tests, the perf suite); -1 draws a new one each run.
var fixed_map_seed := -1
var map := {}                # DarkForest.generate() output (forest only)
var map_seed := -1
var spawn_rng := RandomNumberGenerator.new() # spawn jitter and zone picks: seeded by the map, so a fixed seed replays
var fx_rng := RandomNumberGenerator.new()    # presentation only (camera kick); never touches gameplay draws
var map_ms := 0.0            # last generate + build time (budget 200 ms [R11])
var zones: Array = []        # Sprite spawn zones [{id, at, yaw}]
var page_spots := {}         # page id -> Vector3
var _fixed_solids: Array = []
var _forest_node: Node3D
var _map_fresh := false      # the map built in _ready serves the first run
var complete := false        # the session's level-complete hook (the MVP has no exit)
# Set by test runners before entering the tree; they then call game_step().
var external_driver := false
var interact_was := false
var notice := ""             # the newest notification
var notice_time := 0.0
var notices: Array = []      # [[text, seconds left]] shown stacked (newest last)
const MAX_NOTICES := 4
var hud: CanvasLayer         # Hud (P7)
const RouteHud = preload("res://scripts/ui/route_hud.gd")
const Tutorial = preload("res://scripts/core/tutorial.gd")                 # the tutorial's step runner [plan-tutorial]
const TutorialDialogue = preload("res://scripts/ui/tutorial_dialogue.gd") # the Grimoire's talk and point styles
const StoryPanels = preload("res://scripts/ui/story_panels.gd")           # the introduction's story panels [plan-tutorial §2]
var route_hud: Control       # RouteHud: the compass (the minimap and full map were removed [Sir, 2026-11-29])
var prompt: Label
var pause_label: Label
var lofi: CanvasLayer
var art: Node                 # ArtDirection (§11): night grade, practical lights, post layer
var pause_menu: CanvasLayer   # Esc: Resume / Settings / Restart / Quit
var lamps: Array = []
var flicker_t := 0.0
var nav := NavigationGrid.new()
var nav_climb := NavigationGrid.new() # the Sprites' grid: ledges they can climb are passable [R12]
var static_solids: Array = []  # level solids (navigation)
var nav_dirty := false
var presentation := Map1Presentation.new() # Map 1's resolved visibility (fog begin/end/curve, far, grass)
var enemies := {}              # id -> BlightedSprite
var director := CombatDirector.new() # in/out of combat (AggroTracker)
var dead_at := {}              # enemy id -> sim time it died (respawn clock)
const RESPAWN_S := 12.0        # [design] a dead Sprite returns to the pool after this
# Enemy pool [Sir R6]: never more than 20 alive at once. The six spawn zones
# (`zones`) start occupied; the spawner keeps TARGET_ALIVE in play from
# the pool, one every SPAWN_EVERY_S, always outside the player's aggro range,
# so the 20-kill mission stays reachable.
const MAX_ALIVE := 20          # [Sir R6]
const TARGET_ALIVE := 8        # [design] how many the spawner keeps in play
const FOREST_POPULATION := 64
const FOREST_SPAWN_EVERY_S := 8.0
const SPAWN_EVERY_S := 4.0     # movement arena
var next_spawn := 0.0
var spawning := true           # off while tests park the enemies
var map1: Node3D               # Map1World: camp, pathways, the wrap-around combat chunk (forest only)
var rules := Map1Rules.new()   # Map 1's rules: the chunk the player is in (combat, cooldown, spawns)
var route: RefCounted          # RouteTree: this character's branching route (Map 1)
var shared_run_seed := -1      # [plan §5b] the run seed both characters' trees grow from (a fresh character takes it)
var keeps_found_pages := false # Map 1: found pages outlive a death [spec §1]
const M1_POOL := {"sprite": 8, "ghoul": 7, "mortus": 6} # made up front; more on demand
const M1_RING := Vector2(58, 64)  # spawns this far out, at the 40 m fog's edge, fading in from the mist (the 60 m wrap allows no farther) [spec §4]
const M1_CORPSE_S := 6.0          # a body lies this long, then goes back to the pool
const M1_FADE_S := 1.6            # a combat spawn fades in from the mist [layout pass §3]
var mission_hud: Label         # top-right mission tracker
var footstep_timer := 0.0
var death_panel: CanvasLayer
var death_fall: Node         # the player's death sequence [plan-death-animations §2]
var portal_entry: Node       # entering a node portal: the walk in, its light, the other side
const M1_DETECT_R := 100.0   # [Sir, 2026-11-30] Map 1's hostiles detect the player this far (they aggro on spawn)
const M1_DEAGGRO_R := 110.0  # ... and never lose track inside the looping chunk (its farthest point is ~71 m)
const M1_NAMES := {"sprite": "A Blighted Sprite", "ghoul": "A Forest Ghoul", "mortus": "Kostas Mortus"}
var died_at := -1.0
var page_pickups := {}         # page id -> Interactable3D (a page lying in the world)
var grimoire_panel: CanvasLayer # Tab: Grimoire + Player ID (P5)
var damage_numbers: Node3D      # floating numbers on enemy hits [R14]
var banner: CanvasLayer         # level / rank-up announcements [R15]
var vfx: Node3D                 # pooled spell effects (trails, bursts, scorches, flashes)
var retro: Node3D               # retro VFX layers (RetroFx): CIN's Scorch and Burn [retro VFX Phase 1]
var _burn_ticking := false      # set while effect ticks land (their numbers are orange)
var _grim_fx_t := 0.0
var audio: Node                # music in combat, forest ambience [Sir R7]
# CH-01 [Sir, 2026-11-29]: the Wizard and the Wizardess, fully separate progressions. `slots` writes
# each one's exact run (root "" under tests: nothing written, the snapshots stay in `_snaps`).
var slots := CharacterSlots.new()
var _metas := {}               # character -> its MetaProfile (kept pages, rank, chant tiers, records)
var _snaps := {}               # character -> its last snapshot, in memory
var switch_log: Array = []     # tests: [from, to, how ("restored" | "fresh" | "fallback: why")]
var switch_seq: Node           # CharacterSwitch: the 5 s sequence (stage 4)
var switching := false         # the sequence runs: the game is paused, input is blocked
var pcombat: Node3D            # PlayerCombat: the casting layer (action clock, arms)
var hazards := Hazards.new()   # blasts and fire zones (the base for fireball AOE and Burn)
var projectiles := ProjectileService.new() # fireballs in flight and their detonations (P2)
var espells := ESpells.new() # the ten E-rank spells' rules [S-05]
var training: Node3D # the Training Field, through the portal beside the camp [2026-11-14]
var effects := EffectSystem.new() # timed effects on actors (Burn)
var arrows := EnemyArrows.new()   # the Forest Ghouls' arrows [2026-11-15]
var boss_orbs := SoulOrbs.new()    # Mortis's Soul Snatch and Soul Steal orbs [2026-11-30]
var soul_field := SoulField.new()  # Mortis's Soul Shackle field
var boss_bar: Control              # the boss HP bar (HUD)
var boss_page := ""                # the page Mortis left (taken on the way out if not picked up)
var chant := Breakthrough.new()    # this life's written-code locks and their problems
var chant_hud: CanvasLayer         # the chant's system window
var tutorial: RefCounted           # the tutorial's step runner (progress in session.meta) [plan-tutorial]
var tutorial_ui: CanvasLayer       # the Grimoire's dialogue: talk (A) and point (B)
var story_ui: CanvasLayer          # the introduction's story panels
var tutorial_after_story := false  # "Restart Tutorial": Part 1 starts when the intro ends
var chant_key := ""                # the lock the HUD is open on ("" = closed)
var chant_drafts := {}             # lock -> the text typed there (a retry starts from it)
var chant_last := {}               # lock -> the last wrong chant {got, expected, hint}: shown when its window opens again
const CHANT_PULSE_M := 7.0         # the cooldown's pulse throws the player this far back from the portal
# The Dark Forest roster [Sir, 2026-11-15; docs/plan-dark-forest-roster.md]: Sprites in
# packs of 4, Forest Ghouls in pairs in every fourth spawn zone, one Kostas Mortus
# guarding each clearing that holds a page; at most 20 Sprites awake at once.
const AWAKE_SPRITES := 12
const GHOUL_ZONE_EVERY := 4     # zone index % 4 == 3 holds a Ghoul pair, not a Sprite pack
const ARENA_GHOULS := 2         # the arena keeps a pair parked for tests
const MORTUS_MAX := 3            # at most three guards, in distinct page clearings
var player_knock := {}           # {dir, left, speed}: a knockback still pushing the player
var effect_packets := {}       # effect tick action string -> DamagePacket id (each tick lands once)
var sfx: Node3D                # synthesised sound effects
var was_on_floor := true
var fall_speed := 0.0

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.44, 0.47) # open grey sky over the movement arena
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.56, 0.58)
	e.ambient_light_energy = 0.6
	e.fog_enabled = true # light haze: the far wall (120 m) stays readable
	e.fog_light_color = Color(0.42, 0.44, 0.47)
	e.fog_density = 0.004
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.85
	e.adjustment_contrast = 1.05
	e.adjustment_brightness = 1.0
	env.environment = e
	add_child(env)
	level = Map1World if world_kind == "forest" else Greybox
	keeps_found_pages = world_kind == "forest"
	var built: Dictionary
	if world_kind == "forest":
		map1 = Map1World.new()
		built = map1.build(self)
	else: built = level.build(self)
	lamps = built.lamps
	spawn = built.spawn
	nav.setup(built.bounds[0], built.bounds[1], 1.0 if world_kind == "forest" else nav.CELL)
	nav_climb.setup(built.bounds[0], built.bounds[1], 1.0 if world_kind == "forest" else nav_climb.CELL)
	if world_kind == "forest":
		_forest_node = built.node
		_fixed_solids = built.solids
		training = TrainingField.new()
		add_child(training)
		training.build(self)
		_fixed_solids = _fixed_solids + training.forest_solids() # its portal frame, at the camp: enemies path round it
		zones = [{"id": "park", "at": Map1World.SPAWN.at + Vector3(0, -50, 0), "yaw": 0.0}] # the pool waits out of the world
		if not new_map():
			get_tree().quit(1)
			return
		_map_fresh = true
	else:
		static_solids = built.solids
		zones = Greybox.ENEMIES
		page_spots = Greybox.PAGE_SPOTS
	session = GameSession.new(self)
	session.meta.save_failed.connect(func(_error: int): show_notice("Progress could not be saved. Check disk space and permissions.", 8.0))
	player = PlayerScene.instantiate()
	add_child(player)
	player.look_enabled_fn = func() -> bool: return session.input.look_enabled()
	player.health.died.connect(func(_p) -> void:
		died_at = session.run.time
		session.on_player_died())
	player.health.damaged.connect(func(_p, applied: float) -> void:
		if applied > 0.0: session.on_player_damaged())
	var enemy_root := Node3D.new()
	enemy_root.name = "Enemies"
	add_child(enemy_root)
	for i in (int(M1_POOL.sprite) if world_kind == "forest" else MAX_ALIVE):
		var spec: Dictionary = zones[i % zones.size()]
		var id := "sprite_%d" % (i + 1)
		var foe: CharacterBody3D = BlightedSprite.new()
		enemy_root.add_child(foe)
		foe.setup(id, spec.at, spec.yaw)
		enemies[id] = foe
		foe.health.damaged.connect(func(_pk, applied: float) -> void:
			if applied > 0.0: foe.alert_to(player.global_position))
		foe.health.damaged.connect(func(_pk, applied: float) -> void: _number_for(foe, applied))
		foe.health.damaged.connect(func(pk, applied: float) -> void:
			if applied > 0.0 and pk.source_faction == "player": session.meta.note_hit(applied))
		foe.health.died.connect(func(_pk) -> void: on_enemy_died(id))
		_wire_enemy(foe)
	var ghoul_n: int = ARENA_GHOULS if world_kind != "forest" else int(M1_POOL.ghoul)
	for i in ghoul_n: _add_enemy(enemy_root, "ghoul_%d" % (i + 1), ForestGhoul.new(), zones[i % zones.size()])
	for i in (MORTUS_MAX if world_kind != "forest" else int(M1_POOL.mortus)): _add_enemy(enemy_root, "mortus_%d" % (i + 1), KostasMortus.new(), zones[i % zones.size()])
	audio = AudioMix.new()
	audio.name = "AudioMix"
	add_child(audio)
	AudioMix.apply_volumes(session.settings.volumes)
	sfx = Sfx.new()
	sfx.name = "Sfx"
	add_child(sfx)
	noise.noise_emitted.connect(sfx.on_noise)
	player.health.damaged.connect(func(pk, applied: float) -> void:
		if applied <= 0.0: return
		sfx.play("bite" if pk.kind in ["bite", "melee"] else "hit", player.eye_position())
		if lofi: lofi.add_kick(clampf(applied * 0.004, 0.02, 0.1), fx_rng.randf_range(-0.03, 0.03)))
	var hazard_root := Node3D.new()
	hazard_root.name = "Hazards"
	add_child(hazard_root)
	hazards.root = hazard_root
	hazards.ground_fn = func(q: Vector2) -> float: return map1.height_at(q) if map1 else 0.0
	var spell_root := Node3D.new()
	spell_root.name = "Spells"
	add_child(spell_root)
	projectiles.root = spell_root
	vfx = Vfx.new()
	add_child(vfx)
	projectiles.vfx = vfx
	retro = RetroFx.new()
	add_child(retro)
	retro.setup(self)
	projectiles.prewarm_visuals()
	projectiles.effects = effects
	effects.resist_fn = effect_resist
	arrows.root = spell_root
	arrows.vfx = vfx
	boss_orbs.root = spell_root
	soul_field.root = spell_root
	pcombat = PlayerCombat.new()
	pcombat.name = "PlayerCombat"
	add_child(pcombat)
	pcombat.setup(self)
	espells.setup(self)
	player.health.incoming_mult = espells.player_incoming # Reveal / Curse cuts, the Barrier, MAIN FUNCTION's extra HP [S-05]
	_build_interactables()
	death_panel = DeathPanel.new()
	add_child(death_panel)
	death_panel.next_night_requested.connect(func() -> void: session.restart())
	death_fall = DeathFall.new()
	death_fall.name = "DeathFall"
	death_fall.player = player
	death_fall.rig = pcombat.rig
	death_fall.pc = pcombat
	death_fall.restart_fn = func() -> void: session.restart()
	death_fall.manual = external_driver
	add_child(death_fall)
	portal_entry = PortalEntry.new()
	portal_entry.name = "PortalEntry"
	portal_entry.player = player
	portal_entry.held_rig = pcombat.rig
	portal_entry.arrive_fn = func(to: int, _kind: String) -> void:
		if to == -2: _m1_arrive(int(route.node(route.boss_id).parent), true) # Mortis fallen: back to chunk 5, its portals out
		elif to == Map1World.STAIRS_PORTAL_TO: _m1_arrive(int(route.main_line()[1].id)) # the stairs' top portal: main chunk 1
		elif to == Map1World.SANDBOX_PORTAL_TO: _m1_arrive(int(route.boss_id)) # the Sandbox's shortcut: the Boss node
		else: _m1_arrive(to)
	add_child(portal_entry)
	grimoire_panel = GrimoirePanel.new()
	add_child(grimoire_panel)
	grimoire_panel.setup(self)
	grimoire_panel.close_requested.connect(func() -> void: session.handle_action("grimoire"))
	banner = Banner.new()
	banner.name = "Banner"
	add_child(banner)
	banner.shown.connect(func(_it) -> void: if sfx: sfx.play("chime", player.global_position))
	damage_numbers = DamageNumbers.new()
	damage_numbers.name = "DamageNumbers"
	add_child(damage_numbers)
	_make_hud()
	lofi = LoFiView.new()
	add_child(lofi)
	lofi.setup(player.camera, get_viewport().world_3d, LOFI_SHRINK)
	lofi.grain.visible = false # the art-direction post layer owns grain now
	switch_seq = CharacterSwitch.new()
	add_child(switch_seq)
	switch_seq.setup(self)
	get_viewport().disable_3d = true # the view's SubViewport draws the world
	art = ArtDirection.new()
	art.apply(self)
	if world_kind == "forest": # the Silent Hill night: the camera draws no further than the fog hides [graphics direction]
		player.camera.far = ArtDirection.FAR_CLIP
		art.set_night_sky(env.environment, map1.find_child("Moon", false, false) as DirectionalLight3D) # [Sir, 2026-11-30]
		var floor_mesh: MeshInstance3D = find_child("floor", true, false).find_children("*", "MeshInstance3D", true, false)[0] if find_child("floor", true, false) else null
		if floor_mesh and ResourceLoader.exists(GROUND_MAT) and ResourceLoader.exists(GROUND_SHADER):
			var gm: ShaderMaterial = (load(GROUND_MAT) as ShaderMaterial).duplicate() # the grass's ground colour
			gm.shader = load(GROUND_SHADER)
			gm.set_shader_parameter("color_gradient", load("res://scripts/world/grass_field.gd").night_palette())
			floor_mesh.material_override = gm
	player.settings = session.settings
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.setup(session.settings)
	pause_menu.resume_requested.connect(func() -> void:
		if session.paused(): session.handle_action("pause"))
	pause_menu.restart_requested.connect(func() -> void:
		if session.paused(): session.handle_action("pause")
		session.restart())
	pause_menu.quit_requested.connect(func() -> void: get_tree().quit())
	pause_menu.new_game_requested.connect(new_game)
	pause_menu.block_reason = switch_block_reason # CH-01: the Switch button, greyed out with the reason
	pause_menu.switch_requested.connect(func(id: String) -> void: request_switch(id))
	pause_menu.tutorial_reason = calm_block_reason # "Restart Tutorial": only when calm, with the reason
	pause_menu.tutorial_info = tutorial_menu_info # [plan-tutorial §8] Skip this part, the Tutorials list
	pause_menu.sandbox_reason = sandbox_block_reason # "Start Sandbox" [Sir, 2026-12-01]
	pause_menu.sandbox_requested.connect(func() -> void: start_sandbox())
	pause_menu.tutorial_skip_requested.connect(func() -> void: skip_tutorial_part())
	pause_menu.tutorial_replay_requested.connect(func(id: String) -> void: replay_tutorial_part(id))
	pause_menu.tutorial_restart_requested.connect(func() -> void: restart_tutorial())
	_load_user_settings.call_deferred()
	reset_run()
	if not external_driver:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_hud() -> void:
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.bind_spells(espells) # the Barrier's break event latches the vitals' fracture and break
	prompt = hud.prompt
	mission_hud = hud.mission
	pause_label = hud.pause_label
	route_hud = RouteHud.new() # Map 1's compass [plan-map1-branching-route §5]
	route_hud.setup(self)
	hud.add_child(route_hud)
	boss_bar = BossBar.new() # Mortis's HP [plan-mortis-boss §4]
	hud.add_child(boss_bar)
	chant_hud = BreakthroughHud.new() # Breakthrough Chanting's window [plan-breakthrough-chanting §4]
	chant_hud.name = "BreakthroughHud"
	add_child(chant_hud)
	chant_hud.submitted.connect(_chant_submit)
	chant_hud.left.connect(_chant_close)
	tutorial = Tutorial.new(session.meta)
	tutorial.meta_fn = func() -> RefCounted: return session.meta # follows the profile through the load and a switch
	tutorial.step_changed.connect(_tutorial_show)
	tutorial_ui = TutorialDialogue.new()
	tutorial_ui.name = "TutorialDialogue"
	tutorial_ui.resolver = tutorial_target
	add_child(tutorial_ui)
	tutorial_ui.advance_requested.connect(_tutorial_advance)
	move_child.call_deferred(tutorial_ui, -1) # last: its [Space] is read before any other panel's
	story_ui = StoryPanels.new()
	story_ui.name = "StoryPanels"
	add_child(story_ui)
	story_ui.finished.connect(_story_done)
	tutorial_ui.dismissed.connect(func() -> void: tutorial.acknowledge()) # [Space] on a coach mark
	tutorial.goal_fn = tutorial_goal_met
	tutorial.goal_unmet.connect(func(st: Dictionary) -> void: # stay on the step; its objective again
		show_notice(String(st.get("block", st.get("title", "Not yet."))), 2.0)
		_tutorial_show())
	tutorial.part_finished.connect(func(_p: String) -> void:
		if tutorial.replaying: # a replay from the Tutorials menu ends on its own [§8]
			tutorial.replaying = false
			_tutorial_world()
			return
		if tutorial.complete(): _give_start_loadout()
		elif tutorial.next_part() != "": tutorial.start.call_deferred(tutorial.next_part())) # the parts run on, one after another
	move_child.call_deferred(story_ui, -1) # over everything, its keys first

# The real game only: a test runner never has main as its current scene, so a
# player's saved bindings cannot change what the suites press.
func _load_user_settings() -> void:
	if is_inside_tree() and get_tree().current_scene == self:
		session.settings.path = session.Settings.PATH
		session.settings.load_from()
		slots.root = CharacterSlots.ROOT # CH-01: each character's own profile and run
		session.meta = meta_for(session.settings.character) # the kept profile (pages, rank, chant tiers)
		session.restart() # rebuild the run on the loaded profile
		var snap := slots.load_slot(session.settings.character)
		if not snap.is_empty(): restore_character(snap) # where this character left off
		_tutorial_on_launch()

## The real game's launch [plan-tutorial §8]: a new save begins the tutorial; one quit mid-part resumes that part at
## its start; a done (or pre-tutorial) save plays on.
func _tutorial_on_launch() -> void:
	if tutorial.complete(): return
	var p: Dictionary = tutorial.progress()
	if (p.get("done", []) as Array).is_empty() and String(p.get("at", "")) == "": begin_tutorial()
	else:
		var part: String = tutorial.next_part()
		if part == "pages": _walk_place(0.0)
		if part != "": tutorial.start(part)

# "New game (wipe progress)" [Sir R12]: the meta profile back to nothing
# (pages, rank, chant tiers; saved so in the real game), then a fresh run with
# only the start pages. Settings are untouched.
func new_game() -> void:
	if session.paused(): session.handle_action("pause")
	session.meta.reset()
	session.meta.save() # path "" under tests: nothing written
	session.restart()
	show_notice("New game: progress wiped", 2.5)
	if not external_driver: begin_tutorial() # a new save gets the tutorial [plan-tutorial §8]

# A damage number for an applied hit on an enemy [R14]: orange for Burn ticks
# (merged per enemy), larger for the special's blast, white otherwise.
func _number_for(foe: CharacterBody3D, applied: float) -> void:
	if applied <= 0.0 or damage_numbers == null: return
	var kind := "burn" if _burn_ticking else ("special" if projectiles.detonating == "special" else "direct")
	damage_numbers.spawn(foe.global_position + Vector3(0, foe.HEIGHT + 0.15, 0), applied, kind, foe.enemy_id)

# Settings that are not bindings (the router refreshes itself).
func apply_settings() -> void:
	AudioMix.apply_volumes(session.settings.volumes)
	if pcombat and pcombat.wand and pcombat.wand.has_method("set_character"): pcombat.wand.set_character(session.settings.character) # CH-01: each character's own wand
	if pcombat and pcombat.rig:
		preload("res://scripts/player/grimoire_binding.gd").select(pcombat.rig.book, session.settings.character)
	if grimoire_panel and grimoire_panel.view:
		preload("res://scripts/player/grimoire_binding.gd").select(grimoire_panel.view.book, session.settings.character)
	if damage_numbers != null: damage_numbers.enabled = session.settings.damage_numbers
	GrassFieldScript.view_distance = session.settings.grass_distance
	var gf: Node = find_child("GrassField", true, false)
	if gf: gf.set_distance(session.settings.grass_distance)
	apply_graphics()

# Settings > Graphics [Sir, 2026-11-14], applied live. Window, VSync and the frame
# cap are left alone when a test or benchmark drives the world (external_driver).
func apply_graphics() -> void:
	var g: Dictionary = session.settings.gfx
	if player and player.get("tuning") != null: player.tuning.fov = float(g.fov)
	if art: art.set_grain([0.0, 0.035, 0.06][int(g.film_grain)]) # grain raised a little [graphics direction]
	if lofi:
		lofi.shake_scale = clampf(float(g.camera_shake) / 100.0, 0.0, 1.0) # Screen shake (%)
		lofi.kicks_enabled = lofi.shake_scale > 0.0
	var we: Array = find_children("*", "WorldEnvironment", true, false)
	if not we.is_empty() and RenderingServer.get_current_rendering_method() == "forward_plus":
		(we[0] as WorldEnvironment).environment.volumetric_fog_enabled = bool(g.volumetric_fog)
	var sh := int(g.shadows)
	for l in find_children("*", "DirectionalLight3D", true, false):
		var dl := l as DirectionalLight3D
		dl.shadow_enabled = sh > 0
		dl.directional_shadow_max_distance = 25.0 if sh == 1 else (70.0 if dl.name == "Sun" else 50.0)
	RenderingServer.directional_shadow_atlas_set_size(2048 if sh <= 1 else 4096, true)
	if world_kind == "forest": DarkForest.set_tree_distance(_forest_node, float(g.tree_distance))
	if vfx: vfx.set_quality(int(g.effects), self)
	if retro: retro.set_quality(int(g.effects))
	if external_driver or DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(g.vsync) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(g.fps_cap)
	var want_mode: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][int(g.window_mode)]
	if DisplayServer.window_get_mode() != want_mode: DisplayServer.window_set_mode(want_mode)
	if want_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		var sz: Vector2i = session.settings.WINDOW_SIZES[int(g.window_size)]
		if DisplayServer.window_get_size() != sz:
			DisplayServer.window_set_size(sz)
			var scr := DisplayServer.screen_get_usable_rect()
			DisplayServer.window_set_position(scr.position + (scr.size - sz) / 2)

func _unhandled_key_input(event: InputEvent) -> void:
	if switching: # CH-01: not skippable; no input during the switch
		get_viewport().set_input_as_handled()
		return
	if pause_menu != null and pause_menu.visible:
		if pause_menu.is_capturing(): return # the settings panel is reading a key
		if session.input.action_for_event(event) == "pause":
			pause_menu.back() # leave settings first, then resume
			get_viewport().set_input_as_handled()
			return
	session.handle_event(event)

# Discrete actions rebound to mouse buttons (a wheel or side button).
func _unhandled_input(event: InputEvent) -> void:
	if switching: return
	if event is InputEventMouseButton and event.pressed and (pause_menu == null or not pause_menu.visible):
		session.input.note_event(event) # wheel notches: one-tick presses of held actions (jump, forward...)
		session.handle_event(event)

func _physics_process(delta: float) -> void:
	if external_driver: return
	game_step(delta)

func game_step(delta: float) -> void:
	if switching: return # CH-01: the switch sequence pauses the game
	session.step(delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and session != null:
		session.input.flush()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and session != null:
		session.meta.save() # the records (best hit, kills...) since the last save
		save_character() # CH-01: the exact run, for the next launch

func on_pause_changed(is_paused: bool) -> void:
	pause_label.visible = false # the pause menu replaces the old label
	if pause_menu != null:
		if is_paused: pause_menu.open()
		else: pause_menu.close()
	if tutorial_ui != null: tutorial_ui.visible = not is_paused # [Sir, 2026-12-01] the coach mark and its objective wait under the menu
	if not external_driver:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_paused else Input.MOUSE_MODE_CAPTURED

## While the player lies dead [Sir, 2026-11-29]: every living hostile drops its aggro and stands
## (none clips into the fallen view); the dying ones finish their soul burn-out.
func _death_world_step(delta: float) -> void:
	if not boss_orbs.orbs.is_empty(): boss_orbs.reset() # Mortis's orbs and field end with the player [plan-mortis-boss §3]
	soul_field.end()
	for id in enemies:
		var foe: CharacterBody3D = enemies[id]
		if foe.reserve: continue
		if foe.health.dead: foe.tick(delta, session.run.time, {})
		else: foe.calm()

# One unpaused tick of world rules.
func simulate(intent: Dictionary, delta: float) -> void:
	if player.health.dead:
		_death_world_step(delta)
		return
	player.carry_factor = pcombat.combat.movement_factor()
	player.stats = session.stats # Mov Spd drives the run speed
	if portal_entry != null and portal_entry.active(): # entering a portal: input locked, the sequence walks the player in
		portal_entry.step(delta)
		intent = neutral_intent(intent)
		player._look_queue = Vector2.ZERO
	intent = frozen_intent(intent)
	player.simulate(intent, delta, session.run.time)
	if training: training.check_portals(session.run.time)
	_landing_kick()
	pcombat.simulate(intent, delta, session.run.time)
	footsteps(delta)
	try_interact(intent.get("interact", false))
	noise.prune(session.run.time)
	if notice_time > 0.0: notice_time -= delta
	for n in notices: n[1] -= delta
	notices = notices.filter(func(n): return n[1] > 0.0)

## The intent with nothing pressed or moved (the same keys, each at rest).
static func neutral_intent(intent: Dictionary) -> Dictionary:
	var out := {}
	for k in intent:
		var v: Variant = intent[k]
		match typeof(v):
			TYPE_BOOL: out[k] = false
			TYPE_INT: out[k] = 0
			TYPE_FLOAT: out[k] = 0.0
			TYPE_VECTOR2: out[k] = Vector2.ZERO
			TYPE_VECTOR3: out[k] = Vector3.ZERO
			_: out[k] = v
	return out

# An INT or DOUBLE beam [playtest, 2026-11-28]: the camera is locked on the beam (no looking)
# while it is active; the player still moves (DOUBLE's beams: 70% slower, ESpells' "beam_slow"; INT's: full speed).
func frozen_intent(intent: Dictionary) -> Dictionary:
	if espells.move_locked(): player._look_queue = Vector2.ZERO
	return intent

# What the crosshair is on: {kind: "page"|"", target}.
# A page pickup within PAGE_PICKUP_R of the player counts without looking at it
# [Sir, 2026-11-14]: the nearest one in range wins.
const PAGE_PICKUP_R := 5.0
func page_in_reach() -> Node3D:
	var best: Node3D = null
	var best_d := PAGE_PICKUP_R
	for id in page_pickups:
		var pg: Node3D = page_pickups[id]
		if not pg.visible or not pg.is_inside_tree() or session.grimoire.is_found(id): continue
		var d: float = pg.global_position.distance_to(player.global_position + Vector3(0, 0.9, 0))
		if d <= best_d:
			best_d = d
			best = pg
	return best

func target_in_view() -> Dictionary:
	var near_page := page_in_reach()
	if near_page != null: return {"kind": "page", "target": near_page}
	var ct := chant_target()
	if not ct.is_empty() and (not ct.node.has_method("can_interact") or ct.node.can_interact()): return {"kind": "chant", "target": ct}
	if map1 != null and not (portal_entry != null and portal_entry.active()):
		var pt: Dictionary = map1.portal_in_reach(player.global_position)
		if not pt.is_empty() and pt.node.can_interact() and not pt.node.sealed: return {"kind": "portal", "target": pt}
	var hit: Dictionary = player.look_target()
	if hit.is_empty(): return {"kind": "", "target": null}
	var col: Object = hit.collider
	if col != null and col.has_meta("interact"):
		var it: Node3D = col.get_meta("interact")
		return {"kind": it.kind, "target": it}
	return {"kind": "", "target": null}

# Rising edge of F (interact) acts on what the crosshair is on (one press, one action).
# Returns what happened ("" = nothing under the crosshair).
func try_interact(down: bool) -> String:
	var pressed := down and not interact_was
	interact_was = down
	if not pressed: return ""
	var t := target_in_view()
	if t.kind == "page": return pick_up_page(t.target.target_id)
	if t.kind == "chant": # [F] at a sealed portal: the Breakthrough Chant [plan-breakthrough-chanting §4]
		open_chant(t.target)
		return "chant"
	if t.kind == "portal" and portal_entry != null: # [F] Enter [Sir, 2026-11-30]
		portal_entry.start(t.target.node, int(t.target.to), String(t.target.kind))
		return "portal"
	return ""

# A page in the world: found (listed, locked) until its Code Assembly is solved.
func pick_up_page(id: String) -> String:
	if not session.grimoire.find(id): return ""
	_sync_page_pickups()
	tutorial_event("page_found", id)
	show_notice("New page: %s  -  open the Grimoire (Tab) to unlock" % session.grimoire.page(id).title, 4.0)
	sfx.play("pickup", player.global_position)
	return "page"

# A pickup shows only while its page is not yet found this run (unlocked pages are known for good).
func _sync_page_pickups() -> void:
	for id in page_pickups:
		var on: bool = not session.grimoire.is_found(id) and (map1 == null or bool(page_pickups[id].get_meta("dropped", false)))
		page_pickups[id].visible = on
		for ch in page_pickups[id].get_children():
			if ch is CollisionShape3D: ch.disabled = not on

# ---- CH-01: characters [Sir, 2026-11-29; docs/plan-character-switch.md] ------------------------

## The character's kept profile (made and loaded once; the Wizard's first is the legacy profile).
func meta_for(id: String) -> RefCounted:
	if not _metas.has(id):
		var mp: RefCounted = session.MetaProfile.new()
		mp.path = slots.ensure_profile(id)
		mp.load_from()
		_metas[id] = mp
	return _metas[id]

## The active character's run as it is now (WorldSnapshot).
func capture_character() -> Dictionary:
	return WorldSnapshot.capture(self)

## Saves the active character's exact run (memory always; disk in the real game). A dead character
## has no run to keep: the next load starts it at the camp.
func save_character() -> void:
	var id: String = session.settings.character
	if died_at >= 0.0 or (player != null and player.health.dead):
		_snaps.erase(id)
		return
	var snap := capture_character()
	_snaps[id] = snap
	slots.save(id, snap)
	session.meta.save()

## Applies a snapshot on top of the fresh run main has just started. "" when restored; otherwise
## why it fell back to the camp, keeping the progression it could read.
func restore_character(snap: Dictionary) -> String:
	var why := WorldSnapshot.problem(snap, self)
	if why != "":
		if snap.has("progression") and snap.has("stats") and snap.has("found") and snap.has("loadout") and snap.has("run"): WorldSnapshot.apply_profile(self, snap)
		push_warning("Character snapshot not restored (%s): back to the camp" % why)
		return why
	WorldSnapshot.apply(self, snap)
	_chant_reset() # the restored map's locks (its seed's; a seal broken before the switch is sealed again)
	return ""

## Switches to `id` at once (the 5 s sequence wraps this in stage 4): the departing run is saved,
## the arriving one restored exactly (or started fresh at the camp on its first use).
func switch_character_now(id: String) -> String:
	if not id in session.Settings.CHARACTERS: return "unknown character"
	var from: String = session.settings.character
	if id == from: return ""
	save_character()
	session.meta = meta_for(id)
	session.settings.set_value("character", id) # the wand (apply_settings)
	session.grimoire.found.clear() # a restart keeps found pages through a death; never into the other character's run
	shared_run_seed = map_seed # [plan §5b] a fresh arrival grows its tree from the same run seed
	session.restart() # a fresh run on the arriving profile
	shared_run_seed = -1
	var snap: Dictionary = _snaps.get(id, {})
	if snap.is_empty(): snap = slots.load_slot(id)
	var how := "fresh"
	if not snap.is_empty():
		var why := restore_character(snap)
		how = "restored" if why == "" else "fallback: " + why
	switch_log.append([from, id, how])
	return ""

## CH-01: switching is allowed "anywhere calm" [Sir]: the camp, pathways, a field in its cooldown or
## after a cleared fight. "" when it is; otherwise the reason, shown with the greyed-out option.
func switch_block_reason() -> String:
	var why := calm_block_reason()
	if why == "" and tutorial != null and tutorial.switch_locked(): why = "Finish the tutorial first" # [plan-tutorial §8]
	return why

## "Anywhere calm" (CH-01), shared by the Switch and "Restart Tutorial": "" when calm, else the reason.
func calm_block_reason() -> String:
	if died_at >= 0.0 or player.health.dead: return "Not while dead: return to the camp first"
	if map1 != null and rules.phase == "boss": return "Not during the boss fight"
	if portal_entry != null and portal_entry.active(): return "Not while entering a portal"
	if director.in_combat: return "Not in combat"
	if map1 != null and rules.phase in ["entering", "starting", "combat", "ending"]: return "Not while a fight is starting or running"
	if map1 != null and (map1.chunk.has("exit_job") or map1.sealing()): return "Not while the fog seals the way"
	if training != null and bool(training.active): return "Leave the Training Field first"
	if grimoire_panel != null and grimoire_panel.visible:
		return "Not while chanting" if String(grimoire_panel.mode) == "chant" else "Close the Grimoire first"
	if not espells.int_state.is_empty() or not espells.dbl.is_empty() or espells.beam_active(): return "Not mid-cast or mid-beam"
	if espells.cin_charge_start > -INF or espells.drain_mode != "": return "Not while charging or draining"
	if not projectiles.shots.is_empty(): return "Wait for your spells to land"
	if session.run.time < pcombat.pose_until: return "Not mid-cast or mid-beam"
	return ""

## The menus' Switch: refused with its reason, or done (the 5 s sequence wraps it in stage 4).
func request_switch(id: String) -> String:
	var why := switch_block_reason()
	if why == "" and id == session.settings.character: why = "Already playing the %s" % id.capitalize()
	if why != "":
		show_notice(why, 2.0)
		return why
	if session.paused(): session.handle_action("pause") # back to the game for the arrival
	if switch_seq != null and not external_driver: # the 5 s sequence (it switches behind the map)
		switching = true
		session.input.flush()
		switch_seq.start(id)
		return ""
	switch_character_now(id)
	show_notice("Now playing the %s" % id.capitalize(), 2.5)
	return ""

## The sequence has landed: play resumes.
func end_switch_sequence() -> void:
	switching = false
	session.input.flush()
	player._look_queue = Vector2.ZERO # mouse moved during the sequence does not jump the view
	show_notice("Now playing the %s" % String(session.settings.character).capitalize(), 2.5)

## A character's saved run without loading it (the switch map shows where they are).
func peek_character(id: String) -> Dictionary:
	var snap: Dictionary = _snaps.get(id, {})
	return snap if not snap.is_empty() else slots.load_slot(id)

## A pooled enemy by id (made if a restored run had more than this one has yet).
func ensure_enemy(id: String, kind: String) -> CharacterBody3D:
	if enemies.has(id): return enemies[id]
	var foe: CharacterBody3D = _new_enemy(kind)
	_add_enemy(get_node("Enemies"), id, foe, zones[0])
	_to_reserve(foe)
	return foe

## A new (unplaced) hostile of `kind`: sprite, ghoul, mortus or mortis (the boss).
func _new_enemy(kind: String) -> CharacterBody3D:
	match kind:
		"sprite": return BlightedSprite.new()
		"ghoul": return ForestGhoul.new()
		"mortis": return Mortis.new()
	return KostasMortus.new()

# Death [Sir R5]: the run is lost, what was learned is kept.
func show_death_panel() -> void:
	_snaps.erase(session.settings.character) # CH-01: only this character's run is lost; the other's is untouched
	slots.clear(session.settings.character) # its saved run too: the next load starts it at the camp
	var pr: RefCounted = session.progression
	# [Sir, 2026-11-29] no YOU DIED panel: the fall, the grimoire's light, then the camp.
	if death_fall and death_fall.rig: death_fall.start()
	else: death_panel.show_panel("Fell at level %d with %d kills." % [pr.level, pr.kills], "YOU DIED", "Return to camp")

# ---- pages in the world -----------------------------------------------------

func _build_interactables() -> void:
	var root := Node3D.new()
	root.name = "Interactables"
	add_child(root)
	if map1: for id in DarkForest.page_ids() + MAP_TUTORIAL_PAGES + [TUTORIAL_PAGE]: page_spots[id] = zones[0].at # Map 1: every page waits for a drop
	for id in page_spots:
		var pg: StaticBody3D = Interactable3D.new()
		root.add_child(pg)
		pg.setup("page", id, page_spots[id] + Vector3(0, 0.6, 0), Vector3(0.6, 0.6, 0.6))
		if DarkForest.prop_available("Scroll_1"): # Phase 4: a lost page is a scroll
			var scroll: Node3D = DarkForest.prop("Scroll_1", 0.5)
			scroll.name = "Scroll"
			scroll.position.y = 0.15
			scroll.rotation_degrees = Vector3(0, 25, -20)
			pg.add_child(scroll)
		var leaf := MeshInstance3D.new()
		leaf.visible = not DarkForest.prop_available("Scroll_1")
		var lm := BoxMesh.new()
		lm.size = Vector3(0.32, 0.42, 0.02)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.86, 0.45)
		lmat.emission_enabled = true
		lmat.emission = Color(1.0, 0.75, 0.3)
		lmat.emission_energy_multiplier = 2.0
		lm.material = lmat
		leaf.mesh = lm
		leaf.name = "Leaf"
		leaf.position.y = 0.3
		leaf.rotation_degrees = Vector3(-15, 25, 0)
		pg.add_child(leaf)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.8, 0.4)
		glow.light_energy = 1.5
		glow.omni_range = 3.0
		glow.position.y = 0.3
		pg.add_child(glow)
		page_pickups[id] = pg
		pg.add_to_group("world:page:" + id) # a coach mark's world target [plan-tutorial §1]
func hide_overlays() -> void:
	if chant_hud != null and chant_hud.is_open(): _chant_close(false)
	if grimoire_panel != null and grimoire_panel.visible:
		grimoire_panel.close()
		if pcombat.rig and not player.health.dead: pcombat.rig.equip(true)
	if not external_driver and not session.paused(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# Tab (the router opened the "grimoire" overlay): the world keeps running [Sir].
# Why the Grimoire may not open right now ("" = it may). Nothing blocks it since
# the Gambler set went [S-05]; the panel still asks.
func grimoire_blocked() -> String:
	return ""

func close_grimoire() -> void:
	if grimoire_panel != null and grimoire_panel.visible: session.handle_action("grimoire")

func show_grimoire() -> void:
	if pcombat.rig: pcombat.rig.equip(false)
	grimoire_panel.open("grimoire")
	if not external_driver: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Where the player is, for the Player ID card: the clearing's name in the forest.
func location_name() -> String:
	if world_kind != "forest": return "Training Arena"
	var reg: Dictionary = map1.region_of(player.global_position) if map1 else {"kind": ""}
	match String(reg.kind):
		"camp": return "Dark Forest, Camp Ember"
		"pathway": return "Dark Forest, a pathway"
		"chunk": return "Dark Forest, clearing %d" % int(reg.chunk.index)
	return "Dark Forest, deep in the trees"

# The MVP has one region at world level 1 (later regions raise it).
func world_level() -> int:
	return 1

static func _num(x: float) -> String:
	return str(roundi(x)) if absf(x - roundf(x)) < 0.05 else "%.1f" % x

# The player's effects [R14]: each status with its plain-words description (live
# numbers), buff or debuff, and the time left. The held book's status page (page 5)
# shows them; the T overlay was removed [Sir, 2026-11-21].
func effect_rows(now: float) -> Array:
	var out := []
	for st in player_statuses(now):
		var id: String = st.id
		var vals := {}
		var until_text := ""
		match id:
			"Concuss":
				vals = {"pct": _num((1.0 - BlightedSprite.CONCUSS_MULT) * 100.0)}
			"Burn":
				var e: Dictionary = effects.active.get("player", {}).get("Burn", {})
				vals = {"dps": _num(float(e.get("pow", 100.0)) * float(EffectSystem.DEFS.Burn.dps_pct))}
			"Entry Point":
				vals = {"pow": _num((ESpells.MAIN.pow - 1.0) * 100.0), "hp": _num(espells.extra_hp), "mp": _num(espells.extra_mp)}
				until_text = "while in combat"
			"Amplify":
				var v: Array = ESpells.amplify_for(espells.amp_letter)
				vals = {"letter": espells.amp_letter, "pow": _num(v[0] * 100.0), "mp": _num(v[1] * 100.0), "mov": _num(v[2] * 100.0), "mastery": _num(v[3] * 100.0)}
			"Medical Reserve":
				vals = {"pct": _num(espells.reserve_pct * 100.0)}
			"Barrier":
				vals = {"hp": _num(espells.barrier_hp), "max": _num(espells.barrier_max(now))}
				until_text = "while up"
		var detail: String = espells.amp_letter if id == "Amplify" else ("%d%%" % roundi(espells.curse(id, now) * 100.0) if id == "Curse of Ra" else "")
		out.append({"detail": detail, "id": id, "name": EffectSystem.display_name(id), "kind": EffectSystem.kind_of(id), "text": EffectSystem.describe(id, vals), "s": st.s, "until_text": until_text, "stacks": int(st.get("stacks", 1))}) # page 5's ×N badge [U-01]; nothing on the player stacks yet (each refreshes)
	return out

# Footstep noise: running and dashing/sliding are heard, crouching is silent.
func footsteps(delta: float) -> void:
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	footstep_timer -= delta
	if speed < 0.5 or not player.is_on_floor() or player.crouching:
		return
	if footstep_timer <= 0.0:
		noise.emit_noise(player.global_position, DASH_NOISE if player.sprinting else WALK_NOISE, "footsteps", "player", session.run.time)
		footstep_timer = STEP_INTERVAL

func level_solids() -> Array:
	return static_solids.duplicate()

# Walkers' grid (every solid) and the Sprites' climb grid: a solid whose top a
# Sprite can climb to (<= CLIMB_MAX) is passable there [R12].
const NAV_DEFER_US := 4000 # a frame the map spent this long building leaves its nav rebuild to the next [M-07]
## `split` (Map 1 at run time): the walkers' grid now, the climbers' the next frame, so no
## frame pays for both [M-07]. A load, a restart or a test rebuilds both at once.
var _climb_job := {}
var _nav_next := false # a nav rebuild asked for next frame (at its start, before the map builds anything)
func _rebuild_navs(split := false) -> void:
	if map1: map1.hold_frame = true # and that frame builds nothing more [M-07]
	var _prof_t := Time.get_ticks_usec()
	var b: Array = []
	if map1:
		b = map1.nav_bounds()
		nav.setup(b[0], b[1], 1.0)
		nav.surface = map1
		static_solids = map1.solids() + (_fixed_solids if map1.camp_loaded else [])
	var all := level_solids()
	var heights := {}
	nav.rebuild(all, heights)
	_climb_job = {"bounds": b, "all": all, "heights": heights}
	if not (split and map1): _rebuild_climb()
	Map1World.mark("nav_rebuild", _prof_t) # diagnostics only (tests/render/map1_transitions.gd)

## The Sprites' climb grid from the walkers' rebuild (its solids and heights).
func _rebuild_climb() -> void:
	if _climb_job.is_empty(): return
	var _prof_t := Time.get_ticks_usec()
	var job := _climb_job
	_climb_job = {}
	if map1:
		map1.hold_frame = true
		nav_climb.setup(job.bounds[0], job.bounds[1], 1.0)
		nav_climb.surface = map1
	nav_climb.rebuild((job.all as Array).filter(func(bb: AABB) -> bool: return bb.end.y > (nav.surface.height_at(Vector2(bb.get_center().x,bb.get_center().z)) if nav.surface else 0.0) + BlightedSprite.CLIMB_MAX + 0.01), job.heights)
	Map1World.mark("nav_climb", _prof_t)

# Line of sight for enemies: nothing on the world layer between the points.
func clear_line(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# A hard landing kicks the view down a little (presentation only).
func _landing_kick() -> void:
	var on := player.is_on_floor()
	if not on: fall_speed = maxf(fall_speed, -player.velocity.y)
	elif not was_on_floor and fall_speed > 3.5:
		lofi.add_kick(-clampf((fall_speed - 3.5) * 0.02, 0.01, 0.06), 0.0)
		sfx.play("footstep", player.global_position)
	if on: fall_speed = 0.0
	was_on_floor = on

# Blast targets: living enemies (chest height) and, for hazards, the player.
func combat_targets() -> Array:
	var out: Array = []
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		if not e.health.dead and e.visible:
			out.append({"id": id, "pos": e.global_position + Vector3(0, 1.0, 0), "radius": e.RADIUS, "health": e.health, "body": e,
				"a": e.global_position + Vector3(0, e.RADIUS, 0), "b": e.global_position + Vector3(0, e.HEIGHT - e.RADIUS, 0)}) # a-b: the capsule axis
	if training: out.append_array(training.targets()) # dummies and boards, while the player is in the field
	return out

func hazard_targets() -> Array:
	var out := combat_targets()
	var ax: Array = BlightedSprite.capsule_axis(player) # the controller's capsule as it is now (crouch and slide too) [R12]
	out.append({"id": "player", "pos": (ax[0] + ax[1]) * 0.5, "radius": player.RADIUS, "health": player.health, "a": ax[0], "b": ax[1]})
	return out

# Session hook: fires and blasts after the actors move.
func effects_step(delta: float) -> void:
	hazards.tick(delta, session.run.time, {"targets": hazard_targets(), "los": clear_line, "noise": noise})
	projectiles.tick(delta, session.run.time, {"targets": combat_targets(), "ray": world_ray, "los": clear_line, "noise": noise})
	espells.tick(delta, session.run.time)
	arrows.tick(delta, session.run.time, {"player": player, "player_health": player.health, "ray": world_ray, "shield_r": espells.barrier_radius()})
	boss_orbs.tick(delta, session.run.time, {"player": player, "player_health": player.health, "ray": world_ray, "shield_r": espells.barrier_radius()})
	_soul_field_step(session.run.time)
	if training: training.tick(delta, session.run.time)
	vfx.tick(session.run.time)
	_effect_ticks(session.run.time)

## The Soul Field [plan-mortis-boss §2]: inside it the player is slowed (refreshed each tick, gone 0.2 s after).
func _soul_field_step(now: float) -> void:
	soul_field.tick(now)
	if soul_field.inside(player.global_position, now) and not player.health.dead:
		session.stats.add_modifier("soul_field", "mov_spd", soul_field.mov_mult, 0.0, now + 0.2)

# Effect damage (Burn) becomes DamagePackets: one packet id per tick, so a
# tick lands once however often it is offered.
func _effect_ticks(now: float) -> void:
	for ev in effects.tick(now):
		var h: Node = enemies[ev.target].health if enemies.has(ev.target) else (player.health if ev.target == "player" else (training.health_of(String(ev.target)) if training else null))
		if h == null or h.dead: continue
		if not effect_packets.has(ev.action_id): effect_packets[ev.action_id] = CombatController.next_id()
		if String(ev.effect) == "Siphon": # Mortis drains the player and heals as much [plan-mortis-boss §2]
			var src: Node = enemies.get(String(ev.source))
			var hp0: float = h.hp
			h.apply(DamagePacket.new(effect_packets[ev.action_id], String(ev.source), "infected", ev.amount, "drain"), now)
			if src != null and not src.health.dead: src.health.hp = minf(src.health.max_hp, src.health.hp + maxf(0.0, hp0 - h.hp))
			continue
		_burn_ticking = true
		h.apply(DamagePacket.new(effect_packets[ev.action_id], String(ev.source), "player", ev.amount, "fire"), now)
		_burn_ticking = false
	if effect_packets.size() > 512: effect_packets.clear() # ids only matter within a tick's offer

# The first world surface between two points (layer 1: the level): {position, normal} or {}.
func world_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q)

# Session hook: enemies think and move after the player each tick.
## The frame start's navigation: a pending rebuild, else the climb half of last frame's [M-07].
func nav_step() -> void:
	if nav_dirty or _nav_next:
		_rebuild_navs(map1 != null)
		nav_dirty = false
		_nav_next = false
	elif not _climb_job.is_empty(): _rebuild_climb()

func actors_step(delta: float, now: float) -> void:
	nav_step()
	if map1: _map1_step(delta, now)
	var ctx := {"player": player, "player_health": player.health, "noise": noise.events, "nav": nav_climb, "los": clear_line, "concuss": concuss, "ray": world_ray}
	var any_aggro := false
	var awake: Dictionary = _awake_sprites()
	_push_player(delta)
	for id in enemies:
		var foe: CharacterBody3D = enemies[id]
		if foe.reserve: continue
		if foe.kind == "sprite" and not awake.has(id) and world_kind == "forest" and not foe.health.dead and foe.state == BlightedSprite.State.IDLE_ROAM and not foe.inert:
			foe.set_dormant(true) # past the 20 awake: it waits, idle, until a slot frees
			continue
		# Distant idle residents keep their identity and health; combat always runs at full rate.
		foe.set_dormant(world_kind == "forest" and not foe.reserve and not foe.inert and not foe.health.dead and foe.state == BlightedSprite.State.IDLE_ROAM and foe.distance_to_player(player) > 64.0 and not effects.has(id, "Burn", now))
		if foe.dormant: continue
		enemies[id].speed_mult = espells.enemy_speed_mult(id, now) # Reveal, Curse of Ra [S-05]
		enemies[id].atk_mult = 1.0
		enemies[id].cd_mult = espells.enemy_cd_mult(id, now) # Curse of Ra: longer skill cooldowns
		enemies[id].shield_r = espells.barrier_radius() # the Barrier is the target while it is up
		var rs: float = float(foe.resist)
		if rs < 1.0: # Kostas Mortus: every stat reduction halved
			foe.speed_mult = 1.0 - (1.0 - foe.speed_mult) * rs
			foe.atk_mult = 1.0 - (1.0 - foe.atk_mult) * rs
		ctx.nav = nav_climb if foe.can_climb else nav # the Ghoul and Mortus walk round ledges [Sir 2026-11-15b]
		enemies[id].tick(delta, now, ctx)
		if enemies[id].aggroed: any_aggro = true
	_respawn(now)
	if training and training.wants_combat(): any_aggro = true # the Training Field's Sprites: In-Combat while they stand [plan-tutorial §6]
	director.update(now, any_aggro)

# The 20 Sprites allowed awake [Sir, 2026-11-15]: every fighting one first, then
# the nearest idle ones within the dormancy radius. Returns {id: true}.
func _awake_sprites() -> Dictionary:
	var out := {}
	var idle: Array = []
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		if e.kind != "sprite" or e.reserve or e.health.dead or not e.visible: continue
		if e.state != BlightedSprite.State.IDLE_ROAM or e.inert: out[id] = true
		elif e.distance_to_player(player) <= 64.0: idle.append(id)
	idle.sort_custom(func(a, b): return enemies[a].distance_to_player(player) < enemies[b].distance_to_player(player))
	for id in idle:
		if out.size() >= AWAKE_SPRITES: break
		out[id] = true
	return out

# Start-of-run placement: up to four Sprites per zone within the population cap, except
# each fourth, Forest Ghoul pairs in those, and a Kostas Mortus beside each page in
# its own clearing. The arena keeps its old Sprite layout and parks the rest.
func _place_roster(occupied: Array) -> void:
	if map1:
		for e in enemies.values():
			e.reset_to(zones[0].at, 0.0, noise.last_id())
			_to_reserve(e)
		return
	var forest := world_kind == "forest"
	var sprite_zones: Array = []
	var ghoul_zones: Array = []
	for i in zones.size():
		if forest and i % GHOUL_ZONE_EVERY == GHOUL_ZONE_EVERY - 1: ghoul_zones.append(zones[i])
		else: sprite_zones.append(zones[i])
	var ns := 0
	var nr := 0
	var nm := 0
	var mortus_spots: Array = _mortus_spots() if forest else []
	var sprite_cap: int = FOREST_POPULATION - ghoul_zones.size() * 2 - mortus_spots.size() if forest else zones.size()
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		var spec: Dictionary = {}
		var at := Vector3.ZERO
		var keep := false
		match e.kind:
			"sprite":
				spec = sprite_zones[ns % sprite_zones.size()]
				var slot: int = ns / sprite_zones.size()
				at = spec.at + (Vector3(-0.8 if slot % 2 == 0 else 0.8, 0, -0.8 if slot < 2 else 0.8) if forest else Vector3.ZERO)
				keep = ns < sprite_cap and (not forest or slot < 4)
				ns += 1
			"ghoul":
				if not ghoul_zones.is_empty() and nr < ghoul_zones.size() * 2:
					spec = ghoul_zones[nr / 2]
					at = spec.at + Vector3(-1.2 if nr % 2 == 0 else 1.2, 0, 0)
					keep = true
				else: spec = zones[0]
				nr += 1
			"mortus":
				if nm < mortus_spots.size():
					spec = {"at": mortus_spots[nm], "yaw": 0.0}
					at = mortus_spots[nm]
					keep = true
				else: spec = zones[0]
				nm += 1
		if at == Vector3.ZERO: at = spec.at
		if forest and keep and Vector2(at.x - spawn.at.x, at.z - spawn.at.z).length() <= float(e.aggro_r) + 4.0: keep = false # a quiet start: nobody within detection of the camp
		if forest and keep:
			var initial := _initial_forest_spawn(at, occupied)
			if initial.is_empty(): keep = false
			else:
				at = initial.at
				occupied.append(at)
		e.reset_to(at, spec.yaw, noise.last_id())
		if not keep: _to_reserve(e)

# Where each Kostas Mortus guards: 4 m from each page lying in the forest, one per clearing.
func _mortus_spots() -> Array:
	var out: Array = []
	var seen := {}
	for id in page_spots:
		var spot: Vector3 = page_spots[id]
		var ci: int = DarkForest.clearing_at(spot)
		if seen.has(ci): continue
		seen[ci] = true
		out.append(spot + Vector3(4.0, 0, 0))
		if out.size() >= MORTUS_MAX: break
	return out

# One enemy of the roster: placed and wired like the Sprite pool.
func _add_enemy(enemy_root: Node3D, id: String, foe: CharacterBody3D, spec: Dictionary) -> void:
	enemy_root.add_child(foe)
	foe.setup(id, spec.at, spec.yaw)
	enemies[id] = foe
	foe.health.damaged.connect(func(_pk, applied: float) -> void:
		if applied > 0.0: foe.alert_to(player.global_position))
	foe.health.damaged.connect(func(_pk, applied: float) -> void: _number_for(foe, applied))
	foe.health.damaged.connect(func(pk, applied: float) -> void:
		if applied > 0.0 and pk.source_faction == "player": session.meta.note_hit(applied))
	foe.health.died.connect(func(_pk) -> void: on_enemy_died(id))
	_wire_enemy(foe)

func _wire_enemy(foe: CharacterBody3D) -> void:
	foe.health.damaged.connect(func(pk, applied: float) -> void: # damage dealt keeps the player in combat [S-05]
		if pk.source_faction == "player" and applied > 0.0: espells.mark_combat(session.run.time))
	var base_mult: Callable = foe.health.incoming_mult # Kostas Mortus: half from the front
	var eid := String(foe.enemy_id)
	foe.health.incoming_mult = func(pk) -> float: # Reveal: +30% taken (Life Drain ignores it)
		return (float(base_mult.call(pk)) if base_mult.is_valid() else 1.0) * espells.enemy_taken_mult(eid, pk, session.run.time)
	if foe.kind == "mortus" or foe.kind == "mortis": foe.hit_fx = func(at: Vector3) -> void: if vfx: vfx.mortus_impact(at, session.run.time)
	else: foe.hit_fx = func(at: Vector3) -> void: if vfx: vfx.enemy_hit(at, session.run.time)
	if foe.kind == "ghoul": foe.arrows = arrows
	if foe.kind == "mortus": foe.knock_player = knock_player
	if foe.kind == "mortis": _wire_mortis(foe)

## Mortis's hooks [plan-mortis-boss §2-3]: his orbs, the raised undead, Siphon, the Soul Field.
func _wire_mortis(foe: CharacterBody3D) -> void:
	foe.orbs = boss_orbs
	foe.raise_fn = func(kind: String, at: Vector3) -> CharacterBody3D: return _raise_undead(kind, at)
	foe.raised_alive_fn = raised_alive
	foe.siphon_fn = func(now: float) -> void: effects.apply("player", "Siphon", Mortis.c("siphon", "duration"), now, String(foe.enemy_id), player.health.max_hp)
	foe.field_fn = func(at: Vector3, now: float) -> void:
		soul_field.start(at, Mortis.c("shackle", "radius"), Mortis.c("shackle", "duration"), Mortis.c("shackle", "mov_mult"), now)
		show_notice("Soul Shackle", 2.0)

## Call of the Undead: one raised hostile at `at`, hunting at once, outside the fight's spawn budget.
func _raise_undead(kind: String, at: Vector3) -> CharacterBody3D:
	if map1 == null: return null
	var e := _m1_place(kind, at, true)
	e.set_meta("raised", true)
	return e

## Raised undead alive now (the cap counts these).
func raised_alive() -> int:
	var n := 0
	for e in enemies.values():
		if not e.reserve and not e.health.dead and e.has_meta("raised"): n += 1
	return n

## The boss in play (alive or falling), or null.
func boss() -> CharacterBody3D:
	for e in enemies.values():
		if e.kind == "mortis" and not e.reserve: return e
	return null

# EffectSystem.resist_fn: Kostas Mortus takes half of every effect.
func effect_resist(target_id: String) -> float:
	return float(enemies[target_id].resist) if enemies.has(target_id) else 1.0

# Knockback on the player [Sir, 2026-11-15]: pushed `dist` metres along `dir` over a
# short slide; casting is locked while it lasts (pcombat.control_until).
const KNOCK_SPEED := 30.0
func knock_player(dir: Vector3, dist: float) -> void:
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.01: return
	player_knock = {"dir": d.normalized(), "left": dist}
	pcombat.control_until = maxf(pcombat.control_until, session.run.time + dist / KNOCK_SPEED + 0.05)

func _push_player(delta: float) -> void:
	if player_knock.is_empty(): return
	var step: float = minf(float(player_knock.left), KNOCK_SPEED * delta)
	var col := player.move_and_collide(player_knock.dir * step)
	if col != null and col.get_normal().angle_to(Vector3.UP) <= player.floor_max_angle: # a slope, not a wall: slide up it [2026-11-30]
		col = player.move_and_collide(col.get_remainder().slide(col.get_normal()))
		if col != null and col.get_normal().angle_to(Vector3.UP) <= player.floor_max_angle: col = null
	player_knock.left = float(player_knock.left) - step
	if col != null or float(player_knock.left) <= 0.001: player_knock = {} # a tree or rock stops the push

# Concuss [Sir R8]: Mov Spd x0.2 until `until`; re-applying refreshes (same id). The
# player has no Atk Spd any more [S-02]: the basic attack keeps its fixed rate.
func concuss(until: float, mult: float) -> void:
	session.stats.add_modifier("concuss", "mov_spd", mult, 0.0, until)
	show_notice("CONCUSSED", 1.0)

# A kill: EXP and the kill count go straight to Progression [Sir: no orbs]; the
# Sprite's effects end; its respawn clock starts.
func on_enemy_died(id: String) -> void:
	espells.on_kill(session.run.time, enemies[id].global_position if enemies.has(id) else Vector3.INF) # VARIABLE's Medical Reserve (its motes leave the fallen hostile)
	effects.clear_target(id)
	dead_at[id] = session.run.time
	if enemies[id].kind == "mortis": # level-up XP: exactly what the player's level still needs [plan-mortis-boss §2]
		var pr: RefCounted = session.progression
		enemies[id].kill_exp = maxi(1, pr.exp_required(pr.level) - pr.exp)
	session.progression.on_kill(0 if enemies[id].has_meta("no_exp") else int(enemies[id].kill_exp)) # Sprite 25, Ghoul 35, Mortus 200 [Sir, 2026-11-15]; Mortis's raised fall with him for nothing
	session.meta.note_kill(session.progression.kills)
	if map1: rules.on_kill(String(enemies[id].kind)) # no page drops: pages lie in their chunks [plan §4]
	if map1 and enemies[id].kind == "mortis": _mortis_fell(enemies[id])

## Mortis falls [plan-mortis-boss §2-3]: his raised undead fall with him, his orbs and field end, the Boss
## node is cleared for good, a page drops at his feet, and the way back opens.
func _mortis_fell(m: CharacterBody3D) -> void:
	var now := session.run.time
	for e in enemies.values():
		if e != m and e.has_meta("raised") and not e.reserve and not e.health.dead:
			e.set_meta("no_exp", true)
			e.health.apply(DamagePacket.new(CombatController.next_id(), "mortis", "player", e.health.hp + 1.0, "test"), now)
	boss_orbs.reset()
	soul_field.end()
	route.node(route.boss_id).cleared = true
	boss_page = _boss_drop_page(m.global_position + m.facing * 1.5)
	boss_defeated()

## The boss's page: one still to find that no chunk holds; "" when none is left.
func _boss_drop_page(at: Vector3) -> String:
	var given := {}
	for n in route.nodes: if String(n.page_id) != "": given[String(n.page_id)] = true
	var pool := page_pool().filter(func(pid): return not given.has(pid))
	if pool.is_empty(): pool = page_pool()
	if pool.is_empty(): return ""
	var pid: String = pool[0]
	var pg: Node3D = page_pickups[pid]
	pg.global_position = Vector3(at.x, map1.height_at(Vector2(at.x, at.z)) + 0.6, at.z)
	pg.set_meta("dropped", true)
	_sync_page_pickups()
	return pid

# The spawner: a dead Sprite goes back to the pool after RESPAWN_S; while fewer
# than TARGET_ALIVE are in play (and never more than MAX_ALIVE), one comes out
# every SPAWN_EVERY_S at a zone outside the player's aggro range (no pop-in attacks).
func _respawn(now: float) -> void:
	if map1:
		for id in dead_at.keys():
			if now - dead_at[id] < M1_CORPSE_S or enemies[id].inert: continue
			_to_reserve(enemies[id])
			dead_at.erase(id)
		return
	for id in dead_at.keys():
		if now - dead_at[id] < RESPAWN_S or enemies[id].inert: continue
		if enemies[id].kind == "mortus": continue # an elite stays down for the run
		_to_reserve(enemies[id])
		dead_at.erase(id)
	if not spawning or now < next_spawn: return
	if alive_count() >= (FOREST_POPULATION if world_kind == "forest" else mini(TARGET_ALIVE, MAX_ALIVE)): return
	# Failed attempts are also rate-limited, so a blocked source cannot query every tick.
	next_spawn = now + (FOREST_SPAWN_EVERY_S if world_kind == "forest" else SPAWN_EVERY_S)
	for e in enemies.values():
		if not e.reserve: continue
		if e.kind == "mortus" or (e.kind == "ghoul" and world_kind != "forest"): continue # elites are placed, not spawned
		for attempt in 8:
			var spot := _free_zone()
			if spot.is_empty(): return
			var jitter := Vector3(spawn_rng.randf_range(-2.0, 2.0), 0, spawn_rng.randf_range(-2.0, 2.0))
			var candidate := _spawn_candidate(spot.at + jitter, e)
			if candidate.is_empty(): continue
			if not nav.find_path(spot.at, candidate.at).ok: continue
			e.reset_to(candidate.at, spot.yaw)
			return
		return

# Validate the final jittered position, including bodies not yet reflected in navigation.
func _spawn_candidate(at: Vector3, foe: CharacterBody3D) -> Dictionary:
	if nav.surface: at.y = nav.surface.height_at(Vector2(at.x, at.z))
	if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() <= spawn_clear(): return {}
	if nav.blocked(nav.cell_of(at)): return {}
	var ground := world_ray(at + Vector3.UP * 0.5, at - Vector3.UP * 0.5)
	if ground.is_empty() or ground.normal.y < cos(foe.floor_max_angle): return {}
	var pos: Vector3 = ground.position
	if absf(pos.y - at.y) > 0.1: return {}
	for offset in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var edge: Vector3 = pos + offset * BlightedSprite.RADIUS
		var support := world_ray(edge + Vector3.UP * 0.2, edge - Vector3.UP * 0.2)
		if support.is_empty() or absf(support.position.y - pos.y) > 0.1 or support.normal.y < cos(foe.floor_max_angle): return {}
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = foe.get_node("Shape").shape
	query.transform = Transform3D(Basis.IDENTITY, pos + Vector3.UP * (BlightedSprite.HEIGHT * 0.5 + 0.02))
	query.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(): return {}
	# Use current transforms: another actor may have moved/reset earlier in this same tick.
	for other in enemies.values():
		if other == foe or other.reserve or other.health.dead or not other.visible: continue
		var d: Vector3 = other.global_position - pos
		if absf(d.y) < BlightedSprite.HEIGHT and Vector2(d.x, d.z).length() < BlightedSprite.RADIUS * 2.0 + 0.05: return {}
	return {"at": pos}

func alive_count() -> int:
	var n := 0
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		if not e.reserve and not e.health.dead and e.visible: n += 1
	return n

# How far from the player a Sprite may come out: past its detection in the forest;
# 20 m in the 120 x 80 m arena, which a 50 m detection would leave without a zone.
func spawn_clear() -> float:
	return BlightedSprite.AGGRO_R + 4.0 if world_kind == "forest" else 20.0

func _free_zone() -> Dictionary:
	var ok: Array = zones.filter(func(z): return Vector2(z.at.x - player.global_position.x, z.at.z - player.global_position.z).length() > spawn_clear())
	return ok[spawn_rng.randi() % ok.size()] if not ok.is_empty() else {}

func _to_reserve(e: CharacterBody3D) -> void:
	e.set_dormant(true)
	e.reserve = true
	e.visible = false
	e.get_node("Shape").disabled = true
	e.velocity = Vector3.ZERO
	e.aggroed = false

# Initial scene construction precedes physics registration; use the conservative nav grid.
func _initial_forest_spawn(at: Vector3, occupied: Array) -> Dictionary:
	var candidates := [at]
	var cell := nav.cell_of(at)
	for z in range(-2,3):
		for x in range(-2,3):
			candidates.append(nav.centre_of(cell+Vector2i(x,z)))
	candidates.sort_custom(func(a,b): return a.distance_squared_to(at)<b.distance_squared_to(at))
	for p in candidates:
		if nav.blocked(nav.cell_of(p)): continue
		var clear := true
		for other in occupied:
			if Vector2(p.x-other.x,p.z-other.z).length_squared()<0.65*0.65:
				clear = false
				break
		if clear:
			if nav.surface: p.y = nav.surface.height_at(Vector2(p.x,p.z))
			return {"at":p}
	return {}

# Tests: every enemy out of play (hidden, no collision, no AI) until the next
# reset; the ids in `keep` stay as inert target dummies (visible, hittable, no AI).
func park_enemies(keep := []) -> void:
	spawning = false
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		e.inert = true
		e.set_dormant(false)
		e.aggroed = false
		e.velocity = Vector3.ZERO
		if id in keep: continue
		e.visible = false
		e.get_node("Shape").disabled = true
	director.reset()

# Rank and level-ups get the top-centre banner [R15], not a small notice.
# The 16-bit dither follows the world view's pixel grid (it changes with the window).
## A rank-up shows nothing [Sir, 2026-11-30]: the rank still rises (Progression) and the progression strip
## shows the new rank; the popup is gone, like the level-up's.
func _on_ranked(_rank: String, _points: int) -> void:
	pass

func _on_leveled(_level: int, _points: int) -> void:
	pass # no level-up banner [Sir, 2026-11-29]: the wand's HUD shows the level

# A notification (level up, rank up, page found or unlocked, not enough MP, on
# cooldown...): newest last; the same text again only refreshes its timer.
var notices_shown: Array[String] = [] # the last notices shown (tests read it; they expire from `notices`)
# ---------------------------------------------------------------- the tutorial [Sir, 2026-11-30; plan-tutorial]
## While the Grimoire talks the world waits (the session skips its tick) and Space only speaks to it.
func tutorial_paused() -> bool:
	if story_ui != null and story_ui.playing(): return true # the story panels: the world waits under them
	# The Grimoire talks, a coach mark waits on [Space] (the player frozen [Sir, 2026-12-01]), or the walk-in plays.
	return tutorial != null and tutorial.running() and (tutorial.talking() or tutorial.frozen() or tutorial.scene())

## "Restart Tutorial" [Sir, 2026-12-01; plan-tutorial §8]: a pages reset. Only when calm; "" when done, else why not.
func restart_tutorial() -> String:
	var why := calm_block_reason()
	if why != "":
		show_notice(why, 2.0)
		return why
	begin_tutorial()
	return ""

## A tutorial from its start [plan-tutorial §3, §8] (a new save, New game, or "Restart Tutorial"): the profile's pages
## back to the tutorial's start (COUT and CIN owned and sealed; MAIN on the path; the rest to find on the map), the
## rewards ledger cleared, a fresh run (level 1, no XP, an empty loadout, no Training Field portal), the player down
## the road for the walk-in; then the intro from panel 1, the Grimoire's hello, the walk-in and Part 1.
func begin_tutorial() -> void:
	if session.paused(): session.handle_action("pause")
	session.meta.tutorial_start()
	tutorial.restart() # also ends any part showing now
	session.grimoire.found.clear() # found but sealed pages go too (a death keeps them; this does not)
	session.restart()
	_walk_place(0.0)
	tutorial_after_story = true
	if not play_story(): _story_done(false) # no story data: straight to Part 1
	_tutorial_hud()

## The intro has ended (watched or skipped): a tutorial waiting on it starts its next part.
func _story_done(_skipped: bool) -> void:
	if tutorial_after_story:
		tutorial_after_story = false
		var p: String = tutorial.next_part()
		if p != "": tutorial.start(p)
	tutorial_sync()
	_tutorial_hud()

## The introduction's story panels, full screen; the world waits until they end or are skipped.
func play_story() -> bool:
	var ok: bool = story_ui != null and story_ui.play()
	tutorial_sync()
	return ok

## "" when `action` may happen; else why not (shown as a notice by the session).
func tutorial_blocks(action: String) -> String:
	return tutorial.blocked(action) if tutorial != null else ""

## What the player did, for a point step waiting on it.
func tutorial_event(event: String, arg := "") -> void:
	if tutorial == null: return
	tutorial.notify(event, arg)
	if event == "equipped" and _equipped("cout_revelation") and _equipped("scorch_and_burn"): tutorial.notify("loadout_ready") # Part 4 [§6]

func _equipped(id: String) -> bool:
	return pcombat.loadout.values().any(func(pg): return pg != null and String(pg.id) == id)

# ---- the tutorial's world [Sir, 2026-12-01; plan-tutorial §3, §5, §8] ------------------------------------------------
## The walk-in: from down the road (well away from the stairs) up the field, ending short of the MAIN page.
const WALK_FROM := Vector3(75, 0, 158)
const WALK_TO := Vector3(75, 0, 134)
const WALK_S := 4.5
const MAIN_AT := Vector3(75, 0, 126)   # MAIN on the path, between the walk-in's end and the stairs (z 100)
const TUTORIAL_PAGE := "main_function"
var walk_t := -1.0                     # seconds into the walk-in (-1: not walking)

## The start pages go free (and into every run's loadout) on a profile from before the tutorial, or once it is done;
## a profile in the tutorial starts each run with an empty loadout [§3, §6].
func loadout_free() -> bool:
	return session.meta.roster_free or tutorial == null or tutorial.complete()

## The tutorial's world after a run starts or a step changes: MAIN on the path while it is to find, the Training
## Field's portal gone until Part 3 summons it, the HUD hidden through the intro and the walk-in.
func _tutorial_world() -> void:
	if map1 != null and page_pickups.has(TUTORIAL_PAGE):
		var pg: Node3D = page_pickups[TUTORIAL_PAGE]
		var lie: bool = not session.meta.roster_free and map1.camp_loaded and not session.grimoire.is_found(TUTORIAL_PAGE) and not session.grimoire.is_unlocked(TUTORIAL_PAGE)
		if lie: pg.global_position = MAIN_AT + Vector3(0, 0.6, 0)
		pg.set_meta("dropped", lie)
		_sync_page_pickups()
	if training != null and map1 != null:
		if tutorial_hides_field(): training.set_forest_portal(false)
		elif tutorial != null and tutorial.part in ["breakthrough", "combat"] and map1.camp_loaded and not training.forest_open and not training.active: training.set_forest_portal(true)
	if chant != null and chant.locked(Breakthrough.TRAINING) and (tutorial == null or tutorial.part != "breakthrough"):
		chant_unlock(Breakthrough.TRAINING) # the seal is Part 3's only: a replay stopped early leaves none behind [§5, §8]
	if training != null: # Part 4: the lesson's Sprites can die; its exit portal waits for the end [§6]
		var in_part4: bool = tutorial != null and tutorial.part == "combat"
		training.lesson = in_part4
		if in_part4 and training.active and pcombat.loadout.get("passive") == null and session.grimoire.is_unlocked("main_function"):
			pcombat.equip("passive", session.grimoire.page("main_function")) # MAIN takes the passive slot by itself [§6]
		training.set_exit(not in_part4 or bool(tutorial.step().get("exit", false)))
	_tutorial_hud()

## No Training Field portal (sealed or not) while this save's tutorial runs, until Part 3 summons it.
func tutorial_hides_field() -> bool:
	if training != null and training.forest_portal != null and not training.forest_portal.is_in_group("world:tutorial:training_seal"):
		training.forest_portal.add_to_group("world:tutorial:training_seal") # Part 3's coach mark points at it
	return tutorial != null and tutorial.switch_locked() and not tutorial.done("breakthrough") and tutorial.part != "breakthrough"

## The HUD waits through the story, the Grimoire's hello and the walk-in (a step marked "hud": false).
func _tutorial_hud() -> void:
	if hud == null: return
	var hide: bool = (story_ui != null and story_ui.playing()) or tutorial_after_story or (tutorial != null and tutorial.running() and not bool(tutorial.step().get("hud", true)))
	hud.visible = not hide

## The player at the walk-in's point `f` (0 = down the road, 1 = its end), facing up the field toward the stairs.
func _walk_place(f: float) -> void:
	if map1 == null: return # the field is Map 1's
	var e := f * f * (3.0 - 2.0 * f) # eased: a start and a stop, not a slide
	player.global_position = WALK_FROM.lerp(WALK_TO, e)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0 # north, up the field
	player.pitch = deg_to_rad(-4.0)
	player.apply_look()

## The walk-in's clock (the world waits; the player is carried, holding the Grimoire and the wand).
func _walk_step(delta: float) -> void:
	if tutorial == null or not tutorial.scene() or String(tutorial.step().get("id", "")) != "walk_in" or session.paused():
		return
	if walk_t < 0.0: walk_t = 0.0
	walk_t = minf(walk_t + delta, WALK_S)
	_walk_place(walk_t / WALK_S)
	if walk_t >= WALK_S:
		walk_t = -1.0
		tutorial.notify("walk_done")

## [Sir, 2026-12-01] a step's goal, checked in the game itself before the step moves on (never the event alone).
var _goal_base := {}   # values taken when a step starts (the chant: the chant points it began from)
func tutorial_goal_met(st: Dictionary) -> bool:
	var arg := String(st.get("arg", ""))
	var g: RefCounted = session.grimoire
	match String(st.get("wait", "")):
		"walk_done": return walk_t < 0.0 and (map1 == null or Vector2(player.global_position.x - WALK_TO.x, player.global_position.z - WALK_TO.z).length() < 1.0) # (the arena has no field: no walk)
		"page_found": return g.is_found(arg) # the page is in the book
		"grimoire_opened": return grimoire_panel != null and grimoire_panel.visible # the book is really open
		"page_unlocked": return g.is_unlocked(arg) and (arg in session.meta.unlocked or session.meta.roster_free) # unlocked in the profile
		"player_id_opened": return grimoire_panel != null and grimoire_panel.visible and String(grimoire_panel.tab) == "player_id"
		"points_spent": return session.stats.unspent <= 0
		"chant_done": return _chant_total() > int(_goal_base.get("chant", 1 << 30)) # a stat really rose by a chant
		"chant_opened": return chant_hud != null and chant_hud.is_open() and chant_key == arg
		"seal_broken": return chant != null and not chant.locked(arg) # the portal really is unsealed
		"training_entered": return training != null and training.active
		"loadout_ready": # COUT and CIN in spell slots, MAIN the passive
			var lo: Dictionary = pcombat.loadout
			var spells: Array = ["spell_1", "spell_2", "spell_3", "spell_4"].filter(func(sl): return lo.get(sl) != null).map(func(sl): return String(lo[sl].id))
			return "cout_revelation" in spells and "scorch_and_burn" in spells and lo.get("passive") != null and String(lo.passive.id) == "main_function"
		"sprites_spawned": return training != null and training.alive().size() == 3
		"revealed":
			var live: Array = training.alive() if training != null else []
			return not live.is_empty() and live.all(func(e): return effects.has(e.enemy_id, "Reveal", session.run.time))
		"sprites_defeated": return training != null and training.spawned and training.alive().is_empty()
		"training_left": return training != null and not training.active
	return true

func _chant_total() -> int:
	var n := 0
	for k in session.stats.chant_points: n += int(session.stats.chant_points[k])
	return n

## A tutorial reward, paid once per pass (Tutorial.grant) [§3, §8]: "level2" takes a level-1 player exactly to level 2.
func _tutorial_grant(reward: String) -> void:
	if not tutorial.grant(reward): return
	match reward:
		"level2":
			var pr: RefCounted = session.progression
			while pr.level < 2: pr.add_exp(pr.exp_required(pr.level) - pr.exp, "tutorial")
			pr.exp = 0
			show_notice("Level 2!", 2.5)

# ---- "Start Sandbox" [Sir, 2026-12-01] ---------------------------------------------------------------------------
const SANDBOX_WIZARDESS := ["main_function", "cout_revelation", "scorch_and_burn"]

## Only a boss fight (or a portal half-entered) holds it back: "" when it can start now.
func sandbox_block_reason() -> String:
	if map1 != null and rules.phase == "boss": return "Not during the boss fight"
	if portal_entry != null and portal_entry.active(): return "Not while entering a portal"
	return ""

## Every tutorial ends (marked done in both characters' profiles); the Wizard owns and has unlocked every page, the
## Wizardess MAIN, CIN and COUT; a fresh run at the camp, the Training Field open, switching free, an open Boss Node
## portal behind the spawn. This character keeps its level, XP and stats; the other starts fresh at the camp.
func start_sandbox() -> String:
	var why := sandbox_block_reason()
	if why != "":
		show_notice(why, 2.0)
		return why
	if session.paused(): session.handle_action("pause")
	tutorial_after_story = false
	if story_ui != null and story_ui.playing(): story_ui.skip()
	tutorial.stop()
	walk_t = -1.0
	if tutorial_ui != null: tutorial_ui.hide_all()
	if grimoire_panel != null and grimoire_panel.visible: hide_overlays()
	if chant_hud != null and chant_hud.is_open(): _chant_close()
	var me: String = session.settings.character
	for id in session.Settings.CHARACTERS:
		var mp: RefCounted = session.meta if id == me else meta_for(id)
		mp.tutorial = {"done": tutorial.PARTS.duplicate(), "at": "", "granted": []}
		mp.roster_free = false
		mp.owned = []
		mp.unlocked = (PageLibrary.E_IDS as Array).duplicate() if id == "wizard" else SANDBOX_WIZARDESS.duplicate()
		mp.sandbox = true
		mp.save()
		if id != me: # the other character starts fresh at the camp, its loadout from its pages
			_snaps.erase(id)
			slots.clear(id)
	var pr: RefCounted = session.progression
	var keep_pr := {"level": pr.level, "exp": pr.exp, "kills": pr.kills}
	var st: RefCounted = session.stats
	var keep_st := {"points": st.points.duplicate(true), "chant_points": st.chant_points.duplicate(true), "chant_gain": st.chant_gain.duplicate(true), "unspent": st.unspent}
	session.grimoire.found.clear()
	session.restart() # the field at the foot of the stairs: no intro, no walk-in
	for k in keep_pr: session.progression.set(k, keep_pr[k])
	for k in keep_st: session.stats.set(k, keep_st[k])
	player.health.max_hp = float(session.stats.value("max_hp", session.run.time))
	player.health.reset()
	_sandbox_world()
	_tutorial_hud()
	show_notice("Sandbox: every tutorial done, the field open", 3.0)
	return ""

## The Sandbox's shortcut stands behind the spawn while the field is loaded (Map 1 only).
func _sandbox_world() -> void:
	if map1 == null: return
	map1.set_sandbox_portal(session.meta.sandbox and map1.camp_loaded)

# ---- skip and replay [Sir, 2026-12-01; plan-tutorial §8] ----------------------------------------------------------
const SKIP_GIVES := {"pages": "MAIN, COUT and CIN unlocked, and level 2", "stat_chant": "nothing to collect (stat chanting is yours to try any time)",
	"breakthrough": "the Training Field opened", "combat": "COUT and CIN equipped, MAIN as your passive"}

## What the pause menu shows: the part running (Skip), and each part for the Tutorials list with why it can't replay.
func tutorial_menu_info() -> Dictionary:
	var parts := []
	for id in tutorial.PARTS:
		var d: Dictionary = tutorial.load_part(id)
		parts.append({"id": id, "title": String(d.get("title", id)), "done": tutorial.done(id), "why": replay_block_reason(id)})
	var run: String = tutorial.part
	var skip_text := ""
	if run != "":
		var k: int = tutorial.PARTS.find(run) + 1
		skip_text = ("Stop replaying Part %d?" % k) if tutorial.replaying else ("Skip Part %d: %s? You'll get its results: %s." % [k, String(tutorial.data.get("title", run)), String(SKIP_GIVES.get(run, ""))])
	return {"running": run, "replaying": tutorial.replaying, "skip_text": skip_text, "parts": parts}

## Why part `id` can't be replayed now ("" = it can): only a finished part, from the field, when calm, with no part running.
func replay_block_reason(id: String) -> String:
	if not tutorial.done(id): return "Play it in the tutorial first"
	if tutorial.running(): return "Finish (or skip) the part running now first"
	if map1 == null or not map1.camp_loaded or (training != null and training.active): return "Replay from the field before Stillmoon Heights"
	return calm_block_reason()

## "Skip this part" [§8]: the part's results, each paid once (the grant ledger), the part marked done; the next runs on.
## Stopping a replay just ends it.
func skip_tutorial_part() -> String:
	if not tutorial.running(): return "none"
	var id: String = tutorial.part
	if session.paused(): session.handle_action("pause")
	if tutorial.replaying:
		tutorial.finish()
		return "stopped"
	if grimoire_panel != null and grimoire_panel.visible: hide_overlays()
	if chant_hud != null and chant_hud.is_open(): _chant_close()
	walk_t = -1.0
	match id:
		"pages":
			for pid in ["main_function", "cout_revelation", "scorch_and_burn"]:
				if session.grimoire.is_unlocked(pid) or not tutorial.grant("page:" + pid): continue
				session.grimoire.found[pid] = true
				if session.grimoire.unlock(pid): session.progression.on_page_unlocked(false) # its stat points, as an unlock in the lesson
				session.meta.owned.erase(pid)
			_sync_page_pickups()
			_tutorial_grant("level2")
		"breakthrough":
			if tutorial.grant("training_open") and chant != null and chant.locked(Breakthrough.TRAINING): chant_unlock(Breakthrough.TRAINING)
		"combat":
			if tutorial.grant("loadout"):
				for pair in [["spell_1", "scorch_and_burn"], ["spell_2", "cout_revelation"], ["passive", "main_function"]]:
					if session.grimoire.is_unlocked(pair[1]) and not _equipped(pair[1]): pcombat.equip(pair[0], session.grimoire.page(pair[1]))
	tutorial.finish()
	show_notice("Skipped: %s" % String(SKIP_GIVES.get(id, "")), 3.0)
	_tutorial_world()
	return "skipped"

## "Tutorials" > Replay [§8]: the part again on its own, from the field; steps already done move on by themselves,
## and nothing is paid again (the ledger; the Training Field's Sprites give no EXP).
func replay_tutorial_part(id: String) -> String:
	var why := replay_block_reason(id)
	if why != "":
		show_notice(why, 2.0)
		return why
	if session.paused(): session.handle_action("pause")
	if id == "pages": _walk_place(0.0)
	tutorial.start(id, true)
	return ""

## A coach mark whose action is already done when its objective goes up moves on (the book already open...).
func _tutorial_already(st: Dictionary) -> void:
	if tutorial.step() != st: return
	var done := false
	match String(st.get("wait", "")):
		"grimoire_opened": done = grimoire_panel != null and grimoire_panel.visible
		"player_id_opened": done = grimoire_panel != null and grimoire_panel.visible and String(grimoire_panel.tab) == "player_id"
		"points_spent": done = session.stats.unspent <= 0
		"page_found": done = session.grimoire.is_found(String(st.get("arg", ""))) # (a replay: MAIN is in the book already)
		"page_unlocked": done = session.grimoire.is_unlocked(String(st.get("arg", "")))
		"loadout_ready": done = _equipped("cout_revelation") and _equipped("scorch_and_burn")
		"training_entered": done = training != null and training.active
	if done: tutorial.notify(String(st.wait), String(st.get("arg", "")))

## Unlocking a page in Part 1 pays no EXP (the tutorial's level-2 grant replaces it) [§3].
func unlock_exp() -> bool:
	return tutorial == null or tutorial.part != "pages"

## The tutorial is done: the start pages it unlocked go into the empty loadout (Part 4 does this once it exists).
func _give_start_loadout() -> void:
	for slot in pcombat.START:
		var id: String = pcombat.START[slot]
		if pcombat.loadout.get(slot) == null and session.grimoire.is_unlocked(id): pcombat.equip(slot, session.grimoire.page(id))

## The input context follows the talking: an overlay ("tutorial") while it talks over the open world.
func tutorial_sync() -> void:
	var inp: RefCounted = session.input
	var talk := tutorial_paused()
	if talk and inp.context == inp.Context.GAMEPLAY:
		inp.open_overlay("tutorial")
	elif not talk and inp.context == inp.Context.OVERLAY and inp.overlay == "tutorial":
		inp.close_overlay()

func _tutorial_show(_s := {}) -> void:
	if tutorial_ui == null: return
	var st: Dictionary = tutorial.step()
	if st.has("grant"): _tutorial_grant(String(st.grant))
	if String(st.get("wait", "")) == "chant_done" and not _goal_base.has("chant_step_" + str(tutorial.step_i)):
		_goal_base["chant"] = _chant_total() # what a chant must rise from
		_goal_base["chant_step_" + str(tutorial.step_i)] = true
	elif String(st.get("wait", "")) != "chant_done": _goal_base.clear()
	if String(st.get("id", "")) == "summon" and tutorial.part == "breakthrough" and chant != null: chant.lock_training() # Part 3: the seal [§5]
	if String(st.get("id", "")) == "walk_in" and walk_t < 0.0: _walk_place(0.0)
	if String(st.get("style", "")) == "point": _tutorial_already.call_deferred(st) # already done: no coach mark needed
	tutorial_ui.show_step(st, tutorial.line(), tutorial.acked)
	_tutorial_world()
	tutorial_sync()
	if not tutorial_paused(): session.input.flush() # a Space held through the last line doesn't jump

func _tutorial_advance() -> void:
	if tutorial.advance(): _tutorial_show()

## Where a callout points: "hud:<name>" (a visible control) or a world object (the first node in the group named
## by the target). {"rect": screen rect, "on": on screen}; {} when there is none.
func tutorial_target(target: String) -> Dictionary:
	var vs0: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	match target: # [Sir, 2026-12-01] what a show box explains: the open book, the Player ID, the Breakthrough window
		"view:book": return _view_book_rect(vs0)
		"view:loadout": # the left page's Loadout strip (its lower part) [Sir, 2026-12-01]
			var bk: Dictionary = _view_book_rect(vs0)
			if bk.is_empty(): return {}
			var br: Rect2 = bk.rect
			return {"rect": Rect2(br.position + Vector2(br.size.x * 0.04, br.size.y * 0.62), Vector2(br.size.x * 0.44, br.size.y * 0.3)), "on": true}
		"view:card":
			var face: Control = grimoire_panel._face() if grimoire_panel != null and grimoire_panel.visible else null
			return {"rect": face.get_global_rect(), "on": true} if face != null and face.is_visible_in_tree() else _view_book_rect(vs0)
		"chant:hud":
			var win: Control = chant_hud.window if chant_hud != null and chant_hud.is_open() else null
			return {"rect": win.get_global_rect(), "on": true} if win != null and win.is_visible_in_tree() else {}
	if target.begins_with("hud:"):
		var n: Node = find_child(target.substr(4), true, false)
		if n is Control and (n as Control).is_visible_in_tree():
			return {"rect": (n as Control).get_global_rect(), "on": true}
		return {}
	var node: Node = null # the first one showing (a page's pickup is hidden once taken)
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group(target):
			if n is Node3D and (n as Node3D).is_visible_in_tree():
				node = n
				break
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if not (node is Node3D) or cam == null: return {}
	var at: Vector3 = (node as Node3D).global_position
	var vs := get_viewport().get_visible_rect().size
	var p := cam.unproject_position(at)
	var on := not cam.is_position_behind(at) and Rect2(Vector2.ZERO, vs).has_point(p)
	if not on: # off screen: toward it, at the edge
		var d := p - vs * 0.5
		if cam.is_position_behind(at): d = -d
		p = vs * 0.5 + d.normalized() * vs.length()
	return {"rect": Rect2(p - Vector2(60, 60), Vector2(120, 120)) if on else Rect2(p, Vector2.ZERO), "on": on}

## The open View book's rect on screen: its meshes' bounds through the View's own camera (its viewport fills the screen).
func _view_book_rect(vs: Vector2) -> Dictionary:
	var vw: Node = grimoire_panel.view if grimoire_panel != null else null
	if vw == null or not grimoire_panel.visible or vw.book == null or not vw.book.is_visible_in_tree() or vw.book_cam == null: return {}
	var r := Rect2()
	var first := true
	for mi in vw.book.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree(): continue
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		for i in 8:
			var q: Vector2 = vw.book_cam.unproject_position(bb.get_endpoint(i)) * (vs / Vector2(vw.book_vp.size))
			if first:
				r = Rect2(q, Vector2.ZERO)
				first = false
			else: r = r.expand(q)
	return {} if first else {"rect": r.intersection(Rect2(Vector2.ZERO, vs)), "on": true}

func show_notice(text: String, seconds := 1.5, spell := false) -> void:
	notices_shown.append(text)
	if notices_shown.size() > 20: notices_shown.pop_front()
	notice = text
	notice_time = seconds
	for n in notices:
		if n[0] == text:
			n[1] = seconds
			return
	notices.append([text, seconds, spell])
	while notices.size() > MAX_NOTICES: notices.pop_front()

# Presentation: the campfire breathes, old tubes flicker (not simulation state).
func _process(delta: float) -> void:
	if switch_seq and switch_seq.active(): switch_seq.tick(delta)
	_walk_step(delta)
	flicker_t += delta
	for i in lamps.size():
		var lamp: OmniLight3D = lamps[i]
		if lamp.get_meta("flicker", false) is String:
			lamp.light_energy = float(lamp.get_meta("base_energy", 3.5)) * (0.86 + 0.08 * sin(flicker_t * 9.0) + 0.06 * sin(flicker_t * 23.0 + 1.3))
		elif lamp.get_meta("flicker", false):
			var k := sin(flicker_t * 23.0 + i * 3.1) + sin(flicker_t * 7.3 + i)
			var base: float = lamp.get_meta("base_energy", 0.7)
			lamp.light_energy = base * 0.2 if k > 1.6 else base

const TRAINING_LINE := "Training Field · the portal leads back"
## The HUD's zone line: Map 1's rules, or the Training Field while the player is in it
## (the rules stay at "camp" there) [M-05, Sir 2026-11-27].
func zone_line() -> String:
	if training and training.active: return TRAINING_LINE
	return "" # the objectives line is retired: the minimap was removed [plan-map1-branching-route §5]

func publish(_delta: float) -> void:
	if lofi: lofi.sync()
	pcombat.publish()
	var now := session.run.time
	espells.present(now) # the beams, the Barrier, the fields (presentation) [S-05]
	var pr: RefCounted = session.progression
	var m: Dictionary = pr.mission()
	var mission := ("%s (%d/%d)" % [m.text, m.progress, m.target]) if not m.is_empty() else ""
	if map1:
		mission = zone_line() + ("\n" + mission if not mission.is_empty() else "")
	var combat_text := "In combat"
	if director.in_combat and director.countdown(now) < director.OUT_OF_COMBAT_S - 0.01:
		combat_text += "   %.0f s" % director.countdown(now)
	if audio: audio.tick(_delta, director.in_combat, audio_context()) # the camp low-pass, the entry sting, the watched layer [A-AUD-01]
	var lines := []
	var spell_notices := []
	for n in notices:
		if n[2]: spell_notices.append(n[0])
		else: lines.append(n[0])
	var t := target_in_view()
	hud.refresh({"xp": pr.exp, "xp_required": pr.exp_required(pr.level), "level": pr.level, "rank": pr.rank, "hp": player.health.hp, "max_hp": player.health.max_hp,
		"mp": pcombat.mp, "max_mp": pcombat.max_mp(now), "mission": mission, "in_combat": director.in_combat, "combat_text": combat_text, "spell_notices": spell_notices, "slots": pcombat.slot_view(now),
		"statuses": player_statuses(now), "prompt": "F  Pick up page" if t.kind == "page" else ("F  Enter" if t.kind == "portal" else ("F  Break the seal" if t.kind == "chant" else "")), "notices": lines, "channel": channel_view(now),
		"now": now, "espells": espells.ui_state(now),
		"wand_left": pcombat.rig != null and bool(pcombat.rig.book_right), # the wand vitals sit by the wand (book right = wand left)
		"move": clampf(player.horizontal_speed() / maxf(player.run_top(), 0.001), 0.0, 1.0)})
	if boss_bar: # Mortis's HP while he fights [plan-mortis-boss §4]
		var b := boss()
		var fighting: bool = b != null and not b.health.dead and b.aggroed and map1 != null and rules.phase == "boss" and not (training and training.active)
		boss_bar.show_boss(Mortis.NAME if fighting else "", b.health.hp / maxf(b.health.max_hp, 1.0) if b != null else 0.0, _delta)
	if route_hud:
		route_hud.refresh()
		route_hud.visible = route_hud.active() and not (training and training.active)
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		if e.visible: e.set_statuses(effect_statuses(id, now))
	if training and training.active:
		for d in training.dummies: training.set_statuses(d, effect_statuses(String(d.id), now)) # every debuff shows on a dummy too
	grimoire_panel.tick() # the chant hint's countdown
	if grimoire_panel.visible and grimoire_panel.tab == "effects": # live countdown, 4 times a second
		_grim_fx_t += _delta
		if _grim_fx_t >= 0.25:
			_grim_fx_t = 0.0
			grimoire_panel.refresh()
	_show_burning(now)
	damage_numbers.tick(_delta)
	banner.tick(_delta)

# Burn's look [2026-11-14]: only the vfx.embers_full burning Sprites nearest the camera
# wear the Binbun flames (20 at once cost ~1.2 ms p50); the rest keep the orange glow, flickering.
func _show_burning(now: float) -> void:
	var lit: Array = []
	for id in enemies:
		var e: CharacterBody3D = enemies[id]
		if e.visible and not e.health.dead and effects.has(id, "Burn", now): lit.append(e)
		else: e.set_burning(false)
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam else player.global_position
	if lit.size() > vfx.embers_full:
		var distances := {}
		for e in lit: distances[e] = eye.distance_squared_to(e.global_position)
		lit.sort_custom(func(a, b): return distances[a] < distances[b])
	for i in lit.size():
		lit[i].set_burning(true, i < vfx.embers_full)
		lit[i].burn_flicker(now)

var _gfx := {} # player loop kind -> node
func _player_gfx(kind: String, on: bool) -> void:
	var fx: Node3D = _gfx.get(kind)
	if fx == null and on:
		fx = Vfx.make_loop(kind)
		if fx == null: return
		player.add_child(fx)
		_gfx[kind] = fx
	if fx != null: Vfx.set_loop(fx, on)

var _effect_full := {} # presentation: each effect instance's full length, for the sweep
# Timed effects on a target as status icons: [{id, frac (time left / full), s}] [R12].
func effect_statuses(target: String, now: float) -> Array:
	var out := []
	for eid in effects.active.get(target, {}):
		if not effects.has(target, eid, now): continue
		var e: Dictionary = effects.active[target][eid]
		var key := "%s|%s|%d" % [target, eid, e.serial]
		var left: float = e.until - now
		if left > float(_effect_full.get(key, 0.0)): _effect_full[key] = left # first seen, or refreshed: the full length
		out.append({"id": eid, "frac": left / maxf(float(_effect_full[key]), 0.001), "s": left, "stacks": int(e.get("stacks", 1))})
	return out

# The player's buffs and debuffs: Cultivate, Concuss, Sage Arts at work, and any effect on them.
# The HUD's cast bar: {label, frac} while Dragon's Breath or Explosion runs, else {}.
func channel_view(now: float) -> Dictionary:
	var u: Dictionary = espells.ui_state(now)
	if u.int.phase == "init": return {"label": "INT  initialize: click to add beams %d/5" % int(u.int.beams), "frac": 1.0 - u.int.t_left / ESpells.INT.init_s}
	if u.int.phase == "blast": return {"label": "INT  beams left %d" % int(u.int.beams_left), "frac": float(u.int.beams_left) / maxf(1.0, float(u.int.beams))}
	if u.double.phase == "init": return {"label": "DOUBLE  level %d (RMB: fire)" % int(u.double.level), "frac": 1.0 - u.double.t_left / ESpells.DOUBLE.init_s}
	if u.double.phase == "strike": return {"label": "DOUBLE  Strike x%.2f" % float(u.double.mult), "frac": 1.0}
	if float(u.cin_charge) >= 0.0: return {"label": "CIN  charging Burn", "frac": float(u.cin_charge)}
	return {}

func player_statuses(now: float) -> Array:
	var out := []
	for m in session.stats.modifiers:
		if m.id == "concuss" and m.stat == "mov_spd" and now < m.until:
			out.append({"id": "Concuss", "frac": (m.until - now) / BlightedSprite.CONCUSS_S, "s": m.until - now})
	if espells.was_in_combat: out.append({"id": "Entry Point", "frac": 1.0, "s": 0.0}) # MAIN FUNCTION: while in combat (no timer)
	if espells.reserve_pct > 0.0: out.append({"id": "Medical Reserve", "frac": espells.reserve_pct / ESpells.VARIABLE.cap, "s": maxf(0.0, espells.reserve_at - now)})
	if espells.barrier_on: out.append({"id": "Barrier", "frac": espells.barrier_hp / maxf(1.0, espells.barrier_max(now)), "s": 0.0})
	if soul_field.inside(player.global_position, now): out.append({"id": "Soul Field", "frac": clampf((soul_field.until - now) / maxf(Mortis.c("shackle", "duration"), 0.1), 0.0, 1.0), "s": soul_field.until - now})
	out.append_array(effect_statuses("player", now))
	return out

# A new forest [Sir R11]: draw (or take the pinned) seed, generate, build the
# trees, rocks and ledges, and take the map's page spots and spawn zones.
func new_map(seed := -1) -> bool:
	var t0 := Time.get_ticks_usec()
	var candidate_seed: int = seed if seed >= 0 else (fixed_map_seed if fixed_map_seed >= 0 else (shared_run_seed if shared_run_seed >= 0 else randi()))
	map_seed = candidate_seed
	map = {"seed": candidate_seed}
	spawn_rng.seed = map_seed ^ 0x5bd1
	route = RouteTree.make(candidate_seed, String(session.settings.character) if session != null else "wizard") # hash(run seed, character)
	map1.reset(candidate_seed, route)
	rules.reset(candidate_seed ^ 0x52554c, route)
	if training: training.set_forest_portal(true) # the camp is back, its portal with it
	nav.surface = map1
	nav_climb.surface = map1
	for id in page_pickups: page_pickups[id].set_meta("dropped", false)
	map_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return true

func reset_run() -> void:
	session.run.phase_source = rules # code values lock during a fight (run_state.can_edit_code_values) [S-01]
	if training: training.reset() # a restart or death always returns to the forest, at night
	if world_kind == "forest":
		if _map_fresh: _map_fresh = false
		elif not new_map():
			show_notice("Map generation failed. Reusing the previous forest.", 8.0)
	player.global_position = spawn.at
	player.velocity = Vector3.ZERO
	player.yaw = deg_to_rad(spawn.yaw)
	player.pitch = 0.0
	player.crouching = false
	player._apply_height(player.STAND_HEIGHT)
	player.apply_look()
	player.health.max_hp = float(session.stats.value("max_hp", session.run.time)) # Max HP sizes the pool before the refill (1000 base since the rescale)
	player.health.reset()
	player.endurance.reset()
	if hud: hud.reset_vitals() # a respawn or new run: the vitals start over silently
	if retro: retro.reset()
	player.flashlight.visible = false
	player.stats = session.stats
	player.carry_factor = 1.0
	player.reset_movement()
	_rebuild_navs()
	nav_dirty = false
	presentation.reset()
	var occupied := []
	_place_roster(occupied)
	dead_at.clear()
	spawning = true
	next_spawn = FOREST_SPAWN_EVERY_S if world_kind == "forest" else SPAWN_EVERY_S
	director.reset()
	_sync_page_pickups()
	if not session.progression.ranked.is_connected(_on_ranked): session.progression.ranked.connect(_on_ranked)
	if not session.progression.leveled.is_connected(_on_leveled): session.progression.leveled.connect(_on_leveled)
	if death_panel: death_panel.hide_panel()
	died_at = -1.0
	footstep_timer = 0.0
	noise.reset()
	interact_was = false
	notice_time = 0.0
	notices.clear()
	complete = false
	pcombat.reset()
	hazards.reset()
	projectiles.reset()
	espells.reset()
	if vfx: vfx.reset()
	if audio: audio.reset(int(session.run.seed))
	effects = EffectSystem.new()
	effects.resist_fn = effect_resist
	projectiles.effects = effects
	arrows.reset()
	_chant_reset() # a new life: new locks, new problems [plan-breakthrough-chanting §2]
	boss_orbs.reset()
	soul_field.end()
	boss_page = ""
	player_knock = {}
	effect_packets.clear()
	_effect_full.clear()
	if damage_numbers: damage_numbers.clear()
	if banner: banner.clear()
	if sfx: sfx.played.clear()
	fall_speed = 0.0
	was_on_floor = true
	for l in lamps: l.light_energy = l.get_meta("base_energy", 0.7)
	if prompt: prompt.text = ""
	walk_t = -1.0
	if tutorial != null: _tutorial_world() # MAIN on the path, no Training Field portal, while the tutorial runs
	_sandbox_world()

# ---- Map 1, the Dark Forest [Sir, 2026-11-20; docs/spec-map1-dark-forest.md] ----------

## The old start pages a profile in the tutorial finds on the map like any other [Sir, 2026-12-01; plan-tutorial §3]
## (MAIN lies on the path; COUT and CIN are owned).
const MAP_TUTORIAL_PAGES := ["int_initialized_blast", "bool_barrier"]

## Pages still to find (Map 1's page pool): available and not yet found.
func page_pool() -> Array:
	return (DarkForest.page_ids() + MAP_TUTORIAL_PAGES).filter(func(id): return not session.grimoire.is_found(id) and not bool(page_pickups[id].get_meta("dropped", false)) if page_pickups.has(id) else false)

func pages_missing() -> bool:
	return not page_pool().is_empty()

## Pages lie in their chunks [plan-map1-branching-route §4]: each of the tree's 6 page chunks holds one,
## out on the ground while that chunk is loaded (taken: gone for good; seen: the maps pin it). The id is
## the first page still to find, kept on the node once given.
func _m1_pages() -> void:
	if route == null: return
	var loaded := {}
	for ch in [map1.chunk, map1.next_chunk, map1.old_chunk]:
		if not ch.is_empty() and ch.has("node"): loaded[int(ch.node)] = ch
	var given := {}
	for n in route.nodes: if String(n.page_id) != "": given[String(n.page_id)] = true
	for n in route.nodes:
		if not bool(n.page) or bool(n.page_taken): continue
		var id := String(n.page_id)
		if id != "" and session.grimoire.is_found(id): # picked up (F)
			n.page_taken = true
			continue
		var ch: Dictionary = loaded.get(int(n.id), {})
		if ch.is_empty():
			if id != "" and page_pickups.has(id) and bool(page_pickups[id].get_meta("dropped", false)):
				page_pickups[id].set_meta("dropped", false) # its chunk unloaded: the page waits there
				_sync_page_pickups()
			continue
		if id == "":
			for pid in page_pool():
				if not given.has(pid):
					id = pid
					break
			if id == "": continue # every page found: nothing left to lie here
			n.page_id = id
			given[id] = true
			n.page_at = route.page_spot(int(n.id), ch.layout.rocks)
		var pg: Node3D = page_pickups[id]
		if not bool(pg.get_meta("dropped", false)): # out on the ground, at its nearest image round the player (the chunk loops)
			var at: Vector3 = Map1World.nearest_image(ch.centre + Vector3(n.page_at.x, 0, n.page_at.y), player.global_position)
			pg.global_position = Vector3(at.x, map1.height_at(Vector2(at.x, at.z)) + 0.6, at.z)
			pg.set_meta("dropped", true)
			_sync_page_pickups()

## Where the player is in the tree's map space (the compass's boss guide) [plan §5]: {pos: map metres, node: the chunk (or -1), local: metres
## from its middle, way: [a, b, f] on a pathway}. The route tree's grid lines up with the world's axes.
func route_where() -> Dictionary:
	var out := {"pos": Vector2.ZERO, "node": -1, "local": Vector2.ZERO, "way": []}
	if route == null or map1 == null: return out
	var p := player.global_position
	var reg: Dictionary = map1.region_of(p)
	match String(reg.kind):
		"chunk":
			var ch: Dictionary = reg.chunk
			var id := int(ch.get("node", -1))
			if id < 0: return out
			var d := Vector2(p.x - ch.centre.x, p.z - ch.centre.z)
			var local := Vector2(fposmod(d.x + Map1World.HALF, Map1World.CHUNK) - Map1World.HALF, fposmod(d.y + Map1World.HALF, Map1World.CHUNK) - Map1World.HALF)
			out.node = id
			out.local = local
			out.pos = route.map_pos(id) + local
		"pathway":
			var pw: Dictionary = reg.pathway
			var a := int(pw.get("from_node", -1))
			var b := int(pw.get("to", -1))
			if a < 0 or b < 0: return out
			var f := float(reg.along) / maxf(float(pw.length), 1.0)
			out.way = [a, b, f]
			out.pos = route.way_point(a, b, f)
		_: # the camp: its mouth is the north edge of its square
			var local := Vector2(p.x - Map1World.CAMP_MOUTH.x, p.z - Map1World.CAMP_MOUTH.z) + Vector2(0, -Map1World.HALF)
			out.node = 0
			out.local = local
			out.pos = route.map_pos(0) + local
	return out

## Puts a page on the ground at `at` (tests and tools; Map 1's hostiles drop none [plan §4]).
func drop_page(at: Vector3) -> String:
	var pool := page_pool()
	if pool.is_empty(): return ""
	var id: String = pool[spawn_rng.randi() % pool.size()]
	var pg: Node3D = page_pickups[id]
	pg.global_position = Vector3(at.x, map1.height_at(Vector2(at.x, at.z)) + 0.6, at.z)
	pg.set_meta("dropped", true)
	_sync_page_pickups()
	return id

## A pooled enemy of `kind` (reserve), made on demand when the pool is used up.
func _m1_enemy(kind: String) -> CharacterBody3D:
	for e in enemies.values():
		if e.kind == kind and e.reserve and not dead_at.has(e.enemy_id): return e
	var n := 1
	while enemies.has("%s_%d" % [kind, n]): n += 1
	var foe: CharacterBody3D = _new_enemy(kind)
	_add_enemy(get_node("Enemies"), "%s_%d" % [kind, n], foe, zones[0])
	return foe

## Brings one enemy of `kind` into play at `at`, hunting the player; `fade`: it
## fades in from the mist over M1_FADE_S.
func _m1_place(kind: String, at: Vector3, fade := false) -> CharacterBody3D:
	var e := _m1_enemy(kind)
	if e.has_meta("raised"): e.remove_meta("raised")
	if e.has_meta("no_exp"): e.remove_meta("no_exp")
	e.aggro_r = M1_DETECT_R # Map 1: detection to 100 m; it never loses track inside the looping chunk
	e.deaggro_r = M1_DEAGGRO_R
	at.y = map1.height_at(Vector2(at.x, at.z))
	var to := player.global_position - at
	e.reset_to(at, rad_to_deg(atan2(-to.x, -to.z)), noise.last_id())
	e.alert_to(player.global_position)
	_m1_set_fade(e, 1.0 if fade else 0.0)
	if fade: e.set_meta("m1_fade", 0.0)
	elif e.has_meta("m1_fade"): e.remove_meta("m1_fade")
	return e

## Enemies whose ground has gone (a tile hidden behind an exit, a chunk or pathway
## unloaded behind a seal) fall: any well under the ground goes back to the pool.
func _m1_lost() -> void:
	for e in enemies.values():
		if e.reserve or not e.visible or e.has_meta("training"): continue # (the Training Field stands off the map)
		if e.global_position.y < map1.height_at(Vector2(e.global_position.x, e.global_position.z)) - 5.0:
			if rules.phase == "combat" and not e.health.dead: rules.queue.push_front(String(e.kind)) # the budget keeps it: it comes again
			_to_reserve(e)
			dead_at.erase(e.enemy_id)

func _m1_set_fade(e: Node3D, amount: float) -> void:
	for g in e.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = amount

func _m1_fades(delta: float) -> void:
	for e in enemies.values():
		if not e.has_meta("m1_fade"): continue
		var t: float = float(e.get_meta("m1_fade")) + delta
		if t >= M1_FADE_S or e.reserve or e.health.dead:
			_m1_set_fade(e, 0.0)
			e.remove_meta("m1_fade")
		else:
			e.set_meta("m1_fade", t)
			_m1_set_fade(e, 1.0 - t / M1_FADE_S)

## A combat spawn: on the ring just past the fog, never in view, on open ground
## of the chunk (in the wrap, within half a field on each axis, so it is never
## re-centred into sight).
func _m1_spawn_ring(kind: String) -> CharacterBody3D:
	for attempt in 32: # only diagonals pass (both axes within half a field, 32 m+ out): retry
		var a := spawn_rng.randf() * TAU
		var r := spawn_rng.randf_range(M1_RING.x, M1_RING.y)
		var off := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(off.x) > Map1World.HALF - 1.0 or absf(off.z) > Map1World.HALF - 1.0: continue
		var at := player.global_position + off
		if not map1.in_chunk(map1.chunk, at): continue
		at.y = map1.height_at(Vector2(at.x, at.z))
		if nav.blocked(nav.cell_of(at)): continue
		var crowded := false
		for o in enemies.values():
			if not o.reserve and o.visible and Vector2(o.global_position.x - at.x, o.global_position.z - at.z).length() < 1.2: crowded = true
		if crowded: continue
		return _m1_place(kind, at, true)
	return null

## What the forest audio needs this frame [A-AUD-01]: how far out of the camp (the camp's
## low-pass opens over Pathway #0's first CAMP_FOG_BLEND_M), the metres into Pathway #0
## (the entry sting), the pathway the player is on, the camera, and whether the world is
## paused or the Grimoire is open (the watched layer waits).
func audio_context() -> Dictionary:
	var ctx := {"listener": player.camera.global_transform, "quiet": session.paused() or (grimoire_panel != null and grimoire_panel.visible)}
	if map1 == null: return ctx
	var reg: Dictionary = map1.region_of(player.global_position)
	match String(reg.kind):
		"camp": ctx.camp_open = 0.0
		"pathway":
			var a := float(reg.along)
			ctx.on_pathway = true
			ctx.pathway_id = int(reg.pathway.index)
			if String(reg.pathway.from) == "camp":
				ctx.camp_open = smoothstep(0.0, Map1World.CAMP_FOG_BLEND_M, a)
				ctx.pathway0_along = a
	return ctx

## One frame of Map 1 (before the enemies think): the map, the rules, the wrap.
var map1_zone := "" # diagnostics: the zone _map1_step resolved this frame (tests/render/map1_transitions.gd)

func _map1_step(delta: float, now: float) -> void:
	var p := player.global_position
	for ev in map1.update(p, delta):
		match String(ev.event):
			"entered_pathway": # the stairs: no fights on them [plan-map1-hills §3]
				rules.enter_pathway()
				nav_dirty = true
			"camp_unloaded": # the field unloads behind the climber; the fog closes the way down
				if training: training.set_forest_portal(false)
				if audio: audio.seal()
				nav_dirty = true
			"stairs_top": # the top: its open portal now leads on ([F]: main chunk 1) [plan-tutorial §7]
				pass
			"portal": # a node portal [plan-map1-hills §5]: the field, a combat chunk or the Boss node
				_m1_arrive(int(ev.to))
				p = player.global_position
			"return_portal": # Mortis fallen: back to chunk 5, its portals out
				_m1_arrive(int(route.node(route.boss_id).parent), true)
				p = player.global_position
			"wrap_shift": # the field repeats every CHUNK: shift the grids, no rebuild (8 ms) [perf]
				if not (map1.chunk.get("portals", []) as Array).is_empty() or is_instance_valid(map1.chunk.get("return_portal")):
					nav_dirty = true # portals stand still while the field repeats: their boxes need a real rebuild
					continue
				var sh: Vector2 = Vector2(ev.shift) * Map1World.CHUNK
				nav.origin += sh
				nav_climb.origin += sh
				nav.revision += 1
				nav_climb.revision += 1
			_: nav_dirty = true
	if nav_dirty and map1.frame_build_us < NAV_DEFER_US: # not on top of a frame the map spent building [M-07]
		_rebuild_navs(true)
		nav_dirty = false
	# The rules: a fight starts and ends behind a 5 m blackout; the world swaps at its middle [plan-map1-visibility].
	var rules_delta := 0.0 if map1.chunk.has("exit_job") else delta
	for ev in rules.step(rules_delta, map1.settled(p), alive_count()):
		match String(ev.event):
			"combat_start":
				map1.start_combat()
				nav_dirty = true
			"spawn": # no spot found (or spawning held): it goes back to the front of the queue, never lost
				var foe: CharacterBody3D = _m1_spawn_ring(String(ev.kind)) if spawning else null
				if foe == null: rules.queue.push_front(String(ev.kind))
				else: show_notice("%s has seen you" % String(M1_NAMES.get(String(ev.kind), "A hostile")), 2.0) # it comes at once [Sir, 2026-11-30]
			"combat_end": # the fog closes in: when the next wave comes, as a notice top-centre [Sir, 2026-11-22]
				var cd := int(RouteTree.COOLDOWN_S)
				show_notice(NEXT_WAVE_NOTICE % ("%d:%02d" % [cd / 60, cd % 60]), NEXT_WAVE_NOTICE_S)
			"exits_open": # the chunk's portals appear round the player (never moved) [plan-map1-hills §4-5]
				map1.end_combat(p, ev.ways)
				nav_dirty = true # their solid boxes join the walkers' grid
	if nav_dirty and map1.frame_build_us < NAV_DEFER_US: # not on top of a frame the map spent building [M-07]
		_rebuild_navs(true)
		nav_dirty = false
	var reg: Dictionary = map1.region_of(p)
	if not map1.chunk.is_empty() and map1.chunk.wrap: _m1_recentre()
	_m1_fades(delta)
	_chant_step()
	_m1_lost()
	_m1_pages()
	if not (training and training.active) and art: # Map 1's fog [layout pass §4]: the camp's long view, the forest's breathing 24-32 m
		var env: Environment = null
		for n in get_children():
			if n is WorldEnvironment: env = (n as WorldEnvironment).environment
		var zone: String = String(reg.kind) if String(reg.kind) != "" else "pathway"
		if zone == "chunk" and not rules.phase in ["starting", "combat", "ending"]: zone = "peace" # a closed field: thin banks for its 60 m view
		map1_zone = zone
		var vis: float = map1.visibility_at(p, rules)
		map1.vis_now = vis
		var preset := String(session.settings.gfx_value("preset"))
		var peace_reach: float = maxf(session.settings.grass_distance, float(map1.PEACE_GRASS.get(preset, session.settings.grass_distance)))
		var grass_want: float = peace_reach if zone == "peace" else session.settings.grass_distance
		var fog_end: float = map1.fog.update(delta, p, player.camera, zone, map1.height_at(Vector2(p.x, p.z)), vis, 0.0)
		presentation.resolve(delta, fog_end, zone, grass_want) # one resolved state: begin < end, far, grass
		map1.set_grass_reach(presentation.grass)
		if env:
			env.fog_depth_end = presentation.end
			env.fog_depth_begin = presentation.begin
			env.fog_depth_curve = presentation.curve
			env.fog_sky_affect = ArtDirection.sky_fog(presentation.end) # the near fog hides the sky, the open fog shows the moon
		player.camera.far = presentation.far
		if pcombat.wand and pcombat.wand.lamp: pcombat.wand.lamp.light_volumetric_fog_energy = map1.fog.WAND_FOG if zone != "camp" else 1.0 # the wand's cone lights the fog

# ---- Breakthrough Chanting [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md] -------------------------

## A new life's locks: the main line's (by depth), the Boss Node's, and the Training Field's (Sir's test hook).
func _chant_reset() -> void:
	if chant_hud != null and chant_hud.is_open(): _chant_close(false)
	chant_drafts.clear()
	chant_last.clear()
	if map1 == null or route == null: return
	var ids: Array = route.main_line().map(func(n): return int(n.id))
	chant.reset(map_seed, ids, session.meta.unlocked, DarkForest.page_ids())

## Breaks lock `key` and drops its barrier at once (no player standing inside it is ever shoved by a stale collider).
func chant_unlock(key: String) -> void:
	chant.unlock(key)
	_chant_seals()

## Whether lock `key` is sealed now.
func chant_sealed(key: String) -> bool:
	return chant.locked(key)

## The lock a portal carries: main-line portals by their ends; the way back from the Boss Node never.
func _portal_chant_key(pt: Dictionary) -> String:
	if map1 == null or map1.chunk.is_empty() or int(pt.get("to", -1)) < 0: return ""
	return Breakthrough.key(int(map1.chunk.get("node", -1)), int(pt.to))

## A sealed portal within [F]'s reach: {key, node, depth}, or {}.
func chant_target() -> Dictionary:
	if chant_hud != null and chant_hud.is_open(): return {}
	if training and training.active == false and training.forest_open and chant.locked(Breakthrough.TRAINING) and map1 != null and map1.camp_loaded:
		var fp: Vector3 = training.FOREST_PORTAL
		if Vector2(player.global_position.x - fp.x, player.global_position.z - fp.z).length() <= SealBarrier.REACH:
			return {"key": Breakthrough.TRAINING, "node": training.forest_portal, "depth": "Training Field"}
	if map1 != null and not map1.chunk.is_empty() and not (portal_entry != null and portal_entry.active()):
		var best := {}
		var best_d: float = SealBarrier.REACH # [F] reaches a sealed portal from its barrier's edge [2026-11-30]
		for pt in map1.chunk.get("portals", []):
			if not is_instance_valid(pt.node): continue
			var k := _portal_chant_key(pt)
			if k == "" or not chant.locked(k): continue
			var q: Vector3 = (pt.node as Node3D).global_position
			var d := Vector2(player.global_position.x - q.x, player.global_position.z - q.z).length()
			if d <= best_d and absf(player.global_position.y - q.y) < 4.0:
				best_d = d
				var to := int(pt.to)
				var depth: String = "Boss Node" if to == route.boss_id else "Depth %d" % maxi(1, route.main_line().map(func(n): return int(n.id)).find(to))
				best = {"key": k, "node": pt.node, "depth": depth}
		if not best.is_empty(): return best
	return {}

## [F] at a sealed portal: the chant's window, its problem fixed for this life; the world keeps running.
func open_chant(tg: Dictionary) -> void:
	var k := String(tg.key)
	var p := chant_problem(k)
	if p.is_empty(): # no problem fits (no owned page at all): the seal yields
		chant.unlock(k)
		return
	chant_key = k
	var titles := {}
	for pg in p.get("pages", []):
		var page: Resource = session.grimoire.page(String(pg))
		titles[pg] = String(page.title) if page != null else String(pg)
	session.input.open_overlay("breakthrough") # movement, F, spells and the camera stop; the world does not
	chant_hud.open(p, String(tg.depth), session.meta.unlocked, titles, String(chant_drafts.get(k, "")), chant_last.get(k, {}))
	if not external_driver: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tutorial_event("chant_opened", k)

## The seal's problem: the Training Field's in the tutorial's Part 3 is the part's fixed one [plan-tutorial §5].
func chant_problem(k: String) -> Dictionary:
	if k == Breakthrough.TRAINING and tutorial_lesson_chant():
		var fixed := Breakthrough.problem_by_id(String(tutorial.data.get("problem", "")))
		if not fixed.is_empty(): return fixed
	return chant.problem(k)

## Part 3 runs: the Training Field's seal is the lesson (a fixed problem; a wrong chant costs no HP) [§5].
func tutorial_lesson_chant() -> bool:
	return tutorial != null and tutorial.part == "breakthrough"

## Ctrl+Enter: an interpreter error stays in the window; a wrong chant closes it and costs 20% of max HP; a right
## one breaks the seal ([F] then enters as usual).
func _chant_submit(text: String) -> void:
	if chant_key == "": return
	chant_drafts[chant_key] = text
	var r: Dictionary = Breakthrough.check(chant_problem(chant_key), text)
	if String(r.kind) == "error":
		chant_hud.set_result(String(r.message))
		return
	var k := chant_key
	_chant_close()
	if r.ok:
		chant_unlock(k)
		show_notice("The seal breaks", 2.5)
		sfx.play("pickup", player.global_position)
		tutorial_event("seal_broken", k)
		return
	chant.failures += 1
	chant_last[k] = {"got": r.get("got", ""), "expected": r.get("expected", ""), "hint": r.get("hint", r.message)}
	if k == Breakthrough.TRAINING and tutorial_lesson_chant(): # the lesson's seal: no HP lost [§5]
		show_notice("The seal rejects the chant (no HP lost in the lesson). " + String(r.message), 5.0)
		return
	show_notice("The seal rejects the chant. " + String(r.message), 5.0)
	var hurt: float = player.health.max_hp * Breakthrough.DAMAGE_PCT
	player.health.apply(DamagePacket.new(CombatController.next_id(), "breakthrough", "infected", hurt, "spell"), session.run.time)

func _chant_close(release_overlay := true) -> void:
	if chant_hud != null: chant_hud.close()
	chant_key = ""
	if release_overlay and session.input.overlay == "breakthrough": session.input.close_overlay() # (only while that overlay is up)
	if not external_driver and not session.paused() and not player.health.dead: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Each frame: the seals' look; while the window is open at a combat chunk's portal, the cooldown's countdown from
## 10 s, and at 1 s the pulse: out of the window, thrown back, the 3 m fog, the fight starts (its portals unload).
func _chant_step() -> void:
	if map1 == null: return
	_chant_seals()
	if chant_key == "" or not chant_key.begins_with("m:"): return
	if rules.phase != "cooldown":
		_chant_close()
		return
	var left: float = float(route.node(rules.node_id).cooldown_left)
	chant_hud.set_countdown(left if left <= Breakthrough.COUNTDOWN_S else -1.0)
	if left <= Breakthrough.PULSE_AT_S: _chant_pulse()

## The seals' look and barriers: each loaded portal's, and the Training Field's.
func _chant_seals() -> void:
	if map1 == null: return
	for pt in map1.chunk.get("portals", []):
		if is_instance_valid(pt.node): pt.node.set_sealed(chant.locked(_portal_chant_key(pt)))
	if training and is_instance_valid(training.forest_portal): # the Training Field's seal wears the same dome
		var tb: Node3D = training.forest_portal.get_node_or_null("SealBarrier")
		if tb == null:
			tb = SealBarrier.new()
			training.forest_portal.add_child(tb)
		tb.set_on(chant.locked(Breakthrough.TRAINING) and training.forest_open and not training.active)
		tb.arm(player.global_position)

func _chant_pulse() -> void:
	var from: Vector3 = player.global_position
	for pt in map1.chunk.get("portals", []):
		if is_instance_valid(pt.node) and _portal_chant_key(pt) == chant_key: from = (pt.node as Node3D).global_position
	_chant_close()
	var away := player.global_position - from
	away.y = 0.0
	if away.length() < 0.1: away = Vector3(-sin(player.yaw), 0, -cos(player.yaw)) * -1.0
	knock_player(away.normalized(), CHANT_PULSE_M)
	show_notice("The seal flares: hostiles return", 2.0)
	rules.resume = "cooldown"
	rules._go("starting") # the combat entry's blackout, already at its 3 m: the fight starts behind it
	rules.phase_t = float(rules.T.fade_down_s)

## Through a portal (or up the stairs) to node `id`: the world swaps under the 3 m fog, the player lands
## there, the rules take over (a fight at once, or the portals on a cooldown). `open`: portals regardless.
func _m1_arrive(id: int, open := false) -> void:
	if boss_page != "" and page_pickups.has(boss_page) and not session.grimoire.is_found(boss_page): pick_up_page(boss_page) # Mortis's page, taken on the way out
	if boss_page != "" and page_pickups.has(boss_page): page_pickups[boss_page].set_meta("dropped", false)
	boss_page = ""
	boss_orbs.reset()
	soul_field.end()
	for e in enemies.values(): if not e.reserve: _to_reserve(e)
	dead_at.clear()
	_m1_teleport(map1.travel(id))
	if id == 0:
		player.yaw = deg_to_rad(float(Map1World.SPAWN.yaw))
		player.apply_look()
		rules.at_field()
		if training: training.set_forest_portal(true)
		_sandbox_world()
	else:
		if training: training.set_forest_portal(false)
		rules.arrive(id, open)
		if String(route.node(id).kind) == "boss": _boss_arrive()
	_rebuild_navs(true)
	nav_dirty = false

## The Boss node [plan-mortis-boss §3]: Mortis stands ahead of the player and comes at once (full HP every
## visit); once defeated, he is gone and the way back is open.
func _boss_arrive() -> void:
	if bool(route.node(route.boss_id).cleared):
		show_notice("The Boss node", 2.5)
		boss_defeated()
		return
	var fwd := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	_m1_place("mortis", player.global_position + fwd * float(Mortis.cfg().get("spawn_ahead", 22.0)))
	show_notice("Mortis the Necromancer", 3.0)

## Moves the player to `at` (on the ground, still): a portal, a field closing round them.
func _m1_teleport(at: Vector3) -> void:
	player.global_position = at + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	fall_speed = 0.0

## Mortis has been defeated (the boss calls this): the way back to chunk 5 opens [Sir, 2026-11-29].
func boss_defeated() -> void:
	if map1 == null or rules.phase != "boss": return
	map1.boss_defeated(player.global_position)
	show_notice("A way back opens", 3.0)

const NEXT_WAVE_NOTICE := "The field is clear · next wave in %s"
const NEXT_WAVE_NOTICE_S := 7.0 # through the blackout (3.5 s) and well after the fog lifts

## The combat-end swap: dropped pages (still to pick up) move to their copy inside the
## closed field round `at` (the field repeats every CHUNK).
func _m1_into_square(at: Vector3) -> void:
	for id in page_pickups:
		var pg: Node3D = page_pickups[id]
		if not pg.visible: continue
		var d: Vector3 = pg.global_position - at
		d.x = fposmod(d.x + Map1World.HALF, Map1World.CHUNK) - Map1World.HALF
		d.z = fposmod(d.z + Map1World.HALF, Map1World.CHUNK) - Map1World.HALF
		var q := at + Vector3(d.x, 0, d.z)
		q.y = map1.height_at(Vector2(q.x, q.z)) + 0.6
		pg.global_position = q

## The wrap: every enemy and dropped page at its nearest image of the field
## round the player (a shift of a whole field, always beyond the fog).
func _m1_recentre() -> void:
	var p := player.global_position
	var period := Map1World.CHUNK
	var half := Map1World.HALF
	for e in enemies.values():
		if e.reserve or not e.visible: continue
		var d: Vector3 = e.global_position - p
		var sh := Vector3(-period * signf(d.x) if absf(d.x) > half else 0.0, 0, -period * signf(d.z) if absf(d.z) > half else 0.0)
		if sh == Vector3.ZERO: continue
		e.global_position += sh
		e.origin += sh
		e.path.clear()
	boss_orbs.recentre(p, period, half)
	soul_field.recentre(p, period, half)
	for id in page_pickups:
		var pg: Node3D = page_pickups[id]
		if not pg.visible: continue
		var d2: Vector3 = pg.global_position - p
		var sh2 := Vector3(-period * signf(d2.x) if absf(d2.x) > half else 0.0, 0, -period * signf(d2.z) if absf(d2.z) > half else 0.0)
		if sh2 != Vector3.ZERO: pg.global_position += sh2
