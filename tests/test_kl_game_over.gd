extends GutTest
## Loading and saving around Game Over.

const SLOT := "user://test_saves/slot_1.json"

var _game: Node


func before_each() -> void:
	DirAccess.remove_absolute(SLOT)
	OS.set_environment("FILMATION_KL_NO_MENU", "")
	OS.set_environment("FILMATION_KL_ROOM", "")
	_game = (load("res://game/knight_lore_game.tscn") as PackedScene).instantiate()
	add_child_autofree(_game)
	await wait_process_frames(2)
	_game.main_menu.visible = false
	_game._execute_start_game({})
	_game._apply_settings({"lives_mode": "normal"})
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false
	DirAccess.remove_absolute(SLOT)


func _save_with_three_charms() -> void:
	_game.session.charms_collected = 3
	_game.session.lives = 4
	_game.save_game_to_slot(1, SLOT)


func _lose_all_lives() -> void:
	var deaths: int = 0
	while not _game.session.game_over and deaths < 20:
		_game._finish_player_death()
		deaths += 1


func test_loading_after_game_over_clears_the_box_and_starts_the_room_music() -> void:
	_save_with_three_charms()
	_lose_all_lives()
	assert_true(_game.hud.is_end_screen_visible())
	assert_eq(_game.score_sequencer.get_current_cue(), "game_over")
	_game._on_load_game_selected(1, SLOT)
	assert_false(_game.hud.is_end_screen_visible(), "The Game Over box goes")
	assert_null(_game._get_active_menu(), "Controller buttons are back to playing the game")
	assert_eq([_game.session.lives, _game.session.charms_collected], [4, 3])
	assert_string_starts_with(_game.score_sequencer.get_current_cue(), "gameplay", "Music")


func test_loading_from_the_title_starts_the_room_music() -> void:
	_save_with_three_charms()
	_game._on_return_to_main_menu()
	assert_eq(_game.score_sequencer.get_current_cue(), "menu")
	_game._on_load_game_selected(1, SLOT)
	assert_string_starts_with(_game.score_sequencer.get_current_cue(), "gameplay", "Music")


func test_a_finished_game_cannot_be_saved() -> void:
	_lose_all_lives()
	_game._toggle_pause()
	assert_true(_game.pause_menu._save_btn.disabled)
	_game._on_open_save_dialog()
	assert_false(_game._save_load_dialog.visible)
	_game._toggle_pause()
	_game._start_session()
	_game._toggle_pause()
	assert_false(_game.pause_menu._save_btn.disabled, "A new game can be saved again")


func test_an_older_save_of_a_finished_game_shows_that_it_is_over() -> void:
	_lose_all_lives()
	_game.save_game_to_slot(1, SLOT)
	_game._start_session()
	assert_false(_game.hud.is_end_screen_visible())
	_game._on_load_game_selected(1, SLOT)
	assert_true(_game.hud.is_end_screen_visible())
