class_name KitStageOverview
extends KitCard

signal assembly_requested
signal dismissed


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
	var lifetime := Timer.new()
	lifetime.one_shot = true
	lifetime.wait_time = 3.0
	lifetime.ignore_time_scale = true
	lifetime.timeout.connect(card.dismiss)
	card.add_child(lifetime)
	card.ready.connect(card._start_lifetime.bind(lifetime))
	return card


func _start_lifetime(lifetime: Timer) -> void:
	# First-use WebGL shader compilation can take longer than the card's entire lifetime.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if is_inside_tree() and visible:
		lifetime.start()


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
