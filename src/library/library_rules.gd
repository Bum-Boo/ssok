class_name LibraryRules
extends RefCounted

## Client-side copies of the library's upload rules for immediate feedback. The database
## triggers repeat every check; these never replace them.
const TITLE_MAX: int = 40
const NICKNAME_MAX: int = 20
const QUERY_MAX: int = 40
const WORDS_PATH: String = "res://assets/policies/library_banned_words.json"

const ERROR_TITLE: String = "Give your robot a title of 1-40 characters."
const ERROR_NICKNAME: String = "Choose a nickname of 1-20 characters."
const ERROR_WORDS: String = "Please choose different words. Titles and nicknames are shown to everyone."
const ERROR_PERSONAL: String = "Leave out e-mail addresses and phone numbers."
const ERROR_PROJECT: String = "This robot cannot be shared: the project is empty, invalid or too large."
const ERROR_TAGS: String = "Pick 1-3 tags."
const ERROR_DAILY: String = "You reached today's sharing limit. Try again tomorrow."
const ERROR_NETWORK: String = "Could not reach the robot library. Check your connection and try again."
const ERROR_BUSY: String = "The robot library is busy. Try again in a moment."
const ERROR_AUTH: String = "Could not start your anonymous library ID. Try again later."
const ERROR_GENERIC: String = "The robot library could not do that. Try again later."

static var _words: PackedStringArray = PackedStringArray()


static func banned_words() -> PackedStringArray:
	if _words.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH))
		if data is Dictionary and data.get("words") is Array:
			for word: Variant in data.words:
				if word is String and not word.is_empty():
					_words.append(word.to_lower())
	return _words


## Matches the server's library_normalize: lower case without spaces or ASCII punctuation.
static func normalize(text: String) -> String:
	var compact: String = ""
	for character: String in text.to_lower():
		var code: int = character.unicode_at(0)
		if code <= 32 or (code >= 33 and code <= 47) or (code >= 58 and code <= 64) or (code >= 91 and code <= 96) or (code >= 123 and code <= 126) or code == 0x3000:
			continue
		compact += character
	return compact


static func has_banned_word(text: String) -> bool:
	var compact: String = normalize(text)
	for word: String in banned_words():
		if compact.contains(word):
			return true
	return false


static func has_personal_info(text: String) -> bool:
	if text.contains("@"):
		return true
	var digits: int = 0
	for character: String in text:
		if character in [" ", ".", "(", ")", "+", "-", "\t"]:
			continue
		digits = digits + 1 if character.unicode_at(0) >= 48 and character.unicode_at(0) <= 57 else 0
		if digits >= 9:
			return true
	return false


## Returns an English error source to translate, or "" when the title is acceptable.
static func check_title(title: String) -> String:
	var value: String = title.strip_edges()
	if value.is_empty() or value.length() > TITLE_MAX:
		return ERROR_TITLE
	return _check_words(value)


static func check_nickname(nickname: String) -> String:
	var value: String = nickname.strip_edges()
	if value.is_empty() or value.length() > NICKNAME_MAX:
		return ERROR_NICKNAME
	return _check_words(value)


static func _check_words(value: String) -> String:
	if has_banned_word(value):
		return ERROR_WORDS
	if has_personal_info(value):
		return ERROR_PERSONAL
	return ""


## Search text goes into a PostgREST filter; keep letters, digits and spaces only.
static func sanitize_query(text: String) -> String:
	var kept: String = ""
	for character: String in text.strip_edges():
		var code: int = character.unicode_at(0)
		if code < 32 or character in [",", "(", ")", "\"", "'", "*", "\\", ":", "%", "_", ".", "&", "=", "?", "#", "+", "/", "{", "}", "[", "]", "<", ">", ";"]:
			continue
		kept += character
	return kept.strip_edges().left(QUERY_MAX)


## Map a failed response to a learner-facing English source string.
static func error_text(status: int, body: Variant) -> String:
	var message: String = ""
	var code: String = ""
	if body is Dictionary:
		message = str(body.get("message", body.get("msg", body.get("error_description", body.get("error", "")))))
		code = str(body.get("code", ""))
	for key: String in ["ssok_title_invalid", "ssok_nickname_invalid", "ssok_banned_word", "ssok_personal_info", "ssok_project_invalid", "ssok_project_too_large", "ssok_source_too_large", "ssok_daily_limit", "ssok_thumbnail_invalid", "ssok_auth_required"]:
		if message.contains(key):
			return {
				"ssok_title_invalid": ERROR_TITLE, "ssok_nickname_invalid": ERROR_NICKNAME,
				"ssok_banned_word": ERROR_WORDS, "ssok_personal_info": ERROR_PERSONAL,
				"ssok_project_invalid": ERROR_PROJECT, "ssok_project_too_large": ERROR_PROJECT,
				"ssok_source_too_large": ERROR_PROJECT, "ssok_daily_limit": ERROR_DAILY,
				"ssok_thumbnail_invalid": ERROR_GENERIC, "ssok_auth_required": ERROR_AUTH,
			}[key]
	if code == "23514":
		return ERROR_TAGS
	if status == 0:
		return ERROR_NETWORK
	if status == 429:
		return ERROR_BUSY
	if status == 401 or status == 403:
		return ERROR_AUTH
	return ERROR_GENERIC
