extends RefCounted
# Sir's R15 (handoff §10) banners, now none: level-ups show no banner [Sir, 2026-11-29: the level is on
# the wand's HUD] and neither does a rank-up [Sir, 2026-11-30: the progression strip shows the rank].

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

	# The 20th kill: the rank rises, and shows no banner (nor the level-up it brings) [Sir, 2026-11-30].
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
	var hud: CanvasLayer = c.hud
	var any_shown: bool = b.showing() or not b.queue.is_empty()
	for i in int(round(4.0 / DT)):
		s.step(DT)
		if b.showing() or b.root.visible: any_shown = true
	s.step(DT)
	c.publish(0.0)
	check.call(pr.rank == "D" and pr.level >= 2 and s.stats.unspent >= 5 and not any_shown and b.queue.is_empty() and c.notices.is_empty(), "the 20th kill: rank D (+5 points, +300 EXP) with no popup, banner or notice [Sir, 2026-11-30]")
	check.call(hud.progress_card.rank == "D", "the progression strip shows the new rank (%s)" % hud.progress_card.rank)
	check.call(s.input.context == InputRouter.Context.GAMEPLAY and not s.paused(), "nothing pauses or takes input")
	s.meta.reset()
	s.restart()
	await tree.physics_frame
