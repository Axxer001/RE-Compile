extends RefCounted
# Sir's R15 (handoff §10): the rank-up banner. Right numbers; it hides after its
# time; it blocks nothing and keeps clear of the HUD corners. Level-ups show no
# banner [Sir, 2026-11-29: the level is on the wand's HUD].

const DT := 1.0 / 60.0
const InputRouter = preload("res://scripts/core/input_router.gd")

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	s.restart()
	await tree.physics_frame
	c.park_enemies()
	var b: CanvasLayer = c.banner
	var pr: RefCounted = s.progression

	# A level-up shows no banner [Sir, 2026-11-29: the level is on the wand's HUD].
	pr.add_exp(pr.exp_required(1), "test")
	s.step(DT)
	check.call(pr.level == 2 and not b.showing() and b.queue.is_empty() and c.notices.is_empty(), "a level-up shows no banner or notice: the wand's HUD shows the level [Sir, 2026-11-29]")
	b.clear()
	pr.level = 3
	pr.exp = 0
	pr.add_exp(pr.exp_required(3) + pr.exp_required(4) + pr.exp_required(5), "test")
	s.step(DT)
	check.call(pr.level == 6 and not b.showing() and b.queue.is_empty(), "nor does a burst of level-ups")

	# The 20th kill: the rank banner, alone (the level-up it brings shows none).
	b.clear()
	s.restart()
	await tree.physics_frame
	c.park_enemies()
	b.clear()
	pr = s.progression
	pr.kills = 19
	pr.exp = pr.exp_required(1) - 10 # the kill's own 25 EXP levels up too
	pr.on_kill()
	s.step(DT)
	var first: String = b.text()
	check.call(pr.rank == "D" and pr.level >= 2 and first.begins_with("ADVENTURER RANK UP|E  ->  D|+5 stat points   +300 EXP") and not first.contains("Now equippable") and b.queue.is_empty(), "the 20th kill: the gold rank banner (E -> D, +5 points, +300 EXP; every E-rank page is already equippable [S-05]), no level banner after it (%s)" % first)
	check.call(s.input.context == InputRouter.Context.GAMEPLAY and not s.paused() and b.root.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it neither pauses nor takes input")
	var hud: CanvasLayer = c.hud
	steps(c, 0.35)
	var r: Rect2 = b.rect()
	var tl := Rect2(hud.status_row.global_position, hud.status_row.size)
	var tr := Rect2(hud.mission.global_position, hud.mission.size)
	check.call(r.size.x > 200.0 and not r.intersects(tl) and not r.intersects(tr) and not r.intersects(hud.vitals.panel_rect()) and absf(r.get_center().x - hud.progress_card.get_viewport_rect().size.x * 0.5) < 2.0, "top centre, clear of the HUD corners (%s)" % r)
	steps(c, 3.3 - 0.35)
	var still_rank: bool = b.text().begins_with("ADVENTURER RANK UP")
	steps(c, 0.2 + 0.4 + 0.4)
	check.call(still_rank and not b.showing() and not b.root.visible, "the rank banner holds 3.5 s, then hides; nothing follows it")
	s.meta.reset()
	s.restart()
	await tree.physics_frame
