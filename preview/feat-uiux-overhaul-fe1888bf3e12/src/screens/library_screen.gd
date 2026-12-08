class_name LibraryScreen
extends MenuScreen

signal robot_opened(record: Dictionary, origin: Dictionary)

var projects: ProjectPanel
var library_client: SupabaseLibrary


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh_theme()
	var frame: KitCard = KitCard.create()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	content = VBoxContainer.new()
	frame.add_child(content)
	build()


func build() -> void:
	var back: KitButton = Kit.button("Back", "arrow-left", &"ghost")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func() -> void: back_requested.emit())
	content.add_child(back)
	if library_client == null:
		library_client = SupabaseLibrary.new()
	add_child(library_client)
	projects = ProjectPanel.new()
	projects.embedded_in = content
	projects.embedded_overlay = self
	projects.can_copy_directly = func() -> bool: return true
	projects.configure(func() -> Dictionary: return ProjectStore.document(tr("My robot"), ConnectionGraph.new(), ""))
	projects.configure_library(library_client)
	projects.panel_closed.connect(func() -> void: back_requested.emit())
	add_child(projects)
	projects.library_copy_opened.connect(func(record: Dictionary, origin: Dictionary) -> void:
		robot_opened.emit(record, origin))
	projects.open_panel()
	back.grab_focus()


func refresh_theme() -> void:
	SsokThemeBuilder.apply(self, Preferences.dark_appearance(), Preferences.values.text_scale, Preferences.values.code_scale)
