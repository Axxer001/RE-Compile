extends RefCounted
## Map 1's branching route, the data [docs/plan-map1-branching-route.md §1, §3, §4; Phase 1, 3, 4]:
## the tree is seeded per character, has one correct line of 5 chunks to the Boss node, side
## branches at most 2 deep, the spawn budgets and odds, and exactly 6 pages.

const RouteTree = preload("res://scripts/core/route_tree.gd")

static func run(check: Callable) -> void:
	_layout(check)
	_spawns(check)
	_pages(check)
	_state(check)

static func _sig(t: RefCounted) -> Array:
	var out: Array = []
	for n in t.nodes: out.append([n.kind, n.cell, n.parent, (n.exits as Array).map(func(e): return [e.to, e.edge, e.length, e.main]), n.page, n.budget])
	return out

static func _layout(check: Callable) -> void:
	var a: RefCounted = RouteTree.make(4242, "wizard")
	var b: RefCounted = RouteTree.make(4242, "wizard")
	var c: RefCounted = RouteTree.make(4242, "wizardess")
	check.call(_sig(a) == _sig(b), "route tree: the same seed and character give the same tree")
	check.call(_sig(a) != _sig(c), "route tree: the Wizard and the Wizardess walk different trees from one run seed")
	var all_ok := true
	var why := ""
	for s in 40:
		for ch in ["wizard", "wizardess"]:
			var t: RefCounted = RouteTree.make(1000 + s * 37, ch)
			var line: Array = t.main_line()
			var kinds: Array = line.map(func(n): return n.kind)
			if kinds != ["camp", "main", "main", "main", "main", "main", "boss"]:
				all_ok = false
				why = "line %s" % str(kinds)
			for i in range(1, 6):
				if int(line[i].depth) != i: all_ok = false
			var cells := {}
			for n in t.nodes:
				if cells.has(n.cell):
					all_ok = false
					why = "two nodes share a cell"
				cells[n.cell] = true
				if n.kind == "main":
					var ex: int = (n.exits as Array).size()
					var mains: int = (n.exits as Array).filter(func(e): return bool(e.main)).size()
					if ex < 1 or ex > 2 or mains != 1:
						all_ok = false
						why = "main chunk %d: %d exits, %d main" % [n.id, ex, mains]
				if n.kind == "side":
					if int(n.side_depth) < 1 or int(n.side_depth) > 2:
						all_ok = false
						why = "side depth %d" % n.side_depth
					if int(n.side_depth) == 2 and not (n.exits as Array).is_empty():
						all_ok = false
						why = "a depth-2 side chunk has an exit"
				for e in n.exits:
					var to: Dictionary = t.node(int(e.to))
					if (to.cell as Vector2i) - (n.cell as Vector2i) != (e.edge as Vector2i): all_ok = false
					if float(e.length) < 40.0 or float(e.length) > 60.0: all_ok = false
					if (to.back.edge as Vector2i) != -(e.edge as Vector2i): all_ok = false
			if t.boss_id != int(line.back().id): all_ok = false
			for n in t.nodes:
				if (n.cell as Vector2i).y > 0:
					all_ok = false
					why = "a node south of the start's row"
	check.call(all_ok, "route tree (80 trees): one correct line camp > 5 chunks > Boss; every main chunk 1-2 exits (2-3 portals with the way back), exactly one main; nothing south of the start; side chunks 1-2 deep, dead ends; pathways 40-60 m; exits match the grid %s" % why)
	var first: Dictionary = a.node(int(a.main_line()[1].id))
	var outs: Array = a.ways_out(int(first.id))
	check.call(outs.size() == (first.exits as Array).size() + 1 and int(outs.back()[2]) == 0, "route tree: main chunk 1's ways out include the way back to the camp (backtracking all the way)")
	var second: Dictionary = a.main_line()[2]
	check.call(a.ways_out(int(second.id)).size() == (second.exits as Array).size() + 1, "route tree: a deeper chunk's ways out include the way back (backtracking)")

static func _spawns(check: Callable) -> void:
	var t: RefCounted = RouteTree.make(77, "wizard")
	var line: Array = t.main_line()
	var budgets: Array = []
	for i in range(1, 6): budgets.append(int(line[i].budget))
	check.call(budgets == [3, 6, 9, 12, 15], "spawn budget per main depth 1..5: 3, 6, 9, 12, 15 (%s)" % str(budgets))
	var side_ok := true
	for n in t.nodes:
		if n.kind == "side" and int(n.budget) != int(floor(3 * int(n.depth) * (1.5 + 0.1 * int(n.side_depth)))): side_ok = false
	check.call(side_ok, "side chunk budget = the main budget at its parent's depth x (1.5 + 0.1 x side depth)")
	var o1: Dictionary = RouteTree.odds_at(1)
	var o5: Dictionary = RouteTree.odds_at(5)
	check.call(o1 == {"sprite": 60.0, "ghoul": 30.0, "mortus": 10.0} and o5 == {"sprite": 40.0, "ghoul": 40.0, "mortus": 20.0}, "spawn odds 60/30/10 at depth 1, 40/40/20 at depth 5")
	var within := true
	var groups_ok := true
	for n in t.nodes:
		if not n.kind in ["main", "side"]: continue
		var r: Dictionary = t.roll_spawns(int(n.id))
		var cost := 0
		for k in r.queue: cost += int(RouteTree.COST[k])
		if cost > int(n.budget) or cost < int(n.budget): within = false # the budget is spent exactly (the Sprite costs 1)
		if int(r.group) < 2 or int(r.group) > 5: groups_ok = false
	check.call(within, "a fight's spawns use the whole slot budget and never exceed it (Sprite 1, Ghoul 2, Mortus 3)")
	check.call(groups_ok, "hostiles come in groups of 2-5")
	var n3: Dictionary = line[3]
	var r1: Dictionary = t.roll_spawns(int(n3.id))
	var r2: Dictionary = t.roll_spawns(int(n3.id))
	n3.visits = int(n3.visits) + 1
	var r3: Dictionary = t.roll_spawns(int(n3.id))
	check.call(r1 == r2 and r1.queue != r3.queue, "a fixed seed rolls the same fight; re-entering a cleared chunk re-rolls")
	# Deeper favours larger groups: averaged over many trees.
	var g1 := 0.0
	var g5 := 0.0
	for s in 60:
		var tt: RefCounted = RouteTree.make(500 + s, "wizard")
		var ln: Array = tt.main_line()
		g1 += float(tt.roll_spawns(int(ln[1].id)).group)
		g5 += float(tt.roll_spawns(int(ln[5].id)).group)
	check.call(g5 > g1 + 0.5, "deeper chunks favour larger groups (mean %.1f at depth 1, %.1f at depth 5)" % [g1 / 60.0, g5 / 60.0])

static func _pages(check: Callable) -> void:
	var exact := true
	var side_pages := 0
	var main_pages := 0
	var side_nodes := 0
	var main_nodes := 0
	for s in 60:
		var t: RefCounted = RouteTree.make(9000 + s, "wizardess")
		var n_pages := 0
		for n in t.nodes:
			if n.page:
				n_pages += 1
				if not n.kind in ["main", "side"]: exact = false
				if n.kind == "side": side_pages += 1
				else: main_pages += 1
			if n.kind == "side": side_nodes += 1
			if n.kind == "main": main_nodes += 1
		if n_pages != 6: exact = false
	check.call(exact, "exactly 6 pages per character tree, one per chunk at most, only in combat chunks")
	var side_rate := float(side_pages) / side_nodes
	var main_rate := float(main_pages) / main_nodes
	check.call(side_rate > main_rate * 1.3, "pages favour side chunks (weight 3 vs 1): %.0f %% of side chunks hold one, %.0f %% of main chunks" % [side_rate * 100.0, main_rate * 100.0])

static func _state(check: Callable) -> void:
	var t: RefCounted = RouteTree.make(31, "wizard")
	var line: Array = t.main_line()
	t.mark_explored(int(line[1].id))
	t.clear_chunk(int(line[1].id))
	t.current = int(line[1].id)
	check.call(not t.ready(int(line[1].id)) and t.ready(int(line[2].id)), "a cleared chunk waits out its 90 s cooldown; an untouched one is ready")
	t.tick(89.0)
	var waiting: bool = not t.ready(int(line[1].id))
	t.tick(1.5)
	check.call(waiting and t.ready(int(line[1].id)), "the cooldown is 90 s and ticks with the chunk unloaded")
	var st: Dictionary = t.state()
	var u: RefCounted = RouteTree.make(31, "wizard")
	var restored: bool = u.apply_state(st)
	check.call(restored and u.current == t.current and u.node(int(line[1].id)).cleared and bool(u.node(int(line[1].id)).explored), "the tree's state saves and restores per character (explored, cleared, current node)")
	var other: RefCounted = RouteTree.make(32, "wizard")
	check.call(not other.apply_state(st), "a save for another layout is refused (the character starts at the camp)")
