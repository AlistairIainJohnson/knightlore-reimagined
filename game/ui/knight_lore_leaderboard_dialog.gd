class_name KnightLoreLeaderboardDialog
extends CanvasLayer
## Modal dialog displaying the Global Leaderboard (or Local Hall of Fame fallback)
## with top-10 ranked entries, refresh trigger, and Esc dismissal.

signal refresh_requested()
signal closed()

var _title_label: Label
var _status_label: Label
var _table_label: Label
var _refresh_btn: Button
var _close_btn: Button
var _audio_mgr: ZxAudioManager


func _init() -> void:
	name = "KnightLoreLeaderboardDialog"
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func set_audio_manager(mgr: ZxAudioManager) -> void:
	_audio_mgr = mgr


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "LeaderboardBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.03, 0.06, 0.72)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.name = "LeaderboardCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "LeaderboardPanel"
	panel.custom_minimum_size = Vector2(700, 490)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.97)
	style.border_color = Color(0.92, 0.78, 0.35, 0.90)
	style.border_width_bottom = 2
	style.border_width_top = 2
	style.border_width_left = 2
	style.border_width_right = 2
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "GLOBAL LEADERBOARD"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	vbox.add_child(_title_label)

	_status_label = Label.new()
	_status_label.text = "Live scores from reimagined-games.workers.dev"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.68, 0.82, 0.94))
	vbox.add_child(_status_label)

	var sep1 := HSeparator.new()
	vbox.add_child(sep1)

	var table_box := PanelContainer.new()
	table_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var t_style := StyleBoxFlat.new()
	t_style.bg_color = Color(0.04, 0.05, 0.08, 0.88)
	t_style.border_color = Color(0.45, 0.38, 0.20, 0.65)
	t_style.border_width_bottom = 1
	t_style.border_width_top = 1
	t_style.border_width_left = 1
	t_style.border_width_right = 1
	t_style.corner_radius_bottom_left = 5
	t_style.corner_radius_bottom_right = 5
	t_style.corner_radius_top_left = 5
	t_style.corner_radius_top_right = 5
	table_box.add_theme_stylebox_override("panel", t_style)

	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 16)
	tm.add_theme_constant_override("margin_right", 16)
	tm.add_theme_constant_override("margin_top", 12)
	tm.add_theme_constant_override("margin_bottom", 12)
	table_box.add_child(tm)

	_table_label = Label.new()
	_table_label.name = "LeaderboardTableLabel"
	_table_label.add_theme_font_size_override("font_size", 15)
	_table_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.82))
	_table_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tm.add_child(_table_label)
	vbox.add_child(table_box)

	var sep2 := HSeparator.new()
	vbox.add_child(sep2)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	_refresh_btn = Button.new()
	_refresh_btn.text = "Refresh Global"
	_refresh_btn.custom_minimum_size = Vector2(180, 38)
	_refresh_btn.pressed.connect(_on_refresh_pressed)
	btn_row.add_child(_refresh_btn)

	_close_btn = Button.new()
	_close_btn.text = "Close [Esc]"
	_close_btn.custom_minimum_size = Vector2(160, 38)
	_close_btn.pressed.connect(_on_close_pressed)
	btn_row.add_child(_close_btn)


func open(entries: Array, is_global: bool) -> void:
	update_entries(entries, is_global)
	visible = true


func set_loading() -> void:
	if _status_label != null:
		_status_label.text = "Fetching global leaderboard..."
		_status_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.45))


func update_entries(entries: Array, is_global: bool) -> void:
	if _title_label != null:
		_title_label.text = "GLOBAL LEADERBOARD" if is_global else "LOCAL HALL OF FAME"
	if _status_label != null:
		if is_global:
			_status_label.text = "Live scores from reimagined-games.workers.dev"
			_status_label.add_theme_color_override("font_color", Color(0.45, 0.94, 0.65))
		else:
			_status_label.text = "Offline / Local Hall of Fame"
			_status_label.add_theme_color_override("font_color", Color(0.84, 0.78, 0.62))

	if _table_label == null:
		return

	var lines: Array[String] = [
		"RK  NAME           SCORE    QUEST   CHARMS  DAY   MODE"
	]
	if entries.is_empty():
		lines.append("")
		lines.append("    No scores recorded yet. Complete a run to claim #1!")
	else:
		var count: int = mini(10, entries.size())
		for i: int in range(count):
			var entry: Dictionary = entries[i] as Dictionary
			var pname: String = str(entry.get("name", "SABREMAN"))
			var sc: int = int(entry.get("score", 0))
			var pct: float = float(entry.get("pct", 0.0))
			var charms: int = int(entry.get("charms", 0))
			var days: int = int(entry.get("days", 1))
			var mode: String = str(entry.get("mode", "DIR"))
			var win_mark: String = "*" if bool(entry.get("victory", false)) else " "
			lines.append("%2d. %-12s  %06d   %3.0f%%%s   %2d/14   D%02d   %s" % [
				i + 1,
				pname,
				sc,
				pct,
				win_mark,
				charms,
				days,
				mode
			])
	_table_label.text = "\n".join(lines)


func close() -> void:
	visible = false
	closed.emit()


func _on_refresh_pressed() -> void:
	_play_click()
	set_loading()
	refresh_requested.emit()


func _on_close_pressed() -> void:
	_play_click()
	close()


func _play_click() -> void:
	if _audio_mgr != null:
		_audio_mgr.play_sfx("sfx_menu_select")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_on_close_pressed()
			get_viewport().set_input_as_handled()
