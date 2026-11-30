extends RefCounted
## Map 1's branching route [Sir, 2026-11-29; docs/plan-map1-branching-route.md]: one character's tree,
## pure seeded data (no nodes). Generated from hash(run_seed, character): the Wizard and the Wizardess
## walk different trees that both start at the camp and end at the Boss node.
##   camp > Pathway > Combat Chunk 1 > ... > Combat Chunk 5 > Boss node portal (the main line)
##   every main chunk has 2 exits (3 portals with the way back) [plan-map1-hills §5]; exactly one continues
##   the main line, the other leads to side chunks 1-2 deep that end in a dead end.
## Every node has a grid cell; an exit's `edge` is the world direction it leaves by (+X east, -Z north,
## map1_world.EDGES), so the world, the compass and the maps share one layout. The tree's mutable state
## (explored, cleared, cooldowns, pages, pins, the current node) is plain data: it is saved per character.

const MAIN_CHUNKS := 5
const PATHWAY_M := Vector2(40.0, 60.0)       # [default] each pathway's length
const COOLDOWN_S := 90.0                     # [default] a cleared chunk's cooldown
const PAGES := 6                             # [review #4] per character tree
const PAGE_WEIGHT := {"main": 1, "side": 3}
const BUDGET_STEP := 3                       # main depth 1..5: 3, 6, 9, 12, 15
const COST := {"sprite": 1, "ghoul": 2, "mortus": 3}
const BASE_ODDS := {"sprite": 60.0, "ghoul": 30.0, "mortus": 10.0}
const ODDS_PER_DEPTH := {"sprite": -5.0, "ghoul": 2.5, "mortus": 2.5} # depth 5: 40 / 40 / 20 [review #6]
const GROUP := Vector2i(2, 5)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)] # N E S W

var run_seed := 0
var character := ""
var seed_value := 0
var nodes: Array = []        # index = node id
var current := 0             # the node the character is at (0 = the camp)
var boss_id := -1

## hash(run_seed, character): the tree's own seed.
static func tree_seed(run_seed_in: int, character_in: String) -> int:
	return hash([run_seed_in, character_in]) & 0x7fffffff

static func make(run_seed_in: int, character_in: String) -> RefCounted:
	var t: RefCounted = (load("res://scripts/core/route_tree.gd") as GDScript).new()
	t.generate(run_seed_in, character_in)
	return t

func _node(kind: String, depth: int, side_depth: int, parent: int, cell: Vector2i) -> Dictionary:
	var n := {"id": nodes.size(), "kind": kind, "depth": depth, "side_depth": side_depth, "parent": parent, "cell": cell,
		"exits": [], "back": {}, "budget": 0, "page": false,
		"explored": false, "seen": false, "cleared": false, "visits": 0, "cooldown_left": 0.0,
		"page_taken": false, "page_id": "", "page_at": Vector2.ZERO}
	nodes.append(n)
	return n

## Builds the whole tree. Same (run_seed, character) -> the same tree.
func generate(run_seed_in: int, character_in: String) -> void:
	run_seed = run_seed_in
	character = character_in
	seed_value = tree_seed(run_seed_in, character_in)
	var rng := RandomNumberGenerator.new()
	for attempt in 64:
		rng.seed = seed_value + attempt * 7919
		if _try(rng): return
	push_error("route_tree: no layout for seed %d" % seed_value) # never in practice: 64 attempts on an open grid

func _try(rng: RandomNumberGenerator) -> bool:
	nodes = []
	current = 0
	var used := {}
	var camp := _node("camp", 0, 0, -1, Vector2i.ZERO)
	used[camp.cell] = true
	# The main line: a self-avoiding walk, never heading back south, room left for side branches.
	var line: Array = []
	var prev: Dictionary = camp
	var dir := Vector2i(0, -1)
	for d in range(1, MAIN_CHUNKS + 2): # 5 chunks, then the Boss node
		var cell: Vector2i = prev.cell + dir
		if used.has(cell): return false
		var n := _node("boss" if d == MAIN_CHUNKS + 1 else "main", mini(d, MAIN_CHUNKS), 0, prev.id, cell)
		used[cell] = true
		_link(prev, n, dir, rng)
		line.append(n)
		prev = n
		var options: Array = []
		for o in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]: # N E W: the walk drifts, never back
			if not used.has(prev.cell + o): options.append(o)
		if options.is_empty(): return false
		dir = options[rng.randi() % options.size()]
	boss_id = int(line.back().id)
	# Side branches: every main chunk has 2-3 exits in all (1-2 side exits beside the main one).
	for n in line:
		if n.kind != "main": continue
		var free: Array = []
		for o in DIRS:
			if not used.has(n.cell + o) and (n.cell + o).y <= 0: free.append(o) # never south of the start's row (the maps draw the route climbing)
		_shuffle(free, rng)
		var want := 1 # [plan-map1-hills §5] a main chunk's portals: the main line, one side branch, the way back (3)
		if free.is_empty(): return false
		for k in mini(want, free.size()):
			var o: Vector2i = free[k]
			var s := _node("side", int(n.depth), 1, int(n.id), n.cell + o)
			used[s.cell] = true
			_link(n, s, o, rng)
			if rng.randf() < 0.5: # 1-2 deep
				var deeper: Array = []
				for o2 in DIRS:
					if not used.has(s.cell + o2) and (s.cell + o2).y <= 0: deeper.append(o2)
				if not deeper.is_empty():
					var o2: Vector2i = deeper[rng.randi() % deeper.size()]
					var s2 := _node("side", int(n.depth), 2, int(s.id), s.cell + o2)
					used[s2.cell] = true
					_link(s, s2, o2, rng)
	# The correct exit's direction is random among each chunk's exits [default]: the list order is shuffled.
	for n in nodes: _shuffle(n.exits, rng)
	for n in nodes:
		n.budget = budget_of(n)
	_place_pages(rng)
	return true

## A parent -> child pathway: an exit on the parent (`edge` out of it) and, on the child, the way back.
func _link(a: Dictionary, b: Dictionary, edge: Vector2i, rng: RandomNumberGenerator) -> void:
	var length := float(rng.randi_range(int(PATHWAY_M.x * 10.0), int(PATHWAY_M.y * 10.0))) / 10.0 # whole decimetres: the nearest double, so a save reads back exactly
	a.exits.append({"to": int(b.id), "edge": edge, "length": length, "main": b.kind in ["main", "boss"] and a.kind in ["camp", "main"]})
	b.back = {"to": int(a.id), "edge": -edge, "length": length}

static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

## Spawn slot budget [review #5, #7]: main depth d -> 3d; a side chunk -> the main budget at its parent's
## depth x (1.5 + 0.1 x its side depth).
static func budget_of(n: Dictionary) -> int:
	match String(n.kind):
		"main": return BUDGET_STEP * int(n.depth)
		"side": return int(floor(BUDGET_STEP * int(n.depth) * (1.5 + 0.1 * int(n.side_depth))))
	return 0

## Where a chunk's page lies, in the chunk's own frame (x/z in metres from its middle): seeded, clear of
## the middle's open ground edge and the field's border, never on a rock.
func page_spot(id: int, rocks: Array) -> Vector2:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, id, "page"])
	var best := Vector2(8, 8)
	for attempt in 40:
		var q := Vector2(r.randf_range(-22.0, 22.0), r.randf_range(-22.0, 22.0))
		if q.length() < 6.0: continue
		var clear := true
		for rk in rocks: if q.distance_to(Vector2(float(rk[0]), float(rk[1]))) < Vector2(float(rk[2]), float(rk[3])).length() * 0.5 + 1.5: clear = false
		if clear: return q.snapped(Vector2(0.5, 0.5)) # half metres: exact in a save
		best = q
	return best.snapped(Vector2(0.5, 0.5))

## Exactly PAGES pages, weighted pick without repeats: side chunks 3, main chunks 1 [review #4].
func _place_pages(rng: RandomNumberGenerator) -> void:
	var pool: Array = []
	for n in nodes:
		if n.kind in ["main", "side"]: pool.append(n)
	for k in mini(PAGES, pool.size()):
		var total := 0
		for n in pool: total += int(PAGE_WEIGHT[n.kind])
		var r := rng.randi() % total
		for i in pool.size():
			r -= int(PAGE_WEIGHT[pool[i].kind])
			if r < 0:
				pool[i].page = true
				pool.remove_at(i)
				break

# ---- queries ------------------------------------------------------------------------------------

func node(id: int) -> Dictionary:
	return nodes[id] if id >= 0 and id < nodes.size() else {}

## The main line, camp first, the Boss node last.
func main_line() -> Array:
	var out: Array = [nodes[0]]
	var n: Dictionary = nodes[0]
	while true:
		var next := -1
		for e in n.exits:
			if bool(e.main): next = int(e.to)
		if next < 0: break
		n = nodes[next]
		out.append(n)
	return out

## Every pathway out of `id` once it is cleared: its exits, then the way back (main chunk 1's leads to the
## camp) [Sir, 2026-11-29: backtracking all the way]. Plain data: [edge, length, to].
func ways_out(id: int) -> Array:
	var n := node(id)
	var out: Array = []
	if String(n.kind) == "boss": return out # the Boss node is reached by portal only [Sir, 2026-11-29]
	for e in n.exits: out.append([e.edge, float(e.length), int(e.to)]) # chunk 5's includes the Boss node's portal
	if not (n.back as Dictionary).is_empty(): out.append([n.back.edge, float(n.back.length), int(n.back.to)])
	return out

## Where a node is in world terms relative to another (the compass's guide): grid steps of a chunk
## plus an average pathway.
func offset_m(from_id: int, to_id: int, chunk_m: float) -> Vector3:
	var d: Vector2i = node(to_id).cell - node(from_id).cell
	var step := chunk_m + (PATHWAY_M.x + PATHWAY_M.y) * 0.5
	return Vector3(d.x * step, 0, d.y * step)

## A chunk can start a fight now: never cleared, or its cooldown is over.
func ready(id: int) -> bool:
	var n := node(id)
	if not n.kind in ["main", "side"]: return false
	return not bool(n.cleared) or float(n.cooldown_left) <= 0.0

## Cooldowns tick for every chunk, loaded or not.
func tick(dt: float) -> void:
	for n in nodes:
		if float(n.cooldown_left) > 0.0: n.cooldown_left = maxf(float(n.cooldown_left) - dt, 0.0)

func clear_chunk(id: int) -> void:
	var n := node(id)
	if n.is_empty(): return
	n.cleared = true
	n.cooldown_left = COOLDOWN_S

func mark_explored(id: int) -> void:
	var n := node(id)
	if n.is_empty(): return
	n.explored = true
	n.seen = true

# ---- spawns -------------------------------------------------------------------------------------

## The depth the spawn odds use: a main chunk's own, a side chunk's parent main depth.
static func odds_at(depth: int) -> Dictionary:
	var past := maxi(depth - 1, 0)
	var out := {}
	for k in BASE_ODDS: out[k] = maxf(float(BASE_ODDS[k]) + float(ODDS_PER_DEPTH[k]) * past, 0.0)
	return out

## The chunk's hostiles for one fight: kinds within the slot budget (a spawn never exceeds what is left),
## drawn with the depth's odds; and the group size (2-5, deeper chunks favour larger groups). Same node
## and visit -> the same roll; re-entering a cleared chunk re-rolls (its visit count moved on).
func roll_spawns(id: int) -> Dictionary:
	var n := node(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, id, int(n.get("visits", 0))])
	var odds := odds_at(int(n.depth))
	var left := int(n.budget)
	var queue: Array = []
	while left > 0:
		var total := 0.0
		for k in odds: if int(COST[k]) <= left: total += float(odds[k])
		if total <= 0.0: break
		var r := rng.randf() * total
		var pick := "sprite"
		for k in odds:
			if int(COST[k]) > left: continue
			r -= float(odds[k])
			pick = k
			if r < 0.0: break
		queue.append(pick)
		left -= int(COST[pick])
	var depth_k := int(n.depth) + int(n.side_depth)
	var group := clampi(GROUP.x + int(floor(rng.randf_range(0.0, 1.0 + 0.7 * depth_k))), GROUP.x, GROUP.y)
	return {"queue": queue, "group": group, "cost": int(n.budget) - left}

# ---- saves --------------------------------------------------------------------------------------

const STATE_KEYS := ["explored", "seen", "cleared", "visits", "cooldown_left", "page_taken", "page_id", "page_at"]

## The mutable part, plain data (the layout comes back from the seeds).
func state() -> Dictionary:
	var per: Array = []
	for n in nodes:
		var s := {}
		for k in STATE_KEYS: s[k] = n[k]
		per.append(s)
	return {"run_seed": run_seed, "character": character, "count": nodes.size(), "current": current, "nodes": per}

## Restores `st` onto this tree; a state for another layout (another seed or build) is refused: false,
## and the caller starts the character at the camp [review #9].
func apply_state(st: Dictionary) -> bool:
	if int(st.get("run_seed", -1)) != run_seed or String(st.get("character", "")) != character or int(st.get("count", -1)) != nodes.size(): return false
	var per: Array = st.get("nodes", [])
	if per.size() != nodes.size(): return false
	for i in per.size():
		for k in STATE_KEYS:
			if (per[i] as Dictionary).has(k): nodes[i][k] = per[i][k]
	current = clampi(int(st.get("current", 0)), 0, nodes.size() - 1)
	return true

# ---- map space [plan §5]: grid cells STEP_M apart, a chunk CHUNK_M square round each (the compass's guide) --

const STEP_M := 110.0          # a 60 m chunk plus an average 50 m pathway
const CHUNK_M := 60.0

func map_pos(id: int) -> Vector2:
	return Vector2(node(id).cell) * STEP_M

## A chunk's edge middle toward `edge`, in map metres.
func edge_mid(id: int, edge: Vector2i) -> Vector2:
	return map_pos(id) + Vector2(edge) * (CHUNK_M * 0.5)

## The pathway a <-> b at fraction f from a (map metres).
func way_point(a: int, b: int, f: float) -> Vector2:
	var d: Vector2i = node(b).cell - node(a).cell
	return edge_mid(a, d).lerp(edge_mid(b, -d), clampf(f, 0.0, 1.0))
