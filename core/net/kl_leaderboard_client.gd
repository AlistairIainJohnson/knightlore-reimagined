class_name KlLeaderboardClient
extends Node
## HTTP client for the Knight Lore Reimagined shared Cloudflare Worker + KV global leaderboard.
## Falls back gracefully to local Hall of Fame entries when offline or unconfigured.

signal leaderboard_loaded(entries: Array, is_global: bool)
signal score_submitted(success: bool, entries: Array, is_global: bool)

const DEFAULT_ENDPOINT_URL: String = "https://knightlore-leaderboard.reimagined-games.workers.dev/leaderboard"

var endpoint_url: String = DEFAULT_ENDPOINT_URL
var _get_req: HTTPRequest
var _post_req: HTTPRequest
var _fallback_entries: Array[Dictionary] = []


func _ready() -> void:
	var env_url: String = OS.get_environment("KNIGHTLORE_LEADERBOARD_URL")
	if not env_url.is_empty():
		endpoint_url = env_url

	_get_req = HTTPRequest.new()
	_get_req.name = "LeaderboardGetRequest"
	_get_req.timeout = 5.0
	_get_req.request_completed.connect(_on_get_completed)
	add_child(_get_req)

	_post_req = HTTPRequest.new()
	_post_req.name = "LeaderboardPostRequest"
	_post_req.timeout = 5.0
	_post_req.request_completed.connect(_on_post_completed)
	add_child(_post_req)


func set_fallback_entries(entries: Array[Dictionary]) -> void:
	_fallback_entries = entries.duplicate(true)


func is_configured() -> bool:
	return not endpoint_url.strip_edges().is_empty()


func fetch_leaderboard(limit: int = 10) -> void:
	if not is_configured() or _get_req == null:
		leaderboard_loaded.emit(_fallback_entries, false)
		return
	var url: String = "%s?limit=%d" % [endpoint_url.strip_edges(), clampi(limit, 1, 50)]
	var err: Error = _get_req.request(url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)
	if err != OK:
		leaderboard_loaded.emit(_fallback_entries, false)


func submit_score(
	player_name: String,
	score: int,
	mode_str: String,
	pct: float,
	charms: int,
	days: int,
	victory: bool
) -> void:
	if not is_configured() or _post_req == null:
		score_submitted.emit(false, _fallback_entries, false)
		return
	var body: String = build_payload(player_name, score, mode_str, pct, charms, days, victory)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var err: Error = _post_req.request(endpoint_url.strip_edges(), headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		score_submitted.emit(false, _fallback_entries, false)


static func sanitize_name(raw: String) -> String:
	var cleaned: String = ""
	var up: String = raw.strip_edges().to_upper()
	for i: int in range(up.length()):
		var ch: int = up.unicode_at(i)
		var is_az: bool = ch >= 65 and ch <= 90
		var is_09: bool = ch >= 48 and ch <= 57
		if is_az or is_09 or ch == 32 or ch == 45 or ch == 95:
			cleaned += up[i]
		if cleaned.length() >= 12:
			break
	cleaned = cleaned.strip_edges()
	return cleaned if not cleaned.is_empty() else "SABREMAN"


static func build_payload(
	player_name: String,
	score: int,
	mode_str: String,
	pct: float,
	charms: int,
	days: int,
	victory: bool
) -> String:
	return JSON.stringify({
		"name": sanitize_name(player_name),
		"score": clampi(score, 0, 100000),
		"mode": "ROT" if mode_str == "ROT" else "DIR",
		"pct": clampf(snappedf(pct, 0.1), 0.0, 100.0),
		"charms": clampi(charms, 0, 14),
		"days": clampi(days, 1, 40),
		"victory": victory,
	})


static func parse_entries(json_text: String) -> Array[Dictionary]:
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var d: Dictionary = parsed as Dictionary
	var raw_entries: Variant = d.get("entries", [])
	if typeof(raw_entries) != TYPE_ARRAY:
		return []
	var out: Array[Dictionary] = []
	for item: Variant in (raw_entries as Array):
		if typeof(item) == TYPE_DICTIONARY:
			var ed: Dictionary = item as Dictionary
			out.append({
				"name": sanitize_name(str(ed.get("name", ed.get("initials", "SABREMAN")))),
				"score": int(ed.get("score", 0)),
				"mode": "ROT" if str(ed.get("mode", "DIR")) == "ROT" else "DIR",
				"pct": float(ed.get("pct", 0.0)),
				"charms": clampi(int(ed.get("charms", 0)), 0, 14),
				"days": clampi(int(ed.get("days", 1)), 1, 40),
				"victory": bool(ed.get("victory", false)),
			})
	return out


func _on_get_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		leaderboard_loaded.emit(_fallback_entries, false)
		return
	var entries: Array[Dictionary] = parse_entries(body.get_string_from_utf8())
	if entries.is_empty() and not _fallback_entries.is_empty():
		leaderboard_loaded.emit(_fallback_entries, false)
		return
	leaderboard_loaded.emit(entries, true)


func _on_post_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		score_submitted.emit(false, _fallback_entries, false)
		return
	var entries: Array[Dictionary] = parse_entries(body.get_string_from_utf8())
	if entries.is_empty():
		entries = _fallback_entries
	score_submitted.emit(true, entries, true)
