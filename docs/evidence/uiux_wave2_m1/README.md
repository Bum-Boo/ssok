# SSOK UI/UX Wave 2 마일스톤 1

2026-12-03 · `feat/uiux-overhaul` · Windows · Godot `4.7.2.stable.official.ed1daf0bf`

- Wave 1 통합 커밋 `1f4a0fddbc102cfd230eb2a6827b54fb96b713b1`. 부모는 UI 키트·글꼴 `d1be89e6fbac5049e11696d26fdc535b8f69a219`과 카메라·3D 배선 `a003879fdb48bb924999d532dc6edbe91f126347`이에요. 양쪽에 있던 회전 아이콘은 키트 쪽 자산을 택했어요.
- 구현 커밋 `5f336f16729c160556aad674c61cb9c46b1c71b5`. 이 보고서는 후속 기록 커밋에 들어 있어요.
- [ADR 0050](../../adr/0050-robot-library-discovery.md)은 로봇 라이브러리 진입과 사본 열기, [ADR 0051](../../adr/0051-block-auto-apply-and-checklist.md)은 배선 체크리스트와 블록 자동 반영을 기록해요. 통합 중 번호가 겹친 Wave 1 카메라 결정을 [ADR 0052](../../adr/0052-viewport-gestures-and-direct-wiring.md)로 옮겼어요.

## 구현과 확인 범위

- 타이틀은 번들 썸네일 3장과 라이브러리 진입을 표시해요. 서버가 설정된 상황에서 타이틀의 요청은 0건이고, 진입 후 커뮤니티 목록을 불러와요. 추천 5종은 전용 탭이나 빈 목록의 안내 아래에서 열 수 있어요. 깨끗한 작업장은 한 번에 정지된 사본을 열고, 저장하지 않은 작업이 있으면 교체 여부를 물어요. 스테이지는 원래 작업을 저장하고 자유 제작에서 사본을 열어요.
- 배선은 실제 그래프의 미연결 포트와 단계별 추천을 표시해요. 새 연결 행동과 기존 수동 선택, 3D 포트 클릭, 3D 호버 표시가 같은 그래프를 사용해요. 중복 부품에만 서수를 붙여요. 배터리 스위치는 위, 투시와 범례는 아래 보기에 있어요.
- 블록을 편집하면 300ms 뒤 유효한 코드가 반영돼요. 코드 탭에서 직접 편집한 경우 두 초안을 보존하고 선택을 받아요. 보드에서 제공하는 블록은 색 칩 목록에 표시돼요. 선택 뒤 삽입, 드래그 정렬과 제어 블록 안 들여쓰기를 검사해요. 스테이지의 수동 반영 안내는 제거했어요.
- 저장소의 `tools/localization/uiux_wave2_m1_messages.json`에서 원문 50건과 세 번역을 함께 관리해요. 회전 아이콘은 유지하고, 문자 레이블은 글꼴에 있는 기존 번역의 방향 이름을 사용해요.

## 검증

Wave 1 통합 직후 다음 4개 검사를 통과했어요. Godot는 항상 `--headless`로 실행했어요.

| 검사 | 결과 |
| --- | --- |
| `godot --headless --path . --import --quit` | 통과 |
| `tests/blender_camera_check.gd` | 통과 |
| `tests/port_click_wiring_check.gd` | 통과 |
| `tests/ui_kit_components_check.gd` | 통과 |

`tests/ui_kit_boundary_check.gd` 기본 모드의 측정값은 키트 밖 테마 override **100건**, 직접 `StyleBoxFlat` 생성 **8건**이에요. 이번 변경의 신규 override는 0건이에요. 남은 기존 화면 이관은 마일스톤 2 범위예요.

`python tools/docs/maintain.py --check --base 1f4a0fd`와 `git diff --check`를 통과했어요.

최종 헤드리스 검사 120개가 모두 통과했어요. 이 저장소의 실행기는 `tools/ci/verify.py`예요. `--headless-only --list`로 얻은 전체 목록을 겹치지 않게 나누고, `--match`로 같은 검사를 실행했어요. 누락은 0개예요. 최초 실행에서 `game_flow_check`는 병렬 실행 중 시간 초과였고, `workshop_emphasis_check`와 `tests-test_release_documents.py`는 라이브러리의 새 타입 역할과 패키지 문서 경로를 반영한 뒤 다시 통과했어요. 마지막 파일 메뉴 수정 후에는 관련 라이브러리 UI, 키보드, 번역과 테마 경계 검사도 다시 통과했어요.

직접 실행한 무창 import, 시작 장면 로드, 영어 세션의 `localization_check.gd`와 `ui_kit_boundary_check.gd`도 통과했어요. 번역 검사에는 단언 75,388개가 포함됐어요. 무창 Web 레이아웃 검사에서 화면 좌표 122개를 수집했고, 로컬 Web 팩 감사에서 리소스 1,239개와 오류 0건을 확인했어요.

로컬 Web 팩의 Chrome 헤드리스 조작 검사 10건도 통과했어요. 프로젝트 가져오기·내보내기, 블록 추가·값 입력과 자동 반영, 실제 포트 재배선과 실행 취소·다시 실행, 페이지 새로 고침 후 프로젝트 복원을 확인했어요. 1152×577 작업실을 캡처했고 브라우저 오류는 0건이에요. 커뮤니티 목록, 좋아요, 신고와 공유 경로는 테스트용 전송으로 검증했어요.

| Check | Result | Seconds |
| --- | --- | ---: |
| `import` | PASS | 5.0 |
| `scene-load` | PASS | 1.9 |
| `agent_camera_hold_check` | PASS | 99.4 |
| `agent_camera_kit_check` | PASS | 39.8 |
| `agent_camera_loop_check` | PASS | 39.6 |
| `agent_goal_ui_check` | PASS | 39.7 |
| `app_controller_check` | PASS | 39.6 |
| `assembly_snap_check` | PASS | 1.8 |
| `authoring_ui_check` | PASS | 40.2 |
| `beginner_course_check` | PASS | 285.2 |
| `biped_app_check` | PASS | 140.8 |
| `biped_board_clearance_check` | PASS | 12.0 |
| `biped_motion_check` | PASS | 3.8 |
| `blender_camera_check` | PASS | 1.5 |
| `blender_edit_check` | PASS | 1.6 |
| `block_program_check` | PASS | 39.9 |
| `browser_evidence_check` | PASS | 34.6 |
| `construction_kit_check` | PASS | 7.3 |
| `construction_kit_motion_check` | PASS | 43.1 |
| `construction_kit_store_check` | PASS | 18.0 |
| `construction_kit_ui_check` | PASS | 44.2 |
| `control_flow_check` | PASS | 52.0 |
| `core_authoring_check` | PASS | 46.6 |
| `device_kit_ports_check` | PASS | 1.9 |
| `font_coverage_check` | PASS | 13.2 |
| `game_flow_check` | PASS | 196.5 |
| `generic_gripper_check` | PASS | 1.1 |
| `humanoid_contract_check` | PASS | 1.1 |
| `humanoid_motion_check-walk` | PASS | 8.8 |
| `humanoid_motion_check-backward` | PASS | 7.9 |
| `humanoid_motion_check-pick` | PASS | 7.8 |
| `humanoid_motion_check-run` | PASS | 11.6 |
| `humanoid_motion_check-walk-reverse-links` | PASS | 11.3 |
| `humanoid_motion_check-run-reverse-links` | PASS | 9.6 |
| `humanoid_motion_check-run-settle-frames=181` | PASS | 7.0 |
| `humanoid_ui_check` | PASS | 45.1 |
| `humanoid_ui_check-modular` | PASS | 42.5 |
| `interface_preferences_check` | PASS | 65.6 |
| `keyboard_navigation_check` | PASS | 36.9 |
| `kit_robot_runtime_check` | PASS | 184.5 |
| `learned_app_check` | PASS | 34.7 |
| `learned_policy_check` | PASS | 35.2 |
| `learned_tracking_check` | PASS | 39.0 |
| `learner_language_check` | PASS | 1.1 |
| `library_check` | PASS | 63.3 |
| `library_ui_check` | PASS | 99.4 |
| `lineup_refit_check` | PASS | 0.6 |
| `localization_check` | PASS | 18.9 |
| `manual_control_check` | PASS | 5.5 |
| `material_assets_check` | PASS | 1.7 |
| `mesh_assets_check` | PASS | 1.8 |
| `modular_humanoid_check-walk` | PASS | 1.6 |
| `modular_humanoid_check-pick` | PASS | 2.0 |
| `modular_humanoid_check-pick-reverse-links` | PASS | 1.9 |
| `modular_pickup_parallel_check` | PASS | 10.6 |
| `motion_lab_check` | PASS | 42.6 |
| `motion_lab_ui_check` | PASS | 54.2 |
| `parts_freedom_blocks_check` | PASS | 1.1 |
| `parts_freedom_mechanics_check` | PASS | 33.1 |
| `parts_freedom_runtime_check` | PASS | 3.3 |
| `parts_freedom_workshop_check` | PASS | 26.6 |
| `parts_pack_button_check` | PASS | 2.9 |
| `parts_pack_environment_check` | PASS | 10.7 |
| `parts_pack_gears_check` | PASS | 11.9 |
| `parts_pack_inventory_check` | PASS | 38.9 |
| `parts_pack_led_check` | PASS | 0.9 |
| `parts_pack_line_check` | PASS | 3.9 |
| `parts_tray_check` | PASS | 33.4 |
| `pickup_bridge_ui_check` | PASS | 34.8 |
| `pickup_lab_ui_check` | PASS | 34.8 |
| `pickup_store_check` | PASS | 38.4 |
| `pickup_trial_check` | PASS | 64.5 |
| `port_click_wiring_check` | PASS | 142.2 |
| `port_indicators_check` | PASS | 2.3 |
| `power_net_check` | PASS | 0.7 |
| `project_store_check` | PASS | 74.9 |
| `quadruped_gait_check` | PASS | 47.7 |
| `relative_code_check` | PASS | 1.3 |
| `robot_car_check` | PASS | 2.5 |
| `robot_lineup_presets_check` | PASS | 36.5 |
| `run_mode_check` | PASS | 4.5 |
| `scene_workshop_ui_check` | PASS | 114.4 |
| `servo_torque_budget_check` | PASS | 0.5 |
| `snap_build_check` | PASS | 1.1 |
| `snap_build_input_check` | PASS | 28.1 |
| `sonar_stage_check` | PASS | 150.6 |
| `stage_authoring_check` | PASS | 52.3 |
| `stage_coach_check` | PASS | 126.6 |
| `stage_contract_check` | PASS | 93.1 |
| `stage_own_build_check` | PASS | 117.7 |
| `stage_ui_check` | PASS | 23.4 |
| `tutorial_ui_check` | PASS | 39.5 |
| `ui_kit_boundary_check` | PASS | 0.5 |
| `ui_kit_components_check` | PASS | 0.7 |
| `viewport_framing_check` | PASS | 38.4 |
| `wire_visuals_check` | PASS | 15.0 |
| `workshop_compact_check` | PASS | 84.4 |
| `workshop_emphasis_check` | PASS | 35.8 |
| `workshop_goal_observation_check` | PASS | 184.7 |
| `workshop_goal_space_check` | PASS | 121.1 |
| `workshop_look_check` | PASS | 47.7 |
| `workshop_presentation_check` | PASS | 75.3 |
| `workshop_road_check` | PASS | 0.5 |
| `workshop_run_label_check` | PASS | 18.0 |
| `workshop_ui_check` | PASS | 14.7 |
| `yaw_biped_check` | PASS | 0.9 |
| `tests-camera_experiment_check.py` | PASS | 0.3 |
| `tests-desktop_client_check.py` | PASS | 2.2 |
| `tests-desktop_session_check.py` | PASS | 3.8 |
| `tests-motion_mcp_check.py` | PASS | 8.4 |
| `tests-test_ci_verify.py` | PASS | 2.6 |
| `tests-test_desktop_package.py` | PASS | 0.3 |
| `tests-test_operator_doctor.py` | PASS | 0.2 |
| `tests-test_operator_release.py` | PASS | 0.5 |
| `tests-test_pickup_bridge.py` | PASS | 2.2 |
| `tests-test_release_documents.py` | PASS | 31.5 |
| `tools-docs-test_maintain.py` | PASS | 0.6 |
| `tools-motion_lab-test_races.py` | PASS | 1.6 |
| `tools-motion_lab-test_service.py` | PASS | 2.1 |
| `tools-rl_lab-test_rl_lab.py` | PASS | 1.5 |
