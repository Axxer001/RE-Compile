extends RefCounted
# Run identity and the single simulation clock (ADR-002 §1). Owns nothing else:
# HP, inventory, quest progress stay with their components. A restart creates
# a new RunState instead of clearing scattered flags.
# Also the run's CODE VALUES [S-01a, roster 2026-11-27]: the values a player sets
# on skill pages in view mode (FOR LOOP's n, INT's stones, STRING LENGTH's word).
# They belong to the run, so a new run starts from each page's defaults.

const PageLibrary = preload("res://scripts/core/page_library.gd")
const FIGHT_PHASES := ["starting", "combat", "ending"] # Map 1 phases in which code values are locked

## A code value changed (accepted by set_code_value).
signal code_value_changed(page_id: String, key: String, value: Variant)

enum Lifecycle { RUNNING, COMPLETE }

static var _issued := 0

var run_id: int
var seed: int
var tick := 0
var time := 0.0
var lifecycle := Lifecycle.RUNNING

func _init(seed_value := -1) -> void:
	_issued += 1
	run_id = _issued
	seed = seed_value if seed_value >= 0 else randi()

func advance(delta: float) -> void:
	tick += 1
	time += delta

# ---- code values -------------------------------------------------------------------

var code_values := {}            # page_id -> {key: value}, only values the player changed
## Read-only source of the Map 1 phase (an object with `phase`, e.g. main's rules);
## null = no fight known, so values are editable.
var phase_source: Object

## The code-value specs of a page ({key, type, min, max, default, label, decl}), [] if none.
static func specs(page_id: String) -> Array:
	if not _specs.has(page_id):
		var pg: Resource = PageLibrary.make(page_id)
		_specs[page_id] = Array(pg.code_values) if pg != null else []
	return _specs[page_id]
static var _specs := {}

static func spec(page_id: String, key: String) -> Dictionary:
	for s in specs(page_id):
		if String(s.key) == key: return s
	return {}

## The value in use: the player's, or the page's default. null for an unknown key.
func get_code_value(page_id: String, key: String) -> Variant:
	var s := spec(page_id, key)
	if s.is_empty(): return null
	return code_values.get(page_id, {}).get(key, s.get("default"))

## False while a fight is in progress (code values are set between fights).
func can_edit_code_values() -> bool:
	return phase_source == null or not (String(phase_source.get("phase")) in FIGHT_PHASES)

## Why `value` can't be stored for this spec, or "" when it can.
static func refusal(s: Dictionary, value: Variant) -> String:
	var key := String(s.key)
	var lo := int(s.get("min", 0))
	var hi := int(s.get("max", 0))
	if String(s.get("type", "int")) == "string":
		if typeof(value) != TYPE_STRING and typeof(value) != TYPE_STRING_NAME: return "%s must be text" % key
		var n := String(value).length()
		if n < lo: return "%s: at least %d letter%s" % [key, lo, "" if lo == 1 else "s"]
		if n > hi: return "%s: %d letters max" % [key, hi]
		return ""
	if typeof(value) != TYPE_INT: return "%s must be a whole number" % key
	if int(value) < lo or int(value) > hi: return "%s must be %d–%d" % [key, lo, hi]
	return ""

## Stores a code value. Returns "" when accepted, otherwise the short reason it was
## refused (out of range, too long, unknown, or locked during a fight); a refused
## value changes nothing.
func set_code_value(page_id: String, key: String, value: Variant) -> String:
	var s := spec(page_id, key)
	if s.is_empty(): return "%s has no code value %s" % [page_id, key]
	if not can_edit_code_values(): return "Locked during a fight"
	var why := refusal(s, value)
	if why != "": return why
	var v: Variant = String(value) if String(s.get("type", "int")) == "string" else int(value)
	if not code_values.has(page_id): code_values[page_id] = {}
	code_values[page_id][key] = v
	code_value_changed.emit(page_id, key, v)
	return ""
