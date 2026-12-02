class_name LibraryConfig
extends RefCounted

## Where the optional public robot library lives (ADR 0046). The app stays offline unless
## both the project URL and the public anon key are set in Project Settings. Only the
## anon/publishable key belongs here; a service or secret key disables the feature.
const URL_SETTING: String = "ssok/library/supabase_url"
const KEY_SETTING: String = "ssok/library/anon_key"
const APP_SETTING: String = "ssok/library/web_app_url"
const LINK_SETTING: String = "ssok/library/share_link_base"
const DEFAULT_APP_URL: String = "https://bum-boo.github.io/ssok/"

var supabase_url: String = ""
var anon_key: String = ""
var web_app_url: String = DEFAULT_APP_URL
## Prefix for copied links; "{code}" is replaced, otherwise the code is appended.
## Empty means the share-link Edge Function on the project URL.
var share_link_base: String = ""


static func from_project() -> LibraryConfig:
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
	return supabase_url.begins_with("https://") and supabase_url.length() > 8 and not anon_key.is_empty() and not is_secret_key(anon_key)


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
	var base: String = share_link_base
	if base.is_empty():
		base = supabase_url + "/functions/v1/robot?c="
	return base.replace("{code}", code) if base.contains("{code}") else base + code


func thumbnail_url(path: String) -> String:
	return "%s/storage/v1/object/public/%s/%s" % [supabase_url, SupabaseLibrary.BUCKET, path.uri_encode().replace("%2F", "/")]
