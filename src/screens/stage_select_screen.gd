class_name StageSelectScreen
extends MenuScreen

## Classic cards keep their IDs and unrestricted access. Each world has its own mission map.

signal stage_chosen(level_id: String)
signal lab_requested

const ART: String = "res://assets/stages/art/%s.jpg"
const CARD_WIDTH: float = 228.0
const PICTURE_HEIGHT: float = 128.0

var play_buttons: Dictionary = {}
var selected_world: int = -1
var world_buttons: Array[Button] = []
var _classic: HFlowContainer
var _missions: HFlowContainer
var _world_nav: HFlowContainer


func build() -> void:
	header("Stages", "Pick a stage. Build your own robot to reach its goal.")
	var cleared: Dictionary = StageProgress.load_cleared()
	_world_nav = HFlowContainer.new()
	Kit.spacing(_world_nav, SsokTokens.S2, SsokTokens.S2)
	content.add_child(_world_nav)
	for index: int in CampaignMissions.WORLDS.size():
		var world: Button = SsokTheme.button(CampaignMissions.WORLDS[index], "play")
		world.name = "World%d" % (index + 1)
		world.clip_text = false
		world.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		world.custom_minimum_size.x = 152.0 * SsokTheme.ui_scale
		world.pressed.connect(_show_world.bind(index))
		world_buttons.append(world)
		_world_nav.add_child(world)
	var classic_button: Button = SsokTheme.button("Classic course", "box")
	classic_button.clip_text = false
	classic_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	classic_button.custom_minimum_size.x = 152.0 * SsokTheme.ui_scale
	classic_button.pressed.connect(_show_world.bind(-1))
	_world_nav.add_child(classic_button)
	var grid := HFlowContainer.new()
	_classic = grid
	Kit.spacing(grid, SsokTokens.S4, SsokTokens.S4)
	content.add_child(grid)
	var first_open: Button = null
	for level: Dictionary in StageLevels.all():
		var parts: Array = _picture_card(level.get("art", level.id))
		var panel: PanelContainer = parts[0]
		var box: VBoxContainer = parts[1]
		panel.name = "Stage_" + level.id
		grid.add_child(panel)
		var top := HBoxContainer.new()
		box.add_child(top)
		var number: Label = text(top, "", 13, false, SsokTheme.ACCENT)
		SsokLocale.bind(number, "STAGE %s", [level.number])
		number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var done: bool = cleared.has(level.id)
		var badge: Label = text(top, "Cleared" if done else "New", 13, not done, SsokTheme.ACCENT if done else Color.TRANSPARENT)
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		text(box, level.title, 20)
		if StageProgress.cleared_with_solution(level.id):
			text(box, "Cleared with solution", 13, true)
		var facts := HBoxContainer.new()
		Kit.spacing(facts, SsokTokens.S2)
		box.add_child(facts)
		text(facts, level.get("course", "Beginner"), 14, true).autowrap_mode = TextServer.AUTOWRAP_OFF
		text(facts, level.topic, 14, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var goal: Label = text(box, level.goal, 15)
		goal.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var play: Button = SsokTheme.button("Play again" if done else "Play", "play")
		play.name = "Play"
		play.custom_minimum_size.y = 44
		play.pressed.connect(func() -> void: stage_chosen.emit(level.id))
		box.add_child(play)
		play_buttons[level.id] = play
		if not done and first_open == null:
			first_open = primary(play)
	var lab_card: Array = _picture_card("lab")
	(lab_card[0] as Control).name = "Lab"
	grid.add_child(lab_card[0])
	text(lab_card[1], "Free building (Lab)", 20)
	var lab_detail: Label = text(lab_card[1], "Build, wire and program your own robot.", 15)
	lab_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lab: Button = SsokTheme.button("Open Lab", "box")
	lab.custom_minimum_size.y = 44
	lab.pressed.connect(func() -> void: lab_requested.emit())
	lab_card[1].add_child(lab)
	_missions = HFlowContainer.new()
	Kit.spacing(_missions, SsokTokens.S4, SsokTokens.S4)
	content.add_child(_missions)
	_show_world(selected_world)
	# Keep the stage map heading and card art in view on entry. Tab moves from Back to Play.
	var back: Button = content.find_child("BackButton", true, false) as Button
	back.grab_focus.call_deferred()


func _show_world(index: int) -> void:
	selected_world = index
	_classic.visible = index < 0
	_missions.visible = index >= 0
	for child: Node in _missions.get_children():
		_missions.remove_child(child)
		child.queue_free()
	for id: String in play_buttons.keys():
		if id.contains("-") and id.get_slice("-", 0).is_valid_int():
			play_buttons.erase(id)
	if index < 0:
		return
	var cleared: Dictionary = StageProgress.load_cleared()
	var opened: Dictionary = StageProgress.load_opened()
	for level: Dictionary in CampaignMissions.all():
		if level.world != index:
			continue
		var contents: Array = _picture_card(level.art)
		var panel: PanelContainer = contents[0]
		var card: VBoxContainer = contents[1]
		panel.name = "Stage_" + level.id
		_missions.add_child(panel)
		var top: Label = text(card, "", 13, true)
		SsokLocale.bind(top, "STAGE %s", [level.number])
		text(card, level.title, 20)
		var goal: Label = text(card, level.goal if level.available else "Coming soon", 15)
		goal.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var done: bool = cleared.has(level.id)
		if done:
			text(card, "Cleared with solution" if StageProgress.cleared_with_solution(level.id) else "Cleared", 13, true)
		var open: bool = CampaignMissions.unlocked(level, cleared, opened)
		var label: String = ("Play again" if done else "Play") if open else "Locked" if level.available else "Coming soon"
		var play: Button = SsokTheme.button(label, "play")
		play.name = "Play"
		play.custom_minimum_size.y = 44
		play.disabled = not open
		if not open and level.available:
			play.tooltip_text = "Clear the previous mission"
		play.pressed.connect(func() -> void: stage_chosen.emit(level.id))
		card.add_child(play)
		play_buttons[level.id] = play


## A card whose picture runs edge to edge above its padded text.
func _picture_card(art_id: String) -> Array:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = CARD_WIDTH
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"PictureCard"
	panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var column := VBoxContainer.new()
	Kit.spacing(column, 0)
	panel.add_child(column)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.texture = load(ART % art_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size.y = PICTURE_HEIGHT
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(picture)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Kit.spacing(margin, SsokTokens.S4)
	column.add_child(margin)
	var box := VBoxContainer.new()
	Kit.spacing(box, SsokTokens.S2)
	margin.add_child(box)
	return [panel, box]


