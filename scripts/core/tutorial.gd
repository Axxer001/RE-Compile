extends RefCounted
## The tutorial's step runner [Sir, 2026-11-30; docs/plan-tutorial.md §1, §8]. Pure: no nodes. A part is a list of
## steps from data/tutorial/tutorial_<part>.json. A `talk` step is lines the Grimoire says ([Space] advances); a
## `point` step is a coach mark: it freezes the player until [Space] (`acknowledge`) [Sir, 2026-12-01], then waits,
## as the objective, for the player to do something (an event the world reports with `notify`). A `scene` step is
## the world's to play (the walk-in); it ends with its `wait` event too.
## While a part runs, the gated actions are refused with a reason unless the current step allows them.
## Progress lives in the profile (`meta.tutorial`): finished parts, and the part under way, which resumes at its
## start [§8]. One tutorial per save.

signal step_changed(step: Dictionary)
signal part_finished(part: String)
signal goal_unmet(step: Dictionary)   # [Sir, 2026-12-01] the step's event came, but its goal isn't met in the game

const PARTS := ["pages", "stat_chant", "breakthrough", "combat"]
## What a step can let through; anything else here is refused while a part runs.
const GATED := ["grimoire", "toggle_book", "switch", "stairs", "loadout", "portal"]
const DEFAULT_BLOCK := "Finish this step of the tutorial first."

var meta: RefCounted          # MetaProfile: tutorial = {"done": [part ids], "at": part id or "", "granted": [reward ids]}
var meta_fn: Callable         # () -> the profile now; set by main, whose session.meta is replaced on load and on a switch
var part := ""                # the part running now ("" = none)
var data := {}                # that part's data
var step_i := 0
var line_i := 0
var acked := false            # the current point step's coach mark was dismissed ([Space])
## (step) -> bool [Sir, 2026-12-01]: whether the step's goal really holds in the game (main.tutorial_goal_met). An
## event alone never moves a step on: the goal is checked first.
var goal_fn: Callable
var replaying := false        # the part runs again from the Tutorials menu: no rewards, no next part after it [§8]

func _init(meta_value: RefCounted = null) -> void:
	meta = meta_value

## A part's data ({} if the file is missing or not valid JSON).
static func load_part(id: String) -> Dictionary:
	var path := "res://data/tutorial/tutorial_%s.json" % id
	if not FileAccess.file_exists(path): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

func progress() -> Dictionary:
	var m := _meta()
	if m == null: return {"done": [], "at": ""}
	if not (m.get("tutorial") is Dictionary): m.tutorial = {"done": [], "at": ""}
	return m.tutorial

## The profile progress lives in: the session's current one when main says so, else the one given.
func _meta() -> RefCounted:
	return meta_fn.call() if meta_fn.is_valid() else meta

## A tutorial reward (a page, the level-2 XP, the Training Field) is paid once per save, ever [§8]: true the first
## time `reward` is asked for (and records it), false after, a restarted tutorial included.
func grant(reward: String) -> bool:
	var p := progress()
	if not (p.get("granted") is Array): p.granted = []
	if reward in p.granted: return false
	(p.granted as Array).append(reward)
	_save()
	return true

func granted(reward: String) -> bool:
	return reward in progress().get("granted", [])

## A new tutorial pass (a new save, or the menu's "Restart Tutorial", a pages reset [Sir, 2026-12-01; §8]): every part
## not done, Part 1 under way, and the rewards ledger cleared so this pass pays them again (once each: `grant`).
func restart() -> void:
	stop()
	var p := progress()
	p.done = []
	p.at = PARTS[0]
	p.granted = []
	_save()

## Character switching is locked while this save's tutorial is under way and not finished [§8].
func switch_locked() -> bool:
	return not complete() and (running() or String(progress().get("at", "")) != "")

func done(id: String) -> bool:
	return id in progress().get("done", [])

## Every part finished (or skipped): the tutorial is over for this save. A part not built yet (no data file) does
## not hold the save in the tutorial.
func complete() -> bool:
	return PARTS.all(func(p): return done(p) or not available(p))

func available(id: String) -> bool:
	return FileAccess.file_exists("res://data/tutorial/tutorial_%s.json" % id)

## The part to run next: the one under way (from its start), else the first not done ("" = none).
func next_part() -> String:
	var at := String(progress().get("at", ""))
	if at != "" and not done(at): return at
	for p in PARTS:
		if not done(p) and available(p): return p
	return ""

func running() -> bool:
	return part != ""

## Start a part at its first step. `replay` runs one that is already done (never saved as under way).
func start(id: String, replay := false) -> bool:
	var d := load_part(id)
	if d.is_empty() or (d.get("steps", []) as Array).is_empty(): return false
	part = id
	data = d
	step_i = 0
	line_i = 0
	acked = false
	replaying = replay and done(id)
	if not replay and not done(id):
		progress().at = id
		_save()
	step_changed.emit(step())
	return true

func step() -> Dictionary:
	if not running(): return {}
	var s: Array = data.get("steps", [])
	return s[step_i] if step_i < s.size() else {}

func talking() -> bool:
	return String(step().get("style", "")) in ["talk", "show"] # show (C): the small box over what it explains

func pointing() -> bool:
	return String(step().get("style", "")) == "point"

## A coach mark is up: the player is frozen until [Space].
func frozen() -> bool:
	return pointing() and not acked

## [Space] on a coach mark: it goes; its instruction stays as the objective. True if it did.
func acknowledge() -> bool:
	if not frozen(): return false
	acked = true
	step_changed.emit(step())
	return true

## The world plays this step (the walk-in).
func scene() -> bool:
	return String(step().get("style", "")) == "scene"

## The line being said now (talk steps).
func line() -> Dictionary:
	var ls: Array = step().get("lines", [])
	return ls[line_i] if talking() and line_i < ls.size() else {}

## [Space] on a talk step: the next line, or the next step after the last.
func advance() -> bool:
	if not talking(): return false
	line_i += 1
	if line_i >= (step().get("lines", []) as Array).size(): _next_step()
	return true

## The world reports what the player did; a point step waiting on it moves on. Returns true if it did.
func notify(event: String, arg := "") -> bool:
	var s := step()
	if talking() or String(s.get("wait", "")) != event: return false
	if s.has("arg") and String(s.arg) != arg: return false
	if goal_fn.is_valid() and not bool(goal_fn.call(s)):
		goal_unmet.emit(s)
		return false
	_next_step()
	return true

## "" when `action` may happen now; else the reason it can't (a gated action outside what the step allows; any
## gated action while the Grimoire talks).
func blocked(action: String) -> String:
	if not running() or not action in GATED: return ""
	var s := step()
	if talking() or scene(): return String(s.get("block", "Listen to the Grimoire first ([Space])."))
	if frozen(): return "Press [Space] first."
	if action in s.get("allow", []): return ""
	return String(s.get("block", DEFAULT_BLOCK))

func _next_step() -> void:
	step_i += 1
	line_i = 0
	acked = false
	if step_i >= (data.get("steps", []) as Array).size():
		finish()
		return
	step_changed.emit(step())

## The part is over: marked done (and saved) unless it was a replay of a done part. (`replaying` stays readable by
## part_finished's listeners; the next start or stop clears it.)
func finish() -> void:
	var id := part
	part = ""
	data = {}
	step_i = 0
	line_i = 0
	acked = false
	if id == "": return
	var p := progress()
	if not id in p.done: (p.done as Array).append(id)
	if String(p.get("at", "")) == id: p.at = ""
	_save()
	step_changed.emit({})
	part_finished.emit(id)

## Quit mid-part (or a load): nothing of the part is kept but that it is under way; it restarts from its start.
func stop() -> void:
	part = ""
	data = {}
	step_i = 0
	line_i = 0
	acked = false
	replaying = false
	step_changed.emit({})

func _save() -> void:
	var m := _meta()
	if m != null and m.has_method("save"): m.save()
