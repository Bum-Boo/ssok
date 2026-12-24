# SSOK Wave 1 B 카메라·배치·3D 배선 검증

2026-12-03 · Codex · Windows · Godot 4.7.2 stable `ed1daf0bf` · 헤드리스

| 항목 | Git 참조 |
|---|---|
| 기준 | `origin/feat/stage123-coach` · `ca3caaec889fa987bed2f8d8a50bd56d6647326b` |
| 구현 | `feat/uiux-camera-3dwire` · `19ccd4b1189cf7ce0fcef3ef521d39f550480645` |
| 릴리스 문서 패키징 | `9672fda5ee718f5c2aaa3ed726ec87bd93838433` |

## 변경

- 트랙패드와 마우스 입력을 늘렸어요. 오른쪽 드래그, Alt+왼쪽 드래그, 빈 바닥 드래그와 두 손가락 스와이프로 시점을 돌려요. 짧은 우클릭은 배치·변형을 취소하고, 배치 중 휠은 줌에 쓰여요.
- 카메라 패드와 배치 도구줄을 독립 위젯으로 구성했어요. 트레이를 탭해 부품을 집고 구멍을 탭해 놓을 수 있어요. 호환 구멍의 후광은 화면에서 지름 24 px 이상이며 선택 반경은 24 px예요.
- 3D 전기 포트 클릭과 배선 탭이 같은 그래프 연결 명령을 사용해요. 연결 중에는 미리보기 선과 호환 여부를 보여요. 2단계 모터 드라이버의 전원 출력과 모터 단자 한 쌍이 같은 좌표에 있어 표시 링만 벌렸어요. 그래프의 포트와 부품 변환은 그대로 유지돼요.
- 초급 코치가 배선할 두 포트를 월드 라벨로 가리켜요. 네 언어에 버튼·툴팁·안내·거부 이유를 반영했어요. 기존 번들 글꼴에 없는 일부 기호는 버튼 아이콘, 번역된 버튼 이름 또는 원으로 감싼 숫자로 표시해요.

[ADR 0052](../../adr/0052-viewport-gestures-and-direct-wiring.md) · [조작법](../../CONTROLS.md)

## Windows 헤드리스 결과

`godot`은 로컬 Godot 4.7.2 Windows 콘솔 실행 파일로 실행했어요.

| 명령 | 결과 |
|---|---|
| `godot --headless --path . --import --quit` | 종료 0 |
| `godot --headless --path . --quit` | 종료 0 |
| `godot --headless --path . --language en --script tests/localization_check.gd` | 73,259개 검사 통과 |
| `godot --headless --path . --script tests/blender_camera_check.gd` | 통과. 드래그·핀치·배치 줌·짧은 우클릭과 숫자 줄 축 시점, 24 px 스냅 확인 |
| `godot --headless --path . --script tests/port_click_wiring_check.gd` | 106개 검사 통과. 스테이지 1~3의 미연결 포트를 3D 클릭으로 연결하고, 부품 변환의 정확한 일치와 Undo/Redo를 확인 |
| `godot --headless --path . --language en --script tests/snap_build_input_check.gd` | 40개 검사 통과. 트레이 탭·드래그와 배치 도구줄로 마지막 구멍 유지 확인 |
| `godot --headless --path . --fixed-fps 60 --script build/verification-wave1/hud_probe.gd` | 32개 조합 통과. 네 언어, 두 테마, 1280×720·1440×900·1152×648·1280×720 150% 확대의 버튼 크기, 영역, 글리프와 아이콘을 검사 |
| `python tools/docs/maintain.py --check` | 통과 |
| `python -m unittest discover -s tools/docs -p 'test_*.py'` | 10개 검사 통과 |

## 전체 스위트

```powershell
python -X utf8 tools/ci/verify.py --headless-only --godot <Godot 4.7.2 콘솔 실행 파일> --output build/verification-wave1/full
```

이 브랜치의 전체 검증 명령은 `tools/ci/verify.py`에 있어요. 헤드리스 목록 **117개 모두 통과**했어요.
전체 실행을 시작한 뒤 배치 도구줄의 마지막 구멍 유지 동작을 보완했어요. 보완 전에 시작한 첫 8개
검사는 최종 앱으로 다시 실행했어요. 남은 작업실·Python 검사는 병렬로도 실행했어요.
이 실행에서 발견한 릴리스 문서 ZIP의 누락 3건을 고친 뒤 문서 압축·추출 검사를 다시 통과했어요.
설정·키보드·작업실 UI·코치·뷰포트 5종도 별도로 통과했어요.
117개 목록을 모두 검증한 뒤 중복으로 돌고 있던 순차 실행을 96개 통과 시점에 종료했어요.
아래 표는 최종 앱의 재검사, 순차 실행, 병렬 실행과 패키징 수정 후 재검사를 합쳐 검사당 한 결과를 기록해요.

로컬 `build/verification-wave1/final-results.json`에 검사별 명령, 실행 폴더와 종료 코드가 있어요.
원본 로그는 같은 폴더의 `full`, `final-prefix`, `tail`, `package-fix`, `viewport`에 있어요.

<details>
<summary>개별 검사 결과</summary>

| 검사 | 결과 | 실행 시간(초) | 실행 폴더 |
|---|---|---:|---|
| `import` | PASS | 5.3 | `final-prefix` |
| `scene-load` | PASS | 0.8 | `final-prefix` |
| `agent_camera_hold_check` | PASS | 50.9 | `final-prefix` |
| `agent_camera_kit_check` | PASS | 16.2 | `final-prefix` |
| `agent_camera_loop_check` | PASS | 51.3 | `final-prefix` |
| `agent_goal_ui_check` | PASS | 18.8 | `final-prefix` |
| `app_controller_check` | PASS | 13.3 | `final-prefix` |
| `assembly_snap_check` | PASS | 0.7 | `final-prefix` |
| `authoring_ui_check` | PASS | 16.3 | `full` |
| `beginner_course_check` | PASS | 148.7 | `full` |
| `biped_app_check` | PASS | 61.4 | `full` |
| `biped_board_clearance_check` | PASS | 2.8 | `full` |
| `biped_motion_check` | PASS | 2.4 | `full` |
| `blender_camera_check` | PASS | 0.8 | `full` |
| `blender_edit_check` | PASS | 0.6 | `full` |
| `block_program_check` | PASS | 12.1 | `full` |
| `browser_evidence_check` | PASS | 14.7 | `full` |
| `construction_kit_check` | PASS | 2.2 | `full` |
| `construction_kit_motion_check` | PASS | 16.1 | `full` |
| `construction_kit_store_check` | PASS | 7.5 | `full` |
| `construction_kit_ui_check` | PASS | 15.7 | `full` |
| `control_flow_check` | PASS | 13.5 | `full` |
| `core_authoring_check` | PASS | 14.4 | `full` |
| `device_kit_ports_check` | PASS | 0.6 | `full` |
| `game_flow_check` | PASS | 95.2 | `full` |
| `generic_gripper_check` | PASS | 0.5 | `full` |
| `humanoid_contract_check` | PASS | 0.4 | `full` |
| `humanoid_motion_check-walk` | PASS | 2.5 | `full` |
| `humanoid_motion_check-backward` | PASS | 2.4 | `full` |
| `humanoid_motion_check-pick` | PASS | 2.3 | `full` |
| `humanoid_motion_check-run` | PASS | 2.4 | `full` |
| `humanoid_motion_check-walk-reverse-links` | PASS | 2.5 | `full` |
| `humanoid_motion_check-run-reverse-links` | PASS | 2.7 | `full` |
| `humanoid_motion_check-run-settle-frames=181` | PASS | 2.4 | `full` |
| `humanoid_ui_check` | PASS | 13.2 | `full` |
| `humanoid_ui_check-modular` | PASS | 20.5 | `full` |
| `interface_preferences_check` | PASS | 19.1 | `full` |
| `keyboard_navigation_check` | PASS | 13.8 | `full` |
| `kit_robot_runtime_check` | PASS | 61.3 | `full` |
| `learned_app_check` | PASS | 18.1 | `full` |
| `learned_policy_check` | PASS | 11.0 | `full` |
| `learned_tracking_check` | PASS | 17.6 | `full` |
| `learner_language_check` | PASS | 0.7 | `full` |
| `library_check` | PASS | 12.7 | `full` |
| `library_ui_check` | PASS | 47.9 | `full` |
| `lineup_refit_check` | PASS | 0.4 | `full` |
| `localization_check` | PASS | 18.7 | `full` |
| `manual_control_check` | PASS | 2.6 | `full` |
| `material_assets_check` | PASS | 0.9 | `full` |
| `mesh_assets_check` | PASS | 0.9 | `full` |
| `modular_humanoid_check-walk` | PASS | 0.9 | `full` |
| `modular_humanoid_check-pick` | PASS | 1.0 | `full` |
| `modular_humanoid_check-pick-reverse-links` | PASS | 1.1 | `full` |
| `modular_pickup_parallel_check` | PASS | 7.3 | `full` |
| `motion_lab_check` | PASS | 29.2 | `full` |
| `motion_lab_ui_check` | PASS | 22.3 | `full` |
| `parts_freedom_blocks_check` | PASS | 0.5 | `full` |
| `parts_freedom_mechanics_check` | PASS | 13.4 | `full` |
| `parts_freedom_runtime_check` | PASS | 1.2 | `full` |
| `parts_freedom_workshop_check` | PASS | 16.8 | `full` |
| `parts_pack_button_check` | PASS | 1.3 | `full` |
| `parts_pack_environment_check` | PASS | 4.4 | `full` |
| `parts_pack_gears_check` | PASS | 3.7 | `full` |
| `parts_pack_inventory_check` | PASS | 28.9 | `full` |
| `parts_pack_led_check` | PASS | 0.7 | `full` |
| `parts_pack_line_check` | PASS | 1.9 | `full` |
| `parts_tray_check` | PASS | 15.8 | `full` |
| `pickup_bridge_ui_check` | PASS | 34.7 | `full` |
| `pickup_lab_ui_check` | PASS | 19.6 | `full` |
| `pickup_store_check` | PASS | 15.6 | `full` |
| `pickup_trial_check` | PASS | 18.2 | `full` |
| `port_click_wiring_check` | PASS | 49.0 | `full` |
| `port_indicators_check` | PASS | 0.7 | `full` |
| `power_net_check` | PASS | 0.8 | `full` |
| `project_store_check` | PASS | 19.3 | `full` |
| `quadruped_gait_check` | PASS | 15.8 | `full` |
| `relative_code_check` | PASS | 0.6 | `full` |
| `robot_car_check` | PASS | 1.2 | `full` |
| `robot_lineup_presets_check` | PASS | 20.2 | `full` |
| `run_mode_check` | PASS | 1.6 | `full` |
| `scene_workshop_ui_check` | PASS | 58.8 | `full` |
| `servo_torque_budget_check` | PASS | 0.4 | `full` |
| `snap_build_check` | PASS | 0.9 | `full` |
| `snap_build_input_check` | PASS | 14.9 | `full` |
| `sonar_stage_check` | PASS | 76.3 | `full` |
| `stage_authoring_check` | PASS | 25.1 | `full` |
| `stage_coach_check` | PASS | 61.1 | `full` |
| `stage_contract_check` | PASS | 35.7 | `full` |
| `stage_own_build_check` | PASS | 67.2 | `full` |
| `stage_ui_check` | PASS | 11.4 | `full` |
| `tutorial_ui_check` | PASS | 12.2 | `full` |
| `viewport_framing_check` | PASS | 13.3 | `full` |
| `wire_visuals_check` | PASS | 11.8 | `full` |
| `workshop_compact_check` | PASS | 41.2 | `full` |
| `workshop_emphasis_check` | PASS | 25.0 | `full` |
| `workshop_goal_observation_check` | PASS | 88.7 | `tail` |
| `workshop_goal_space_check` | PASS | 107.8 | `tail` |
| `workshop_look_check` | PASS | 13.9 | `tail` |
| `workshop_presentation_check` | PASS | 25.5 | `tail` |
| `workshop_road_check` | PASS | 0.5 | `tail` |
| `workshop_run_label_check` | PASS | 16.0 | `tail` |
| `workshop_ui_check` | PASS | 13.2 | `tail` |
| `yaw_biped_check` | PASS | 0.9 | `package-fix` |
| `tests-camera_experiment_check.py` | PASS | 0.5 | `tail` |
| `tests-desktop_client_check.py` | PASS | 2.5 | `tail` |
| `tests-desktop_session_check.py` | PASS | 1.1 | `tail` |
| `tests-motion_mcp_check.py` | PASS | 5.3 | `tail` |
| `tests-test_ci_verify.py` | PASS | 2.7 | `tail` |
| `tests-test_desktop_package.py` | PASS | 0.3 | `tail` |
| `tests-test_operator_doctor.py` | PASS | 0.2 | `tail` |
| `tests-test_operator_release.py` | PASS | 0.5 | `tail` |
| `tests-test_pickup_bridge.py` | PASS | 1.9 | `tail` |
| `tests-test_release_documents.py` | PASS | 33.6 | `package-fix` |
| `tools-docs-test_maintain.py` | PASS | 0.5 | `tail` |
| `tools-motion_lab-test_races.py` | PASS | 1.4 | `tail` |
| `tools-motion_lab-test_service.py` | PASS | 1.9 | `tail` |
| `tools-rl_lab-test_rl_lab.py` | PASS | 1.2 | `tail` |

</details>

## 검증 범위

- 처음 실행에서 발견한 모터 드라이버의 중복 단자 좌표, 기존 입력 테스트가 가리킨 새 도구줄 자리, 현재 글꼴의 미지원 기호를 각각 처리하고 재검사했어요.
- 릴리스 문서 ZIP의 코드 지도 링크 3개가 처음 검사에서 끊겼어요. 신규 위젯과 컨트롤러를 문서 패키징 목록에 추가했어요.
- GUI 창을 열지 않았어요. 렌더러가 필요한 카메라·라이프사이클·브리지 17개는 헤드리스 대상에서 제외돼요. 실제 트랙패드 장치, Web 입력, 렌더된 프레임의 대비·펄스·글자 모양은 Wave 2에서 확인할 범위예요.
- 검증 프로세스는 종료됐어요. 순차 실행이 사용한 Windows 임시 폴더 `%TEMP%/ssok-verify-a6kkkk4f`의 재귀 삭제는 실행 정책이 차단해 폴더 한 개가 남았어요.
