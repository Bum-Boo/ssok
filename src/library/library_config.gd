class_name LibraryConfig
extends RefCounted

## Where the optional public robot library lives (ADR 0046). The app stays offline unless
## both the project URL and the public anon key are set in Project Settings. Only the
## anon/publishable key belongs here; a service or secret key disables the feature.
## Test scripts, CI browser routes and SSOK_LIBRARY=off also keep it offline.
const URL_SETTING: String = "ssok/library/supabase_url"
const KEY_SETTING: String = "ssok/library/anon_key"
const APP_SETTING: String = "ssok/library/web_app_url"
const LINK_SETTING: String = "ssok/library/share_link_base"
const DEFAULT_APP_URL: String = "https://bum-boo.github.io/ssok/"
## Lives here so the title can read share links without compiling the library client.
const THUMBNAIL_BUCKET: String = "robot-thumbnails"

var supabase_url: String = ""
var anon_key: String = ""
var web_app_url: String = DEFAULT_APP_URL
## Prefix for copied links; "{code}" is replaced, otherwise the code is appended.
## Empty links straight to the web build (`?r=CODE`), which works but shows no preview card.
var share_link_base: String = ""
## Set when this run must not contact the library (see offline_requested()).
var offline: bool = false


## The configuration the app uses: the project settings, unless this run must stay offline.
static func from_project() -> LibraryConfig:
	var config: LibraryConfig = from_settings()
	config.offline = offline_requested()
	return config


## Test scripts and CI browser routes never touch the network, even in a configured build.
static func offline_requested() -> bool:
	if OS.get_environment("SSOK_LIBRARY").to_lower() == "off":
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("(() => { const q = new URLSearchParams(window.location.search); return q.has('ssok_verify') || q.has('ssok_workshop') || q.get('ssok_library') === '0'; })()", true))
	return OS.get_cmdline_args().has("--script")


## The stored settings without the offline rule (for the opt-in live check).
static func from_settings() -> LibraryConfig:
	return create(str(ProjectSettings.get_setting(URL_SETTING, "")), str(ProjectSettings.get_setting(KEY_SETTING, "")),
		str(ProjectSettings.get_setting(APP_SETTING, DEFAULT_APP_URL)), str(ProjectSettings.get_setting(LINK_SETTING, "")))


static func create(url: String, key: String, app_url: String = DEFAULT_APP_URL, link_base: String = "") -> LibraryConfig:
	var config := LibraryConfig.new()
	config.supabase_url = url.strip_edges().trim_suffix("/")
	config.anon_key = key.strip_edges()
	config.web_app_url = app_url.strip_edges() if not app_url.strip_edges().is_empty() else DEFAULT_APP_URL
	config.share_link_base = link_base.strip_edges()
	return config


func enabled() -> bool:
	return not offline and supabase_url.begins_with("https://") and supabase_url.length() > 8 and not anon_key.is_empty() and not is_secret_key(anon_key)


## A key that grants more than public access must never ship in a client.
static func is_secret_key(key: String) -> bool:
	if key.begins_with("sb_secret_"):
		return true
	var pieces: PackedStringArray = key.split(".")
	if pieces.size() != 3:
		return false
	var payload: String = pieces[1].replace("-", "+").replace("_", "/")
	while payload.length() % 4 != 0:
		payload += "="
	var claims: Variant = JSON.parse_string(Marshalls.base64_to_utf8(payload))
	return claims is Dictionary and str(claims.get("role", "")) == "service_role"


func share_link(code: String) -> String:
	if share_link_base.is_empty():
		var separator: String = "&" if web_app_url.contains("?") else "?"
		return web_app_url + separator + "r=" + code
	return share_link_base.replace("{code}", code) if share_link_base.contains("{code}") else share_link_base + code


func thumbnail_url(path: String) -> String:
	return "%s/storage/v1/object/public/%s/%s" % [supabase_url, THUMBNAIL_BUCKET, path.uri_encode().replace("%2F", "/")]
