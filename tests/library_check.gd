extends SceneTree

## Robot library client checks without a network: share codes, tags, upload rules, request
## building and the anonymous sign-in/upload/delete sequence over a mocked transport.
var _checks: int = 0
var _failures: int = 0
var _requests: Array[Dictionary] = []
var _responses: Array[Dictionary] = []
var _session_path: String = "user://library_session_test_%d.cfg" % OS.get_process_id()

const URL: String = "https://example-project.supabase.co"
const KEY: String = "sb_publishable_test_key_not_secret"
const USER: String = "00000000-0000-4000-8000-00000000000a"
const ROBOT: String = "11111111-2222-4333-8444-555555555555"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_share_codes()
	_check_tags()
	_check_rules()
	_check_config()
	await _check_client()
	_check_thumbnails()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_session_path))
	print("library_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _check_share_codes() -> void:
	_check(ShareCode.normalize("k7q 29m") == "K7Q-29M", "share code: lower case and spaces")
	_check(ShareCode.normalize("K7Q29M") == "K7Q-29M", "share code: dash inserted")
	for bad: String in ["K7Q-29O", "K7Q-291", "I7Q-29M", "07Q-29M", "K7Q-29", "K7Q-29MM", "", "한글한글한글"]:
		_check(ShareCode.normalize(bad).is_empty(), "share code rejects " + bad)
	_check(ShareCode.ALPHABET.length() == 32 and not ShareCode.ALPHABET.contains("0") and not ShareCode.ALPHABET.contains("O") and not ShareCode.ALPHABET.contains("1") and not ShareCode.ALPHABET.contains("I"), "unambiguous 32-letter alphabet")
	_check(ShareCode.is_valid("K7Q-29M") and not ShareCode.is_valid("k7q-29m"), "valid codes are canonical")
	# The SQL check constraint must accept exactly the client alphabet.
	var sql: String = FileAccess.get_file_as_string("res://supabase/migrations/20261202000000_robot_library.sql")
	_check(sql.contains("'23456789ABCDEFGHJKLMNPQRSTUVWXYZ'") and sql.contains("^[2-9A-HJ-NP-Z]{3}-[2-9A-HJ-NP-Z]{3}$"), "server code alphabet matches")
	var server_alphabet: String = ""
	for code: int in range(50, 58) + range(65, 91):
		var character: String = String.chr(code)
		if character not in ["I", "O"]:
			server_alphabet += character
	_check(server_alphabet == ShareCode.ALPHABET, "regex character classes equal the alphabet")


func _check_tags() -> void:
	var car: Dictionary = MotionSnapshot.encode(RoverPreset.build())
	var graph := {"parts": [{"id": "kit_wheel_40"}, {"id": "kit_motor_12"}, {"id": "hc_sr04"}, {"id": "microbit"}, {"id": "kit_led"}]}
	_check(RobotTags.auto_tags(graph) == ["wheeled", "sensor", "light", "microbit"], "wheeled sensor robot tags: " + str(RobotTags.auto_tags(graph)))
	_check(RobotTags.auto_tags({"parts": [{"id": "servo"}, {"id": "kit_beam_60"}, {"id": "arduino_uno"}]}) == ["arm", "arduino"], "servo arm tags")
	_check(RobotTags.auto_tags({"parts": [{"id": "servo"}, {"id": "leg_link"}, {"id": "foot"}]}) == ["legged"], "servo joints on legs are not an arm")
	_check(RobotTags.auto_tags({"parts": [{"id": "kit_gear_2"}, {"id": "kit_env_ball"}]}) == ["gears"], "environment parts add no tags")
	_check(RobotTags.auto_tags({}).is_empty() and RobotTags.auto_tags({"parts": "bad"}).is_empty(), "malformed graph yields no tags")
	var biped: Dictionary = MotionSnapshot.encode(BipedPreset.build())
	_check(RobotTags.auto_tags(biped).has("legged"), "biped example is legged")
	var arm: Dictionary = MotionSnapshot.encode(ArmPreset.build())
	_check(RobotTags.auto_tags(arm).has("arm"), "servo arm example has the arm tag")
	_check(RobotTags.auto_tags(car).has("wheeled"), "kit car is wheeled")
	_check(RobotTags.valid_user_tags(["race"]) and RobotTags.valid_user_tags(["race", "carry", "art"]), "one to three user tags")
	_check(not RobotTags.valid_user_tags([]) and not RobotTags.valid_user_tags(["race", "carry", "art", "dance"]), "tag count bounded")
	_check(not RobotTags.valid_user_tags(["race", "race"]) and not RobotTags.valid_user_tags(["my own tag"]) and not RobotTags.valid_user_tags(["wheeled"]), "no duplicate, free-text or automatic user tags")
	var sql: String = FileAccess.get_file_as_string("res://supabase/migrations/20261202000000_robot_library.sql")
	for tag: String in RobotTags.AUTO + RobotTags.USER:
		_check(sql.contains("'%s'" % tag), "server allows tag " + tag)
		_check(RobotTags.LABELS.has(tag), "tag has a label: " + tag)


func _check_rules() -> void:
	_check(LibraryRules.check_title("My racer").is_empty(), "plain title accepted")
	_check(LibraryRules.check_title("로봇 자동차 🚗").is_empty(), "Unicode title accepted")
	_check(LibraryRules.check_title("   ") == LibraryRules.ERROR_TITLE, "blank title rejected")
	_check(LibraryRules.check_title("x".repeat(41)) == LibraryRules.ERROR_TITLE and LibraryRules.check_title("x".repeat(40)).is_empty(), "40-character title limit")
	_check(LibraryRules.check_nickname("n".repeat(21)) == LibraryRules.ERROR_NICKNAME, "20-character nickname limit")
	_check(LibraryRules.check_title("f u-c k bot") == LibraryRules.ERROR_WORDS, "spaced banned word")
	_check(LibraryRules.check_nickname("씨 발") == LibraryRules.ERROR_WORDS, "Korean banned word")
	_check(LibraryRules.check_title("call 010-1234-5678") == LibraryRules.ERROR_PERSONAL, "phone number rejected")
	_check(LibraryRules.check_nickname("me@example.com") == LibraryRules.ERROR_PERSONAL, "e-mail rejected")
	_check(LibraryRules.check_title("Robot 2026 v12345").is_empty(), "short numbers accepted")
	_check(LibraryRules.check_title("Grasshopper class").is_empty(), "ordinary words are not flagged")
	_check(LibraryRules.sanitize_query("  a,b(c)*d\"e:f%g ") == "abcdefg", "search text cannot inject filter syntax")
	_check(LibraryRules.sanitize_query("빠른 로봇") == "빠른 로봇", "Korean search text kept")
	# The client list and the SQL seed list stay identical.
	var sql: String = FileAccess.get_file_as_string("res://supabase/migrations/20261202000000_robot_library.sql")
	var seed: String = sql.get_slice("insert into public.banned_words (word) values", 1).get_slice(";", 0)
	var server_words: PackedStringArray = PackedStringArray()
	for match: RegExMatch in RegEx.create_from_string("\\('([^']+)'\\)").search_all(seed):
		server_words.append(match.get_string(1))
	var client_words: PackedStringArray = LibraryRules.banned_words()
	_check(client_words.size() >= 20, "client word list loaded")
	_check(Array(server_words) == Array(client_words), "client and server word lists match")
	_check(LibraryRules.error_text(400, {"message": "ssok_daily_limit"}) == LibraryRules.ERROR_DAILY, "daily limit message")
	_check(LibraryRules.error_text(400, {"code": "23514", "message": "violates check constraint"}) == LibraryRules.ERROR_TAGS, "tag constraint message")
	_check(LibraryRules.error_text(0, null) == LibraryRules.ERROR_NETWORK, "network message")
	_check(LibraryRules.error_text(429, null) == LibraryRules.ERROR_BUSY, "rate limit message")


func _check_config() -> void:
	_check(LibraryConfig.offline_requested() and not LibraryConfig.from_project().enabled(), "test scripts keep a configured library offline")
	var stored: LibraryConfig = LibraryConfig.from_settings()
	_check(stored.supabase_url.begins_with("https://") and not LibraryConfig.is_secret_key(stored.anon_key), "committed settings hold a URL and a public key only")
	_check(stored.share_link("K7Q-29M") == "https://ssok-share.vercel.app/r/K7Q-29M", "committed links use the deployed card page")
	_check(not LibraryConfig.create("", KEY).enabled() and not LibraryConfig.create(URL, "").enabled(), "both URL and key are required")
	_check(not LibraryConfig.create("http://example.com", KEY).enabled(), "HTTPS required")
	var service: String = "eyJhbGciOiJIUzI1NiJ9." + Marshalls.utf8_to_base64("{\"role\":\"service_role\"}").replace("=", "").replace("+", "-").replace("/", "_") + ".sig"
	var anon: String = "eyJhbGciOiJIUzI1NiJ9." + Marshalls.utf8_to_base64("{\"role\":\"anon\"}").replace("=", "").replace("+", "-").replace("/", "_") + ".sig"
	_check(LibraryConfig.is_secret_key(service) and not LibraryConfig.create(URL, service).enabled(), "service-role key refused")
	_check(LibraryConfig.is_secret_key("sb_secret_abc") and not LibraryConfig.is_secret_key(KEY), "secret keys refused, publishable keys accepted")
	_check(LibraryConfig.create(URL, anon).enabled(), "legacy anon JWT accepted")
	var config: LibraryConfig = LibraryConfig.create(URL + "/", KEY)
	_check(config.share_link("K7Q-29M") == "https://bum-boo.github.io/ssok/?r=K7Q-29M", "default share link opens the web build")
	_check(LibraryConfig.create(URL, KEY, "", "https://ssok.example/r/{code}").share_link("K7Q-29M") == "https://ssok.example/r/K7Q-29M", "share link base can be replaced")
	_check(config.thumbnail_url(USER + "/abc.webp") == URL + "/storage/v1/object/public/robot-thumbnails/" + USER + "/abc.webp", "public thumbnail URL")


func _check_client() -> void:
	for robot: Dictionary in RobotLineup.ROBOTS:
		var record: Dictionary = RobotLineup.project(robot)
		var restored: Dictionary = ProjectStore.parse(ProjectStore.serialize(record))
		_check(not restored.is_empty() and restored.title == record.title and restored.source == record.source
			and MotionSnapshot.encode(ProjectStore.graph_from(restored)) == MotionSnapshot.encode(ProjectStore.graph_from(record)),
			"featured robot has a valid local copy: " + robot.title)
	var session: LibrarySession = LibrarySession.load_from(_session_path)
	var client := SupabaseLibrary.new(LibraryConfig.create(URL, KEY), session)
	client.transport = _mock
	root.add_child(client)
	# Public reads use the anon key and never create an identity.
	var list: Dictionary = client.list_request({"sort": "popular", "tag": "race", "query": "빠른,(x)", "offset": 24})
	var url: String = list.url
	_check(list.method == HTTPClient.METHOD_GET and url.begins_with(URL + "/rest/v1/robots?"), "list endpoint")
	_check(url.contains("hidden=is.false") and url.contains("order=like_count.desc%2Ccreated_at.desc"), "popular order and hidden filter: " + url)
	_check(url.contains("tags=" + "cs.{race}".uri_encode()) and url.contains("offset=24") and url.contains("limit=24"), "tag filter and paging")
	_check(url.contains("or=" + "(title.ilike.*빠른x*,nickname.ilike.*빠른x*)".uri_encode()), "title/nickname search")
	_check(not url.get_slice("?", 1).contains("project"), "list never downloads projects")
	_check(Array(list.headers).has("apikey: " + KEY) and Array(list.headers).has("Authorization: Bearer " + KEY), "anon headers")
	_check(not client.list_request({"tag": "nonsense"}).url.contains("tags="), "unknown tag ignored")
	_check(client.list_request({}).url.contains("order=created_at.desc%2Cid.desc"), "newest is the default sort")
	_check(client.code_request("k7q29m").url.contains("share_code=eq.K7Q-29M") and client.code_request("bad").is_empty(), "code lookup normalizes and validates")
	_check(client.detail_request("../robots").is_empty() and client.delete_request("1 or 1=1").is_empty(), "ids are validated before use in URLs")
	_check(client.report_request(ROBOT, "because").is_empty(), "report reasons are fixed")

	_responses = [{"status": 200, "body": [{"id": ROBOT, "title": "A", "share_code": "K7Q-29M"}, "not a row"]}]
	var listed: Dictionary = await client.list({})
	_check(listed.ok and listed.rows.size() == 1, "list keeps only row objects")
	_check(not session.signed_in() and _requests.size() == 1, "browsing does not sign in")
	_requests.clear()
	_check((await client.mine()).rows.is_empty() and _requests.is_empty(), "my robots needs no request without an identity")

	# Upload: anonymous sign-in -> thumbnail -> insert.
	var document: Dictionary = ProjectStore.document("Arm", ArmPreset.build(), "arm = Servo(9)\n")
	var picture: Dictionary = LibraryThumbnail.encode(Image.create(LibraryThumbnail.WIDTH, LibraryThumbnail.HEIGHT, false, Image.FORMAT_RGB8))
	var rejected: Dictionary = await client.upload(document, "x".repeat(41), "robo", ["race"], picture)
	_check(not rejected.ok and rejected.error == LibraryRules.ERROR_TITLE and _requests.is_empty(), "client rules stop an upload before any request")
	rejected = await client.upload(document, "Arm", "robo", [], picture)
	_check(rejected.error == LibraryRules.ERROR_TAGS, "user tags required")
	rejected = await client.upload(document, "Arm", "robo", ["art"], {})
	_check(not rejected.ok and _requests.is_empty(), "a picture is required")
	var empty_document: Dictionary = ProjectStore.document("Empty", ConnectionGraph.new(), "")
	rejected = await client.upload(empty_document, "Empty", "robo", ["art"], picture)
	_check(rejected.error == LibraryRules.ERROR_PROJECT, "empty workbench cannot be shared")

	_requests.clear()
	_responses = [
		{"status": 200, "body": {"access_token": "token-1", "refresh_token": "refresh-1", "expires_in": 3600, "user": {"id": USER}}},
		{"status": 200, "body": {"Key": "robot-thumbnails/x"}},
		{"status": 201, "body": [{"id": ROBOT, "share_code": "K7Q-29M", "title": "Arm", "nickname": "robo"}]},
	]
	var parent: String = "22222222-3333-4444-8555-666666666666"
	var uploaded: Dictionary = await client.upload(document, "  Arm  ", "robo", ["art", "dance"], picture, parent)
	_check(uploaded.ok and uploaded.robot.share_code == "K7Q-29M", "upload succeeds: " + str(uploaded.get("error", "")))
	_check(_requests.size() == 3, "three requests for an upload")
	if _requests.size() == 3:
		var signup: Dictionary = _requests[0]
		_check(signup.url == URL + "/auth/v1/signup" and signup.method == HTTPClient.METHOD_POST, "anonymous sign-up endpoint")
		_check(JSON.parse_string(signup.body.get_string_from_utf8()) == {"data": {}}, "sign-up sends no e-mail or personal data")
		var picture_request: Dictionary = _requests[1]
		_check(picture_request.url.begins_with(URL + "/storage/v1/object/robot-thumbnails/" + USER + "/") and picture_request.url.ends_with(".webp"), "thumbnail goes to the user's folder")
		_check(Array(picture_request.headers).has("Authorization: Bearer token-1") and Array(picture_request.headers).has("Content-Type: image/webp"), "thumbnail uses the user token")
		_check(picture_request.body == picture.bytes, "thumbnail bytes sent unchanged")
		var insert: Dictionary = _requests[2]
		var fields: Dictionary = JSON.parse_string(insert.body.get_string_from_utf8())
		_check(insert.url.begins_with(URL + "/rest/v1/robots?") and Array(insert.headers).has("Prefer: return=representation"), "insert endpoint")
		_check(fields.title == "Arm" and fields.nickname == "robo" and fields.user_tags == ["art", "dance"], "trimmed title, nickname and tags")
		_check(fields.auto_tags.has("arm") and fields.parent_id == parent, "automatic tags and remix parent")
		_check(fields.thumbnail_path == picture_request.url.get_slice("robot-thumbnails/", 1), "row points at the uploaded picture")
		_check(not fields.has("owner_id") and not fields.has("like_count") and not fields.has("hidden") and not fields.has("share_code"), "server-owned fields are not sent")
		_check(ProjectStore.valid(fields.project) and fields.project.source == document.source and fields.project.title == "Arm", "payload is the unchanged ssok-project v1 document")
	var reloaded: LibrarySession = LibrarySession.load_from(_session_path)
	_check(reloaded.user_id == USER and reloaded.refresh_token == "refresh-1" and reloaded.nickname == "robo", "identity and nickname kept on this device")

	# A rejected insert removes the orphaned picture.
	_requests.clear()
	_responses = [{"status": 200, "body": {}}, {"status": 400, "body": {"code": "P0001", "message": "ssok_daily_limit"}}, {"status": 200, "body": []}]
	var limited: Dictionary = await client.upload(document, "Arm", "robo", ["art"], picture)
	_check(not limited.ok and limited.error == LibraryRules.ERROR_DAILY, "server limit message shown")
	_check(_requests.size() == 3 and _requests[2].method == HTTPClient.METHOD_DELETE and _requests[2].url.contains("/storage/v1/object/robot-thumbnails/" + USER + "/"), "orphaned picture deleted")

	# Expired token refreshes instead of creating a new identity.
	session.expires_at = 0.0
	_requests.clear()
	_responses = [
		{"status": 200, "body": {"access_token": "token-2", "refresh_token": "refresh-2", "expires_in": 3600, "user": {"id": USER}}},
		{"status": 200, "body": [{"id": ROBOT, "thumbnail_path": USER + "/abcdefgh12345678.webp"}]},
		{"status": 200, "body": {}},
	]
	var removed: Dictionary = await client.remove({"id": ROBOT})
	_check(removed.ok, "owner delete succeeds")
	_check(_requests.size() == 3 and _requests[0].url.ends_with("grant_type=refresh_token"), "expired token refreshed")
	if _requests.size() == 3:
		_check(_requests[1].method == HTTPClient.METHOD_DELETE and _requests[1].url.contains("id=eq." + ROBOT), "delete by id")
		_check(_requests[2].url.ends_with("robot-thumbnails/" + USER + "/abcdefgh12345678.webp"), "own picture deleted with the robot")
	_requests.clear()
	_responses = [{"status": 200, "body": []}]
	_check(not (await client.remove({"id": ROBOT})).ok, "deleting someone else's robot reports failure")

	# Likes and reports.
	_requests.clear()
	_responses = [{"status": 409, "body": {"code": "23505"}}]
	_check((await client.set_like(ROBOT, true)).ok, "duplicate like is already liked")
	_check(JSON.parse_string(_requests[0].body.get_string_from_utf8()) == {"robot_id": ROBOT}, "like sends only the robot id")
	_requests.clear()
	_responses = [{"status": 204}]
	_check((await client.set_like(ROBOT, false)).ok and _requests[0].url.contains("user_id=eq." + USER), "unlike removes only my like")
	_responses = [{"status": 409, "body": {"code": "23505"}}]
	var reported: Dictionary = await client.report(ROBOT, "spam")
	_check(reported.ok and reported.get("duplicate", false), "second report is acknowledged, not repeated")
	_responses = [{"status": 200, "body": [{"robot_id": ROBOT}]}]
	_check((await client.liked([ROBOT, "bad"])).has(ROBOT), "liked state from my likes")

	# A revoked identity is replaced and the learner is told.
	session.expires_at = 0.0
	_responses = [
		{"status": 400, "body": {"error": "invalid_grant"}},
		{"status": 200, "body": {"access_token": "token-3", "refresh_token": "refresh-3", "expires_in": 3600, "user": {"id": "00000000-0000-4000-8000-0000000000bb"}}},
	]
	_check((await client.ensure_session()).is_empty() and client.identity_replaced, "lost identity replaced and reported")
	_responses = [{"status": 0}]
	session.forget_identity()
	_check((await client.ensure_session()) == LibraryRules.ERROR_NETWORK, "offline sign-in reports the network")
	client.queue_free()


func _check_thumbnails() -> void:
	var wide := Image.create(1600, 900, false, Image.FORMAT_RGBA8)
	wide.fill(Color(0.2, 0.4, 0.6))
	var card: Image = LibraryThumbnail.from_image(wide)
	_check(card != null and card.get_width() == 480 and card.get_height() == 270, "wide viewport scaled to a card")
	var tall := Image.create(600, 900, false, Image.FORMAT_RGB8)
	card = LibraryThumbnail.from_image(tall)
	_check(card != null and card.get_size() == Vector2i(480, 270), "tall viewport cropped to 16:9")
	_check(LibraryThumbnail.from_image(null) == null and LibraryThumbnail.from_image(Image.new()) == null, "empty capture rejected")
	var encoded: Dictionary = LibraryThumbnail.encode(LibraryThumbnail.from_image(wide))
	_check(not encoded.is_empty() and encoded.bytes.size() <= SupabaseLibrary.MAX_THUMBNAIL_BYTES, "encoded card fits the bucket limit")
	var texture: Texture2D = LibraryThumbnail.texture_from_bytes(encoded.get("bytes", PackedByteArray()))
	_check(texture != null and texture.get_width() == 480, "downloaded card decodes")
	_check(LibraryThumbnail.texture_from_bytes("<html>".to_utf8_buffer()) == null, "non-image download rejected")


func _mock(request: Dictionary) -> Dictionary:
	_requests.append(request)
	var response: Dictionary = _responses.pop_front() if not _responses.is_empty() else {"status": 500}
	if response.has("body") and not response.body is PackedByteArray:
		response = response.duplicate()
		response.body = JSON.stringify(response.body).to_utf8_buffer()
	return response


func _check(condition: bool, explanation: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL " + explanation)
