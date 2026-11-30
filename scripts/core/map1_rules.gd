extends RefCounted
## Map 1, the Dark Forest [Sir, 2026-11-20; docs/spec-map1-dark-forest.md]: the
## rules, as pure seeded data (no nodes). The world (map1_world.gd, main.gd)
## tells it where the player is and what died; it answers with events.
## The route is a tree [Sir, 2026-11-29; docs/plan-map1-branching-route.md]: route_tree.gd holds every
## chunk's state (cleared, its 90 s cooldown, its spawn roll); these rules run the chunk the player is in.
##
## Phases: "camp" -> "pathway" -> "entering" (in a closed combat chunk) ->
## "starting" (0.5 s inside a ready chunk: the 3 m blackout, the field wraps) -> "combat" ->
## "ending" (the blackout again: the field closes, its ways out load) -> "cooldown" (exits open)
## -> "pathway" (an exit taken) ... A chunk still on its cooldown opens instead ("opening": the same
## blackout, no fight). If the cooldown runs out with the player in the chunk: "starting" again.
## No combat ever starts in a pathway. The Boss node's arena is "boss".

const RouteTree = preload("res://scripts/core/route_tree.gd")

# ---- tuning (spec §2-§4, plan §2-§3) --------------------------------------------------------
const T := {
	"fade_down_s": 3.0,         # a blackout: visibility fades to VIS.blackout ...
	"hold_s": 0.5,              # ... holds while the world loads and unloads (the swap is at its middle) ...
	"fade_up_s": 1.5,           # ... and opens out again
	"inside_s": 0.5,            # [plan §2] this long inside a ready chunk: In-Combat
	"release_s": 0.4,           # a group's hostiles come out this far apart; a kill releases the next at once
	"cooldown_s": RouteTree.COOLDOWN_S,
}
# Visibility, the fog's opaque distance in m [Sir, 2026-11-22; plan-map1-branching-route §2: blackout 3, combat 40].
# Stillmoon Heights [plan-map1-hills §4]: 60 m in and out of combat; entry, clear and arrival dip to 3 m.
const VIS := {"camp": 40.0, "pathway": 14.0, "peace": 60.0, "combat": 60.0, "blackout": 3.0}
const RAMP_M := 3.0             # entering a pathway or a chunk: visibility moves to the new zone's over these metres

var rng := RandomNumberGenerator.new()
var tree: RefCounted            # RouteTree: main sets the character's; a bare reset makes one (tests)
var phase := "camp"
var chunks := 0                 # combat chunks entered this run
var node_id := 0                # the tree node the player is at
var phase_t := 0.0              # seconds in the current phase (the blackouts' clock)
var inside_t := 0.0             # seconds settled inside the chunk ("entering", "cooldown")
var resume := ""                # a cancelled "starting" goes back to this phase
var spawn_s := 0.0              # the release clock
var queue: Array = []           # this fight's hostiles still to come (route_tree.roll_spawns)
var group := 2                  # how many are out at once
var spawned := 0
var kills := 0
var cooldown_left := 0.0        # the current chunk's (mirrors the tree)
var exits := 0                  # ways out open (cooldown)

func reset(seed_value: int, tree_in: RefCounted = null) -> void:
	rng.seed = seed_value
	tree = tree_in if tree_in != null else RouteTree.make(seed_value, "wizard")
	phase = "camp"
	chunks = 0
	node_id = 0
	phase_t = 0.0
	inside_t = 0.0
	resume = ""
	spawn_s = 0.0
	queue = []
	group = 2
	spawned = 0
	kills = 0
	cooldown_left = 0.0
	exits = 0

func _go(next: String) -> void:
	phase = next
	phase_t = 0.0

# ---- the player's whereabouts (the world calls these) ----------------------------------

## The player stepped into a pathway (Pathway #0 from the camp, or a way out).
func enter_pathway() -> void:
	_go("pathway")
	exits = 0
	inside_t = 0.0

## The player reached the chunk at a pathway's end (tree node `id`; -1: the next on the main line).
func enter_chunk(id := -1) -> void:
	if id < 0:
		var line: Array = tree.main_line()
		id = int(line[mini(chunks + 1, line.size() - 1)].id)
	node_id = id
	tree.current = id
	tree.mark_explored(id)
	chunks += 1
	inside_t = 0.0
	cooldown_left = float(tree.node(id).cooldown_left)
	_go("boss" if String(tree.node(id).kind) == "boss" else "entering")

## Through a portal (or up the stairs) into chunk `id` [plan-map1-hills §5]: the fog is at 3 m; if the
## chunk is off its cooldown In-Combat starts at once (no portals until it is cleared); on its cooldown its
## portals appear. `open`: always the portals (the way back from the Boss node).
func arrive(id: int, open := false) -> void:
	node_id = id
	tree.current = id
	tree.mark_explored(id)
	chunks += 1
	inside_t = 0.0
	cooldown_left = float(tree.node(id).cooldown_left)
	if String(tree.node(id).kind) == "boss":
		_go("boss")
		return
	resume = "entering"
	_go("starting" if tree.ready(id) and not open else "opening")
	phase_t = swap_s() - 1e-4 # at the blackout's swap: the next step starts the fight (or opens the portals)

## Back at the field (the way back from main chunk 1): no fights there.
func at_field() -> void:
	node_id = 0
	tree.current = 0
	inside_t = 0.0
	exits = 0
	_go("camp")

func _start_combat() -> Dictionary:
	_go("combat")
	var roll: Dictionary = tree.roll_spawns(node_id)
	queue = (roll.queue as Array).duplicate()
	group = int(roll.group)
	spawned = 0
	kills = 0
	spawn_s = float(T.release_s) # the first comes out at once
	return {"event": "combat_start", "hostiles": queue.size(), "group": group}

## The swap moment of a blackout: the fade down plus half the hold.
static func swap_s() -> float:
	return float(T.fade_down_s) + float(T.hold_s) * 0.5

## One frame. `settled`: the player is inside the current chunk; `alive`: enemies alive now.
## Returns events: {event: combat_starting | start_cancelled | combat_start | spawn | combat_end |
## exits_open (ways: route_tree.ways_out) | exits_close}. combat_start and exits_open fire at a
## blackout's swap moment (the world swaps then).
func step(dt: float, settled: bool, alive: int, _unused := false) -> Array:
	var out := []
	phase_t += dt
	tree.tick(dt)
	if phase in ["entering", "cooldown", "starting", "combat", "ending", "opening"]: cooldown_left = float(tree.node(node_id).cooldown_left)
	match phase:
		"entering":
			inside_t = inside_t + dt if settled else 0.0
			if inside_t + 1e-6 >= float(T.inside_s):
				resume = "entering"
				if tree.ready(node_id):
					_go("starting")
					out.append({"event": "combat_starting"})
				else:
					_go("opening") # a chunk still on its cooldown: its ways out load behind the blackout, no fight
		"starting":
			if not settled: # stepped back out before the swap: the fog lifts again
				_go(resume)
				inside_t = 0.0
				out.append({"event": "start_cancelled"})
			elif phase_t + 1e-6 >= swap_s():
				if resume == "cooldown": out.append({"event": "exits_close"})
				exits = 0
				out.append(_start_combat())
		"combat":
			if not queue.is_empty():
				spawn_s += dt
				while not queue.is_empty() and alive < group and spawn_s + 1e-6 >= float(T.release_s):
					spawn_s -= float(T.release_s)
					out.append({"event": "spawn", "kind": queue.pop_front()})
					alive += 1
					spawned += 1
				if alive >= group: spawn_s = float(T.release_s) # the next comes the moment one falls
			elif alive <= 0:
				tree.clear_chunk(node_id)
				tree.node(node_id).visits = int(tree.node(node_id).visits) + 1 # a later fight here re-rolls
				_go("ending")
				out.append({"event": "combat_end"})
		"ending", "opening":
			if phase_t + 1e-6 >= swap_s():
				_go("cooldown")
				inside_t = 0.0
				var ways: Array = tree.ways_out(node_id)
				exits = ways.size()
				out.append({"event": "exits_open", "count": exits, "ways": ways})
		"cooldown":
			inside_t = inside_t + dt if settled else 0.0
			if tree.ready(node_id) and inside_t + 1e-6 >= float(T.inside_s): # the cooldown ran out in the chunk: fight again
				resume = "cooldown"
				_go("starting")
				out.append({"event": "combat_starting"})
	return out

## The blackouts' visibility (m), or -1 outside them (the world sets it by place). A clear opens to the
## pathway's 20 m [review #2].
func timed_visibility() -> float:
	var down := float(T.fade_down_s)
	var half := float(T.hold_s) * 0.5
	var up := float(T.fade_up_s)
	match phase:
		"starting": return lerpf(float(VIS.peace), float(VIS.blackout), smoothstep(0.0, down, phase_t))
		"opening": return lerpf(float(VIS.peace), float(VIS.blackout), smoothstep(0.0, down, phase_t))
		"ending": return lerpf(float(VIS.combat), float(VIS.blackout), smoothstep(0.0, down, phase_t))
		"combat":
			if phase_t < half + up: return lerpf(float(VIS.blackout), float(VIS.combat), smoothstep(half, half + up, phase_t))
			return float(VIS.combat)
		"cooldown":
			if phase_t < half + up: return lerpf(float(VIS.blackout), float(VIS.peace), smoothstep(half, half + up, phase_t))
			return float(VIS.peace)
	return -1.0

## An enemy died in combat (no page drops: pages lie in their chunks [plan §4]).
func on_kill(_kind: String) -> void:
	if phase == "combat": kills += 1

## Hostiles still to come in this fight (the queue), for the HUD and tests.
func left_to_come() -> int:
	return queue.size()
