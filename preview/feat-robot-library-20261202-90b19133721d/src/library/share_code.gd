class_name ShareCode
extends RefCounted

## Short public robot codes such as K7Q-29M. The server generates them; the client only
## normalizes what a learner types. 0/O and 1/I are excluded so codes read aloud safely.
const ALPHABET: String = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"


## Accepts "k7q 29m", "K7Q29M" or "K7Q-29M"; returns "K7Q-29M", or "" when invalid.
static func normalize(input: String) -> String:
	var compact: String = input.to_upper().replace(" ", "").replace("-", "").replace("\t", "")
	if compact.length() != 6:
		return ""
	for character: String in compact:
		if not ALPHABET.contains(character):
			return ""
	return compact.left(3) + "-" + compact.right(3)


static func is_valid(code: String) -> bool:
	return code.length() == 7 and normalize(code) == code
