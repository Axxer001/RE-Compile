extends Node
## A dialogue voice, Undertale-style [Sir, 2026-11-30]: a short sound for every Nth letter as a line types out; spaces
## and punctuation never count. Per speaker (data/tutorial/tutorial_voices.json): the sound, volume, pitch, a random
## pitch jitter per blip, and N. Finishing a line early stops it (no burst for the skipped letters).

const DATA := "res://data/tutorial/tutorial_voices.json"

var voices := {}
var voice := {}          # the speaker's voice for the line typing now ({} = silent)
var letters := 0         # letters revealed on this line so far
var played := 0          # blips played on this line (tests read it)
var player: AudioStreamPlayer
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	voices = d.get("voices", {}) if d is Dictionary else {}
	player = AudioStreamPlayer.new()
	player.name = "VoicePlayer"
	player.bus = "SFX"
	player.max_polyphony = 2 # a blip may still ring as the next starts
	add_child(player)
	rng.randomize()

## A new line by `speaker` starts typing.
func begin(speaker: String) -> void:
	voice = voices.get(speaker, {})
	letters = 0
	played = 0
	if voice.is_empty(): return
	var path := String(voice.get("sound", ""))
	player.stream = load(path) if ResourceLoader.exists(path) else null
	player.volume_db = float(voice.get("volume_db", 0.0))

## The letters of `text` from `from` up to `to` (exclusive) have just appeared.
func reveal(text: String, from: int, to: int) -> void:
	if voice.is_empty(): return
	var nth := maxi(1, int(voice.get("every_nth", 2)))
	for i in range(maxi(from, 0), mini(to, text.length())):
		if not counts(text[i]): continue
		letters += 1
		if letters % nth == 0: _blip()

## The line is done or skipped: no more blips.
func stop() -> void:
	voice = {}
	if player != null: player.stop()

## Letters and digits count; spaces and punctuation don't.
static func counts(ch: String) -> bool:
	return ch.to_upper() != ch.to_lower() or ch.is_valid_int()

## The blips a whole line by a voice of `every_nth` makes.
static func blips_for(text: String, every_nth: int) -> int:
	var n := 0
	for ch in text: if counts(ch): n += 1
	return n / maxi(1, every_nth)

func _blip() -> void:
	played += 1
	if player.stream == null: return
	var j := float(voice.get("pitch_jitter", 0.0))
	player.pitch_scale = float(voice.get("pitch", 1.0)) * (1.0 + rng.randf_range(-j, j))
	player.play()
