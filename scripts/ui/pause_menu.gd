extends CanvasLayer
# Esc pause menu: Resume / Settings / Restart run / New game (wipe progress) /
# Quit. UI only: the world wires the signals (resume -> GameSession unpause,
# restart -> a new run that keeps the meta profile, new_game -> wipe the meta
# profile and start from zero [Sir R12], quit). New game needs a second
# click to confirm; anything else disarms it.
# Opens the settings panel itself.

signal resume_requested
signal restart_requested
signal new_game_requested
signal quit_requested
signal switch_requested(id: String) # CH-01: the other character
signal tutorial_restart_requested     # "Restart Tutorial" [Sir, 2026-12-01], after the in-menu confirm
signal tutorial_skip_requested        # "Skip this part" [plan-tutorial §8], after its confirm
signal tutorial_replay_requested(id: String) # "Tutorials": one part replayed on its own [§8]
signal sandbox_requested                # "Start Sandbox" [Sir, 2026-12-01], after its confirm

const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")

var root: Control
var buttons := {}
var panel: CanvasLayer
var wipe_armed := false
var block_reason: Callable        # CH-01: () -> String, "" when a switch is allowed (main.switch_block_reason)
var switch_reason: Label          # why the Switch button is greyed out
var tutorial_reason: Callable     # () -> String, "" when the tutorial can restart now (main.calm_block_reason)
var confirm: VBoxContainer        # "Restart the tutorial? You'll watch the intro again." Restart / Cancel
var confirm_label: Label
var confirm_yes: Button
var confirm_no: Button
const TUTORIAL_ASK := "Restart the tutorial? This resets your pages, level and spells to the tutorial start."
## () -> {"running": part id ("" none), "replaying": bool, "skip_text": what a skip grants, "parts": [{id, title, done,
## why}]} (main.tutorial_menu_info): the Skip button and the Tutorials list read it.
var tutorial_info: Callable
var box: VBoxContainer
var skip_confirm: VBoxContainer   # "Skip Part N: <title>? You'll get ..." Skip / Cancel
var skip_label: Label
var skip_yes: Button
var tutorials: PanelContainer     # the replay list
var sandbox_reason: Callable      # () -> String, "" when the Sandbox can start now (main.sandbox_block_reason)
var sandbox_confirm: VBoxContainer
var sandbox_label: Label
var sandbox_yes: Button
const SANDBOX_ASK := "Start Sandbox? Ends any tutorial and starts a fresh run at camp."
var tutorial_rows: VBoxContainer
const WIPE_TEXT := "New game (wipe progress)"
const WIPE_CONFIRM := "Confirm: wipe pages, rank and chant tiers"

func setup(settings: RefCounted) -> void:
	layer = 20 # above HUD (1), inventory/terminal (6), death (10)
	visible = false
	root = ColorRect.new()
	(root as ColorRect).color = Color(0, 0, 0, 0.6)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(260, 0)
	box.position = Vector2(-130, -260)
	box.add_theme_constant_override("separation", 10)
	root.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	for id in ["resume", "skip", "switch", "settings", "tutorials", "tutorial", "sandbox", "restart", "new_game", "quit"]:
		var b := Button.new()
		b.name = "Btn_" + id
		b.text = {"restart": "Restart run", "new_game": WIPE_TEXT, "tutorial": "Restart Tutorial", "skip": "Skip this part", "tutorials": "Tutorials", "sandbox": "Start Sandbox"}.get(id, id.capitalize())
		b.custom_minimum_size = Vector2(260, 40)
		b.pressed.connect(_on.bind(id))
		box.add_child(b)
		buttons[id] = b
		if id == "switch":
			switch_reason = Label.new()
			switch_reason.name = "SwitchReason"
			switch_reason.add_theme_font_size_override("font_size", 13)
			switch_reason.add_theme_color_override("font_color", Color(1.0, 0.72, 0.4))
			switch_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			switch_reason.autowrap_mode = TextServer.AUTOWRAP_WORD
			switch_reason.custom_minimum_size = Vector2(260, 0)
			box.add_child(switch_reason)
		if id == "tutorial": _build_confirm(box)
		if id == "skip": _build_skip(box)
		if id == "sandbox": _build_sandbox(box)
	_build_tutorials()
	panel = SettingsPanel.new()
	add_child(panel)
	panel.setup(settings)
	panel.switch_requested.connect(func(id: String) -> void: switch_requested.emit(id))
	set_meta("settings", settings)
	panel.closed.connect(func(): root.visible = true)

## The confirm under "Restart Tutorial": the question (or why it can't now) and Restart / Cancel.
func _build_confirm(box: VBoxContainer) -> void:
	confirm = VBoxContainer.new()
	confirm.name = "TutorialConfirm"
	confirm.visible = false
	confirm.add_theme_constant_override("separation", 6)
	box.add_child(confirm)
	confirm_label = Label.new()
	confirm_label.name = "Ask"
	confirm_label.text = TUTORIAL_ASK
	confirm_label.add_theme_font_size_override("font_size", 15)
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	confirm_label.custom_minimum_size = Vector2(260, 0)
	confirm.add_child(confirm_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	confirm.add_child(row)
	confirm_yes = Button.new()
	confirm_yes.name = "Yes"
	confirm_yes.text = "Restart"
	confirm_yes.custom_minimum_size = Vector2(126, 36)
	confirm_yes.pressed.connect(_on.bind("tutorial_yes"))
	row.add_child(confirm_yes)
	var no := Button.new()
	confirm_no = no
	no.name = "No"
	no.text = "Cancel"
	no.custom_minimum_size = Vector2(126, 36)
	no.pressed.connect(_on.bind("tutorial_no"))
	row.add_child(no)

## The Switch button: "Switch to <the other>", greyed out with the reason when it is not calm.
func refresh_switch() -> void:
	if not buttons.has("switch"): return
	var st: RefCounted = get_meta("settings") if has_meta("settings") else null
	var other := "wizard" if st != null and String(st.character) == "wizardess" else "wizardess"
	var why: String = String(block_reason.call()) if block_reason.is_valid() else ""
	buttons.switch.text = "Switch to the %s" % other.capitalize()
	buttons.switch.disabled = why != ""
	buttons.switch.set_meta("target", other)
	switch_reason.text = why
	switch_reason.visible = why != ""
	panel.block_reason = block_reason

func open() -> void:
	_disarm()
	refresh_switch()
	refresh_tutorial()
	if tutorials: tutorials.visible = false
	if box: box.visible = true
	visible = true
	root.visible = true
	panel.close()
	buttons.resume.grab_focus()

func close() -> void:
	panel.close()
	if tutorials: tutorials.visible = false
	visible = false

func is_capturing() -> bool:
	return panel != null and panel.capturing()

# Esc while open: leave settings first, then resume.
func back() -> void:
	if panel.visible: panel.close()
	else: _on("resume")

func _disarm() -> void:
	wipe_armed = false
	if buttons.has("new_game"): buttons.new_game.text = WIPE_TEXT
	if confirm != null: confirm.visible = false
	if skip_confirm != null: skip_confirm.visible = false
	if sandbox_confirm != null: sandbox_confirm.visible = false

func _info() -> Dictionary:
	return tutorial_info.call() if tutorial_info.is_valid() else {"running": "", "replaying": false, "skip_text": "", "parts": []}

## The Skip button shows only while a tutorial part runs [§8].
func refresh_tutorial() -> void:
	if not buttons.has("skip"): return
	buttons.skip.visible = String(_info().get("running", "")) != ""

## The confirm under "Skip this part": what skipping it gives, Skip / Cancel.
func _build_skip(parent: VBoxContainer) -> void:
	skip_confirm = VBoxContainer.new()
	skip_confirm.name = "SkipConfirm"
	skip_confirm.visible = false
	skip_confirm.add_theme_constant_override("separation", 6)
	parent.add_child(skip_confirm)
	skip_label = Label.new()
	skip_label.name = "Ask"
	skip_label.add_theme_font_size_override("font_size", 15)
	skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	skip_label.custom_minimum_size = Vector2(260, 0)
	skip_confirm.add_child(skip_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	skip_confirm.add_child(row)
	for pair in [["Yes", "Skip", "skip_yes"], ["No", "Cancel", "skip_no"]]:
		var b := Button.new()
		b.name = pair[0]
		b.text = pair[1]
		b.custom_minimum_size = Vector2(126, 36)
		b.pressed.connect(_on.bind(pair[2]))
		row.add_child(b)
		if pair[0] == "Yes": skip_yes = b

## The confirm under "Start Sandbox": the question (or why it can't now), Start / Cancel.
func _build_sandbox(parent: VBoxContainer) -> void:
	sandbox_confirm = VBoxContainer.new()
	sandbox_confirm.name = "SandboxConfirm"
	sandbox_confirm.visible = false
	sandbox_confirm.add_theme_constant_override("separation", 6)
	parent.add_child(sandbox_confirm)
	sandbox_label = Label.new()
	sandbox_label.name = "Ask"
	sandbox_label.add_theme_font_size_override("font_size", 15)
	sandbox_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sandbox_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	sandbox_label.custom_minimum_size = Vector2(260, 0)
	sandbox_confirm.add_child(sandbox_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	sandbox_confirm.add_child(row)
	for pair in [["Yes", "Start", "sandbox_yes"], ["No", "Cancel", "sandbox_no"]]:
		var b := Button.new()
		b.name = pair[0]
		b.text = pair[1]
		b.custom_minimum_size = Vector2(126, 36)
		b.pressed.connect(_on.bind(pair[2]))
		row.add_child(b)
		if pair[0] == "Yes": sandbox_yes = b

## "Tutorials": each part, replayable on its own once done (no rewards twice) [§8].
func _build_tutorials() -> void:
	tutorials = PanelContainer.new()
	tutorials.name = "TutorialsMenu"
	tutorials.visible = false
	tutorials.set_anchors_preset(Control.PRESET_CENTER)
	tutorials.custom_minimum_size = Vector2(440, 0)
	tutorials.position = Vector2(-220, -200)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.95)
	sb.border_color = Color(0.6, 0.45, 0.26)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	tutorials.add_theme_stylebox_override("panel", sb)
	root.get_parent().add_child(tutorials)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	tutorials.add_child(col)
	var t := Label.new()
	t.text = "TUTORIALS"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24)
	col.add_child(t)
	var sub := Label.new()
	sub.text = "Replay any part on its own. Nothing you have is taken away, and no reward comes twice."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.custom_minimum_size = Vector2(400, 0)
	sub.add_theme_font_size_override("font_size", 14)
	col.add_child(sub)
	tutorial_rows = VBoxContainer.new()
	tutorial_rows.name = "Parts"
	tutorial_rows.add_theme_constant_override("separation", 8)
	col.add_child(tutorial_rows)
	var back_b := Button.new()
	back_b.name = "Back"
	back_b.text = "Back"
	back_b.custom_minimum_size = Vector2(400, 36)
	back_b.pressed.connect(_on.bind("tutorials_back"))
	col.add_child(back_b)

func _fill_tutorials() -> void:
	for ch in tutorial_rows.get_children():
		tutorial_rows.remove_child(ch)
		ch.queue_free()
	var parts: Array = _info().get("parts", [])
	for k in parts.size():
		var pt: Dictionary = parts[k]
		var row := HBoxContainer.new()
		row.name = "Part_%s" % pt.id
		row.add_theme_constant_override("separation", 10)
		tutorial_rows.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var nm := Label.new()
		nm.text = "Part %d: %s" % [k + 1, String(pt.title)]
		nm.add_theme_font_size_override("font_size", 17)
		info.add_child(nm)
		var why := String(pt.get("why", ""))
		if why != "":
			var wl := Label.new()
			wl.name = "Why"
			wl.text = why
			wl.add_theme_font_size_override("font_size", 13)
			wl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.4))
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD
			wl.custom_minimum_size = Vector2(290, 0)
			info.add_child(wl)
		var b := Button.new()
		b.name = "Replay"
		b.text = "Replay"
		b.custom_minimum_size = Vector2(96, 36)
		b.disabled = why != ""
		b.pressed.connect(_on.bind("replay:" + String(pt.id)))
		row.add_child(b)

func _on(id: String) -> void:
	if id != "new_game" and id != "tutorial_yes" and id != "skip_yes" and id != "sandbox_yes": _disarm()
	if id.begins_with("replay:"):
		close()
		tutorial_replay_requested.emit(id.substr(7))
		return
	match id:
		"skip":
			var inf := _info()
			skip_label.text = String(inf.get("skip_text", ""))
			skip_confirm.visible = true
			skip_yes.grab_focus()
		"skip_yes":
			_disarm()
			close()
			tutorial_skip_requested.emit()
		"skip_no": buttons.skip.grab_focus()
		"sandbox": # ask first; say why instead when it can't start now
			var why: String = String(sandbox_reason.call()) if sandbox_reason.is_valid() else ""
			sandbox_label.text = SANDBOX_ASK if why == "" else why
			sandbox_yes.visible = why == ""
			sandbox_confirm.visible = true
			if why == "": sandbox_yes.grab_focus()
		"sandbox_yes":
			_disarm()
			close()
			sandbox_requested.emit()
		"sandbox_no": buttons.sandbox.grab_focus()
		"tutorials":
			_fill_tutorials()
			box.visible = false
			tutorials.visible = true
		"tutorials_back":
			tutorials.visible = false
			box.visible = true
			buttons.tutorials.grab_focus()
		"tutorial": # ask first; when it can't happen now, say why instead (no Restart)
			var why: String = String(tutorial_reason.call()) if tutorial_reason.is_valid() else ""
			confirm_label.text = TUTORIAL_ASK if why == "" else why
			confirm_yes.visible = why == ""
			confirm.visible = true
			(confirm_yes if why == "" else confirm_no).grab_focus()
		"tutorial_yes":
			_disarm()
			close()
			tutorial_restart_requested.emit()
		"tutorial_no": buttons.tutorial.grab_focus()
		"new_game":
			if not wipe_armed:
				wipe_armed = true
				buttons.new_game.text = WIPE_CONFIRM
				return
			_disarm()
			close()
			new_game_requested.emit()
		"resume": close(); resume_requested.emit()
		"settings": root.visible = false; panel.open()
		"restart": close(); restart_requested.emit()
		"quit": quit_requested.emit()
		"switch":
			refresh_switch()
			if not buttons.switch.disabled:
				close()
				switch_requested.emit(String(buttons.switch.get_meta("target")))
