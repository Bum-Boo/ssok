extends SceneTree

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := BoardProfile.new()
	var source: String = "# Preserve comments and spacing\nfrom servo import Servo\narm = Servo(pin=9)\narm.write(90)\nsleep(0.05)\narm.write_relative(-20)\n"
	var decoded: Dictionary = ServoProgram.parse(source, profile)
	_check(not decoded.has("error"), "all runtime instructions have block representation")
	_check(ServoProgram.generate(decoded.instructions, profile).source == source, "untouched round-trip is lossless")
	_check(ServoProgram.parse("import os", profile).has("error"), "unsupported code cannot silently disappear")
	_check(ServoProgram.parse("arm.write(999)", profile).has("error"), "out-of-range blocks rejected")
	var restricted := BoardProfile.new()
	restricted.api = [BoardProfile.GENERIC_API[0], BoardProfile.GENERIC_API[1]]
	_check(ServoProgram.parse("sleep(1)", restricted).has("error"), "profile API determines available operations")
	var blocks: Array = [profile.defaults("servo"), profile.defaults("write"), profile.defaults("sleep"), profile.defaults("write_relative")]
	blocks[2].args.seconds = 0.05
	blocks[3].args.angle = -20
	var generated: Dictionary = ServoProgram.generate(blocks, profile)
	_check(not generated.has("error"), "profile defaults generate runnable code")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._load_preset(LegacyProjectFixture.arm(), LegacyProjectFixture.arm_code(), "")
	_check(main.blocks.palette.find_children("*", "Button", true, false).size() == profile.api.size(), "block palette generated from board descriptor")
	main.code_edit.text = generated.source
	main._on_run_pressed()
	await create_timer(0.2).timeout
	_check(not main.runtime.is_running(), "generated program completes")
	var drive: ServoDrive = main.run_mode.servo_on_pin(9)
	_check(drive != null, "generated binding resolves real wiring")
	_check(drive.powered and is_equal_approx(drive.target_deg, -20.0), "generated relative-angle block powers actual servo target")
	await create_timer(0.8).timeout
	_check(is_equal_approx(drive.current_deg, -20.0) and is_equal_approx(drive.joint.get_param(HingeJoint3D.PARAM_LIMIT_LOWER), deg_to_rad(-20.0)), "generated command advances physical hinge to target")
	_check(main.runtime._servos.has("arm"), "actual runtime receives declared servo")
	main._ensure_assembly_mode()
	main.program_tabs.current_tab = 2
	main.code_edit.text = source
	main.blocks.read_source(source)
	var wait_row: VBoxContainer = main.blocks.rows.get_child(2)
	var duration_field: LineEdit = wait_row.find_child("Argument_seconds", true, false)
	_check(duration_field.text == "0.05", "numeric block field displays the exact parsed duration")
	_check(not main.blocks.has_draft(), "reading a program establishes the block baseline")
	duration_field.text = "0.125"
	duration_field.text_changed.emit(duration_field.text)
	_check(main.blocks.has_draft() and is_equal_approx(main.blocks.instructions[4].args.seconds, 0.125), "decimal block editing preserves precision and marks a draft")
	await create_timer(0.45).timeout
	_check(main.code_edit.text.contains("sleep(0.125)") and not main.blocks.has_draft(), "visible Blocks changes reach Code within 0.5 seconds")
	duration_field.focus_exited.emit()
	duration_field.text = "-"
	duration_field.text_changed.emit(duration_field.text)
	_check(main.blocks.instructions[4].args.seconds == "-", "incomplete numeric text remains a draft while editing")
	duration_field.focus_exited.emit()
	_check(duration_field.text == "0.125" and main.blocks.instructions[4].args.seconds is float and main.blocks.instructions[4].args.seconds == 0.125, "leaving an incomplete field restores both the display and the block value")
	main.blocks._selected = 2
	main.blocks._add_block("sleep")
	_check(main.blocks.instructions[3].op == "sleep", "palette inserts after the selected block")
	_check(main.blocks.move_block(3, 2) and main.blocks.instructions[2].op == "sleep", "block moves before the target")
	main.blocks.read_source("while True:\n    sleep(0.5)\nsleep(0.125)\n")
	_check(main.blocks.move_block(2, 0, true), "drop into while moves a child block")
	var nested: Dictionary = ServoProgram.generate(main.blocks.instructions, main.blocks.profile)
	var parsed: Dictionary = ServoProgram.parse(nested.source, main.blocks.profile)
	_check(not parsed.has("error") and parsed.instructions.any(func(item: Dictionary) -> bool:
		return item.get("op") == "sleep" and item.get("indent", 0) == 4), "generated nested block retains indentation in ServoProgram")
	main.blocks.read_source(source)
	main.code_edit.text = "# newer learner code"
	main.blocks._add_block("sleep")
	await create_timer(0.45).timeout
	_check(main.blocks._conflict.visible and main.blocks.has_draft() and main.code_edit.text == "# newer learner code", "debounce shows the conflict and preserves manual code")
	main.blocks._apply()
	_check(main.code_edit.text == "# newer learner code", "stale blocks cannot overwrite new code")
	_check(main.blocks._source_at_load == source, "conflict remains until explicitly reread")
	main.blocks.read_source(main.code_edit.text)
	main.blocks.instructions.append(profile.defaults("servo"))
	main.blocks._apply()
	_check(main.code_edit.text.contains("arm = Servo(9)"), "fresh blocks update editor without running")
	_check(not main.mode_button.button_pressed, "applying blocks does not start physics")
	main._load_preset(LegacyProjectFixture.arm(), LegacyProjectFixture.arm_code(), "")
	var clean_source: String = main.code_edit.text
	main.blocks.instructions.append(profile.defaults("sleep"))
	_check(main._workspace_key() != main._clean_workspace, "unapplied blocks mark the workspace as unsaved")
	main.blocks._request_read()
	_check(main.blocks._read_confirmation.visible and main.blocks.has_draft(), "reading code asks before replacing a block draft")
	main.blocks._read_confirmation.close()
	main._request_starter(main._on_biped_pressed)
	_check(main._replace_dialog.visible and main.code_edit.text == clean_source, "starter replacement preserves pending block draft until confirmed")
	main._replace_dialog.close()
	var prepared: Dictionary = main._prepare_project_document()
	_check(prepared.source.ends_with("sleep(0.5)") and main.code_edit.text == prepared.source, "save preparation includes unapplied blocks and updates the editor")
	_check(not main.blocks.has_draft() and not main.mode_button.button_pressed, "save preparation commits blocks without running")
	main.blocks.instructions.append(profile.defaults("sleep"))
	main.code_edit.text = "# independently edited code"
	var conflicted: Dictionary = main._prepare_project_document()
	_check(conflicted.has("error") and main.blocks.has_draft() and main.code_edit.text == "# independently edited code", "save refuses code/block conflict while preserving both drafts")
	main.blocks.read_source(main.code_edit.text)
	main.blocks.instructions.append({"op": "sleep", "args": {"seconds": "invalid"}})
	_check(main._prepare_project_document().has("error") and main.blocks.has_draft(), "invalid block values remain recoverable and cannot be silently omitted from save")
	main._load_preset(LegacyProjectFixture.arm(), "unsupported source", "")
	_check(not main.blocks.has_draft() and main.blocks.instructions.is_empty(), "opening a project cannot retain another project's block draft")
	main.blocks._apply()
	_check(main.code_edit.text == "unsupported source", "an unrepresentable imported program cannot be cleared by empty blocks")
	main.free()
	await process_frame
	await process_frame
	print("block_program_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL " + description)
