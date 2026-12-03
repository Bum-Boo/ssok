class_name WiringPanel
extends ScrollContainer

## Suggest a compatible connection for each unwired input. Keep manual port selection
## and existing connections available below the checklist.

## Emitted when the learner flips the battery switch.
signal power_toggled(on: bool)
## Emitted when the ports the learner points at (menus or a hovered wire) change.
signal focus_changed(endpoints: Array[Dictionary])
## Emitted when the see-through structure toggle changes.
signal xray_toggled(on: bool)

## Ports that feed other ports. Every wire runs from a port that needs something to one of these.
const PROVIDER_TAGS: Array[StringName] = [&"power_source", &"driver_output"]
const POWER_TAGS: Array[StringName] = [&"power_source", &"power_sink"]

var assembly: AssemblyMode
var can_edit: Callable
## Returns the electrical tier of the session; power ports are offered only from tier 1.
var power_tier: Callable
var recommend: Callable
var checklist: VBoxContainer
var _pending_actions: Array[Button] = []
var _buttons_by_pair: Dictionary = {}
var _manual: VBoxContainer
var source_choice: OptionButton
var pin_choice: OptionButton
var connect_button: Button
var power_switch: CheckButton
var needs_power: Label
var xray_toggle: CheckButton
## Ports currently pointed at, mirrored in 3D by WireVisuals.
var focus: Array[Dictionary] = []
var _hovered: Array[Dictionary] = []
var connections: VBoxContainer
var sources: Array[Dictionary] = []
var pins: Array[Dictionary] = []
var _empty: Label
var _editable: bool = false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(content)
	var caption: Label = Kit.label("Connect what still needs a wire", SsokType.SECTION)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(caption)
	var power_area := VBoxContainer.new()
	content.add_child(power_area)
	checklist = VBoxContainer.new()
	content.add_child(checklist)
	var alternate: KitButton = Kit.button("Connect somewhere else", "chevron-down", &"ghost")
	alternate.name = "AlternateWiring"
	alternate.toggle_mode = true
	content.add_child(alternate)
	_manual = VBoxContainer.new()
	_manual.hide()
	alternate.toggled.connect(func(open: bool) -> void:
		_manual.visible = open
		_update_focus())
	content.add_child(_manual)
	source_choice = KitSelect.create()
	source_choice.name = "SourceChoice"
	source_choice.fit_to_longest_item = false
	source_choice.clip_text = true
	source_choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	source_choice.tooltip_text = "Port to connect"
	source_choice.item_selected.connect(func(_index: int) -> void:
		_refresh_pins()
		_update_focus())
	_manual.add_child(source_choice)
	pin_choice = KitSelect.create()
	pin_choice.name = "PinChoice"
	pin_choice.fit_to_longest_item = false
	pin_choice.clip_text = true
	pin_choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pin_choice.tooltip_text = "Connects to"
	pin_choice.item_selected.connect(func(_index: int) -> void:
		refresh_actions()
		_update_focus())
	_manual.add_child(pin_choice)
	connect_button = Kit.button("Connect wire", "cpu")
	connect_button.name = "ConnectButton"
	connect_button.pressed.connect(_connect_wire)
	_manual.add_child(connect_button)
	content.add_child(HSeparator.new())
	xray_toggle = CheckButton.new()
	xray_toggle.text = "See-through frame"
	xray_toggle.tooltip_text = "Make beams and plates see-through while this tab is open"
	xray_toggle.button_pressed = true
	xray_toggle.toggled.connect(func(on: bool) -> void: xray_toggled.emit(on))

	var legend := Label.new()
	legend.name = "WireLegend"
	legend.text = "Thick orange wires carry power. Thin blue wires carry signals. Red marks a port with a problem."
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.theme_type_variation = &"TypeCaption"
	power_switch = CheckButton.new()
	power_switch.name = "PowerSwitch"
	power_switch.button_pressed = true
	power_switch.toggled.connect(func(on: bool) -> void:
		power_toggled.emit(on)
		_refresh_power())
	power_area.add_child(power_switch)
	needs_power = Label.new()
	needs_power.name = "NeedsPower"
	needs_power.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	needs_power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	needs_power.theme_type_variation = &"WarningLabel"
	power_area.add_child(needs_power)
	connections = VBoxContainer.new()
	content.add_child(connections)
	_empty = Label.new()
	_empty.text = "Add a motor and a board to wire your robot."
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_empty)
	var view: KitButton = Kit.button("View", "chevron-down", &"ghost")
	view.toggle_mode = true
	content.add_child(view)
	var view_options := VBoxContainer.new()
	view_options.add_child(xray_toggle)
	view_options.add_child(legend)
	view_options.hide()
	view.toggled.connect(func(open: bool) -> void: view_options.visible = open)
	content.add_child(view_options)
	assembly.graph_changed.connect(refresh)
	assembly.transform_active_changed.connect(func(_active: bool) -> void: refresh_actions())
	refresh()


func _process(_delta: float) -> void:
	if _editable != _can_edit():
		refresh_actions()


static func is_power_port(port: Port) -> bool:
	return port.tag in POWER_TAGS


## Wiring choices that carry a signal, without the power cables.
func signal_sources() -> Array[Dictionary]:
	return sources.filter(func(endpoint: Dictionary) -> bool:
		return not is_power_port(_port_of(endpoint)))


func refresh() -> void:
	if not is_node_ready():
		return
	var selected: Dictionary = sources[source_choice.selected] if source_choice.selected >= 0 and source_choice.selected < sources.size() else {}
	sources.clear()
	source_choice.clear()
	var powered: bool = _uses_power()
	# Signal ports first, then power, and only the ones that still need a wire.
	for power: bool in [false, true]:
		if power and not powered:
			continue
		for index: int in assembly.graph.parts.size():
			for port: Port in assembly.graph.parts[index].part_def.ports:
				if port.kind != Port.Kind.ELEC or is_power_port(port) != power or _is_provider(port):
					continue
				if assembly._is_port_linked(index, port.id):
					continue
				var endpoint: Dictionary = {"part": index, "port": port.id}
				sources.append(endpoint)
				source_choice.add_item(_endpoint_label(endpoint))
				if endpoint == selected:
					source_choice.select(sources.size() - 1)
	if sources.is_empty():
		# The menu stays in place when nothing is left to wire, and says so.
		source_choice.add_item(tr("Everything is connected"))
		source_choice.set_item_disabled(0, true)
	_refresh_pins()
	_rebuild_checklist()
	_hovered = []
	for child: Node in connections.get_children():
		connections.remove_child(child)
		child.queue_free()
	var wires: int = 0
	for power: bool in [false, true]:
		for link: Dictionary in assembly.graph.links:
			var port: Port = Wiring._find_port(assembly.graph.parts[link.a_part].part_def, link.a_port)
			if port == null or port.kind != Port.Kind.ELEC or is_power_port(port) != power:
				continue
			wires += 1
			var ends: Array[Dictionary] = [{"part": link.a_part, "port": link.a_port}, {"part": link.b_part, "port": link.b_port}]
			var button: KitButton = Kit.icon_button("trash", "Disconnect wire")
			button.name = "DisconnectWire"
			button.pressed.connect(func() -> void:
				if _can_edit():
					assembly.disconnect_wire(link))
			_pending_actions.append(button)
			var row: KitListRow = _wire_row(ends[0], ends[1], button)
			connections.add_child(row)

	_empty.visible = sources.is_empty() and wires == 0
	_refresh_power()
	refresh_actions()
	_update_focus()


func _wire_row(source: Dictionary, destination: Dictionary, action: KitButton) -> KitListRow:
	var first: PartDef = assembly.graph.parts[source.part].part_def
	var second: PartDef = assembly.graph.parts[destination.part].part_def
	var row: KitListRow = KitListRow.create(_endpoint_label(source), "→ " + _endpoint_label(destination), PartCard.thumbnail(first.id), SsokTheme.POWER_WIRE if is_power_port(_port_of(source)) else SsokTheme.SIGNAL_WIRE, action, PartCard.thumbnail(second.id))
	var endpoints: Array[Dictionary] = [source, destination]
	row.set_meta("endpoints", endpoints)
	row.mouse_entered.connect(func() -> void: set_port_focus(endpoints))
	row.mouse_exited.connect(func() -> void:
		if _hovered == endpoints:
			set_port_focus([]))
	action.focus_entered.connect(func() -> void: set_port_focus(endpoints))
	action.focus_exited.connect(func() -> void:
		if _hovered == endpoints:
			set_port_focus([]))
	return row


func set_port_focus(endpoints: Array[Dictionary]) -> void:
	_hovered = endpoints
	_update_focus()


func _rebuild_checklist() -> void:
	_pending_actions.clear()
	_buttons_by_pair.clear()
	for child: Node in checklist.get_children():
		checklist.remove_child(child)
		child.queue_free()
	var preferred: Array = recommend.call() if recommend.is_valid() else []
	for source: Dictionary in sources:
		var destination: Dictionary = {}
		for pair: Dictionary in preferred:
			if _same_port(pair.a, source) and _available_pair(source, pair.b):
				destination = pair.b
				break
			if _same_port(pair.b, source) and _available_pair(source, pair.a):
				destination = pair.a
				break
		if destination.is_empty():
			for index: int in assembly.graph.parts.size():
				if not destination.is_empty():
					break
				for port: Port in assembly.graph.parts[index].part_def.ports:
					var candidate: Dictionary = {"part": index, "port": port.id}
					if _is_provider(port) and _available_pair(source, candidate):
						destination = candidate
						break
		if destination.is_empty():
			var first: PartDef = assembly.graph.parts[source.part].part_def
			checklist.add_child(KitListRow.create(_endpoint_label(source), "No compatible port available", PartCard.thumbnail(first.id)))
			continue
		var action: KitButton = Kit.button("Connect", "", &"secondary", SsokTokens.SMALL)
		action.pressed.connect(_connect_recommended.bind(source, destination))
		_pending_actions.append(action)
		_buttons_by_pair[_pair_key(source, destination)] = action
		checklist.add_child(_wire_row(source, destination, action))


func _available_pair(source: Dictionary, destination: Dictionary) -> bool:
	if source.part == destination.part or destination.part < 0 or destination.part >= assembly.graph.parts.size():
		return false
	var port: Port = _port_of(destination)
	return port != null and port.kind == Port.Kind.ELEC and assembly._ports_accept(_port_of(source), port) and not assembly._is_port_linked(destination.part, destination.port)


func _same_port(first: Dictionary, second: Dictionary) -> bool:
	return first.part == second.part and first.port == second.port


func _pair_key(first: Dictionary, second: Dictionary) -> String:
	var keys: Array[String] = ["%d/%s" % [first.part, first.port], "%d/%s" % [second.part, second.port]]
	keys.sort()
	return " ".join(keys)


func recommended_button(pair: Dictionary) -> Button:
	return _buttons_by_pair.get(_pair_key(pair.a, pair.b)) if not pair.is_empty() else null


func _connect_recommended(source: Dictionary, destination: Dictionary) -> void:
	if _can_edit() and not assembly._is_port_linked(source.part, source.port) and _available_pair(source, destination):
		assembly.connect_wire(source.part, source.port, destination.part, destination.port)


func _refresh_pins() -> void:
	var selected: Dictionary = pins[pin_choice.selected] if pin_choice.selected >= 0 and pin_choice.selected < pins.size() else {}
	pins.clear()
	pin_choice.clear()
	if source_choice.selected < 0 or source_choice.selected >= sources.size():
		refresh_actions()
		return
	var endpoint: Dictionary = sources[source_choice.selected]
	var source_port: Port = _port_of(endpoint)
	for index: int in assembly.graph.parts.size():
		if index == endpoint.part:
			continue
		for port: Port in assembly.graph.parts[index].part_def.ports:
			if port.kind != Port.Kind.ELEC or not assembly._ports_accept(source_port, port):
				continue
			var pin: Dictionary = {"part": index, "port": port.id}
			pins.append(pin)
			pin_choice.add_item(_endpoint_label(pin))
			pin_choice.set_item_disabled(pins.size() - 1, assembly._is_port_linked(index, port.id))
			if pin == selected:
				pin_choice.select(pins.size() - 1)
	if pin_choice.selected >= 0 and pin_choice.is_item_disabled(pin_choice.selected):
		for index: int in pins.size():
			if not pin_choice.is_item_disabled(index):
				pin_choice.select(index)
				break
	refresh_actions()


func refresh_actions() -> void:
	if connect_button == null:
		return
	_editable = _can_edit()
	source_choice.disabled = not _editable or sources.is_empty()
	pin_choice.disabled = not _editable or pins.is_empty()
	var available: bool = source_choice.selected >= 0 and source_choice.selected < sources.size() and pin_choice.selected >= 0 and pin_choice.selected < pins.size()
	if available:
		var source: Dictionary = sources[source_choice.selected]
		var pin: Dictionary = pins[pin_choice.selected]
		available = not assembly._is_port_linked(source.part, source.port) and not assembly._is_port_linked(pin.part, pin.port)
	connect_button.disabled = not _editable or not available
	for action: Button in _pending_actions:
		action.disabled = not _editable


## The battery switch and the list of parts that still have no power, from tier 1 only.
func _refresh_power() -> void:
	var has_battery: bool = false
	for part: Dictionary in assembly.graph.parts:
		if part.part_def.power_source_voltage > 0.0:
			has_battery = true
	power_switch.visible = has_battery
	power_switch.text = "Power on" if power_switch.button_pressed else "Power off"
	needs_power.visible = false
	if not _uses_power():
		return
	var report: Dictionary = PowerNet.evaluate(assembly.graph, power_switch.button_pressed)
	var names: PackedStringArray = []
	for problem: Dictionary in report.problems:
		if problem.part >= 0:
			names.append(part_label(assembly.graph, problem.part, assembly.graph.parts[problem.part].part_def.display_name))
	if not report.problems.is_empty() and report.problems[0].code == PowerNet.NO_SOURCE:
		needs_power.text = tr("There is no battery. Add a battery holder and connect it to the board.")
	elif not report.problems.is_empty() and report.problems[0].code == PowerNet.SWITCH_OFF:
		needs_power.text = tr("The battery switch is off. Turn it on in the Wiring tab.")
	elif not names.is_empty():
		needs_power.text = tr("No power yet: %s") % ", ".join(names)
	else:
		return
	needs_power.visible = true


## The hovered wire wins; otherwise the port picked in the menus and where it would go.
func _update_focus() -> void:
	var next: Array[Dictionary] = []
	if not _hovered.is_empty():
		next = _hovered.duplicate()
	elif _manual.visible:
		if source_choice.selected >= 0 and source_choice.selected < sources.size():
			next.append(sources[source_choice.selected])
		if pin_choice.selected >= 0 and pin_choice.selected < pins.size():
			next.append(pins[pin_choice.selected])
	if next == focus:
		return
	focus = next
	focus_changed.emit(focus)


func _uses_power() -> bool:
	return power_tier.is_valid() and int(power_tier.call()) >= 1


func _connect_wire() -> void:
	refresh_actions()
	if connect_button.disabled:
		return
	var source: Dictionary = sources[source_choice.selected]
	var pin: Dictionary = pins[pin_choice.selected]
	assembly.connect_wire(source.part, source.port, pin.part, pin.port)


func _can_edit() -> bool:
	return can_edit.is_valid() and can_edit.call() and not assembly.transform_active


func _is_provider(port: Port) -> bool:
	return port.tag in PROVIDER_TAGS or Wiring.pin_number(port) >= 0


func _port_of(endpoint: Dictionary) -> Port:
	return Wiring._find_port(assembly.graph.parts[endpoint.part].part_def, endpoint.port)


func _endpoint_label(endpoint: Dictionary) -> String:
	var definition: PartDef = assembly.graph.parts[endpoint.part].part_def
	return port_label(endpoint.part, definition.display_name, endpoint.port, assembly.graph)


static func port_label(part: int, part_name: String, id: StringName, graph: ConnectionGraph = null) -> String:
	return "%s · %s" % [part_label(graph, part, part_name), port_name(id)]


static func part_label(graph: ConnectionGraph, index: int, display_name: String) -> String:
	var caption: String = TranslationServer.translate(display_name)
	if graph == null or index < 0 or index >= graph.parts.size():
		return caption
	var ordinal: int = 0
	var count: int = 0
	for i: int in graph.parts.size():
		if graph.parts[i].part_def.display_name == display_name:
			count += 1
			if i <= index:
				ordinal += 1
	return TranslationServer.translate("%s %d") % [caption, ordinal] if count > 1 else caption


## A learner-facing name for a port id such as `pin_0`, `power_out_2` or `trig_pin`.
static func port_name(id: StringName) -> String:
	var text: String = String(id)
	var number: String = text.get_slice("_", text.get_slice_count("_") - 1)
	var numbered: bool = number.is_valid_int()
	if text == "power_in":
		return TranslationServer.translate("Power")
	if text == "power":
		return TranslationServer.translate("Motor power")
	if text.begins_with("power_out"):
		return TranslationServer.translate("Power out %s") % number if numbered else TranslationServer.translate("Power out")
	if text in ["signal", "signal_pin"]:
		return TranslationServer.translate("Signal")
	if text == "trig_pin":
		return TranslationServer.translate("Trigger")
	if text == "echo_pin":
		return TranslationServer.translate("Echo")
	if numbered and text.begins_with("pin_"):
		return TranslationServer.translate("Pin %s") % number
	if numbered and text.begins_with("input_"):
		return TranslationServer.translate("Input %s") % number
	if numbered and text.begins_with("motor_"):
		return TranslationServer.translate("Motor output %s") % number
	return text


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		source_choice.tooltip_text = tr("Port to connect")
		pin_choice.tooltip_text = tr("Connects to")
		xray_toggle.tooltip_text = tr("Make beams and plates see-through while this tab is open")
		refresh()
