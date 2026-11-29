extends Node
# Music and ambience [Sir R7; A-AUD-01, 2026-11-29: plan Codex/RECompile-Forest-Ambience-Plan.md].
#   The forest bed (Dark_Forest_Ambience) loops everywhere: in the camp at -10 dB behind a
#   2.5 kHz low-pass that opens over Pathway #0's first 12 m (the fog's CAMP_FOG_BLEND_M).
#   In combat (CombatDirector.in_combat) the song (In_combat) fades in over 1.5 s; after the
#   3 s grace [R12] it fades out over 3 s and resumes where it left off within the run.
#   RULE [Sir]: the music never overpowers the forest by default. The files are normalised
#   offline (bed -24 LUFS, music -28 LUFS / -12 dBTP), the forest is never ducked (DUCK 0),
#   and the music's default volume is 0.55 against the ambience's 0.8.
#   Stings (2D, SFX bus): the entry sting (Opening) once per run 3 m into Pathway #0; the
#   fog seal (Closing_In) on the seal events, at most once per 4 s. The music ducks -4 dB
#   under them (0.3 s attack, 1 s release).
#   The "watched" layer (3D, mono, exploration only, seeded per run): whispers behind the
#   player, a stalker's steps behind on pathways, a rare distant scream.
# Buses Master / Music / Ambience / SFX / UI, volumes from the settings. If a file is
# missing, the old synthesised loops stand in. Presentation only: gameplay never reads it.

const BUSES := ["Music", "Ambience", "SFX", "UI"] # Master always exists
const BUS_OF := {"master": "Master", "music": "Music", "ambience": "Ambience", "sfx": "SFX", "ui": "UI"}
const RATE := 22050
const AMBIENCE_S := 16.0
const MUSIC_S := 8.0          # 4 bars at 120 bpm (the synthesised fallback)
const FADE_IN_S := 1.5        # [Sir R7]
const FADE_OUT_S := 3.0       # [Sir R7]
const DUCK := 0.0             # the forest is never ducked under the music [Sir, A-AUD-01]
const DIR := "res://assets/audio/map1/"
const STING_DUCK_DB := -4.0   # the music under a sting
const STING_ATTACK_S := 0.3
const STING_RELEASE_S := 1.0
const CAMP_DB := -10.0        # the bed in the camp, sheltered
const CAMP_CUTOFF_HZ := 2500.0
const OPEN_CUTOFF_HZ := 20000.0
const ENTRY_AT_M := 3.0       # the entry sting, this far into Pathway #0
const SEAL_GAP_S := 4.0
## The watched layer. every: [min, max] s of exploration between plays; dist: m from the
## listener; behind: 90-270 deg from facing (else any direction); chance: per due time.
const ONESHOTS := {
	"whisper": {"file": "whisper", "every": [45.0, 90.0], "dist": [8.0, 14.0], "behind": true, "lift": -0.6},
	"steps": {"file": "stalker_steps", "every": [90.0, 180.0], "dist": [12.0, 20.0], "behind": true, "lift": -1.5, "pathway_only": true, "pitch": 0.05, "drift": 1.2},
	"scream": {"file": "scream", "every": [180.0, 360.0], "dist": [30.0, 45.0], "behind": false, "lift": 0.0, "chance": 0.5, "once_per_pathway": true, "after_entry_s": 20.0},
}
const RETRY_S := 5.0          # a due one-shot whose place rule fails tries again this much later

var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var sting: AudioStreamPlayer  # entry sting and fog seal (2D, SFX)
var voices: Array = []        # the watched layer: {player: AudioStreamPlayer3D, drift}
var level := 0.0              # music 0..1 (the fade)
var camp_open := 1.0          # 0 in the camp .. 1 open forest
var sting_db := 0.0           # the music's sting duck now (0..STING_DUCK_DB)
var clock := 0.0              # presentation seconds this run
var sched := 0.0              # exploration seconds this run (the watched layer's clock)
var next_at := {}             # one-shot -> sched time it is due
var entry_played := false
var entry_at := -INF
var last_seal_at := -INF
var scream_pathway := -1
var music_pos := 0.0
var counts := {}              # tests: entry, seal, seal_skipped, whisper, steps, scream
var played: Array = []        # tests: [sched, kind, position]
var rng := RandomNumberGenerator.new()
var files := {}               # name -> stream (null when missing)

static var _streams := {}

static func ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")

# Volumes 0..1 per bus ("master", "music", "ambience", "sfx", "ui").
static func apply_volumes(v: Dictionary) -> void:
	ensure_buses()
	for key in v:
		var i := AudioServer.get_bus_index(String(BUS_OF.get(key, "")))
		if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(v[key]), 0.0001)))

## The camp's low-pass on the Ambience bus (made once).
static func camp_filter() -> AudioEffectLowPassFilter:
	ensure_buses()
	var b := AudioServer.get_bus_index("Ambience")
	for i in AudioServer.get_bus_effect_count(b):
		var e := AudioServer.get_bus_effect(b, i)
		if e is AudioEffectLowPassFilter: return e
	var f := AudioEffectLowPassFilter.new()
	f.cutoff_hz = OPEN_CUTOFF_HZ
	AudioServer.add_bus_effect(b, f)
	return f

static func load_file(nm: String, looped: bool) -> AudioStream:
	var path := DIR + nm + ".ogg"
	if not ResourceLoader.exists(path): return null
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = looped
	return st

func _ready() -> void:
	ensure_buses()
	for nm in ["forest_bed", "combat_music"]: files[nm] = load_file(nm, true)
	for nm in ["forest_entry", "fog_seal", "whisper", "stalker_steps", "scream"]: files[nm] = load_file(nm, false)
	ambience = AudioStreamPlayer.new()
	ambience.name = "Ambience"
	ambience.bus = "Ambience"
	ambience.stream = files.forest_bed if files.forest_bed != null else stream("ambience")
	add_child(ambience)
	music = AudioStreamPlayer.new()
	music.name = "Music"
	music.bus = "Music"
	music.stream = files.combat_music if files.combat_music != null else stream("music")
	music.volume_db = linear_to_db(0.0001)
	add_child(music)
	sting = AudioStreamPlayer.new()
	sting.name = "Sting"
	sting.bus = "SFX"
	add_child(sting)
	for i in 3:
		var v := AudioStreamPlayer3D.new()
		v.name = "Watched%d" % i
		v.bus = "SFX"
		v.unit_size = 6.0
		v.max_distance = 50.0
		v.attenuation_filter_cutoff_hz = 3000.0 # far sounds go dull
		add_child(v)
		voices.append({"player": v, "drift": Vector3.ZERO})
	camp_filter()
	reset()

# Shutdown / world teardown: stop the players and drop the static stream cache,
# which otherwise outlives the scene tree and is reported as leaked at exit
# (AudioStreamWAV + its playing AudioStreamPlaybackWAV) [2026-11-14].
func _exit_tree() -> void:
	if ambience: ambience.stop()
	if music: music.stop()
	if sting: sting.stop()
	for v in voices: v.player.stop()
	for pl in [ambience, music, sting]: if pl: pl.stream = null # the Ogg files and their playbacks go with the node
	for v in voices: v.player.stream = null
	files.clear()
	_streams.clear()

## A new run or a respawn: the song from 0:00, the entry sting armed, the watched layer
## re-seeded (`seed`: the run's), the bed from a random point.
func reset(seed := 0) -> void:
	level = 0.0
	sting_db = 0.0
	music_pos = 0.0
	music.stop()
	sting.stop()
	for v in voices: v.player.stop()
	clock = 0.0
	sched = 0.0
	entry_played = false
	entry_at = -INF
	last_seal_at = -INF
	scream_pathway = -1
	counts = {}
	played = []
	rng.seed = hash(seed) ^ 0xA0D1
	next_at = {}
	for k in ONESHOTS: next_at[k] = _draw_every(k)
	if ambience.stream != null and is_inside_tree():
		ambience.play(rng.randf_range(0.0, maxf(ambience.stream.get_length() - 1.0, 0.0)))
	_apply()

func _draw_every(k: String) -> float:
	var e: Array = ONESHOTS[k].every
	return sched + rng.randf_range(float(e[0]), float(e[1]))

## Per tick (presentation clock). ctx (all optional): camp_open (0 camp .. 1 open),
## pathway0_along (m into Pathway #0, -1 elsewhere), on_pathway, pathway_id, listener
## (Transform3D: the camera), quiet (paused or the Grimoire open: the watched layer waits).
func tick(delta: float, in_combat: bool, ctx := {}) -> void:
	clock += delta
	var target := 1.0 if in_combat else 0.0
	if level < target: level = minf(target, level + delta / FADE_IN_S)
	elif level > target: level = maxf(target, level - delta / FADE_OUT_S)
	if level > 0.0 and not music.playing: music.play(music_pos) # resumes where it left off this run
	elif level <= 0.0 and music.playing:
		music_pos = music.get_playback_position()
		music.stop()
	camp_open = clampf(float(ctx.get("camp_open", 1.0)), 0.0, 1.0)
	if not entry_played and float(ctx.get("pathway0_along", -1.0)) >= ENTRY_AT_M:
		entry_played = true
		entry_at = clock
		_sting("forest_entry", "entry")
	var duck_target := STING_DUCK_DB if sting.playing else 0.0
	if sting_db > duck_target: sting_db = maxf(duck_target, sting_db + STING_DUCK_DB * delta / STING_ATTACK_S)
	elif sting_db < duck_target: sting_db = minf(duck_target, sting_db - STING_DUCK_DB * delta / STING_RELEASE_S)
	for v in voices:
		if v.player.playing: v.player.global_position += v.drift * delta
	if not in_combat and level <= 0.0 and not bool(ctx.get("quiet", false)):
		sched += delta # the watched layer only runs while exploring
		_watched(ctx)
	_apply()

## The fog seal: a pathway or the camp closing behind the player (at most once per 4 s).
func seal() -> void:
	if clock - last_seal_at < SEAL_GAP_S:
		counts.seal_skipped = int(counts.get("seal_skipped", 0)) + 1
		return
	last_seal_at = clock
	_sting("fog_seal", "seal")

func _sting(file: String, key: String) -> void:
	counts[key] = int(counts.get(key, 0)) + 1
	var st: AudioStream = files.get(file)
	if st == null or not is_inside_tree(): return
	sting.stream = st
	sting.play()

func _watched(ctx: Dictionary) -> void:
	for k in ONESHOTS:
		if sched < float(next_at[k]): continue
		var spec: Dictionary = ONESHOTS[k]
		var pid := int(ctx.get("pathway_id", -1))
		if spec.get("pathway_only", false) and not bool(ctx.get("on_pathway", false)):
			next_at[k] = sched + RETRY_S
			continue
		if spec.get("once_per_pathway", false) and pid >= 0 and pid == scream_pathway:
			next_at[k] = sched + RETRY_S
			continue
		if clock - entry_at < float(spec.get("after_entry_s", 0.0)):
			next_at[k] = sched + RETRY_S
			continue
		next_at[k] = _draw_every(k)
		if rng.randf() >= float(spec.get("chance", 1.0)): continue
		if spec.get("once_per_pathway", false): scream_pathway = pid
		_play_watched(k, spec, ctx)

func _play_watched(k: String, spec: Dictionary, ctx: Dictionary) -> void:
	var lt: Transform3D = ctx.get("listener", Transform3D.IDENTITY)
	var fwd := -lt.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var ang := rng.randf_range(PI * 0.5, PI * 1.5) if spec.behind else rng.randf_range(0.0, TAU)
	var dir := fwd.rotated(Vector3.UP, ang)
	var d: Array = spec.dist
	var at := lt.origin + dir * rng.randf_range(float(d[0]), float(d[1])) + Vector3(0, float(spec.lift), 0)
	var pitch := 1.0 + rng.randf_range(-1.0, 1.0) * float(spec.get("pitch", 0.0))
	var side := dir.cross(Vector3.UP).normalized() * float(spec.get("drift", 0.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
	counts[k] = int(counts.get(k, 0)) + 1
	played.append([snappedf(sched, 0.001), k, at.snapped(Vector3.ONE * 0.01)])
	var st: AudioStream = files.get(String(spec.file))
	if st == null or not is_inside_tree(): return
	var slot: Dictionary = voices[0]
	for v in voices:
		if not v.player.playing:
			slot = v
			break
	var p: AudioStreamPlayer3D = slot.player
	p.stream = st
	p.global_position = at
	p.pitch_scale = pitch
	slot.drift = side
	p.play()

func _apply() -> void:
	music.volume_db = linear_to_db(maxf(level, 0.0001)) + sting_db
	ambience.volume_db = linear_to_db(1.0 - DUCK * level) + lerpf(CAMP_DB, 0.0, camp_open)
	camp_filter().cutoff_hz = lerpf(CAMP_CUTOFF_HZ, OPEN_CUTOFF_HZ, camp_open * camp_open)

func ambience_gain() -> float:
	return 1.0 - DUCK * level

static func stream(which: String) -> AudioStreamWAV:
	if not _streams.has(which): _streams[which] = _render_ambience() if which == "ambience" else _render_music()
	return _streams[which]

static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = data.size() / 2
	return w

# Quiet forest: wind (low-passed noise breathing slowly), leaf rustles, a few
# distant bird chirps, a faint insect shimmer and one creak per loop.
static func _render_ambience() -> AudioStreamWAV:
	var n := int(AMBIENCE_S * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xF0E57
	var rustles := []
	var t := 0.6
	while t < AMBIENCE_S - 1.0:
		rustles.append(t)
		t += rng.randf_range(1.5, 3.5)
	var chirps := []
	for i in 7: chirps.append(rng.randf_range(0.5, AMBIENCE_S - 0.5))
	var creak_at := rng.randf_range(4.0, AMBIENCE_S - 4.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	var wind := 0.0
	var wind2 := 0.0
	var leaf := 0.0
	var ph_bird := 0.0
	var ph_ins := 0.0
	var ph_creak := 0.0
	for i in n:
		var ts := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		wind += (noise - wind) * 0.02
		wind2 += (wind - wind2) * 0.05
		var breath := 0.55 + 0.45 * sin(TAU * ts / AMBIENCE_S * 2.0) * sin(TAU * ts / AMBIENCE_S * 3.0 + 1.0)
		var v := wind2 * 2.2 * breath
		for r in rustles:
			var u: float = (ts - r) / 0.7
			if u > 0.0 and u < 1.0:
				leaf += (noise - leaf) * 0.35
				v += leaf * 0.09 * sin(PI * u) * (0.6 + 0.4 * sin(ts * 70.0))
		for c in chirps:
			var u: float = (ts - c) / 0.09
			if u > 0.0 and u < 1.0:
				ph_bird += TAU * (2600.0 + 1200.0 * u) / RATE
				v += sin(ph_bird) * 0.035 * sin(PI * u)
		ph_ins += TAU * 4300.0 / RATE
		v += sin(ph_ins) * 0.006 * (0.5 + 0.5 * sin(TAU * 31.0 * ts))
		var cu := (ts - creak_at) / 0.6
		if cu > 0.0 and cu < 1.0:
			ph_creak += TAU * (85.0 + 25.0 * sin(cu * 9.0)) / RATE
			v += (fmod(ph_creak, TAU) / TAU - 0.5) * 0.05 * sin(PI * cu)
		# Seamless loop: fade the last and first 50 ms toward each other.
		var edge := minf(ts, AMBIENCE_S - ts)
		if edge < 0.05: v *= edge / 0.05
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(data)

# Combat loop: 120 bpm, A minor. Kick on the beat, hats on the off-beats, a
# driving bass ostinato and a low pad.
static func _render_music() -> AudioStreamWAV:
	var n := int(MUSIC_S * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xC0BA7
	var beat := 0.5
	var bass_notes := [55.0, 55.0, 65.41, 49.0] # A1 A1 C2 G1, one per bar
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph_b := 0.0
	var ph_p := 0.0
	var ph_k := 0.0
	var lp := 0.0
	for i in n:
		var ts := float(i) / RATE
		var bt := fmod(ts, beat)
		var bar := int(ts / (beat * 4.0)) % 4
		var noise := rng.randf_range(-1.0, 1.0)
		var kick_env := exp(-bt * 18.0)
		ph_k += TAU * (45.0 + 90.0 * exp(-bt * 30.0)) / RATE
		var v := sin(ph_k) * kick_env * 0.55
		var ht := fmod(ts + beat * 0.5, beat)
		v += noise * exp(-ht * 60.0) * 0.08
		var eighth := fmod(ts, beat * 0.5)
		var f: float = bass_notes[bar] * (2.0 if int(ts / (beat * 0.5)) % 4 == 3 else 1.0)
		ph_b += TAU * f / RATE
		var saw := fmod(ph_b, TAU) / TAU * 2.0 - 1.0
		lp += (saw - lp) * 0.08
		v += lp * 0.32 * exp(-eighth * 6.0)
		ph_p += TAU * (f * 2.0) / RATE
		v += (sin(ph_p) + 0.5 * sin(ph_p * 1.5)) * 0.05
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(data)

# Peak of a rendered loop (tests: not silent, not clipped flat).
static func peak(which: String) -> float:
	var d: PackedByteArray = stream(which).data
	var m := 0
	for i in range(0, d.size(), 8): m = maxi(m, absi(d.decode_s16(i)))
	return m / 32767.0
