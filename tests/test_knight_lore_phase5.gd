extends GutTest
## Phase 5 test suite verifying ZxAudioManager stream playback, full UI flow (MainMenu, PauseMenu),
## HUD integration, and audio/UI signal dispatch.

var _audio_mgr: ZxAudioManager
var _main_menu: KnightLoreMainMenu
var _pause_menu: KnightLorePauseMenu


func before_each() -> void:
	_audio_mgr = ZxAudioManager.new()
	add_child_autofree(_audio_mgr)


func test_audio_config_loaded_and_tunes_present() -> void:
	assert_true(_audio_mgr._audio_cfg.has("tunes"), "audio_cfg should have 'tunes'")
	assert_true(_audio_mgr._score_cfg.has("cues"), "score_cfg should have 'cues'")
	assert_true(_audio_mgr._soundscapes_cfg.has("sfx_events"), "soundscapes_cfg should have 'sfx_events'")
	var tunes: Dictionary = _audio_mgr._audio_cfg.get("tunes", {}) as Dictionary
	assert_true(tunes.has("menu"), "Must contain menu tune")
	assert_true(tunes.has("start_game"), "Must contain start_game tune")
	assert_true(tunes.has("game_over"), "Must contain game_over tune")
	assert_true(tunes.has("game_complete"), "Must contain game_complete tune")
	assert_gt((tunes["menu"] as Array).size(), 50, "Menu tune should have 98 notes")


func test_play_and_stop_tune() -> void:
	_audio_mgr.play_tune("start_game", false)
	assert_true(_audio_mgr.is_tune_playing("start_game"), "start_game should be playing")

	_audio_mgr.stop_music(0.0)
	assert_false(_audio_mgr.is_tune_playing(), "No tune should be playing after stop")


func test_sfx_dispatcher_allocates_voices() -> void:
	_audio_mgr.play_sfx("sfx_jump")
	_audio_mgr.play_sfx("sfx_portcullis_slam")
	_audio_mgr.play_sfx("sfx_transform")
	_audio_mgr.play_sfx("sfx_step_player", 4.0)

	var active_count: int = 0
	for p: AudioStreamPlayer in _audio_mgr._room_sfx_players:
		if p.playing:
			active_count += 1
	assert_gt(active_count, 1, "Multiple SFX players should be active simultaneously")


func test_audio_mute_toggle() -> void:
	assert_false(_audio_mgr.muted, "Default should not be muted")
	var res: bool = _audio_mgr.toggle_mute()
	assert_true(res, "toggle_mute should return true (muted)")
	assert_true(_audio_mgr.muted, "AudioManager muted should be true")

	res = _audio_mgr.toggle_mute()
	assert_false(res, "toggle_mute should return false (unmuted)")
	assert_false(_audio_mgr.muted, "AudioManager muted should be false")


func test_main_menu_initialization_and_strings() -> void:
	_main_menu = KnightLoreMainMenu.new()
	add_child_autofree(_main_menu)
	assert_not_null(_main_menu._title_label, "Title label should be constructed")
	assert_not_null(_main_menu._bg_tex_rect, "Background TextureRect should be constructed")
	assert_not_null(_main_menu._bg_tex_rect.texture, "Background parchment artwork texture should load cleanly")
	assert_not_null(_main_menu._logo_tex_rect, "Logo TextureRect should be constructed")
	assert_not_null(_main_menu._logo_tex_rect.texture, "Knight Lore Reimagined logo texture should load cleanly")
	assert_true(_main_menu._splash_active, "Boot should start in splash loading screen stage")
	_main_menu.set_splash_active(false)
	assert_false(_main_menu._splash_active, "Dismissing splash should reveal main menu options")
	assert_true(_main_menu._menu_center.visible, "Main menu options panel should become visible")
	assert_eq(_main_menu._title_label.text, "KNIGHT LORE REIMAGINED", "Title screen must read KNIGHT LORE REIMAGINED")
	assert_true(_main_menu._menu_labels.is_empty(), "Menu must not display legacy 1-0 option lines")
	assert_eq(_main_menu._selected_control_mode, "directional", "Default control should be directional")
	assert_eq(_main_menu._selected_camera_mode, "true_isometric", "Default camera should be true_isometric")

	# Toggle control mode
	_main_menu._on_toggle_control()
	assert_eq(_main_menu._selected_control_mode, "rotational", "Toggling control should set rotational")
	_main_menu._on_toggle_control()
	assert_eq(_main_menu._selected_control_mode, "directional", "Toggling control again should set directional")

	# Toggle camera mode
	_main_menu._on_toggle_camera()
	assert_eq(_main_menu._selected_camera_mode, "dimetric_2_1", "Toggling camera should set dimetric_2_1")
	_main_menu._on_toggle_camera()
	assert_eq(_main_menu._selected_camera_mode, "true_isometric", "Toggling camera again should set true_isometric")


func test_main_menu_start_signal() -> void:
	_main_menu = KnightLoreMainMenu.new()
	add_child_autofree(_main_menu)
	watch_signals(_main_menu)

	_main_menu._on_start_pressed()
	assert_signal_emitted(_main_menu, "start_game_requested", "Start button should emit start_game_requested")


func test_main_menu_exit_signal() -> void:
	_main_menu = KnightLoreMainMenu.new()
	add_child_autofree(_main_menu)
	assert_not_null(_main_menu._exit_btn, "Main menu must build an Exit Game button")
	watch_signals(_main_menu)

	_main_menu._on_exit_pressed()
	assert_signal_emitted(_main_menu, "exit_game_requested", "Exit button should emit exit_game_requested")


func test_pause_menu_flow() -> void:
	_pause_menu = KnightLorePauseMenu.new()
	add_child_autofree(_pause_menu)
	watch_signals(_pause_menu)

	assert_false(_pause_menu.visible, "Pause menu should be hidden initially")
	_pause_menu.open(false, false, false)
	assert_true(_pause_menu.visible, "Pause menu should be visible after open()")
	assert_true(get_tree().paused, "Tree should be paused when pause menu is open")

	_pause_menu.close()
	assert_false(_pause_menu.visible, "Pause menu should be hidden after close()")
	assert_false(get_tree().paused, "Tree should be unpaused after close()")

	# Toggle controls inside pause menu
	_pause_menu.open(false, false, false)
	_pause_menu._on_control_pressed()
	assert_signal_emitted(_pause_menu, "control_mode_toggled", "Pause menu should emit control_mode_toggled")
	_pause_menu.close()


func test_gameplay_scene_audio_and_menu_wiring() -> void:
	var game_scene: Node = load("res://game/knight_lore_game.tscn").instantiate()
	add_child_autofree(game_scene)

	var kl_game: Object = game_scene
	assert_not_null(kl_game.get("audio_manager"), "Game should instantiate audio_manager")
	assert_not_null(kl_game.get("score_sequencer"), "Game should instantiate score_sequencer")
	assert_not_null(kl_game.get("ambience_director"), "Game should instantiate ambience_director")
	assert_not_null(kl_game.get("pause_menu"), "Game should instantiate pause_menu")
	assert_not_null(kl_game.get("main_menu"), "Game should instantiate main_menu")
	assert_not_null(kl_game.get("hud"), "Game should instantiate hud")


func test_main_menu_splash_accepts_mouse_clicks() -> void:
	_main_menu = KnightLoreMainMenu.new()
	add_child_autofree(_main_menu)
	_main_menu.set_splash_active(true)

	assert_eq(_main_menu.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Main menu root must ignore mouse so clicks reach _unhandled_input")
	for child: Node in _main_menu.get_children():
		if child is ColorRect:
			assert_eq((child as ColorRect).mouse_filter, Control.MOUSE_FILTER_IGNORE, "Backdrop ColorRect must not swallow splash clicks")

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_main_menu._unhandled_input(click)
	assert_false(_main_menu._splash_active, "Mouse click on splash screen should dismiss splash")


func test_pause_menu_keyboard_shortcuts_when_paused() -> void:
	_pause_menu = KnightLorePauseMenu.new()
	add_child_autofree(_pause_menu)
	watch_signals(_pause_menu)

	# Esc and P resume
	for kc: int in [KEY_ESCAPE, KEY_P]:
		_pause_menu.open(false, false, false)
		assert_true(get_tree().paused, "Tree should be paused")
		var ev := InputEventKey.new()
		ev.keycode = kc as Key
		ev.pressed = true
		_pause_menu._unhandled_input(ev)
		assert_false(_pause_menu.visible, "Key %d should close pause menu" % kc)
		assert_false(get_tree().paused, "Key %d should unpause tree" % kc)
	assert_signal_emitted(_pause_menu, "resume_requested", "Esc/P should emit resume_requested")

	# Tab and N keep menu open and toggle
	_pause_menu.open(false, false, false)
	for pair: Array in [[KEY_TAB, "control_mode_toggled"], [KEY_N, "sound_toggled"]]:
		var ev := InputEventKey.new()
		ev.keycode = pair[0] as Key
		ev.pressed = true
		_pause_menu._unhandled_input(ev)
		assert_signal_emitted(_pause_menu, pair[1], "Key should emit %s" % pair[1])
		assert_true(_pause_menu.visible, "Toggle shortcut should keep pause menu open")
	_pause_menu.close()

	# M, H, R close and emit their respective signals
	for pair: Array in [[KEY_M, "map_requested"], [KEY_H, "hint_requested"], [KEY_R, "restart_requested"]]:
		_pause_menu.open(false, false, false)
		var ev := InputEventKey.new()
		ev.keycode = pair[0] as Key
		ev.pressed = true
		_pause_menu._unhandled_input(ev)
		assert_signal_emitted(_pause_menu, pair[1], "Key should emit %s" % pair[1])
		assert_false(_pause_menu.visible, "Action shortcut should close pause menu")


func test_return_to_main_menu_stops_gameplay_simulation() -> void:
	var game_scene: Node = load("res://game/knight_lore_game.tscn").instantiate()
	add_child_autofree(game_scene)

	game_scene.call("_start_session")
	var room_container: Node = game_scene.get("room_container") as Node
	assert_eq(room_container.process_mode, Node.PROCESS_MODE_INHERIT, "Room container should run during gameplay")

	game_scene.call("_show_main_menu", false)
	assert_eq(room_container.process_mode, Node.PROCESS_MODE_DISABLED, "Room container must be disabled when returning to main menu")

	var sess: KnightLoreSession = game_scene.get("session") as KnightLoreSession
	var progress_before: float = sess.half_day_progress
	game_scene.call("_physics_process", 0.5)
	assert_eq(sess.half_day_progress, progress_before, "Day clock must not advance while main menu is visible")


func test_help_and_hint_drop_key_labels() -> void:
	var f := FileAccess.open("res://data/knight_lore/strings_and_ui.json", FileAccess.READ)
	assert_not_null(f, "strings_and_ui.json should exist")
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	assert_true(parsed is Dictionary, "strings_and_ui.json should parse as Dictionary")
	var guides: Array = ((parsed as Dictionary).get("prologue", {}) as Dictionary).get("guides", []) as Array
	var found_controls: bool = false
	for g: Variant in guides:
		var gd: Dictionary = g as Dictionary
		if str(gd.get("heading", "")) == "EXPLORER CONTROLS":
			found_controls = true
			var detail: String = str(gd.get("detail", ""))
			assert_true(detail.contains("E / Enter to Pick Up & Drop"), "Explorer controls must list E / Enter for Pick Up & Drop")
			assert_false(detail.contains("Shift to Pick Up & Drop"), "Explorer controls must not list Shift for Pick Up & Drop")
	assert_true(found_controls, "EXPLORER CONTROLS guide entry should exist")

	var kl_data := KnightLoreData.load_default()
	var sess := KnightLoreSession.new()
	sess.start_new_game(kl_data)
	var hint: Dictionary = KnightLoreHintEngine.get_room_hint(136, kl_data, sess)
	var sol: String = str(hint.get("solution", ""))
	assert_true(sol.contains("[E / Enter]"), "Cauldron hint must reference [E / Enter] to drop")
	assert_false(sol.contains("[Shift]"), "Cauldron hint must not reference [Shift] to drop")


func test_settings_and_save_load_consume_escape_without_unpausing() -> void:
	var game_scene: Node = load("res://game/knight_lore_game.tscn").instantiate()
	add_child_autofree(game_scene)

	var pm: KnightLorePauseMenu = game_scene.get("pause_menu") as KnightLorePauseMenu
	var settings_dlg: KnightLoreSettingsDialog = game_scene.get("_settings_dialog") as KnightLoreSettingsDialog
	var save_dlg: KnightLoreSaveLoadDialog = game_scene.get("_save_load_dialog") as KnightLoreSaveLoadDialog

	pm.open(false, false, false)
	game_scene.call("_on_open_settings")
	assert_true(settings_dlg.visible, "Settings dialog should be open")
	assert_true(get_tree().paused, "Game should remain paused")

	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	get_viewport().push_input(esc)
	await get_tree().process_frame

	assert_false(settings_dlg.visible, "Esc should close settings dialog")
	assert_true(pm.visible, "Pause menu should remain open after closing settings with Esc")
	assert_true(get_tree().paused, "Game should remain paused after closing settings with Esc")

	game_scene.call("_on_open_save_dialog")
	assert_true(save_dlg.visible, "Save/Load dialog should be open")
	get_viewport().push_input(esc)
	await get_tree().process_frame

	assert_false(save_dlg.visible, "Esc should close save/load dialog")
	assert_true(pm.visible, "Pause menu should remain open after closing save/load with Esc")
	assert_true(get_tree().paused, "Game should remain paused after closing save/load with Esc")

	pm.close()
