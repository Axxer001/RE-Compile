extends RefCounted
## Waiting for a portal to finish building [Sir, 2026-12-01: the portal assembly animation]. A node portal assembles
## itself (masonry, then ignition) and a sealed one deploys its dome, on its own frame clock (_process); [F] works only
## once can_interact(). The suites wait for it, never bypass it: the engine clock runs faster only while they wait
## (Engine.time_scale), so every stage still plays, and the simulation's own clock (session.step) is untouched.

const FAST := 10.0
const MAX_FRAMES := 900

## Waits until `portal` can be used (does nothing for a node without the build, or a freed one).
static func ready(tree: SceneTree, portal: Object) -> void:
	if portal == null or not is_instance_valid(portal) or not portal.has_method("can_interact"): return
	var keep := Engine.time_scale
	Engine.time_scale = FAST
	var guard := 0
	while is_instance_valid(portal) and not portal.can_interact() and guard < MAX_FRAMES:
		await tree.process_frame
		guard += 1
	Engine.time_scale = keep

## Waits for every portal standing in the world `c` (main) now: the loaded chunk's, its way back, the stairs' top one.
static func ready_all(c: Node3D) -> void:
	if c.get("map1") == null: return
	for n in c.map1.find_children("*", "", true, false):
		if n.has_method("can_interact"): await ready(c.get_tree(), n)
