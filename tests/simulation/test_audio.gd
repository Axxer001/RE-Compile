extends RefCounted
# R7 audio [Sir: "Music only in combat, should have quiet forest ambience"]:
# the buses, the synthesised loops, the combat fade in (1.5 s) and out (3 s,
# after the 3 s grace [R12]), the ambience duck, and per-bus volumes from settings.

const DT := 1.0 / 60.0
const AudioMix = preload("res://scripts/audio/audio_mix.gd")

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.restart()
	await tree.physics_frame
	c.park_enemies(["sprite_1"])
	var foe: CharacterBody3D = c.enemies["sprite_1"]
	var mix: Node = c.audio
	var buses := ["Master", "Music", "Ambience", "SFX", "UI"]
	check.call(buses.all(func(b): return AudioServer.get_bus_index(b) >= 0) and c.sfx.players.all(func(p): return p.bus == "SFX") and mix.music.bus == "Music" and mix.ambience.bus == "Ambience", "buses Master, Music, Ambience, SFX and UI; effects, music and ambience on their own")
	# A-AUD-01 [2026-11-29]: the real files (normalised offline: bed -24 LUFS, music -28 LUFS).
	var fl: Dictionary = mix.files
	var missing: Array = ["forest_bed", "combat_music", "forest_entry", "fog_seal", "whisper", "stalker_steps", "scream"].filter(func(k): return fl.get(k) == null)
	check.call(missing.is_empty() and mix.ambience.stream == fl.forest_bed and mix.music.stream == fl.combat_music, "the forest bed and the song (In_combat) play from res://assets/audio/map1 (missing: %s)" % str(missing))
	check.call(missing.is_empty() and fl.forest_bed.loop and fl.combat_music.loop and not fl.forest_entry.loop and not fl.fog_seal.loop and not fl.whisper.loop and absf(fl.combat_music.get_length() - 63.8) < 0.5, "the bed and the song loop; the stings and the watched one-shots play once")
	var pa: float = AudioMix.peak("ambience")
	var pm: float = AudioMix.peak("music")
	check.call(pa > 0.05 and pa < 0.6 and pm > 0.3 and pm < 0.99, "the synthesised fallback loops still render (peaks %.2f, %.2f)" % [pa, pm])
	var dv: Dictionary = s.settings.DEFAULT_VOLUMES
	check.call(is_equal_approx(dv.music, 0.55) and dv.music < dv.ambience and -28.0 + linear_to_db(dv.music) <= -24.0 + linear_to_db(dv.ambience) - 4.0, "by default the music sits at least 4 LU under the forest (%.1f vs %.1f LUFS)" % [-28.0 + linear_to_db(dv.music), -24.0 + linear_to_db(dv.ambience)])

	# Exploring: ambience only.
	steps(c, 0.5)
	check.call(not c.director.in_combat and mix.level == 0.0 and not mix.music.playing and is_equal_approx(mix.ambience_gain(), 1.0), "exploring: no music, full ambience")
	# Combat starts: music in over 1.5 s, ambience ducks.
	foe.aggroed = true
	steps(c, 0.75 + DT)
	var half_in: float = mix.level
	steps(c, 0.8)
	var camp_db: float = lerpf(AudioMix.CAMP_DB, 0.0, mix.camp_open)
	check.call(absf(half_in - 0.5) < 0.03 and is_equal_approx(mix.level, 1.0) and mix.music.playing and is_equal_approx(mix.ambience_gain(), 1.0) and absf(mix.ambience.volume_db - camp_db) < 0.05 and absf(mix.music.volume_db) < 0.05, "in combat: music fades in over 1.5 s (%.2f at 0.75 s); the forest is never ducked [A-AUD-01]" % half_in)
	# The last aggro drops: music holds through the 3 s grace [R12], then fades out over 3 s.
	foe.aggroed = false
	steps(c, 2.8)
	var held: float = mix.level
	steps(c, 0.2 + 1.5 + DT)
	var half_out: float = mix.level
	steps(c, 1.7)
	check.call(is_equal_approx(held, 1.0) and absf(half_out - 0.5) < 0.04 and mix.level == 0.0 and not mix.music.playing and is_equal_approx(mix.ambience_gain(), 1.0), "out of combat: the music holds the 3 s grace (%.2f), fades out over 3 s (%.2f half-way)" % [held, half_out])
	await _forest_audio(check, tree)

	# Volumes per bus from the settings.
	var st: RefCounted = s.settings
	st.set_value("vol_music", 0.5)
	st.set_value("vol_ambience", 0.25)
	var mdb: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	var adb: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience"))
	check.call(absf(mdb - linear_to_db(0.5)) < 0.01 and absf(adb - linear_to_db(0.25)) < 0.01, "volume sliders set the bus levels (music %.1f dB, ambience %.1f dB)" % [mdb, adb])
	check.call(st.save("user://test_audio_settings.cfg") == OK, "audio settings save")
	var t: RefCounted = st.get_script().new()
	t.load_from("user://test_audio_settings.cfg")
	check.call(is_equal_approx(t.volumes.music, 0.5) and is_equal_approx(t.volumes.ambience, 0.25), "volumes round-trip through the settings file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_audio_settings.cfg"))
	st.reset()
	t.reset()
	check.call(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(st.DEFAULT_VOLUMES.music)), "reset restores the default volumes")
	s.restart()
	await tree.physics_frame
	check.call(mix.level == 0.0 and not mix.music.playing, "restart: no music")

	# ---- the remaining spell sound: the special's long-range boom ---------------------------------
	var fx: Node3D = c.sfx
	var pk: float = fx.peak("nuke")
	check.call(pk > 0.08 and pk < 0.95 and fx.streams.nuke.loop_mode == AudioStreamWAV.LOOP_DISABLED and fx.LOOPED.is_empty(), "the boom renders unclipped (peak %.2f) and does not loop; no spell sound loops since S-05" % pk)
	var g150: float = fx.boom_gain(150.0)
	check.call(fx.boom_player.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE and fx.boom_gain(5.0) <= 1.0 + 1e-6 and g150 > 0.2 and g150 < 0.4 and fx.boom_player.max_distance >= 300.0 and pk <= 0.85, "the Explosion boom is positional with distance falloff: full at 5 m (capped at 0 dB, recipe peak %.2f), %.1f dB at 150 m: heard across the forest" % [pk, linear_to_db(g150)])
	s.restart()
	await tree.physics_frame

# The forest audio's own rules [A-AUD-01], on a second AudioMix driven by hand.
static func _forest_audio(check: Callable, tree: SceneTree) -> void:
	var m: Node = AudioMix.new()
	tree.root.add_child(m)
	m.reset(7)
	var dt := 0.1
	var face := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)) # looking along -Z
	# The camp's low-pass opens with the walk out.
	m.tick(dt, false, {"camp_open": 0.0})
	var camp_cut: float = AudioMix.camp_filter().cutoff_hz
	var camp_vol: float = m.ambience.volume_db
	m.tick(dt, false, {"camp_open": 1.0})
	check.call(absf(camp_cut - AudioMix.CAMP_CUTOFF_HZ) < 1.0 and absf(camp_vol - AudioMix.CAMP_DB) < 0.05 and absf(AudioMix.camp_filter().cutoff_hz - AudioMix.OPEN_CUTOFF_HZ) < 1.0 and absf(m.ambience.volume_db) < 0.05, "the camp: the bed at -10 dB behind a 2.5 kHz low-pass, open on the pathway")
	# The entry sting: once per run, 3 m into Pathway #0; the music ducks under it.
	for a in [0.0, 2.0, 3.5, 6.0, 1.0, 4.0]: m.tick(dt, false, {"pathway0_along": a})
	var once: int = int(m.counts.get("entry", 0))
	m.level = 1.0
	for i in 4: m.tick(dt, true, {})
	var ducked: float = m.sting_db
	m.reset(7)
	m.tick(dt, false, {"pathway0_along": 5.0})
	check.call(once == 1 and int(m.counts.get("entry", 0)) == 1 and ducked < -3.9, "the entry sting plays once per run (%d), again after a reset; the music ducks %.1f dB under it" % [once, ducked])
	# The fog seal: at most once per 4 s.
	m.reset(7)
	m.seal()
	for i in 10: m.tick(dt, false, {})
	m.seal() # 1 s later: skipped
	for i in 31: m.tick(dt, false, {})
	m.seal() # 4.1 s after the first
	check.call(int(m.counts.get("seal", 0)) == 2 and int(m.counts.get("seal_skipped", 0)) == 1, "the fog seal is rate-limited to one per 4 s %s" % str(m.counts))
	# The watched layer: never in combat, paused or in the Grimoire; behind the player; seeded.
	m.reset(7)
	for i in 600: m.tick(1.0, true, {"on_pathway": true, "listener": face}) # 10 min at 1 s ticks
	var in_combat: int = m.played.size()
	m.reset(7)
	for i in 600: m.tick(1.0, false, {"on_pathway": true, "listener": face, "quiet": true})
	var quiet: int = m.played.size()
	var run_a := func(seed: int) -> Array:
		m.reset(seed)
		for i in 900: m.tick(1.0, false, {"on_pathway": true, "pathway_id": int(i / 300), "listener": face}) # 15 min, 3 pathways
		return m.played.duplicate(true)
	var a: Array = run_a.call(7)
	var c: Dictionary = m.counts.duplicate()
	var b: Array = run_a.call(7)
	var d: Array = run_a.call(8)
	var behind := true
	for e in a:
		if String(e[1]) == "scream": continue
		var flat: Vector3 = Vector3(e[2].x, 0, e[2].z)
		var r: float = flat.length()
		var lim: Array = AudioMix.ONESHOTS[e[1]].dist
		if flat.normalized().dot(Vector3.FORWARD) > 0.01 or r < float(lim[0]) - 0.05 or r > float(lim[1]) + 0.05: behind = false
	check.call(in_combat == 0 and quiet == 0, "no whisper, steps or scream in combat or with the world paused / the Grimoire open")
	check.call(int(c.get("whisper", 0)) >= 9 and int(c.get("whisper", 0)) <= 20 and int(c.get("steps", 0)) >= 5 and int(c.get("scream", 0)) <= 3 and behind, "15 min exploring: whispers and steps behind the player at their distances, screams at most once per pathway %s" % str(c))
	check.call(a == b and a != d and not a.is_empty(), "the watched layer is deterministic for a run seed (%d plays)" % a.size())
	# The song resumes where it left off within a run, from 0:00 on a new one.
	m.reset(7)
	m.music_pos = 21.0
	m.tick(dt, true, {})
	var resumed: float = m.music.get_playback_position()
	m.reset(7)
	check.call(resumed >= 20.9 and m.music_pos == 0.0, "the song resumes where it stopped (%.1f s); a new run starts it from 0:00" % resumed)
	for pl in [m.ambience, m.music, m.sting]: pl.stop()
	for i in 4: await tree.process_frame # the audio thread lets go of the playbacks before the node goes
	m.queue_free()
	await tree.process_frame
