extends SceneTree

## Opt-in check against the configured Supabase project (ADR 0046). It signs in two
## anonymous users, uploads with a thumbnail, lists/searches/likes/reports, loads by code,
## checks that RLS refuses deleting someone else's robot or picture, and deletes everything
## it created through the owners' own delete path. It is not a *_check.gd suite on purpose:
## CI must never touch the network.
##
##   godot --headless --path . --script tools/library/live_check.gd -- --live [--card-url <base>]
##
## --card-url also fetches the deployed share-card page (<base>/r/<code>) for the test robot,
## once as Discordbot and once as a browser. --hold-file <path> writes A's share code to that
## file and waits (up to 15 minutes) until the file is deleted before cleaning up, so an outside
## browser check can open the robot.
##
## Leftovers it cannot remove: the anonymous auth users themselves (deleting users needs a
## secret key, which never belongs in the app).
var _checks: int = 0
var _failures: int = 0
var _created: Array[Dictionary] = []
var _owners: Dictionary = {}
var _tag: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--live"):
		print("library live_check: pass -- --live to contact the configured project")
		quit(2)
		return
	var config: LibraryConfig = LibraryConfig.from_settings()
	_check(config.enabled(), "project settings hold a usable URL and publishable key")
	if not config.enabled():
		_finish()
		return
	_tag = "zz-live-%s" % str(Time.get_unix_time_from_system()).sha256_text().left(6)
	var a: SupabaseLibrary = _client(config, "a")
	var b: SupabaseLibrary = _client(config, "b")
	var anon: SupabaseLibrary = _client(config, "anon")
	await _exercise(a, b, anon)
	await _cleanup()
	_finish()


func _client(config: LibraryConfig, name: String) -> SupabaseLibrary:
	var path: String = "user://library_live_%s_%d.cfg" % [name, OS.get_process_id()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var client := SupabaseLibrary.new(config, LibrarySession.load_from(path))
	client.name = "Live_" + name
	root.add_child(client)
	return client


func _picture(color: Color) -> Dictionary:
	var image := Image.create(LibraryThumbnail.WIDTH, LibraryThumbnail.HEIGHT, false, Image.FORMAT_RGB8)
	image.fill(color)
	image.fill_rect(Rect2i(160, 80, 160, 110), Color.WHITE)
	return LibraryThumbnail.encode(image)


func _exercise(a: SupabaseLibrary, b: SupabaseLibrary, anon: SupabaseLibrary) -> void:
	# Reading needs no identity.
	var listed: Dictionary = await anon.list({})
	_check(listed.ok, "anonymous visitor lists robots: " + str(listed.get("error", "")))
	_check(not anon.session.signed_in(), "browsing did not create an identity")

	# Server-side rules hold even when a client skips its own checks.
	_check((await a.ensure_session()).is_empty() and a.session.signed_in(), "anonymous sign-in A")
	var document: Dictionary = ProjectStore.document("Live test car", KitCarPreset.build(), "# live check\n")
	var raw: Dictionary = a.upload_fields(document, "Live", "tester", ["race"], a.session.user_id + "/abcdefgh12345678.webp")
	for case: Array in [["title", "f u c k bot", "ssok_banned_word"], ["nickname", "me@example.com", "ssok_personal_info"], ["title", "x".repeat(41), "ssok_title_invalid"]]:
		var fields: Dictionary = raw.duplicate(true)
		fields[case[0]] = case[1]
		fields.erase("thumbnail_path")
		var refused: Dictionary = await a.execute(a.insert_request(fields))
		_check(not refused.ok and str(refused.body).contains(case[2]), "server refuses %s: %s" % [case[2], str(refused.body).left(160)])

	# Upload with a thumbnail.
	var uploaded: Dictionary = await a.upload(document, "Live car " + _tag, "livetester", ["race", "free"], _picture(Color(0.2, 0.5, 0.8)))
	_check(uploaded.ok, "A uploads with a thumbnail: " + str(uploaded.get("error", "")))
	if not uploaded.ok:
		return
	var robot: Dictionary = uploaded.robot
	_remember(robot, a)
	var code: String = str(robot.get("share_code", ""))
	_check(ShareCode.is_valid(code), "server issued a share code " + code)
	_check(robot.get("owner_id") == a.session.user_id and int(robot.get("like_count", -1)) == 0, "owner and counters set by the server")
	_check(robot.get("auto_tags", []).has("wheeled") and robot.get("user_tags", []) == ["free", "race"], "tags stored: " + str(robot.get("auto_tags")) + str(robot.get("user_tags")))

	# List, search, tag filter, code lookup, thumbnail.
	var newest: Dictionary = await anon.list({"sort": "newest"})
	_check(_has(newest.rows, robot.id), "new robot appears in the newest list")
	var searched: Dictionary = await anon.list({"query": _tag})
	_check(searched.ok and searched.rows.size() == 1 and _has(searched.rows, robot.id), "search by title finds exactly it")
	var by_nick: Dictionary = await anon.list({"query": "livetester"})
	_check(_has(by_nick.rows, robot.id), "search by nickname finds it")
	var tagged: Dictionary = await anon.list({"tag": "free", "query": _tag})
	var other_tag: Dictionary = await anon.list({"tag": "dance", "query": _tag})
	_check(_has(tagged.rows, robot.id) and not _has(other_tag.rows, robot.id), "tag filter")
	var popular: Dictionary = await anon.list({"sort": "popular"})
	_check(popular.ok, "popular order query accepted")
	var found: Dictionary = await anon.find_code(code.to_lower().replace("-", " "))
	_check(found.ok and found.robot.get("id") == robot.id, "load by typed code")
	var record: Dictionary = ProjectStore.parse(JSON.stringify(found.robot.get("project", {})))
	_check(not record.is_empty() and record.source == document.source, "downloaded project validates and keeps the code")
	var texture: Texture2D = await anon.thumbnail(str(robot.get("thumbnail_path", "")))
	_check(texture != null and texture.get_width() == LibraryThumbnail.WIDTH, "public thumbnail downloads and decodes")

	# Likes: one per user.
	_check((await b.ensure_session()).is_empty() and b.session.user_id != a.session.user_id, "anonymous sign-in B is a different user")
	_check((await b.set_like(robot.id, true)).ok, "B likes")
	_check((await b.set_like(robot.id, true)).ok, "second like is already liked (no double count)")
	var after_like: Dictionary = await anon.detail(robot.id)
	_check(int(after_like.robot.get("like_count", -1)) == 1, "like counted once: " + str(after_like.robot.get("like_count")))
	_check((await b.liked([robot.id])).has(robot.id), "B sees its like")
	_check(not (await a.liked([robot.id])).has(robot.id), "A does not see B's like as its own")
	_check((await b.set_like(robot.id, false)).ok, "B removes the like")
	var after_unlike: Dictionary = await anon.detail(robot.id)
	_check(int(after_unlike.robot.get("like_count", -1)) == 0, "unlike decrements")

	# Reports: one per user; one report stays below the hide threshold.
	var report: Dictionary = await b.report(robot.id, "spam")
	_check(report.ok and not report.get("duplicate", false), "B reports once")
	var again: Dictionary = await b.report(robot.id, "other")
	_check(again.ok and again.get("duplicate", false), "second report from B is a duplicate")
	_check(not (await anon.detail(robot.id)).robot.is_empty(), "one report does not hide the robot")

	# Remix lineage.
	var remix: Dictionary = await b.upload(record, "Live remix " + _tag, "livetester2", ["dance"], _picture(Color(0.8, 0.4, 0.2)), robot.id)
	_check(remix.ok and remix.robot.get("parent_id") == robot.id, "B uploads a remix with parent_id: " + str(remix.get("error", "")))
	if remix.ok:
		_remember(remix.robot, b)
		var lineage: Dictionary = await anon.remixes(robot.id)
		_check(_has(lineage.rows, remix.robot.id), "parent lists the remix")
		var child: Dictionary = await anon.detail(remix.robot.id)
		_check(child.robot.get("parent", {}).get("id") == robot.id, "remix detail embeds its parent")

	# RLS: B cannot delete A's robot or picture.
	var refused_delete: Dictionary = await b.remove(robot)
	_check(not refused_delete.ok, "B cannot delete A's robot")
	_check(not (await anon.detail(robot.id)).robot.is_empty(), "A's robot still exists after B's attempt")
	var path: String = str(robot.get("thumbnail_path", ""))
	await b.execute(b.thumbnail_delete_request(path))
	anon._thumbnails.clear()
	_check(await anon.thumbnail(path) != null, "B cannot delete A's picture")
	var mine: Dictionary = await a.mine()
	_check(_has(mine.rows, robot.id), "A sees its robot under My robots")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var card_index: int = args.find("--card-url")
	if card_index >= 0 and card_index + 1 < args.size():
		await _check_card(args[card_index + 1].trim_suffix("/"), robot, a)
	var hold_index: int = args.find("--hold-file")
	if hold_index >= 0 and hold_index + 1 < args.size():
		var hold: String = args[hold_index + 1]
		var file: FileAccess = FileAccess.open(hold, FileAccess.WRITE)
		file.store_string(str(robot.share_code))
		file.close()
		print("     holding ", robot.share_code, " until ", hold, " is removed")
		var deadline: int = Time.get_ticks_msec() + 15 * 60 * 1000
		while FileAccess.file_exists(hold) and Time.get_ticks_msec() < deadline:
			await create_timer(2.0).timeout
		DirAccess.remove_absolute(hold)


func _check_card(base: String, robot: Dictionary, client: SupabaseLibrary) -> void:
	var url: String = "%s/r/%s" % [base, robot.share_code]
	var bot: Dictionary = await _fetch(url, "Mozilla/5.0 (compatible; Discordbot/2.0; +https://discordapp.com)")
	var html: String = bot.body.get_string_from_utf8()
	var image: String = client.config.thumbnail_url(str(robot.thumbnail_path))
	_check(bot.status == 200 and bot.headers.contains("content-type: text/html"), "card page is text/html for Discordbot (%d)" % bot.status)
	_check(html.contains('property="og:title" content="%s · ssok"' % robot.title) and html.contains('content="%s"' % image) and html.contains("summary_large_image"), "card has the title and the real thumbnail URL")
	_check(html.contains(str(robot.nickname)), "card names the nickname")
	print("     card page ", url)
	var visit: Dictionary = await _fetch(url, "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36")
	_check(visit.status == 302 and visit.headers.contains("location: https://bum-boo.github.io/ssok/?r=" + robot.share_code.to_lower()) or visit.headers.contains("location: https://bum-boo.github.io/ssok/?r=" + robot.share_code), "browser is redirected to the web build: %d %s" % [visit.status, visit.headers.left(400)])


func _fetch(url: String, agent: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.max_redirects = 0
	http.accept_gzip = false
	http.timeout = 20.0
	root.add_child(http)
	if http.request(url, PackedStringArray(["User-Agent: " + agent])) != OK:
		http.queue_free()
		return {"status": 0, "headers": "", "body": PackedByteArray()}
	var result: Array = await http.request_completed
	http.queue_free()
	return {"status": int(result[1]), "headers": "
".join(result[2]).to_lower(), "body": result[3]}


func _cleanup() -> void:
	# Owners delete their own rows; children first so the parent link is not needed.
	_created.reverse()
	var anon_check: SupabaseLibrary = null
	for entry: Dictionary in _created:
		var owner: SupabaseLibrary = _owners[entry.id]
		anon_check = owner
		var removed: Dictionary = await owner.remove(entry)
		_check(removed.ok, "owner deletes %s: %s" % [entry.get("share_code", ""), str(removed.get("error", ""))])
		owner._thumbnails.clear()
		var gone: Dictionary = await owner.detail(str(entry.id))
		_check(gone.ok and gone.robot.is_empty(), "row is gone " + str(entry.get("share_code", "")))
		var path: String = str(entry.get("thumbnail_path", ""))
		print("     created picture ", path)
		# The public URL can be served from the CDN cache for up to max-age; ask storage itself.
		var folder: String = path.get_base_dir()
		var listing: Dictionary = await owner.execute(owner._request(HTTPClient.METHOD_POST,
			"%s/storage/v1/object/list/%s" % [owner.config.supabase_url, SupabaseLibrary.BUCKET],
			owner._headers(true, ["Content-Type: application/json"]),
			JSON.stringify({"prefix": folder, "limit": 100}).to_utf8_buffer()))
		var names: Array = []
		if listing.body is Array:
			for item: Variant in listing.body:
				if item is Dictionary:
					names.append(str(item.get("name", "")))
		_check(listing.ok and not names.has(path.get_file()), "picture is gone from storage: %s %s" % [str(listing.status), str(names)])
		var fresh: Dictionary = await owner.execute(owner._request(HTTPClient.METHOD_GET, owner.config.thumbnail_url(path) + "?v=" + str(Time.get_ticks_usec()), PackedStringArray()))
		_check(not fresh.ok, "uncached public URL no longer serves it (status %d)" % int(fresh.get("status", 0)))
		var by_code: Dictionary = await owner.find_code(str(entry.get("share_code", "")))
		_check(by_code.robot.is_empty(), "code no longer resolves")
	for child: Node in root.get_children():
		if child is SupabaseLibrary:
			DirAccess.remove_absolute(ProjectSettings.globalize_path((child as SupabaseLibrary).session.path))


func _remember(robot: Dictionary, owner: SupabaseLibrary) -> void:
	_created.append(robot)
	_owners[robot.id] = owner


func _has(rows: Array, id: Variant) -> bool:
	return rows.any(func(row: Dictionary) -> bool: return row.get("id") == id)


func _finish() -> void:
	print("library live_check: %d checks, %d failures, %d robots created" % [_checks, _failures, _created.size()])
	quit(1 if _failures else 0)


func _check(condition: bool, explanation: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL " + explanation)
	else:
		print("ok  ", explanation)
