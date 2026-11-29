extends RefCounted
## CH-01 [Sir, 2026-11-29]: each character's own save. Progression is fully separate; only Settings
## are shared.
##   user://characters/<id>.json          {version, character, saved_unix, snapshot: var_to_str(...)}:
##                                        the exact run (WorldSnapshot), written on every switch and quit
##   user://characters/<id>_profile.cfg   the kept profile (MetaProfile: pages, rank, chant tiers,
##                                        records), as before, one per character
## The Wizard's first profile is the existing user://profile.cfg (the progress so far stays his). Every
## write goes through .tmp and keeps the last good file as .bak; a load falls back to the .bak.
## `root` "" (tests) writes nothing.

const VERSION := 1
const ROOT := "user://characters"
const LEGACY_PROFILE := "user://profile.cfg"

var root := ""   # nothing written until the real game sets ROOT (main._load_user_settings): tests never touch the player's saves

func slot_path(id: String) -> String:
	return "%s/%s.json" % [root, id]

func profile_path(id: String) -> String:
	return "%s/%s_profile.cfg" % [root, id]

## The character's kept-profile path; the Wizard's first one is copied from the legacy profile.
func ensure_profile(id: String) -> String:
	if root == "": return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var p := profile_path(id)
	if id == "wizard" and not FileAccess.file_exists(p) and FileAccess.file_exists(LEGACY_PROFILE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(LEGACY_PROFILE), ProjectSettings.globalize_path(p))
	return p

## Writes `snap` (WorldSnapshot.capture) as the character's slot. Returns an Error.
func save(id: String, snap: Dictionary) -> int:
	if root == "": return OK
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var p := slot_path(id)
	var body := JSON.stringify({"version": VERSION, "character": id, "saved_unix": int(Time.get_unix_time_from_system()), "snapshot": var_to_str(snap)})
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null: return FileAccess.get_open_error()
	f.store_string(body)
	f.close()
	if FileAccess.file_exists(p) and not load_slot(id, p).is_empty(): DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".bak"))
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(p + ".tmp"), ProjectSettings.globalize_path(p))

## The character's snapshot, or {} (no slot yet, unreadable, wrong version: the backup is tried).
func load_slot(id: String, from := "") -> Dictionary:
	if root == "": return {}
	var p: String = from if from != "" else slot_path(id)
	var d := _read(p)
	if d.is_empty() and from == "": d = _read(p + ".bak")
	return d

func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var parser := JSON.new() # quiet: a damaged file is expected (the backup is read instead), not an engine error
	if parser.parse(FileAccess.get_file_as_string(p)) != OK: return {}
	var j: Variant = parser.data
	if not (j is Dictionary) or int(j.get("version", -1)) != VERSION or not j.has("snapshot"): return {}
	var snap: Variant = str_to_var(String(j.snapshot))
	return snap if snap is Dictionary else {}

func has_slot(id: String) -> bool:
	return root != "" and FileAccess.file_exists(slot_path(id))

## A death: the character's saved run goes (the profile stays); the next load starts it at the camp.
func clear(id: String) -> void:
	if root == "": return
	for p in [slot_path(id), slot_path(id) + ".bak"]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
