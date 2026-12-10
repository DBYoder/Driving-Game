extends Node
## The shared leaderboard (autoload `Leaderboard`; the server is server/app.py): the top
## ten times and the top ten scores on each route, from everyone's runs, and each day's
## daily challenge's (Challenge). And the other games' boards: the sale barn's daily sale
## (SaleRingScreen) and the crop duster's daily job (Flight), the ten best days that day and
## of all the days.
##
## In the browser it's the site the game came from. A desktop build posts there too once
## the project setting highway/leaderboard_url is set to the site's address; until then
## (and in tests) it's off and nothing's sent.

signal posted(result: Dictionary)  ## {ok, reached, error, time_rank, points_rank, challenge_time_rank, challenge_points_rank} (ranks 1-10, or 0: not in the top ten)
signal fetched(route_id: String, board: Dictionary)  ## {ok, error, challenge, times: [...], points: [...]}
signal sale_posted(result: Dictionary)  ## {game, ok, reached, error, rank, ever_rank} (1-10, or 0: not in the top ten)
signal sales_fetched(day: String, board: Dictionary)  ## {game, ok, error, scores: [{name, score, day, date}...]}

## Why a request never got an answer from the leaderboard, by HTTPRequest's result.
const FAILURES := {
	HTTPRequest.RESULT_CANT_CONNECT: "can't connect",
	HTTPRequest.RESULT_CANT_RESOLVE: "can't find the site",
	HTTPRequest.RESULT_CONNECTION_ERROR: "the connection failed",
	HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: "the secure connection failed",
	HTTPRequest.RESULT_NO_RESPONSE: "no answer",
	HTTPRequest.RESULT_TIMEOUT: "timed out",
	HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: "too many redirects",
}

const TIMEOUT := 10.0
const NAME_LENGTH := 16
const BARN_DAILY := "barn-daily"  ## the daily sale's game, on the server
const DUSTER_DAILY := "duster-daily"  ## the daily crop dusting job's

var base_url := ""  ## "" = no leaderboard


func _ready() -> void:
	if OS.has_feature("web"):
		base_url = str(JavaScriptBridge.eval("window.location.origin", true))
	else:
		base_url = str(ProjectSettings.get_setting("highway/leaderboard_url", ""))
	base_url = base_url.trim_suffix("/")


func enabled() -> bool:
	return base_url != ""


## Post a run that ended (finished or wrecked): the reply comes as `posted`.
func post_run(body: Dictionary) -> void:
	if not enabled():
		return
	_send("/api/runs", HTTPClient.METHOD_POST, JSON.stringify(body), func(ok: bool, data: Dictionary, error: String, reached: bool):
		var result := {"ok": ok, "reached": reached, "error": error}
		for key: String in ["time_rank", "points_rank", "challenge_time_rank", "challenge_points_rank"]:
			result[key] = int(data[key]) if data.get(key) != null else 0
		posted.emit(result))


## Ask for a route's top tens (or a day's challenge's): they come as `fetched`.
func fetch(route_id: String, challenge_day := "") -> void:
	if not enabled():
		fetched.emit(route_id, {"ok": false, "error": "no leaderboard here", "challenge": challenge_day, "times": [], "points": []})
		return
	var path := "/api/leaderboard?route=" + route_id.uri_encode()
	if challenge_day != "":
		path += "&challenge=" + challenge_day.uri_encode()
	_send(path, HTTPClient.METHOD_GET, "", func(ok: bool, data: Dictionary, error: String, _reached: bool):
		fetched.emit(route_id, {"ok": ok, "error": error, "challenge": challenge_day, "times": data.get("times", []),
			"points": data.get("points", [])}))


## Post a daily sale played to the end, or a daily job flown (sale_body): the reply comes as
## `sale_posted`, with the body's game.
func post_sale(body: Dictionary) -> void:
	if not enabled():
		return
	_send("/api/runs", HTTPClient.METHOD_POST, JSON.stringify(body), func(ok: bool, data: Dictionary, error: String, reached: bool):
		var result := {"game": body.get("game", BARN_DAILY), "ok": ok, "reached": reached, "error": error}
		for key: String in ["rank", "ever_rank"]:
			result[key] = int(data[key]) if data.get(key) != null else 0
		sale_posted.emit(result))


## Ask for a day's ten best daily sales (or `game`'s: the daily jobs): they come as
## `sales_fetched`, with the game.
func fetch_sales(day: String, game := BARN_DAILY) -> void:
	if not enabled():
		sales_fetched.emit(day, {"game": game, "ok": false, "error": "no leaderboard here", "scores": []})
		return
	var path := "/api/leaderboard?game=%s&challenge=%s" % [game, day.uri_encode()]
	_send(path, HTTPClient.METHOD_GET, "", func(ok: bool, data: Dictionary, error: String, _reached: bool):
		sales_fetched.emit(day, {"game": game, "ok": ok, "error": error, "scores": data.get("scores", [])}))


## What gets posted for a daily sale (or `game`'s day: a daily job's pay): the day's score,
## whole dollars (it can be less than nothing).
static func sale_body(player: String, score: float, day: String, version: String, game := BARN_DAILY) -> Dictionary:
	return {"game": game, "name": tidy_name(player), "score": int(round(score)), "challenge": day, "version": version}


## Where a daily sale placed, or why it isn't there (as placing()).
static func sale_placing(result: Dictionary) -> String:
	if not result.get("ok", false):
		var why := str(result.get("error", ""))
		if not result.get("reached", false):
			return "Couldn't reach the leaderboard" + (" (%s)" % why if why != "" else "")
		return "Not on the leaderboard: " + why
	var today := int(result.get("rank", 0))
	var ever := int(result.get("ever_rank", 0))
	var line := "%s today!" % ordinal(today) if today > 0 else "Not in today's top ten this time"
	return line + ("  And %s of all the days!" % ordinal(ever) if ever > 0 else "")


## What gets posted for a run: the server checks it all again. `challenge_day`: the day of
## the daily challenge it was, or "".
static func run_body(route_id: String, player: String, points: int, seconds: float, car_id: String,
		condition_id: String, version: String, challenge_day := "") -> Dictionary:
	var body := {"route": route_id, "name": tidy_name(player), "points": maxi(points, 0),
		"seconds": snappedf(seconds, 0.01) if seconds > 0.0 else null, "car": car_id,
		"condition": condition_id, "version": version}
	if challenge_day != "":
		body.challenge = challenge_day
	return body


## A name as the leaderboard keeps it: letters, numbers, spaces and . ' _ -, at most 16.
static func tidy_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in " .'_-":
			out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges().left(NAME_LENGTH).strip_edges()


## "1st", "2nd", "3rd", "4th"...
static func ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suffix]


## One line on the results screen for where a run placed (a daily challenge's: where it
## placed that day, and on the route too if it made its top ten), or why it isn't there:
## the leaderboard turned it away, or it never got an answer (and what went wrong).
static func placing(result: Dictionary, route_title: String, challenge := false) -> String:
	if not result.get("ok", false):
		var why := str(result.get("error", ""))
		if not result.get("reached", false):
			return "Couldn't reach the leaderboard" + (" (%s)" % why if why != "" else "")
		return "Not on the leaderboard: " + why
	var ever := _ranks(result, "time_rank", "points_rank")
	if not challenge:
		return "%s on %s!" % [ever, route_title] if ever != "" else "Not in %s's top ten this time" % route_title
	var today := _ranks(result, "challenge_time_rank", "challenge_points_rank")
	var line := "%s today!" % today if today != "" else "Not in today's top ten this time"
	return line + ("  And %s on %s!" % [ever, route_title] if ever != "" else "")


## "2nd fastest and 5th best score", or "".
static func _ranks(result: Dictionary, time_key: String, points_key: String) -> String:
	var parts: Array[String] = []
	if int(result.get(time_key, 0)) > 0:
		parts.append("%s fastest" % ordinal(int(result[time_key])))
	if int(result.get(points_key, 0)) > 0:
		parts.append("%s best score" % ordinal(int(result[points_key])))
	return " and ".join(parts)


## `done(ok, reply, error, reached)`: `reached` is whether the leaderboard itself answered
## (a run it turns away comes back with its reason in `error`). Anything else that goes
## wrong says what in `error`, and in the browser's console with the codes.
func _send(path: String, method: int, body: String, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)
	var what := "%s %s" % ["POST" if method == HTTPClient.METHOD_POST else "GET", path]
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray):
		http.queue_free()
		var data = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() > 0 else null
		var reply: Dictionary = data if typeof(data) == TYPE_DICTIONARY else {}
		if result != HTTPRequest.RESULT_SUCCESS:
			push_warning("Leaderboard: %s failed: HTTPRequest result %d" % [what, result])
			done.call(false, {}, failure(result, 0), false)
		elif code != 200 and reply.has("error"):
			done.call(false, reply, str(reply.error), true)  # turned away, and why
		elif code != 200:
			push_warning("Leaderboard: %s failed: HTTP %d" % [what, code])
			done.call(false, reply, failure(result, code), false)
		else:
			done.call(true, reply, "", true))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := http.request(base_url + path, headers, method, body)
	if err != OK:
		http.queue_free()
		push_warning("Leaderboard: %s couldn't be sent: error %d" % [what, err])
		done.call(false, {}, "couldn't send it", false)


## What went wrong with a request, in a few words: HTTPRequest's `result`, or the HTTP
## `code` of an answer that wasn't the leaderboard's (a proxy's error page, say).
static func failure(result: int, code: int) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return FAILURES.get(result, "request failed, %d" % result)
	return ("server error %d" if code >= 500 else "error %d") % code
