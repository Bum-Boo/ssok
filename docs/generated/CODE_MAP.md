# 파일 구조와 코드 위치

자동 생성: `python3 tools/docs/maintain.py --write`. 이 checkout의 위치 지도이며 구현 검증 보고서가 아니에요.
수정 진입점은 [START_HERE](../START_HERE.md), 데이터 관계는 [DATA_MODEL](../DATA_MODEL.md)를 읽어요.

## 디렉터리 트리

```text
ssok/
  project.godot
  scenes/
    app.gd
    main.gd
  src/
    assembly/  (6 GDScript files)
    blocks/  (1 GDScript files)
    core/  (24 GDScript files)
    library/  (7 GDScript files)
    profiles/  (1 GDScript files)
    runtime/  (35 GDScript files)
    screens/  (5 GDScript files)
    ui/  (52 GDScript files)
  presets/
  assets/
    blender/
    branding/
    construction_kit/
    featured_robots/
    fonts/
    humanoid/
    icons/
    kenney/
    learning_biped/
    locales/
    materials/
    meshes/
    modular_humanoid/
    part_thumbnails/
    parts/
    policies/
    power/
    shaders/
    stages/
    workbench/
  addons/
    beehave/
    godot_state_charts/
  tests/
    fixtures/
  tools/
    app_control/
    blender/
    ci/
    docs/
    fonts/
    godot/
    library/
    localization/
    lookdev/
    motion_lab/
    release/
    rl_lab/
  .github/
    workflows/
  docs/
    START_HERE.md / STATUS.md
    DATA_MODEL.md / FLOWS.md
    POLICIES.md / MAINTENANCE.md
    context.json
    adr/
    generated/
    evidence/  (open only relevant reports)
```

## 자체 GDScript 클래스 위치

서드파티 내부와 빌드 산출물은 펼치지 않아요. `.uid`는 클래스 본문이 아니에요.

| 파일 | 선언된 클래스 |
|---|---|
| [presets/arm.gd](../../presets/arm.gd) | ArmPreset |
| [presets/beginner_builds.gd](../../presets/beginner_builds.gd) | BeginnerBuilds |
| [presets/biped.gd](../../presets/biped.gd) | BipedPreset |
| [presets/biped_gait.gd](../../presets/biped_gait.gd) | BipedGait |
| [presets/biped_motion.gd](../../presets/biped_motion.gd) | BipedMotion |
| [presets/claw_crane.gd](../../presets/claw_crane.gd) | ClawCranePreset |
| [presets/construction_kit_humanoid.gd](../../presets/construction_kit_humanoid.gd) | ConstructionKitHumanoidPreset |
| [presets/dash.gd](../../presets/dash.gd) | DashPreset |
| [presets/humanoid.gd](../../presets/humanoid.gd) | HumanoidPreset |
| [presets/humanoid_motion.gd](../../presets/humanoid_motion.gd) | HumanoidMotion |
| [presets/modular_humanoid.gd](../../presets/modular_humanoid.gd) | ModularHumanoidPreset |
| [presets/preset_build.gd](../../presets/preset_build.gd) | PresetBuild |
| [presets/pup.gd](../../presets/pup.gd) | PupPreset |
| [presets/robot_lineup.gd](../../presets/robot_lineup.gd) | RobotLineup |
| [presets/robot_showcase.gd](../../presets/robot_showcase.gd) | RobotShowcase |
| [presets/rover.gd](../../presets/rover.gd) | RoverPreset |
| [presets/yaw_biped.gd](../../presets/yaw_biped.gd) | YawBipedPreset |
| [scenes/app.gd](../../scenes/app.gd) | (scene script) |
| [scenes/main.gd](../../scenes/main.gd) | (scene script) |
| [src/assembly/assembly_mode.gd](../../src/assembly/assembly_mode.gd) | AssemblyMode |
| [src/assembly/part_node.gd](../../src/assembly/part_node.gd) | PartNode |
| [src/assembly/port_indicators.gd](../../src/assembly/port_indicators.gd) | PortIndicators |
| [src/assembly/port_wire_controller.gd](../../src/assembly/port_wire_controller.gd) | PortWireController |
| [src/assembly/transform_gizmo.gd](../../src/assembly/transform_gizmo.gd) | TransformGizmo |
| [src/assembly/wire_visuals.gd](../../src/assembly/wire_visuals.gd) | WireVisuals |
| [src/blocks/servo_program.gd](../../src/blocks/servo_program.gd) | ServoProgram |
| [src/core/app_controller.gd](../../src/core/app_controller.gd) | AppController |
| [src/core/board_profile.gd](../../src/core/board_profile.gd) | BoardProfile |
| [src/core/campaign_course.gd](../../src/core/campaign_course.gd) | CampaignCourse |
| [src/core/campaign_field.gd](../../src/core/campaign_field.gd) | CampaignField |
| [src/core/campaign_missions.gd](../../src/core/campaign_missions.gd) | CampaignMissions |
| [src/core/campaign_recipes.gd](../../src/core/campaign_recipes.gd) | CampaignRecipes |
| [src/core/connection_graph.gd](../../src/core/connection_graph.gd) | ConnectionGraph |
| [src/core/field_mission_recipes.gd](../../src/core/field_mission_recipes.gd) | FieldMissionRecipes |
| [src/core/field_mission_scenery.gd](../../src/core/field_mission_scenery.gd) | FieldMissionScenery |
| [src/core/final_mission_builds.gd](../../src/core/final_mission_builds.gd) | FinalMissionBuilds |
| [src/core/final_mission_field.gd](../../src/core/final_mission_field.gd) | FinalMissionField |
| [src/core/gallery_field.gd](../../src/core/gallery_field.gd) | GalleryField |
| [src/core/gallery_missions.gd](../../src/core/gallery_missions.gd) | GalleryMissions |
| [src/core/part_def.gd](../../src/core/part_def.gd) | PartDef |
| [src/core/part_names.gd](../../src/core/part_names.gd) | PartNames |
| [src/core/part_tray.gd](../../src/core/part_tray.gd) | PartTray |
| [src/core/port.gd](../../src/core/port.gd) | Port |
| [src/core/project_store.gd](../../src/core/project_store.gd) | ProjectStore |
| [src/core/stage_catalog.gd](../../src/core/stage_catalog.gd) | StageCatalog |
| [src/core/stage_definition.gd](../../src/core/stage_definition.gd) | StageDefinition |
| [src/core/stage_level.gd](../../src/core/stage_level.gd) | StageLevel |
| [src/core/stage_levels.gd](../../src/core/stage_levels.gd) | StageLevels |
| [src/core/stage_progress.gd](../../src/core/stage_progress.gd) | StageProgress |
| [src/core/stage_tutorials.gd](../../src/core/stage_tutorials.gd) | StageTutorials |
| [src/library/library_config.gd](../../src/library/library_config.gd) | LibraryConfig |
| [src/library/library_rules.gd](../../src/library/library_rules.gd) | LibraryRules |
| [src/library/library_session.gd](../../src/library/library_session.gd) | LibrarySession |
| [src/library/library_thumbnail.gd](../../src/library/library_thumbnail.gd) | LibraryThumbnail |
| [src/library/robot_tags.gd](../../src/library/robot_tags.gd) | RobotTags |
| [src/library/share_code.gd](../../src/library/share_code.gd) | ShareCode |
| [src/library/supabase_library.gd](../../src/library/supabase_library.gd) | SupabaseLibrary |
| [src/profiles/learner_program.gd](../../src/profiles/learner_program.gd) | LearnerProgram |
| [src/runtime/agent_camera_loop.gd](../../src/runtime/agent_camera_loop.gd) | AgentCameraLoop |
| [src/runtime/agent_desktop_bridge.gd](../../src/runtime/agent_desktop_bridge.gd) | AgentDesktopBridge |
| [src/runtime/agent_goal_inbox.gd](../../src/runtime/agent_goal_inbox.gd) | AgentGoalInbox |
| [src/runtime/bundled_biped_motion.gd](../../src/runtime/bundled_biped_motion.gd) | BundledBipedMotion |
| [src/runtime/campaign_observation.gd](../../src/runtime/campaign_observation.gd) | CampaignObservation |
| [src/runtime/contact_button.gd](../../src/runtime/contact_button.gd) | ContactButton |
| [src/runtime/contact_gripper.gd](../../src/runtime/contact_gripper.gd) | ContactGripper |
| [src/runtime/drive_motor.gd](../../src/runtime/drive_motor.gd) | DriveMotor |
| [src/runtime/field_mission_observation.gd](../../src/runtime/field_mission_observation.gd) | FieldMissionObservation |
| [src/runtime/final_mission_observation.gd](../../src/runtime/final_mission_observation.gd) | FinalMissionObservation |
| [src/runtime/gallery_observation.gd](../../src/runtime/gallery_observation.gd) | GalleryObservation |
| [src/runtime/gear_constraint.gd](../../src/runtime/gear_constraint.gd) | GearConstraint |
| [src/runtime/kit_humanoid_motion.gd](../../src/runtime/kit_humanoid_motion.gd) | KitHumanoidMotion |
| [src/runtime/learned_biped_motion.gd](../../src/runtime/learned_biped_motion.gd) | LearnedBipedMotion |
| [src/runtime/led_device.gd](../../src/runtime/led_device.gd) | LEDDevice |
| [src/runtime/line_sensor.gd](../../src/runtime/line_sensor.gd) | LineSensor |
| [src/runtime/manual_controller.gd](../../src/runtime/manual_controller.gd) | ManualController |
| [src/runtime/mini_runtime.gd](../../src/runtime/mini_runtime.gd) | MiniRuntime |
| [src/runtime/motion_lab_client.gd](../../src/runtime/motion_lab_client.gd) | MotionLabClient |
| [src/runtime/motion_policy.gd](../../src/runtime/motion_policy.gd) | MotionPolicy |
| [src/runtime/motion_snapshot.gd](../../src/runtime/motion_snapshot.gd) | MotionSnapshot |
| [src/runtime/motion_trial.gd](../../src/runtime/motion_trial.gd) | MotionTrial |
| [src/runtime/pickup_policy.gd](../../src/runtime/pickup_policy.gd) | PickupPolicy |
| [src/runtime/pickup_scenario_store.gd](../../src/runtime/pickup_scenario_store.gd) | PickupScenarioStore |
| [src/runtime/pickup_trial.gd](../../src/runtime/pickup_trial.gd) | PickupTrial |
| [src/runtime/power_net.gd](../../src/runtime/power_net.gd) | PowerNet |
| [src/runtime/quadruped_gait.gd](../../src/runtime/quadruped_gait.gd) | QuadrupedGait |
| [src/runtime/robot_motion_program.gd](../../src/runtime/robot_motion_program.gd) | RobotMotionProgram |
| [src/runtime/robot_topology.gd](../../src/runtime/robot_topology.gd) | RobotTopology |
| [src/runtime/run_mode.gd](../../src/runtime/run_mode.gd) | RunMode |
| [src/runtime/servo_drive.gd](../../src/runtime/servo_drive.gd) | ServoDrive |
| [src/runtime/sonar_beam.gd](../../src/runtime/sonar_beam.gd) | SonarBeam |
| [src/runtime/sonar_sensor.gd](../../src/runtime/sonar_sensor.gd) | SonarSensor |
| [src/runtime/stage_evaluator.gd](../../src/runtime/stage_evaluator.gd) | StageEvaluator |
| [src/runtime/wiring.gd](../../src/runtime/wiring.gd) | Wiring |
| [src/screens/library_screen.gd](../../src/screens/library_screen.gd) | LibraryScreen |
| [src/screens/loading_screen.gd](../../src/screens/loading_screen.gd) | LoadingScreen |
| [src/screens/menu_screen.gd](../../src/screens/menu_screen.gd) | MenuScreen |
| [src/screens/stage_select_screen.gd](../../src/screens/stage_select_screen.gd) | StageSelectScreen |
| [src/screens/title_screen.gd](../../src/screens/title_screen.gd) | TitleScreen |
| [src/ui/agent_trace_panel.gd](../../src/ui/agent_trace_panel.gd) | AgentTracePanel |
| [src/ui/attachment_feedback.gd](../../src/ui/attachment_feedback.gd) | AttachmentFeedback |
| [src/ui/blender_camera.gd](../../src/ui/blender_camera.gd) | BlenderCamera |
| [src/ui/block_program_panel.gd](../../src/ui/block_program_panel.gd) | BlockProgramPanel |
| [src/ui/browser_evidence.gd](../../src/ui/browser_evidence.gd) | BrowserEvidence |
| [src/ui/browser_route_evidence.gd](../../src/ui/browser_route_evidence.gd) | (scene script) |
| [src/ui/camera_pad.gd](../../src/ui/camera_pad.gd) | CameraPad |
| [src/ui/fly_camera.gd](../../src/ui/fly_camera.gd) | FlyCamera |
| [src/ui/guide_highlight.gd](../../src/ui/guide_highlight.gd) | GuideHighlight |
| [src/ui/interface_preferences.gd](../../src/ui/interface_preferences.gd) | InterfacePreferences |
| [src/ui/kit/kit.gd](../../src/ui/kit/kit.gd) | Kit |
| [src/ui/kit/kit_button.gd](../../src/ui/kit/kit_button.gd) | KitButton |
| [src/ui/kit/kit_card.gd](../../src/ui/kit/kit_card.gd) | KitCard |
| [src/ui/kit/kit_card_grid.gd](../../src/ui/kit/kit_card_grid.gd) | KitCardGrid |
| [src/ui/kit/kit_confirm.gd](../../src/ui/kit/kit_confirm.gd) | KitConfirm |
| [src/ui/kit/kit_drawer.gd](../../src/ui/kit/kit_drawer.gd) | KitDrawer |
| [src/ui/kit/kit_empty_state.gd](../../src/ui/kit/kit_empty_state.gd) | KitEmptyState |
| [src/ui/kit/kit_list_row.gd](../../src/ui/kit/kit_list_row.gd) | KitListRow |
| [src/ui/kit/kit_modal.gd](../../src/ui/kit/kit_modal.gd) | KitModal |
| [src/ui/kit/kit_number.gd](../../src/ui/kit/kit_number.gd) | KitNumber |
| [src/ui/kit/kit_part_tile.gd](../../src/ui/kit/kit_part_tile.gd) | KitPartTile |
| [src/ui/kit/kit_project_file.gd](../../src/ui/kit/kit_project_file.gd) | KitProjectFile |
| [src/ui/kit/kit_segmented.gd](../../src/ui/kit/kit_segmented.gd) | KitSegmented |
| [src/ui/kit/kit_select.gd](../../src/ui/kit/kit_select.gd) | KitSelect |
| [src/ui/kit/kit_stage_overview.gd](../../src/ui/kit/kit_stage_overview.gd) | KitStageOverview |
| [src/ui/kit/kit_stepper.gd](../../src/ui/kit/kit_stepper.gd) | KitStepper |
| [src/ui/kit/kit_toast.gd](../../src/ui/kit/kit_toast.gd) | KitToast |
| [src/ui/kit/ssok_theme_builder.gd](../../src/ui/kit/ssok_theme_builder.gd) | SsokThemeBuilder |
| [src/ui/kit/ssok_tokens.gd](../../src/ui/kit/ssok_tokens.gd) | SsokTokens |
| [src/ui/kit/ssok_type.gd](../../src/ui/kit/ssok_type.gd) | SsokType |
| [src/ui/library_browser.gd](../../src/ui/library_browser.gd) | LibraryBrowser |
| [src/ui/library_upload_dialog.gd](../../src/ui/library_upload_dialog.gd) | LibraryUploadDialog |
| [src/ui/motion_lab_panel.gd](../../src/ui/motion_lab_panel.gd) | MotionLabPanel |
| [src/ui/part_card.gd](../../src/ui/part_card.gd) | PartCard |
| [src/ui/pickup_lab_panel.gd](../../src/ui/pickup_lab_panel.gd) | PickupLabPanel |
| [src/ui/placement_toolbar.gd](../../src/ui/placement_toolbar.gd) | PlacementToolbar |
| [src/ui/project_panel.gd](../../src/ui/project_panel.gd) | ProjectPanel |
| [src/ui/settings_panel.gd](../../src/ui/settings_panel.gd) | SettingsPanel |
| [src/ui/ssok_locale.gd](../../src/ui/ssok_locale.gd) | SsokLocale |
| [src/ui/ssok_theme.gd](../../src/ui/ssok_theme.gd) | SsokTheme |
| [src/ui/stage_coach.gd](../../src/ui/stage_coach.gd) | StageCoach |
| [src/ui/stage_goal_display.gd](../../src/ui/stage_goal_display.gd) | StageGoalDisplay |
| [src/ui/stage_hud.gd](../../src/ui/stage_hud.gd) | StageHud |
| [src/ui/stage_panel.gd](../../src/ui/stage_panel.gd) | StagePanel |
| [src/ui/tutorial_panel.gd](../../src/ui/tutorial_panel.gd) | TutorialPanel |
| [src/ui/web_clipboard.gd](../../src/ui/web_clipboard.gd) | WebClipboard |
| [src/ui/wiring_panel.gd](../../src/ui/wiring_panel.gd) | WiringPanel |
| [src/ui/workbench_surface.gd](../../src/ui/workbench_surface.gd) | WorkbenchSurface |
| [src/ui/workshop_framing.gd](../../src/ui/workshop_framing.gd) | WorkshopFraming |
| [src/ui/workshop_guide.gd](../../src/ui/workshop_guide.gd) | WorkshopGuide |
| [src/ui/workshop_look.gd](../../src/ui/workshop_look.gd) | WorkshopLook |
| [src/ui/workshop_materials.gd](../../src/ui/workshop_materials.gd) | WorkshopMaterials |

보드와 언어는 논리 계층이에요. 실제 BoardProfile은 `src/core/`, MiniRuntime은
`src/runtime/`에 있어요. `src/profiles/`의 폴더 존재만으로 구현을 판단하지 않아요.
