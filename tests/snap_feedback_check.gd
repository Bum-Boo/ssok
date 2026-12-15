extends SceneTree

const PARTS := "res://assets/construction_kit/parts/"
var _main: Node3D
var _pointer := Vector2.ZERO
var _checks := 0
var _failures := 0
var _capture := ""
var _confirmations := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		_capture = "user://snap_feedback_" + args[0]
		DirAccess.make_dir_recursive_absolute(_capture)
	root.size = Vector2i(1152, 648) if args.has("compact") else Vector2i(1280, 800)
	if args.has("dark"):
		root.get_node("Preferences").set_preference("appearance", "dark", "user://snap_feedback_test_preferences.cfg")
	SsokLocale.select_locale(args[1] if args.size() > 1 else "en", false)
	for mode: String in ["lab", "stage"]:
		await _exercise(mode, args.has("baseline"))
	print("snap_feedback_check: %d checks, %d failures; %s" % [_checks, _failures, ProjectSettings.globalize_path(_capture)])
	quit(0 if _failures == 0 else 1)


func _exercise(mode: String, baseline: bool) -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.session = {"mode": mode, "level": StageLevels.all()[3]}
	root.add_child(_main)
	await process_frame
	await process_frame
	if is_instance_valid(_main._overview):
		_main._overview.dismiss()
	_main._load_preset(ConnectionGraph.new(), "", "")
	_main._show_drawer(0)
	var assembly: AssemblyMode = _main.assembly
	_confirmations = 0
	if not baseline:
		assembly.mechanical_attachment_committed.connect(func() -> void:
			_confirmations += 1
			_check(not assembly.mechanical_links_for(assembly.selected_part).is_empty(), mode + ": confirmation sees committed graph")
			_check(_main._attachment_feedback._sound.playing, mode + ": graph confirmation starts the click player"))
	var plate: PartNode = assembly.spawn_part(load(PARTS + "kit_plate_120_80.tres"), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.055, 0)))
	var beam: PartDef = load(PARTS + "kit_beam_60.tres")
	_main.part_search.text = _main.tr(beam.display_name)
	_main._filter_parts()
	_main._frame_workshop()
	_main.navigation.frame_bounds(AABB(Vector3(-0.13, 0.015, -0.075), Vector3(0.26, 0.1, 0.15)))
	await physics_frame
	await process_frame
	await process_frame
	_main._show_drawer(0)
	await process_frame
	var tray: Button
	for tile: Button in _main.part_buttons:
		if tile.get_meta("part_definition") == beam:
			tray = tile
			break
	_check(tray != null and tray.is_visible_in_tree(), "%s: actual beam tray entry (%s/%s; drawer %s, category %s)" % [mode, tray != null, tray.visible if tray != null else false, _main.work_drawer.visible, _main.part_category.selected])
	if tray == null or not tray.is_visible_in_tree():
		_main.free()
		return
	var target: Vector2 = _project(plate.get_port_global_position(&"h2_front"))
	await _motion(tray.get_global_rect().get_center())
	await _button(true)
	if mode == "stage":
		await _button(false)
	await _motion(target, MOUSE_BUTTON_MASK_LEFT if mode == "lab" else 0)
	var state := assembly.placement_state()
	_check(state.get("target_port") == &"h2_front" and not state.get("blocked", true) and assembly.graph.links.is_empty(), mode + ": mere preview is not a link: " + str(state))
	if not baseline:
		_feedback_check("Attachment preview", "pin", mode + ": preview has no success check")
		_check(_confirmations == 0, mode + ": no sound event on preview")
	await _shot(mode + "-01-preview")
	if mode == "stage":
		await _button(true)
	await _button(false)
	_check(not assembly.placement_active and not assembly.graph.links.is_empty(), mode + ": click/drop creates real mechanical links")
	if not baseline:
		_check(_confirmations == 1 and assembly.selected_part.global_transform.is_equal_approx(state.transform), mode + ": one confirmation, aligned to previewed pose")
		_feedback_check("Attached", "check", mode + ": success is visible on commit")
	await _shot(mode + "-02-attached")
	if not baseline and assembly.graph.parts.size() == 2:
		await _check_lifecycle(mode, tray)
	_main.free()
	await process_frame


func _check_lifecycle(mode: String, tray: Button) -> void:
	var assembly: AssemblyMode = _main.assembly
	var feedback: AttachmentFeedback = _main._attachment_feedback
	var links := assembly.graph.links.duplicate(true)
	var pose := assembly.selected_part.global_transform
	_check(feedback._detail.text.contains(_main.tr(assembly.graph.parts[0].part_def.display_name)), mode + ": confirmation names the connected part")
	await _key(KEY_Z, true)
	_check(assembly.graph.parts.size() == 1 and assembly.graph.links.is_empty() and not feedback._card.visible, mode + ": Undo removes attachment and check together")
	await _key(KEY_Z, true, true)
	_check(assembly.graph.links == links and feedback._card.visible and _confirmations == 1, mode + ": Redo restores actual check without replaying sound")
	_main.mode_button.button_pressed = true
	await process_frame
	_check(_main.run_mode.is_built() and not feedback._card.visible and not feedback._markers[0].visible, mode + ": running hides edit feedback")
	_main.mode_button.button_pressed = false
	await process_frame
	_feedback_check("Attached", "check", mode + ": returning to edit restores graph-based feedback")
	# Save while a connected part is held. The temporary detach must never reach disk.
	assembly.begin_move(assembly.selected_part)
	_check(assembly.graph.links.is_empty(), mode + ": re-placement has temporarily released the links")
	var record: Dictionary = _main._prepare_project_document()
	var folder := "user://snap_feedback_project_%d" % OS.get_process_id()
	var saved := ProjectStore.save(record, folder)
	_check(saved.has("id"), mode + ": real save accepts a committed snapshot")
	if not saved.has("id"):
		return
	_main._load_project(ProjectStore.load_project(saved.id, folder))
	ProjectStore.remove(saved.id, folder)
	DirAccess.remove_absolute(folder)
	_main._frame_workshop()
	_main.navigation.frame_bounds(AABB(Vector3(-0.13, 0.015, -0.075), Vector3(0.26, 0.1, 0.15)))
	await physics_frame
	await process_frame
	_check(assembly.graph.links == links and not feedback._card.visible and _confirmations == 1, mode + ": reload keeps links but does not show stale selection or replay sound")
	var beam: PartNode = assembly._part_nodes[1]
	var solid: Vector2 = _project(beam.global_position)
	await _click(solid)
	_check(assembly.selected_part == beam, mode + ": short click reselects loaded part")
	_feedback_check("Attached", "check", mode + ": reselect reveals saved counterpart")
	await _shot(mode + "-03-reselected")
	assembly.select_part(null)
	await process_frame
	await _motion(solid)
	await _button(true)
	await _motion(solid + Vector2(-8, 0), MOUSE_BUTTON_MASK_LEFT)
	_check(assembly.placement_active and assembly.graph.links.is_empty(), mode + ": body drag enters re-placement without stale link feedback")
	await _key(KEY_ESCAPE)
	await _button(false)
	_check(assembly.graph.links == links and beam.global_transform.is_equal_approx(pose), mode + ": Escape restores exact graph and pose")
	_feedback_check("Attached", "check", mode + ": cancel restores persistent check without a new confirmation")
	_check(_confirmations == 1, mode + ": no confirmation sound on cancel, Run, or reopen")
	assembly.select_part(null)
	await process_frame
	await _motion(solid)
	await _button(true)
	await _motion(_project(Vector3(-0.13, PresetBuild.FLOOR_TOP, 0.07)), MOUSE_BUTTON_MASK_LEFT)
	await _button(false)
	_check(not assembly.placement_active and assembly.graph.links.is_empty() and assembly.selected_part == beam and _confirmations == 1, mode + ": dragging the existing beam to bare floor really detaches it")
	_feedback_check("Not attached", "", mode + ": detached beam stays visibly unattached")
	await _key(KEY_Z, true)
	_check(assembly.graph.links == links and beam.global_transform.is_equal_approx(pose), mode + ": Undo restores the detached beam at its mount")
	# Test specimens stand beside the stock parts, so the aimed ports remain visibly exposed.
	var occupied := _socket(assembly, Vector3(-0.025, 0.05, 0.075), &"kit_m4", Vector3.ZERO, Vector3.UP)
	var mate := _socket(assembly, Vector3.ZERO, &"kit_m4", Vector3(0.035, 0, 0), Vector3.DOWN)
	_check(assembly.connect_parts(mate.graph_index, &"mount", occupied.graph_index, &"mount"), mode + ": exposed occupied socket has an actual graph link")
	var wrong := _socket(assembly, Vector3(0.062, 0.05, 0.065), &"test_incompatible", Vector3.ZERO, Vector3.UP)
	await physics_frame
	await process_frame
	_main._show_drawer(0)
	_main.navigation.frame_bounds(AABB(Vector3(-0.15, 0.015, -0.09), Vector3(0.3, 0.1, 0.18)))
	await process_frame
	var before := assembly._snapshot()
	await _motion(tray.get_global_rect().get_center())
	await _button(true)
	if mode == "stage":
		await _button(false)
	await _motion(_project(occupied.get_port_global_position(&"mount")), MOUSE_BUTTON_MASK_LEFT if mode == "lab" else 0)
	if mode == "stage":
		await _button(true)
	await _button(false)
	_check(assembly.placement_state().get("reason") == AssemblyMode.OCCUPIED_HOLE and assembly._snapshot() == before, mode + ": occupied click/drop rejects without moving or adding a part: " + str(assembly.placement_state()))
	_feedback_check("Not attached", "x", mode + ": occupied mount visibly refuses")
	await _shot(mode + "-04-occupied")
	await _click(_project(wrong.get_port_global_position(&"mount")))
	_check(assembly.placement_state().get("reason") == AssemblyMode.INCOMPATIBLE_HOLE and assembly._snapshot() == before, mode + ": incompatible click leaves part held for retry: " + str(assembly.placement_state()))
	_feedback_check("Not attached", "x", mode + ": incompatible mount visibly refuses")
	await _shot(mode + "-05-incompatible")
	var restored_plate: PartNode = assembly._part_nodes[0]
	await _click(_project(restored_plate.get_port_global_position(&"h16_front")))
	_check(not assembly.placement_active and assembly.graph.links.size() > before.links.size() and _confirmations == 2, mode + ": retry at another hole confirms a new attachment")
	_feedback_check("Attached", "check", mode + ": recovered attachment")
	await _key(KEY_Z, true)
	_check(assembly._snapshot() == before and _confirmations == 2, mode + ": retry is a single Undo step")
	await _click(tray.get_global_rect().get_center())
	await _motion(_project(Vector3(-0.13, PresetBuild.FLOOR_TOP, 0.07)))
	_feedback_check("Floor placement preview", "", mode + ": floor preview is not attachment")
	await _button(true)
	await _button(false)
	_check(not assembly.placement_active and assembly.graph.parts.size() == before.parts.size() + 1 and assembly.graph.links == before.links and _confirmations == 2, mode + ": floor placement leaves the part explicitly unattached without sound")
	_feedback_check("Not attached", "", mode + ": floor result and shape stay distinct")
	await _shot(mode + "-06-floor")


func _socket(assembly: AssemblyMode, position: Vector3, tag: StringName, offset: Vector3, normal: Vector3) -> PartNode:
	var definition := PartDef.new()
	definition.id = &"feedback_test_socket"
	definition.display_name = "Test socket"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.012, 0.012)
	definition.mesh = mesh
	var port := Port.new()
	port.id = &"mount"
	port.local_position = offset + normal * 0.006
	port.local_normal = normal
	port.tag = tag
	port.accepts = [tag]
	definition.ports = [port]
	return assembly.spawn_part(definition, Transform3D(Basis.IDENTITY, position))


func _feedback_check(title: String, marker: String, label: String) -> void:
	var feedback: AttachmentFeedback = _main._attachment_feedback
	_check(feedback._card.visible and feedback._title.text == _main.tr(title), label + " (" + feedback._title.text + ")")
	_check(feedback._markers[0].visible == not marker.is_empty() and (marker.is_empty() or feedback._marker_icons[0].texture == feedback._icons[marker]), label + " marker")
	_check(feedback._title.size.y >= feedback._title.get_minimum_size().y and feedback._detail.size.y >= feedback._detail.get_minimum_size().y, label + " copy fits")


func _project(point: Vector3) -> Vector2:
	return root.get_camera_3d().unproject_position(point)


func _motion(position: Vector2, mask := 0) -> void:
	if not _capture.is_empty():
		Input.warp_mouse(position)
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.relative = position - _pointer
	event.button_mask = mask
	_pointer = position
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	await process_frame


func _button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = _pointer
	event.global_position = _pointer
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	await process_frame


func _click(position: Vector2) -> void:
	await _motion(position)
	await _button(true)
	await _button(false)


func _key(code: Key, command := false, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = command
	event.shift_pressed = shift
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _shot(id: String) -> void:
	if _capture.is_empty():
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_capture.path_join(id + ".png")) == OK, id + " captured")


func _check(result: bool, label: String) -> void:
	_checks += 1
	if not result:
		_failures += 1
		push_error(label)
