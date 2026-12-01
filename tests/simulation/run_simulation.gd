extends SceneTree
# Headless simulation suite. Never awaits rendering.
#   godot --headless --path . -s res://tests/simulation/run_simulation.gd
# Emits exactly one `RESULT {json}` line; status PASS only after every check ran.
# --fixture=fail|missing-pass|hang deliberately breaks the suite (harness self-test).
# --part=arena|forest runs one half (verify.ps1 SimArena / SimForest); no flag runs both.

var SUITE := "simulation"
var part := ""
var checks := 0
var failures: Array[String] = []
var fixture := ""

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL: ", label)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			fixture = arg.trim_prefix("--fixture=")
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
			SUITE = "simulation-" + part
	if part == "forest":
		run_forest.call_deferred()
		return
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.world_kind = "arena" # the rule tests run in the movement arena; the forest has its own checks
	root.add_child(main)
	run.call_deferred(main)

func run(c: Node3D) -> void:
	if fixture == "hang":
		return # never quits; wrapper must report a timeout
	await physics_frame # bodies join the physics space before queries
	await physics_frame
	await preload("res://tests/simulation/test_fps.gd").run(check, c)
	await preload("res://tests/simulation/test_movement.gd").run(check, c)
	await preload("res://tests/simulation/test_arena.gd").run(check, c)
	await preload("res://tests/simulation/test_r1e.gd").run(check, c)
	preload("res://tests/simulation/test_health.gd").run(check, c)
	preload("res://tests/simulation/test_grimoire_core.gd").run(check, c)
	await preload("res://tests/simulation/test_audio.gd").run(check, c)
	preload("res://tests/simulation/test_retro_code.gd").run(check, c) # retro VFX Phase 2: clicks, lock-in, rumble, screen shake
	preload("res://tests/simulation/test_character.gd").run(check, c) # CH-01: the character wands
	preload("res://tests/simulation/test_character.gd").run_rules(check, c) # CH-01: switch only when calm; the menus
	preload("res://tests/simulation/test_character.gd").run_sequence(check, c) # CH-01: the 5 s sequence
	await preload("res://tests/simulation/test_chant.gd").run(check, c)
	await preload("res://tests/simulation/test_threat.gd").run(check, c)
	await preload("res://tests/simulation/test_polish.gd").run(check, c)
	preload("res://tests/simulation/test_settings.gd").run(check, c)
	await preload("res://tests/simulation/test_pause_menu.gd").run(check, c)
	await preload("res://tests/simulation/test_hud.gd").run(check, c)
	await preload("res://tests/simulation/test_r12.gd").run(check, c)
	await preload("res://tests/simulation/test_r13.gd").run(check, c)
	await preload("res://tests/simulation/test_r14.gd").run(check, c)
	await preload("res://tests/simulation/test_e_spells.gd").run(check, c) # S-05: the ten E-rank spells' rules
	await preload("res://tests/simulation/test_r15.gd").run(check, c)
	await preload("res://tests/simulation/test_book_card.gd").run(check, c)
	await preload("res://tests/simulation/test_grimoire_spreads.gd").run(check, c) # the spreads for kids [Sir, 2026-11-30]
	await preload("res://tests/simulation/test_vfx.gd").run(check, c)
	await preload("res://tests/simulation/test_held_grimoire.gd").run(check, c)
	await preload("res://tests/simulation/test_view_mode.gd").run(check, c)
	preload("res://tests/simulation/test_target_along.gd").run(check, c)
	await preload("res://tests/simulation/test_grimoire_updates.gd").run(check, c)
	await preload("res://tests/simulation/test_tutorial.gd").run(check, c) # the tutorial, phase 1 [plan-tutorial §10]
	preload("res://tests/simulation/test_tutorial.gd").run_story(check, c) # phase 2: the story panels
	preload("res://tests/simulation/test_tutorial.gd").run_voice(check, c) # the dialogue voice blips
	await preload("res://tests/simulation/test_roster.gd").run(check, c)
	await preload("res://tests/simulation/test_terrain_ready.gd").run(check, c)
	if part == "arena":
		finish()
		return
	# The Dark Forest: the game world, built as the game builds it.
	await _silence()
	c.queue_free()
	await physics_frame
	await run_forest()

func run_forest() -> void:
	if fixture == "hang":
		return
	var forest: Node3D = load("res://scenes/main.tscn").instantiate()
	forest.external_driver = true
	root.add_child(forest)
	await physics_frame
	await physics_frame
	preload("res://tests/simulation/test_route_tree.gd").run(check) # Map 1's branching route: the tree's data [plan-map1-branching-route]
	await preload("res://tests/simulation/test_map1.gd").run(check, forest) # Map 1 replaces the generated forest [2026-11-20]
	await preload("res://tests/simulation/test_route_world.gd").run(check, forest) # the branching route in the built world: pages, backtracking
	await preload("res://tests/simulation/test_mortis.gd").run(check, forest) # the first boss [plan-mortis-boss]
	await preload("res://tests/simulation/test_breakthrough.gd").run(check, forest) # written-code locks [plan-breakthrough-chanting]
	await preload("res://tests/simulation/test_character_snapshot.gd").run(check, forest) # CH-01: per-character saves, exact snapshots
	preload("res://tests/simulation/test_map1_presentation.gd").run(check)
	await preload("res://tests/simulation/test_training.gd").run(check, forest)
	await preload("res://tests/simulation/test_tutorial.gd").run_restart(check, forest) # "Restart Tutorial" [Sir, 2026-12-01]
	await preload("res://tests/simulation/test_tutorial.gd").run_phase6(check, forest) # skip, saved parts, Tutorials replay [Sir, 2026-12-01]
	await preload("res://tests/simulation/test_tutorial.gd").run_sandbox(check, forest) # "Start Sandbox" [Sir, 2026-12-01]
	await preload("res://tests/simulation/test_terrain_trap.gd").run(check, forest) # the side-chunk-8 trap: the player's safe margin [2026-11-30]
	await preload("res://tests/simulation/test_grimoire_updates.gd").run_pages(check, forest)
	await preload("res://tests/simulation/test_roster.gd").run_forest(check, forest)
	await preload("res://tests/simulation/test_graphics.gd").run(check, forest)
	finish()

func finish() -> void:
	if fixture == "fail":
		check(false, "injected fixture failure")
	if fixture == "missing-pass":
		quit(0)
		return
	await _silence()
	var status := "PASS" if failures.is_empty() else "FAIL"
	print("RESULT ", JSON.stringify({"suite": SUITE, "status": status, "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Every player stopped, then a few frames for the audio thread to drop the playbacks: a world
## freed with its forest bed still streaming leaks the Ogg playback at exit [A-AUD-01].
func _silence() -> void:
	for n in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false): n.stop()
	for i in 4: await process_frame
