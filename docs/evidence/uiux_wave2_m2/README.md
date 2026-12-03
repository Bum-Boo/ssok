# SSOK UI/UX Wave 2 마일스톤 2

2026-12-03 · `feat/uiux-overhaul` · Windows · Godot `4.7.2.stable.official.ed1daf0bf`

- 마일스톤 1 기준 `653bb7e5b83c567ae32d6fe33231236ec6c738e5`.
- 서랍·코치·모달 구현 커밋 `cd00292786f4cefe87b40bbade226caf743489fc`. 최종 앱 소스 `4b5511d5b8ec7c86b0cc646c510d1ddaddd44d5b`.
- [ADR 0051](../../adr/0051-workshop-drawer-and-coach.md)은 양쪽 작업 패널과 목표 카드 안의 코치 결정을 부분 대체해요. 마일스톤 1의 블록·배선 결정을 [ADR 0053](../../adr/0053-block-auto-apply-and-checklist.md)으로 옮겼어요.

## 전체 13개 항목

| 항목 | 구현과 검증 대상 |
| --- | --- |
| P0-1 글꼴 | 번들 Pretendard·JetBrains Mono·Ssok CJK와 여섯 타입 역할, 모노스페이스 코드 글꼴과 등폭 숫자 |
| P0-2 테마와 장식 | 밝게·어둡게 팔레트, 4px 반경, 공용 컨트롤 변형, 힌트 아이콘과 결과 카드 겹침 제거 |
| P0-3 카메라와 배치 | 카메라 패드, 배치 도구줄, 선택 부품 근처 조작. 기존 마우스 제스처와 고정된 배치 규칙 유지 |
| P0-4 라이브러리 진입 | 타이틀·자유 제작·스테이지의 진입, 깨끗한 작업 공간에서 정지된 사본을 즉시 열기 |
| P0-5 배선 체크리스트 | 실제 그래프에서 추천하는 연결, 전원 스위치, 수동 포트 선택, 중복 부품만 서수로 구분 |
| P0-6 블록 자동 반영 | 300ms 유효 코드 반영, 직접 수정 보호, 명시적 실행 제어 |
| P0-7 코치 | 첫 방문 개요, 번호 스테퍼, 왼쪽 아래 행동 카드, 600ms 완료 표시와 단계 피드백 |
| P1-1 공용 UI 키트 | Theme 교체로 열린 화면의 상태 보존, 키트 밖 테마 덮어쓰기 제거 |
| P1-2 단일 작업 서랍 | 최대 폭 34%, 부품·배선·코드, 핀과 수동 닫기 존중, 실행 후 상태 복원 |
| P1-3 3D 포트 배선 | 월드 레이블 두 개, 호환 포트 클릭 연결과 체크리스트 조작 연결 |
| P1-4 전용 라이브러리 화면 | 커뮤니티·추천·내 로봇, 상세와 사본 열기, 로컬 추천 썸네일 |
| P1-5 블록 칩 | 보드가 제공하는 분류별 색 칩, 선택 뒤 삽입, 순서 이동과 중첩 |
| P1-6 공용 모달 | 설정·튜토리얼·프로젝트·파일 선택·실험·확인·결과, Esc와 포커스 가둠 |

## 동작 기준

제작 화면에서 `T`는 부품, `N`은 코드를 열거나 닫아요. `W`는 로봇의 전진 입력으로 유지해요. 스테이지에서 각 단계의 서랍을 자동으로 제시하는 기회는 한 번이에요. 자유 제작에서는 서랍을 직접 열어요. 창 폭을 줄여도 ① ② ③ ④ 번호가 남고, 부품 타일 이름은 줄바꿈을 사용해요.

공개 진입점의 작업실은 오른쪽 서랍을 사용해요. 이전 검증용 `ssok_workshop=1` 경로는 독립 작업실의 검사 호환을 위해 남겼고 같은 공용 키트와 모달을 사용해요. 커뮤니티 전송은 모의 서버로 검증해요.

## 직접 검증

| 검사 | 결과 |
| --- | --- |
| Godot 무창 가져오기와 시작 장면 | 오류 0건 |
| `font_coverage_check.gd` | 글꼴 raw 3,718,196 B. 현대 한글 11,172자와 네 언어 검사 통과 |
| `ui_kit_boundary_check.gd -- --strict` | 키트 밖 테마 override 0건, `StyleBoxFlat` 직접 생성 0건 |
| `rg 'variation_embolden\|font_size\(' src scenes` | `src/ui/kit/`의 토큰과 테마 API 구현을 제외하면 0건 |
| `localization_check.gd` | 76,084개 단언 통과. 코드 쪽 사용자 부품 레이블에서 `#숫자` 표기를 제거했어요 |
| `workshop_drawer_modal_check.gd` | 1280×720에서 서랍 360px, 가려지지 않는 3D 폭 884px. 1152px 스테퍼 번호 4개, 개요·포커스 가둠·Esc·토스트 검증 |
| 무창 Web 레이아웃 검사 | 좌표 122개 검사 및 수집 |
| 로컬 Chrome 헤드리스 조작 | 10/10, 저장·가져오기·블록 자동 반영·재배선·실행 취소·복원. 콘솔 오류 0건 |
| 최종 Web 팩 감사 | 리소스 1,249개, 오류 0건 |

| Web `index.pck` | 바이트 |
| --- | ---: |
| `v0.3.4-coach` | 16,173,204 |
| Wave 2 마일스톤 2 | 17,081,120 |
| 증가량 | +907,916 |

## 헤드리스 전수 실행

저장소 실행기는 `tools/ci/verify.py`예요. `--headless-only --list`에서 얻은 검사 목록을 겹치지 않게 나눠 실행했어요. 최초 실행에서 코치 검사는 새 스테퍼와 서랍에 맞춰 단언을 갱신했고, 배포 문서 검사는 새 스크립트 링크를 패키지에 포함한 뒤 다시 통과했어요. 글꼴·번역·경계 검사와 1280×720 측정도 별도로 실행했어요.

**121/121 PASS**

| Check | Result | Seconds |
| --- | --- | ---: |
| `import` | PASS | 3.9 |
| `scene-load` | PASS | 1.3 |
| `agent_camera_hold_check` | PASS | 33.3 |
| `agent_camera_kit_check` | PASS | 14.1 |
| `agent_camera_loop_check` | PASS | 13.9 |
| `agent_goal_ui_check` | PASS | 14.1 |
| `app_controller_check` | PASS | 13.9 |
| `assembly_snap_check` | PASS | 0.7 |
| `authoring_ui_check` | PASS | 14.3 |
| `beginner_course_check` | PASS | 113.6 |
| `biped_app_check` | PASS | 55.9 |
| `biped_board_clearance_check` | PASS | 4.0 |
| `biped_motion_check` | PASS | 2.6 |
| `blender_camera_check` | PASS | 1.0 |
| `blender_edit_check` | PASS | 0.7 |
| `block_program_check` | PASS | 15.4 |
| `browser_evidence_check` | PASS | 24.1 |
| `construction_kit_check` | PASS | 2.6 |
| `construction_kit_motion_check` | PASS | 17.5 |
| `construction_kit_store_check` | PASS | 8.3 |
| `construction_kit_ui_check` | PASS | 19.7 |
| `control_flow_check` | PASS | 15.1 |
| `core_authoring_check` | PASS | 16.9 |
| `device_kit_ports_check` | PASS | 0.8 |
| `font_coverage_check` | PASS | 3.7 |
| `game_flow_check` | PASS | 223.9 |
| `generic_gripper_check` | PASS | 0.6 |
| `humanoid_contract_check` | PASS | 0.6 |
| `humanoid_motion_check-walk` | PASS | 3.0 |
| `humanoid_motion_check-backward` | PASS | 2.9 |
| `humanoid_motion_check-pick` | PASS | 3.1 |
| `humanoid_motion_check-run` | PASS | 3.0 |
| `humanoid_motion_check-walk-reverse-links` | PASS | 2.8 |
| `humanoid_motion_check-run-reverse-links` | PASS | 14.0 |
| `humanoid_motion_check-run-settle-frames=181` | PASS | 5.4 |
| `humanoid_ui_check` | PASS | 18.2 |
| `humanoid_ui_check-modular` | PASS | 19.0 |
| `interface_preferences_check` | PASS | 74.5 |
| `keyboard_navigation_check` | PASS | 15.5 |
| `kit_robot_runtime_check` | PASS | 67.8 |
| `learned_app_check` | PASS | 18.5 |
| `learned_policy_check` | PASS | 11.8 |
| `learned_tracking_check` | PASS | 18.8 |
| `learner_language_check` | PASS | 0.5 |
| `library_check` | PASS | 92.6 |
| `library_ui_check` | PASS | 81.1 |
| `lineup_refit_check` | PASS | 0.3 |
| `localization_check` | PASS | 16.1 |
| `manual_control_check` | PASS | 3.5 |
| `material_assets_check` | PASS | 1.8 |
| `mesh_assets_check` | PASS | 1.4 |
| `modular_humanoid_check-walk` | PASS | 1.0 |
| `modular_humanoid_check-pick` | PASS | 1.1 |
| `modular_humanoid_check-pick-reverse-links` | PASS | 1.1 |
| `modular_pickup_parallel_check` | PASS | 7.3 |
| `motion_lab_check` | PASS | 26.9 |
| `motion_lab_ui_check` | PASS | 22.3 |
| `parts_freedom_blocks_check` | PASS | 0.7 |
| `parts_freedom_mechanics_check` | PASS | 15.8 |
| `parts_freedom_runtime_check` | PASS | 1.5 |
| `parts_freedom_workshop_check` | PASS | 20.3 |
| `parts_pack_button_check` | PASS | 1.2 |
| `parts_pack_environment_check` | PASS | 5.7 |
| `parts_pack_gears_check` | PASS | 5.9 |
| `parts_pack_inventory_check` | PASS | 16.7 |
| `parts_pack_led_check` | PASS | 0.8 |
| `parts_pack_line_check` | PASS | 2.0 |
| `parts_tray_check` | PASS | 16.8 |
| `pickup_bridge_ui_check` | PASS | 25.0 |
| `pickup_lab_ui_check` | PASS | 19.8 |
| `pickup_store_check` | PASS | 10.8 |
| `pickup_trial_check` | PASS | 11.8 |
| `port_click_wiring_check` | PASS | 47.3 |
| `port_indicators_check` | PASS | 0.9 |
| `power_net_check` | PASS | 0.6 |
| `project_store_check` | PASS | 22.7 |
| `quadruped_gait_check` | PASS | 16.8 |
| `relative_code_check` | PASS | 0.9 |
| `robot_car_check` | PASS | 1.6 |
| `robot_lineup_presets_check` | PASS | 89.6 |
| `run_mode_check` | PASS | 2.2 |
| `scene_workshop_ui_check` | PASS | 62.9 |
| `servo_torque_budget_check` | PASS | 0.5 |
| `snap_build_check` | PASS | 0.9 |
| `snap_build_input_check` | PASS | 10.1 |
| `sonar_stage_check` | PASS | 142.9 |
| `stage_authoring_check` | PASS | 41.2 |
| `stage_coach_check` | PASS | 41.3 |
| `stage_contract_check` | PASS | 117.5 |
| `stage_own_build_check` | PASS | 105.8 |
| `stage_ui_check` | PASS | 23.0 |
| `tutorial_ui_check` | PASS | 23.9 |
| `ui_kit_boundary_check` | PASS | 0.6 |
| `ui_kit_components_check` | PASS | 1.2 |
| `viewport_framing_check` | PASS | 38.1 |
| `wire_visuals_check` | PASS | 23.9 |
| `workshop_compact_check` | PASS | 66.1 |
| `workshop_drawer_modal_check` | PASS | 63.5 |
| `workshop_emphasis_check` | PASS | 37.8 |
| `workshop_goal_observation_check` | PASS | 167.7 |
| `workshop_goal_space_check` | PASS | 120.2 |
| `workshop_look_check` | PASS | 25.8 |
| `workshop_presentation_check` | PASS | 17.8 |
| `workshop_road_check` | PASS | 0.4 |
| `workshop_run_label_check` | PASS | 17.4 |
| `workshop_ui_check` | PASS | 16.9 |
| `yaw_biped_check` | PASS | 1.0 |
| `tests-camera_experiment_check.py` | PASS | 0.7 |
| `tests-desktop_client_check.py` | PASS | 14.5 |
| `tests-desktop_session_check.py` | PASS | 1.6 |
| `tests-motion_mcp_check.py` | PASS | 8.0 |
| `tests-test_ci_verify.py` | PASS | 7.2 |
| `tests-test_desktop_package.py` | PASS | 2.6 |
| `tests-test_operator_doctor.py` | PASS | 0.5 |
| `tests-test_operator_release.py` | PASS | 1.0 |
| `tests-test_pickup_bridge.py` | PASS | 4.4 |
| `tests-test_release_documents.py` | PASS | 22.6 |
| `tools-docs-test_maintain.py` | PASS | 1.7 |
| `tools-motion_lab-test_races.py` | PASS | 2.4 |
| `tools-motion_lab-test_service.py` | PASS | 2.3 |
| `tools-rl_lab-test_rl_lab.py` | PASS | 1.0 |
