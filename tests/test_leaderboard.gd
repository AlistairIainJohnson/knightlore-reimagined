extends GutTest
## Tests for KlLeaderboardClient, KnightLoreSession scoring / Hall of Fame / assist eligibility,
## KnightLoreLeaderboardDialog, and KnightLoreHud end-screen score submission.


func test_leaderboard_sanitization_and_payload() -> void:
	assert_eq(KlLeaderboardClient.sanitize_name("  Alistair!@# "), "ALISTAIR")
	assert_eq(KlLeaderboardClient.sanitize_name("VeryLongExplorerName"), "VERYLONGEXPL")
	assert_eq(KlLeaderboardClient.sanitize_name("!!!"), "SABREMAN")

	var payload: String = KlLeaderboardClient.build_payload("Alistair", 42500, "ROT", 84.55, 14, 18, true)
	var d: Dictionary = JSON.parse_string(payload) as Dictionary
	assert_eq(d["name"], "ALISTAIR")
	assert_eq(int(d["score"]), 42500)
	assert_eq(d["mode"], "ROT")
	assert_almost_eq(float(d["pct"]), 84.6, 0.1)
	assert_eq(int(d["charms"]), 14)
	assert_eq(int(d["days"]), 18)
	assert_true(bool(d["victory"]))

	var clamped: Dictionary = JSON.parse_string(KlLeaderboardClient.build_payload("Test", 999999, "OTHER", 120.0, 20, 99, false)) as Dictionary
	assert_eq(int(clamped["score"]), 100000)
	assert_eq(clamped["mode"], "DIR")
	assert_almost_eq(float(clamped["pct"]), 100.0, 0.1)
	assert_eq(int(clamped["charms"]), 14)
	assert_eq(int(clamped["days"]), 40)
	assert_false(bool(clamped["victory"]))


func test_leaderboard_parse_entries() -> void:
	var raw: String = '{"entries":[{"name":"TIM_STAMPER","score":52400,"mode":"ROT","pct":100.0,"charms":14,"days":14,"victory":true}]}'
	var entries: Array[Dictionary] = KlLeaderboardClient.parse_entries(raw)
	assert_eq(entries.size(), 1)
	assert_eq(entries[0]["name"], "TIM_STAMPER")
	assert_eq(int(entries[0]["score"]), 52400)
	assert_eq(entries[0]["mode"], "ROT")
	assert_eq(int(entries[0]["charms"]), 14)
	assert_eq(int(entries[0]["days"]), 14)
	assert_true(bool(entries[0]["victory"]))


func test_session_scoring_hall_of_fame_and_assist_eligibility() -> void:
	var kl_data := KnightLoreData.load_default()
	var sess := KnightLoreSession.new()
	sess.start_new_game(kl_data, 12345, 47)

	assert_true(sess.is_eligible_for_global_leaderboard(), "Fresh run should be eligible")
	assert_eq(sess.hall_of_fame.size(), 5, "Should initialize 5 fallback Hall of Fame entries")

	sess.visited_rooms[68] = true
	sess.visited_rooms[136] = true
	sess.charms_collected = 14
	sess.day_count = 15
	sess.lives = 4
	sess.quest_completed = true
	# 3 rooms * 100 + 14 * 2000 + 10000 + (40 - 15) * 500 + 4 * 500 = 300 + 28000 + 10000 + 12500 + 2000 = 52800
	assert_eq(sess.compute_score(), 52800)

	var entry: Dictionary = sess.submit_high_score("KnightHero99", "DIR")
	assert_eq(entry["name"], "KNIGHTHERO99")
	assert_eq(int(entry["score"]), 52800)
	assert_eq(sess.hall_of_fame[0]["name"], "KNIGHTHERO99")

	sess.used_assist_mode = true
	assert_false(sess.is_eligible_for_global_leaderboard(), "Assist mode must disqualify global submission")

	var serialized: Dictionary = sess.serialize_state()
	assert_true(bool(serialized.get("used_assist_mode", false)))
	var hydrated := KnightLoreSession.new()
	assert_true(hydrated.hydrate_state(serialized))
	assert_true(hydrated.used_assist_mode)
	assert_false(hydrated.is_eligible_for_global_leaderboard())


func test_leaderboard_dialog_and_hud_end_screen() -> void:
	var dlg := KnightLoreLeaderboardDialog.new()
	add_child_autofree(dlg)
	dlg.open([{"name": "MELKHIOR", "score": 52400, "mode": "DIR", "pct": 100.0, "charms": 14, "days": 14, "victory": true}], true)
	assert_true(dlg.visible)
	assert_eq(dlg._title_label.text, "GLOBAL LEADERBOARD")
	assert_true(dlg._table_label.text.contains("MELKHIOR"))
	assert_true(dlg._table_label.text.contains("052400"))

	dlg.update_entries([], false)
	assert_eq(dlg._title_label.text, "LOCAL HALL OF FAME")

	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	dlg._unhandled_input(esc)
	assert_false(dlg.visible)

	var kl_data := KnightLoreData.load_default()
	var sess := KnightLoreSession.new()
	sess.start_new_game(kl_data, 1, 47)
	var hud := KnightLoreHud.new()
	add_child_autofree(hud)
	watch_signals(hud)

	hud.show_end_screen(false, sess, "OUT OF LIVES")
	assert_true(hud._end_overlay.visible)
	assert_false(hud._end_submit_btn.disabled)
	hud._end_name_edit.text = "Alistair"
	hud._end_submit_btn.pressed.emit()
	assert_signal_emitted_with_parameters(hud, "score_submitted", ["Alistair"])
	assert_true(hud._end_submit_btn.disabled)
