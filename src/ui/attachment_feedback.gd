class_name AttachmentFeedback
extends Control

## The preview is provisional. The selected part's badges and wording come only from graph links.
const MAX_MARKERS := 6
const MARKER_SIZE := 25.0
const CARD_WIDTH := 300.0

var _assembly: AssemblyMode
var _area_provider: Callable
var _card: KitCard
var _icon: TextureRect
var _title: Label
var _detail: Label
var _markers: Array[KitCard] = []
var _marker_icons: Array[TextureRect] = []
var _icons: Dictionary = {}
var _links: Array[Dictionary] = []
var _points: Array[Vector3] = []
var _dirty := true
var _cached_label: Array = []
var _sound: AudioStreamPlayer


func _init(assembly: AssemblyMode, area_provider: Callable) -> void:
	_assembly = assembly
	_area_provider = area_provider
	name = "AttachmentFeedback"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in ["check", "x", "minus", "pin"]:
		_icons[key] = SsokTheme.icon(key)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.spacing(row, SsokTokens.S2)
	_icon = Kit.status_icon("pin")
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_icon)
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	_title = _add_copy(copy, SsokType.SECTION)
	_detail = _add_copy(copy, SsokType.CAPTION)
	_card = KitCard.create(row)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.hide()
	add_child(_card)
	for index: int in MAX_MARKERS:
		var icon := Kit.status_icon("pin")
		var marker := KitCard.create(icon)
		marker.theme_type_variation = &"AttachmentMarker"
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.hide()
		add_child(marker)
		_markers.append(marker)
		_marker_icons.append(icon)
	_sound = AudioStreamPlayer.new()
	_sound.stream = _confirmation_click()
	add_child(_sound)
	assembly.graph_changed.connect(_invalidate)
	assembly.selection_changed.connect(func(_part: PartNode) -> void: _invalidate())
	assembly.link_added.connect(func(_link: Dictionary) -> void: _invalidate())
	assembly.link_removed.connect(func(_link: Dictionary) -> void: _invalidate())
	assembly.mechanical_attachment_committed.connect(_sound.play)


func _add_copy(parent: VBoxContainer, role: StringName) -> Label:
	var label := Kit.label("", role)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_invalidate()


func _invalidate() -> void:
	_dirty = true


func _process(_delta: float) -> void:
	var area: Rect2 = _area_provider.call()
	if area.size.x < 150.0 or _assembly.process_mode == Node.PROCESS_MODE_DISABLED or _assembly.transform_active:
		_card.hide()
		_show_markers(area, [], "")
		return
	if _assembly.placement_active:
		var state := _assembly.placement_state()
		var point: Vector3 = state.focus_point
		if state.blocked:
			_show_card(area, "x", tr("Not attached"), tr(state.reason))
			var rejected: Array[Vector3] = []
			if point.is_finite():
				rejected.append(point)
			_show_markers(area, rejected, "x")
		elif state.target_part >= 0:
			_show_card(area, "pin", tr("Attachment preview"), tr("Click or release to attach to %s.") % _part_label(state.target_part))
			_show_markers(area, [point], "pin")
		else:
			_show_card(area, "minus", tr("Floor placement preview"), tr("This will place the part without attaching it. Aim at an open hole to attach."))
			_show_markers(area, [], "")
		return
	var part := _assembly.selected_part
	if not is_instance_valid(part):
		_card.hide()
		_show_markers(area, [], "")
		return
	if _dirty:
		_links = _assembly.mechanical_links_for(part)
		_points.clear()
		for link: Dictionary in _links:
			_points.append(part.get_port_global_position(link.port))
		_dirty = false
	if _links.is_empty():
		_show_card(area, "minus", tr("Not attached"), tr("%s has no mechanical connection.") % _part_label(part.graph_index))
		_show_markers(area, [], "")
	else:
		var names := PackedStringArray()
		var seen: Dictionary = {}
		for link: Dictionary in _links:
			if not seen.has(link.part):
				seen[link.part] = true
				names.append(_part_label(link.part))
		_show_card(area, "check", tr("Attached"), tr("Attached to %s") % ", ".join(names))
		_show_markers(area, _points, "check")


func _part_label(index: int) -> String:
	var definition: PartDef = _assembly.graph.parts[index].part_def
	for other: int in _assembly.graph.parts.size():
		if other != index and _assembly.graph.parts[other].part_def == definition:
			return "%s #%d" % [tr(definition.display_name), index + 1]
	return tr(definition.display_name)


func _show_card(area: Rect2, icon: String, title: String, detail: String) -> void:
	var label := [icon, title, detail]
	if label != _cached_label:
		_cached_label = label
		_icon.texture = _icons[icon]
		_title.text = title
		_detail.text = detail
	_icon.self_modulate = SsokTheme.ERROR if icon == "x" else SsokTheme.ACCENT
	_card.show()
	_card.size = Vector2(minf(CARD_WIDTH * SsokTheme.ui_scale, area.size.x), 0)
	_card.position = Vector2(area.position.x, maxf(area.position.y, area.end.y - _card.size.y))


func _show_markers(area: Rect2, points: Array[Vector3], icon: String) -> void:
	var camera := get_viewport().get_camera_3d()
	var projected: Array[Vector2] = []
	if camera != null:
		for point: Vector3 in points:
			if camera.is_position_behind(point):
				continue
			var screen := camera.unproject_position(point)
			if not area.grow(-MARKER_SIZE).has_point(screen):
				continue
			# Close-by holes share one visual badge rather than hiding the part in icons.
			if projected.any(func(other: Vector2) -> bool: return other.distance_to(screen) < MARKER_SIZE):
				continue
			projected.append(screen)
			if projected.size() == MAX_MARKERS:
				break
	for index: int in MAX_MARKERS:
		var marker := _markers[index]
		marker.visible = index < projected.size()
		if marker.visible:
			_marker_icons[index].texture = _icons[icon]
			_marker_icons[index].self_modulate = SsokTheme.ERROR if icon == "x" else SsokTheme.ACCENT
			marker.size = marker.get_combined_minimum_size().max(Vector2.ONE * MARKER_SIZE)
			marker.position = projected[index] - Vector2(marker.size.x * 0.5, marker.size.y)


## Short, quiet mechanical click with no external asset or streaming dependency.
static func _confirmation_click() -> AudioStreamWAV:
	const RATE := 22050
	var samples := PackedByteArray()
	samples.resize(2 * 1323)
	for index: int in samples.size() / 2:
		var t: float = float(index) / RATE
		var transient: float = sin(TAU * 1410.0 * t) * exp(-t * 200.0)
		var body: float = sin(TAU * 540.0 * t) * exp(-t * 115.0)
		samples.encode_s16(index * 2, roundi(5700.0 * (0.45 * transient + 0.55 * body)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	return stream
