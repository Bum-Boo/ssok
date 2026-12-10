extends Node

## Observes menu input targets only on opt-in evidence URLs. Keeping the
## observer separate avoids compiling the workshop just to show the title.
func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 12 != 0:
		return
	var app: Node = get_parent()
	var current: Node = app.get("current")
	if not is_instance_valid(current):
		return
	var screen: String = app.get("current_name")
	var points: Dictionary = {}
	if current is TitleScreen:
		points.play = _point(current.play_button)
		points.lab = _point(current.lab_button)
		points.language = _point(current.language_picker)
	elif screen == "stages":
		var worlds: Array = current.get("world_buttons")
		var stages: Dictionary = current.get("play_buttons")
		for index: int in worlds.size():
			points["world_%d" % index] = _point(worlds[index])
		for id: String in stages:
			var button: Button = stages[id]
			if button.is_visible_in_tree() and not button.disabled:
				points[id] = _point(button)
	elif screen == "loading":
		points.back = _point(current.find_child("BackButton", true, false) as Control)
	JavaScriptBridge.eval("window.__ssokRoute = " + JSON.stringify({
		"screen": screen, "points": points, "locale": SsokLocale.normalize(TranslationServer.get_locale())}) + ";", true)


static func _point(control: Control) -> Array:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		return []
	var center: Vector2 = control.get_global_rect().get_center()
	return [center.x, center.y]
