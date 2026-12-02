class_name LibrarySession
extends RefCounted

## Device-local library state: the anonymous Supabase identity, the learner's nickname and
## where local copies came from. It lives outside projects (like preferences) and is lost
## with the browser or app data; losing it loses delete rights for shared robots.
const PATH: String = "user://library_session.cfg"
const MAX_ORIGINS: int = 256

var path: String = PATH
var user_id: String = ""
var access_token: String = ""
var refresh_token: String = ""
var expires_at: float = 0.0
var nickname: String = ""
## local project id -> {robot_id, share_code, title, nickname}
var origins: Dictionary = {}


static func load_from(file_path: String = PATH) -> LibrarySession:
	var session := LibrarySession.new()
	session.path = file_path
	var file := ConfigFile.new()
	if file.load(file_path) != OK:
		return session
	session.user_id = str(file.get_value("auth", "user_id", ""))
	session.access_token = str(file.get_value("auth", "access_token", ""))
	session.refresh_token = str(file.get_value("auth", "refresh_token", ""))
	session.expires_at = float(file.get_value("auth", "expires_at", 0.0))
	session.nickname = str(file.get_value("profile", "nickname", "")).left(LibraryRules.NICKNAME_MAX)
	var stored: Variant = file.get_value("origins", "projects", {})
	if stored is Dictionary:
		for key: Variant in stored:
			var origin: Variant = stored[key]
			if key is String and origin is Dictionary and _valid_origin(origin):
				session.origins[key] = origin
	return session


func save() -> Error:
	var file := ConfigFile.new()
	file.set_value("auth", "user_id", user_id)
	file.set_value("auth", "access_token", access_token)
	file.set_value("auth", "refresh_token", refresh_token)
	file.set_value("auth", "expires_at", expires_at)
	file.set_value("profile", "nickname", nickname)
	file.set_value("origins", "projects", origins)
	return file.save(path)


func signed_in() -> bool:
	return not user_id.is_empty() and not refresh_token.is_empty()


func token_fresh(now: float = Time.get_unix_time_from_system()) -> bool:
	return not access_token.is_empty() and expires_at - 60.0 > now


## Accepts a GoTrue token response ({access_token, refresh_token, expires_in, user}).
func apply_tokens(body: Variant, now: float = Time.get_unix_time_from_system()) -> bool:
	if not body is Dictionary:
		return false
	var user: Variant = body.get("user")
	if not body.get("access_token") is String or not body.get("refresh_token") is String or not user is Dictionary or not user.get("id") is String:
		return false
	access_token = body.access_token
	refresh_token = body.refresh_token
	user_id = user.id
	expires_at = now + float(body.get("expires_in", 3600))
	return true


func forget_identity() -> void:
	user_id = ""
	access_token = ""
	refresh_token = ""
	expires_at = 0.0


func set_origin(project_id: String, robot: Dictionary) -> void:
	var origin: Dictionary = {"robot_id": str(robot.get("id", "")), "share_code": str(robot.get("share_code", "")),
		"title": str(robot.get("title", "")), "nickname": str(robot.get("nickname", ""))}
	if not _valid_origin(origin):
		return
	if origins.size() >= MAX_ORIGINS and not origins.has(project_id):
		origins.erase(origins.keys()[0])
	origins[project_id] = origin


static func _valid_origin(origin: Dictionary) -> bool:
	return str(origin.get("robot_id", "")).length() == 36 and ShareCode.is_valid(str(origin.get("share_code", "")))
