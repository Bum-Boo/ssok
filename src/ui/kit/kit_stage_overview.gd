class_name KitStageOverview
extends KitCard

signal assembly_requested
signal dismissed

const LIFETIME_MSEC: int = 3000
var _expires_at_msec: int = -1


static func create_overview(title: String, goal: String) -> KitStageOverview:
	var card := KitStageOverview.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size.x = 300.0
	var content := VBoxContainer.new()
	card.add_child(content)
	for caption: Label in [Kit.label(title, SsokType.TITLE), Kit.label(goal)]:
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(caption)
	var row := HFlowContainer.new()
	content.add_child(row)
	for index: int in WorkshopGuide.NAMES.size():
		var phase := VBoxContainer.new()
		row.add_child(phase)
		var picture: TextureRect = Kit.status_icon(["box", "cable", "code-xml", "play"][index])
		picture.custom_minimum_size = Vector2(36, 36)
		phase.add_child(picture)
		var caption: Label = Kit.label("", SsokType.CAPTION)
		phase.add_child(caption)
		SsokLocale.bind(caption, "%s %s", [KitStepper.NUMBERS[index], WorkshopGuide.NAMES[index]], [1])
	content.add_child(Kit.label("About 3 minutes", SsokType.CAPTION))
	var actions := HFlowContainer.new()
	content.add_child(actions)
	var begin: KitButton = Kit.button("Start assembling", "box", &"primary")
	begin.pressed.connect(func() -> void:
		card.assembly_requested.emit()
		card.dismiss())
	actions.add_child(begin)
	var skip := LinkButton.new()
	skip.text = "Skip"
	skip.pressed.connect(card.dismiss)
	actions.add_child(skip)
	return card


func _ready() -> void:
	# Ignore the initial frame's accumulated delta when WebGL first compiles its shaders.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if is_inside_tree() and visible:
		_expires_at_msec = Time.get_ticks_msec() + LIFETIME_MSEC


func _process(_delta: float) -> void:
	if _expires_at_msec >= 0 and Time.get_ticks_msec() >= _expires_at_msec:
		dismiss()


func dismiss() -> void:
	if not visible:
		return
	hide()
	dismissed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		dismiss()
	elif event is InputEventMouseButton and event.pressed and not get_global_rect().has_point(event.position):
		dismiss()
	elif event is InputEventScreenTouch and event.pressed and not get_global_rect().has_point(event.position):
		dismiss()
