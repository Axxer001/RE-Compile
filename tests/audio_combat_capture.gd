extends SceneTree
## A-AUD-01 evidence [2026-11-29]: 60 s of combat with the default volumes, the Music and
## Ambience buses recorded in the engine (the speakers muted), saved as WAVs for the loudness
## comparison (Sir's rule: the music never overpowers the forest by default).
##   godot --path . -s res://tests/audio_combat_capture.gd -- --out=<dir> [--seconds=60]
## Bus recordings are pre-fader: the analysis applies each bus's volume (written to
## <dir>/buses.json). Needs the real audio driver: run it windowed, not --headless.

var out := "user://"
var seconds := 60.0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--seconds="): seconds = float(arg.trim_prefix("--seconds="))
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.world_kind = "arena" # out of the camp: the bed at its full level
	root.add_child(main)
	run.call_deferred(main)

func run(c: Node3D) -> void:
	for i in 10: await process_frame
	c.session.settings.reset() # the default volumes (music 0.55, ambience 0.8)
	c.player.health.incoming_mult = func(_a: float) -> float: return 0.0
	var recs := {}
	for bus in ["Music", "Ambience"]:
		var r := AudioEffectRecord.new()
		var i := AudioServer.get_bus_index(bus)
		AudioServer.add_bus_effect(i, r)
		recs[bus] = r
	AudioServer.set_bus_mute(0, true) # nothing to the speakers; the buses still mix
	var foe: CharacterBody3D = c.enemies["sprite_1"]
	c.park_enemies(["sprite_1"])
	foe.aggroed = true
	for r in recs.values(): r.set_recording_active(true)
	var t0 := Time.get_ticks_msec()
	var combat_frames := 0
	var frames := 0
	while Time.get_ticks_msec() - t0 < seconds * 1000.0:
		foe.aggroed = true # a fight that lasts the whole capture
		await process_frame
		frames += 1
		if c.director.in_combat: combat_frames += 1
	var vols := {}
	for bus in recs:
		recs[bus].set_recording_active(false)
		var w: AudioStreamWAV = recs[bus].get_recording()
		w.save_to_wav(out.path_join(bus.to_lower() + ".wav"))
		vols[bus] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
	var info := {"seconds": seconds, "bus_volume_db": vols, "combat_fraction": float(combat_frames) / maxf(frames, 1), "music_level_end": c.audio.level, "ambience_volume_db": c.audio.ambience.volume_db, "duck": c.audio.DUCK}
	var f := FileAccess.open(out.path_join("buses.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
	print("RESULT ", JSON.stringify(info))
	for n in root.find_children("*", "AudioStreamPlayer", true, false): n.stop()
	for i in 4: await process_frame
	quit(0)
