class_name SupabaseLibrary
extends Node

## Client for the public robot library (ADR 0046): Supabase REST, Storage and anonymous
## Auth over plain HTTPRequest, so it runs in the no-threads Web export. Request builders
## are pure; `transport` can replace the network in tests. Nothing here contacts the
## server until a learner opens the library or shares, likes or reports a robot.
const BUCKET: String = LibraryConfig.THUMBNAIL_BUCKET
const PAGE_SIZE: int = 24
const LIST_COLUMNS: String = "id,share_code,title,nickname,auto_tags,user_tags,like_count,created_at,thumbnail_path,parent_id,owner_id"
const DETAIL_COLUMNS: String = LIST_COLUMNS + ",project,parent:parent_id(id,share_code,title,nickname)"
const REPORT_REASONS: Array[String] = ["inappropriate", "personal_info", "spam", "other"]
const TIMEOUT_SECONDS: float = 20.0
const MAX_THUMBNAIL_BYTES: int = 262144
const _UUID: String = "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$"

var config: LibraryConfig
var session: LibrarySession
## Optional replacement for the network: func(request: Dictionary) -> {status, body: PackedByteArray}.
var transport: Callable = Callable()
## Set when an expired identity had to be replaced; robots shared before can no longer be deleted here.
var identity_replaced: bool = false
var _thumbnails: Dictionary = {}
var _uuid: RegEx = RegEx.create_from_string(_UUID)


func _init(library_config: LibraryConfig = null, library_session: LibrarySession = null) -> void:
	config = library_config if library_config != null else LibraryConfig.from_project()
	session = library_session if library_session != null else LibrarySession.load_from()


func enabled() -> bool:
	return config != null and config.enabled()


func valid_id(id: String) -> bool:
	return _uuid.search(id) != null


# ---------------------------------------------------------------------------
# Request builders: {method, url, headers, body}
# ---------------------------------------------------------------------------

func _request(method: int, url: String, headers: PackedStringArray, body: PackedByteArray = PackedByteArray()) -> Dictionary:
	return {"method": method, "url": url, "headers": headers, "body": body}


## Reads use the learner's token when one exists, otherwise the public anon key.
func _headers(user_token: bool = false, extra: Array[String] = []) -> PackedStringArray:
	var bearer: String = session.access_token if (user_token or session.token_fresh()) and not session.access_token.is_empty() else config.anon_key
	var headers := PackedStringArray(["apikey: " + config.anon_key, "Authorization: Bearer " + bearer, "Accept: application/json"])
	headers.append_array(PackedStringArray(extra))
	return headers


func _json_body(value: Variant) -> PackedByteArray:
	return JSON.stringify(value).to_utf8_buffer()


func _rest(table: String, query: Array[String]) -> String:
	return "%s/rest/v1/%s?%s" % [config.supabase_url, table, "&".join(PackedStringArray(query))]


func list_request(options: Dictionary = {}) -> Dictionary:
	var query: Array[String] = ["select=" + LIST_COLUMNS.uri_encode(), "hidden=is.false"]
	query.append("order=" + ("like_count.desc,created_at.desc" if options.get("sort", "newest") == "popular" else "created_at.desc,id.desc").uri_encode())
	var tag: String = str(options.get("tag", ""))
	if RobotTags.AUTO.has(tag) or RobotTags.USER.has(tag):
		query.append("tags=" + ("cs.{%s}" % tag).uri_encode())
	var text: String = LibraryRules.sanitize_query(str(options.get("query", "")))
	if not text.is_empty():
		query.append("or=" + ("(title.ilike.*%s*,nickname.ilike.*%s*)" % [text, text]).uri_encode())
	query.append("limit=%d" % clampi(int(options.get("limit", PAGE_SIZE)), 1, 50))
	query.append("offset=%d" % maxi(0, int(options.get("offset", 0))))
	return _request(HTTPClient.METHOD_GET, _rest("robots", query), _headers())


func code_request(code: String) -> Dictionary:
	var normalized: String = ShareCode.normalize(code)
	if normalized.is_empty():
		return {}
	return _request(HTTPClient.METHOD_GET, _rest("robots", ["select=" + DETAIL_COLUMNS.uri_encode(), "share_code=eq." + normalized, "hidden=is.false", "limit=1"]), _headers())


func detail_request(id: String) -> Dictionary:
	if not valid_id(id):
		return {}
	return _request(HTTPClient.METHOD_GET, _rest("robots", ["select=" + DETAIL_COLUMNS.uri_encode(), "id=eq." + id, "limit=1"]), _headers())


func remixes_request(id: String) -> Dictionary:
	if not valid_id(id):
		return {}
	return _request(HTTPClient.METHOD_GET, _rest("robots", ["select=" + "id,share_code,title,nickname,created_at".uri_encode(), "parent_id=eq." + id, "hidden=is.false", "order=" + "created_at.desc".uri_encode(), "limit=20"]), _headers())


func mine_request() -> Dictionary:
	if not valid_id(session.user_id):
		return {}
	return _request(HTTPClient.METHOD_GET, _rest("robots", ["select=" + (LIST_COLUMNS + ",hidden").uri_encode(), "owner_id=eq." + session.user_id, "order=" + "created_at.desc".uri_encode(), "limit=50"]), _headers(true))


func liked_request(ids: Array) -> Dictionary:
	var valid: PackedStringArray = PackedStringArray()
	for id: Variant in ids:
		if id is String and valid_id(id):
			valid.append(id)
	if valid.is_empty() or not valid_id(session.user_id):
		return {}
	return _request(HTTPClient.METHOD_GET, _rest("robot_likes", ["select=robot_id", "user_id=eq." + session.user_id, "robot_id=" + ("in.(%s)" % ",".join(valid)).uri_encode()]), _headers(true))


func signup_request() -> Dictionary:
	# Anonymous sign-in: a sign-up without e-mail or phone (must be enabled in the dashboard).
	return _request(HTTPClient.METHOD_POST, config.supabase_url + "/auth/v1/signup",
		PackedStringArray(["apikey: " + config.anon_key, "Content-Type: application/json", "Accept: application/json"]), _json_body({"data": {}}))


func refresh_request() -> Dictionary:
	return _request(HTTPClient.METHOD_POST, config.supabase_url + "/auth/v1/token?grant_type=refresh_token",
		PackedStringArray(["apikey: " + config.anon_key, "Content-Type: application/json", "Accept: application/json"]), _json_body({"refresh_token": session.refresh_token}))


func thumbnail_upload_request(path: String, bytes: PackedByteArray, mime: String) -> Dictionary:
	return _request(HTTPClient.METHOD_POST, "%s/storage/v1/object/%s/%s" % [config.supabase_url, BUCKET, path],
		_headers(true, ["Content-Type: " + mime, "x-upsert: false", "Cache-Control: max-age=3600"]), bytes)


func thumbnail_delete_request(path: String) -> Dictionary:
	return _request(HTTPClient.METHOD_DELETE, "%s/storage/v1/object/%s/%s" % [config.supabase_url, BUCKET, path], _headers(true))


func insert_request(fields: Dictionary) -> Dictionary:
	return _request(HTTPClient.METHOD_POST, _rest("robots", ["select=" + LIST_COLUMNS.uri_encode()]),
		_headers(true, ["Content-Type: application/json", "Prefer: return=representation"]), _json_body(fields))


func delete_request(id: String) -> Dictionary:
	if not valid_id(id):
		return {}
	return _request(HTTPClient.METHOD_DELETE, _rest("robots", ["id=eq." + id, "select=id,thumbnail_path"]),
		_headers(true, ["Prefer: return=representation"]))


func like_request(id: String, liked: bool) -> Dictionary:
	if not valid_id(id):
		return {}
	if liked:
		return _request(HTTPClient.METHOD_POST, _rest("robot_likes", []), _headers(true, ["Content-Type: application/json", "Prefer: return=minimal"]), _json_body({"robot_id": id}))
	return _request(HTTPClient.METHOD_DELETE, _rest("robot_likes", ["robot_id=eq." + id, "user_id=eq." + session.user_id]), _headers(true))


func report_request(id: String, reason: String) -> Dictionary:
	if not valid_id(id) or not REPORT_REASONS.has(reason):
		return {}
	return _request(HTTPClient.METHOD_POST, _rest("robot_reports", []), _headers(true, ["Content-Type: application/json", "Prefer: return=minimal"]), _json_body({"robot_id": id, "reason": reason}))


## Builds the insert payload; returns {"error": source} when a client rule fails.
func upload_fields(document: Dictionary, title: String, nickname: String, user_tags: Array, thumbnail_path: String, parent_id: String = "") -> Dictionary:
	for problem: String in [LibraryRules.check_title(title), LibraryRules.check_nickname(nickname)]:
		if not problem.is_empty():
			return {"error": problem}
	if not RobotTags.valid_user_tags(user_tags):
		return {"error": LibraryRules.ERROR_TAGS}
	# Rebuild from the validated graph: a parsed copy carries 1.0 where the server expects 1.
	var graph: ConnectionGraph = ProjectStore.graph_from(document) if ProjectStore.valid(document) else null
	var record: Dictionary = ProjectStore.document(title.strip_edges(), graph, str(document.get("source", ""))) if graph != null else {}
	if record.is_empty():
		return {"error": LibraryRules.ERROR_PROJECT}
	var text: String = ProjectStore.serialize(record)
	if text.is_empty() or record.graph.get("parts", []).is_empty() or text.to_utf8_buffer().size() > ProjectStore.MAX_BYTES:
		return {"error": LibraryRules.ERROR_PROJECT}
	var tags: Array[String] = []
	for tag: Variant in user_tags:
		tags.append(str(tag))
	var fields: Dictionary = {"title": title.strip_edges(), "nickname": nickname.strip_edges(), "project": record,
		"auto_tags": RobotTags.auto_tags(record.graph), "user_tags": tags, "thumbnail_path": thumbnail_path}
	if valid_id(parent_id):
		fields["parent_id"] = parent_id
	return fields


# ---------------------------------------------------------------------------
# Operations (coroutines). Each returns {ok, status, body, error}.
# ---------------------------------------------------------------------------

func execute(request: Dictionary) -> Dictionary:
	if request.is_empty():
		return {"ok": false, "status": 400, "body": null, "error": LibraryRules.ERROR_GENERIC}
	var response: Dictionary = {}
	if transport.is_valid():
		response = await transport.call(request)
	else:
		response = await _http(request)
	var status: int = int(response.get("status", 0))
	var bytes: PackedByteArray = response.get("body", PackedByteArray())
	var body: Variant = null
	if not bytes.is_empty() and (bytes[0] == 0x7b or bytes[0] == 0x5b):
		body = JSON.parse_string(bytes.get_string_from_utf8())
	var ok: bool = status >= 200 and status < 300
	return {"ok": ok, "status": status, "body": body, "bytes": bytes, "error": "" if ok else LibraryRules.error_text(status, body)}


func _http(request: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SECONDS
	# On the Web the browser already decompresses fetch bodies; Godot would gunzip them again
	# and fail (stream_peer_gzip), so never ask for compressed responses.
	http.accept_gzip = false
	add_child(http)
	if http.request_raw(request.url, request.headers, request.method, request.body) != OK:
		http.queue_free()
		return {"status": 0}
	var result: Array = await http.request_completed
	http.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0}
	return {"status": int(result[1]), "body": result[3]}


## Signs in anonymously on first use and refreshes an expired token. Returns "" or an error.
func ensure_session() -> String:
	if session.token_fresh():
		return ""
	if session.signed_in():
		var refreshed: Dictionary = await execute(refresh_request())
		if refreshed.ok and session.apply_tokens(refreshed.body):
			session.save()
			return ""
		if refreshed.status == 0 or refreshed.status >= 500 or refreshed.status == 429:
			return refreshed.error
		# The stored identity is gone for good; continue with a new one and say so.
		session.forget_identity()
		identity_replaced = true
	var created: Dictionary = await execute(signup_request())
	if not created.ok or not session.apply_tokens(created.body):
		return LibraryRules.ERROR_AUTH if created.status != 0 else LibraryRules.ERROR_NETWORK
	session.save()
	return ""


func list(options: Dictionary = {}) -> Dictionary:
	var response: Dictionary = await execute(list_request(options))
	response["rows"] = _rows(response)
	return response


func find_code(code: String) -> Dictionary:
	var response: Dictionary = await execute(code_request(code))
	var rows: Array = _rows(response)
	response["robot"] = rows[0] if rows.size() == 1 else {}
	return response


func detail(id: String) -> Dictionary:
	var response: Dictionary = await execute(detail_request(id))
	var rows: Array = _rows(response)
	response["robot"] = rows[0] if rows.size() == 1 else {}
	return response


func remixes(id: String) -> Dictionary:
	var response: Dictionary = await execute(remixes_request(id))
	response["rows"] = _rows(response)
	return response


## Only reads with an existing identity; opening the library never creates one.
func mine() -> Dictionary:
	if not session.signed_in():
		return {"ok": true, "rows": [], "error": ""}
	var problem: String = await ensure_session()
	if not problem.is_empty():
		return {"ok": false, "rows": [], "error": problem}
	var response: Dictionary = await execute(mine_request())
	response["rows"] = _rows(response)
	return response


func liked(ids: Array) -> Dictionary:
	if not session.signed_in() or ids.is_empty():
		return {}
	if not (await ensure_session()).is_empty():
		return {}
	var response: Dictionary = await execute(liked_request(ids))
	var result: Dictionary = {}
	for row: Variant in _rows(response):
		if row is Dictionary:
			result[str(row.get("robot_id", ""))] = true
	return result


## thumbnail: {bytes, mime, extension}. Returns {ok, robot, error}.
func upload(document: Dictionary, title: String, nickname: String, user_tags: Array, thumbnail: Dictionary, parent_id: String = "") -> Dictionary:
	var bytes: PackedByteArray = thumbnail.get("bytes", PackedByteArray())
	if bytes.is_empty() or bytes.size() > MAX_THUMBNAIL_BYTES:
		return {"ok": false, "error": "Take a picture of your robot first."}
	var check: Dictionary = upload_fields(document, title, nickname, user_tags, "00000000-0000-4000-8000-000000000000/check0000.webp", parent_id)
	if check.has("error"):
		return {"ok": false, "error": check.error}
	var problem: String = await ensure_session()
	if not problem.is_empty():
		return {"ok": false, "error": problem}
	var path: String = "%s/%s.%s" % [session.user_id, (session.user_id + str(Time.get_ticks_usec()) + str(randi())).sha256_text().left(24), thumbnail.get("extension", "webp")]
	var stored: Dictionary = await execute(thumbnail_upload_request(path, bytes, thumbnail.get("mime", "image/webp")))
	if not stored.ok:
		return {"ok": false, "error": stored.error}
	var fields: Dictionary = upload_fields(document, title, nickname, user_tags, path, parent_id)
	var inserted: Dictionary = await execute(insert_request(fields))
	var rows: Array = _rows(inserted)
	if not inserted.ok or rows.size() != 1:
		# Do not leave an orphaned picture behind a rejected upload.
		await execute(thumbnail_delete_request(path))
		return {"ok": false, "error": inserted.error if not inserted.ok else LibraryRules.ERROR_GENERIC}
	session.nickname = nickname.strip_edges()
	session.save()
	return {"ok": true, "robot": rows[0], "error": ""}


func remove(robot: Dictionary) -> Dictionary:
	var problem: String = await ensure_session()
	if not problem.is_empty():
		return {"ok": false, "error": problem}
	var response: Dictionary = await execute(delete_request(str(robot.get("id", ""))))
	var rows: Array = _rows(response)
	if not response.ok or rows.size() != 1:
		return {"ok": false, "error": response.error if not response.ok else "This robot was shared with a library ID this device no longer has, so it cannot be deleted here."}
	var path: Variant = rows[0].get("thumbnail_path")
	if path is String and path.begins_with(session.user_id + "/"):
		await execute(thumbnail_delete_request(path))
	return {"ok": true, "error": ""}


func set_like(id: String, liked: bool) -> Dictionary:
	var problem: String = await ensure_session()
	if not problem.is_empty():
		return {"ok": false, "error": problem}
	var response: Dictionary = await execute(like_request(id, liked))
	# A duplicate like means the state already matches.
	if response.status == 409:
		response.ok = true
		response.error = ""
	return response


func report(id: String, reason: String) -> Dictionary:
	var problem: String = await ensure_session()
	if not problem.is_empty():
		return {"ok": false, "error": problem}
	var response: Dictionary = await execute(report_request(id, reason))
	if response.status == 409:
		return {"ok": true, "duplicate": true, "error": ""}
	return response


func thumbnail(path: String) -> Texture2D:
	if path.is_empty() or path.contains(".."):
		return null
	if _thumbnails.has(path):
		return _thumbnails[path]
	var response: Dictionary = await execute(_request(HTTPClient.METHOD_GET, config.thumbnail_url(path), PackedStringArray()))
	var texture: Texture2D = null
	if response.ok:
		texture = LibraryThumbnail.texture_from_bytes(response.bytes)
	if texture != null:
		if _thumbnails.size() > 200:
			_thumbnails.clear()
		_thumbnails[path] = texture
	return texture


static func _rows(response: Dictionary) -> Array:
	var body: Variant = response.get("body")
	if not response.get("ok", false) or not body is Array:
		return []
	return body.filter(func(row: Variant) -> bool: return row is Dictionary)
