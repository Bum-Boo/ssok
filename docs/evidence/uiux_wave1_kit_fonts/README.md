# SSOK UI/UX Wave 1 트랙 A

2026-12-03 · `feat/uiux-kit-fonts` · Godot `4.7.2.stable.official.ed1daf0bf`

- 기준 소스 `ca3caaec889fa987bed2f8d8a50bd56d6647326b` (`origin/feat/stage123-coach`).
- 검증 소스 `7ff258899a48e4187fc9d4f3b3fc4a8d00de3557`. 이 기록과 캡처는 후속 증거 커밋에 있어요.
- 범위는 글꼴, 중앙 테마와 P1-1 컴포넌트 기반이에요. 카메라, 조립, 번역 카탈로그와 기존 화면의 호출부는 트랙 경계를 지켰어요.

## 글꼴

[ADR 0049](../../adr/0049-pretendard-type-system.md)는 ADR 0034의 글꼴, 합성 굵기, 크기 체계를 부분 대체해요. Pretendard 1.3.9 기반 Ssok UI와 JetBrains Mono 2.304 및 Ssok CJK를 사용해요. 영어 원문은 카탈로그의 `msgid`로, 한·중·일 번역은 세 PO의 번역문으로 검증했어요. 네 언어에서 검사한 고유 코드 포인트는 영어 88, 한국어 646, 중국어 간체 907, 일본어 723개예요. 현대 한글 11,172개, 옛 글꼴에서 이어받은 낱자모, 지역별 한자 자형과 고정폭 코드도 확인했어요.

| 파일 | Raw (bytes) | zlib level 9 (bytes) |
| --- | ---: | ---: |
| Pretendard-Regular.otf | 1,312,300 | 902,564 |
| Pretendard-Medium.otf | 371,700 | 253,451 |
| Pretendard-Bold.otf | 368,608 | 254,392 |
| SsokCJK-Regular.otf | 1,636,456 | 1,389,626 |
| JetBrainsMono-Regular.ttf | 29,132 | 16,145 |
| **합계** | **3,718,196** | **2,816,178** |
| 기준 글꼴 | 2,570,436 | 2,115,975 |
| 증가량 | 1,147,760 | 700,203 |

Raw 예산은 4,000,000바이트예요. zlib 수치는 글꼴 파일을 각각 압축한 합계예요. fontTools 4.65.0과 핀한 원본으로 별도 디렉터리에서 재생성해 글꼴 다섯 개와 OFL 파일 두 개의 바이트가 커밋본과 일치함을 확인했어요. [재현 명령과 원본 SHA-256](../../../assets/fonts/README.md).

## 테마와 UI 키트

[UI 키트 사용법](../../../src/ui/kit/README.md)에 새 Theme 부착, 타입 역할, 버튼과 입력, 스테퍼, 서랍, 모달, 토스트를 연결하는 방법을 정리했어요. 기존 화면에서 쓰는 공유 Theme 병합과 숫자 크기 호출은 Wave 2 이관을 위해 사용할 수 있어요. 경계 검사의 기준선은 키트 밖 override 호출 135건과 `StyleBoxFlat` 직접 생성 10건이에요. 기본 검사는 기준선을 출력하고, `--strict`는 현재 기준선에서 종료 코드 1을 반환해요. 합성 볼드 속성 검색 결과는 0건이에요.

## Web 실행과 시각 확인

- `tools/ci/build.py --platforms Web`로 무스레드 Web을 내보내고 레이아웃 앵커 120개를 생성했어요. 팩 감사에서 다섯 글꼴을 로드하고 시스템 대체 차단도 확인했어요.
- 1400×950 Windows Chrome 헤드리스 WebGL에서 라이트 모드 [라이브러리](01-library-light.png), [내 로봇](02-my-robots-light.png), [스테이지 결과](03-stage-result-light.png), [확인창](04-confirmation-light.png)을 봤어요. 목록은 흰 바탕에 본문색을 사용했고, 확인창의 닫기 아이콘은 제목 막대 안에 들어왔어요. 앞 두 이미지는 최초 구현 커밋 `887d1b1678ce80603042be1f57e45d48ad7a9f4c`의 앱에서 촬영했어요. 뒤 두 이미지는 검증 소스에서 촬영했어요.
- 기존 화면의 코치 테두리, 부품 이름 말줄임과 결과 카드 옆의 장면 측정 라벨은 화면 이관에서 다룰 항목이에요. 4개 언어 × 2개 테마 전체 렌더 매트릭스와 네이티브 GUI는 이번 검사 범위 밖이에요.

## 검증 결과

| 검사 | 결과 |
| --- | --- |
| `godot --headless --path . --import --quit` 및 `godot --headless --path . --quit` | 리소스 가져오기와 시작 씬 로드 통과 |
| `tests/font_coverage_check.gd` | 번역 글자와 한글 음절 11,172개, 실제 웨이트, tabular 숫자 폭, 용량과 시스템 대체 검사 통과 |
| `tests/ui_kit_components_check.gd` | 113개 통과. 밝고 어두운 테마, 1.0~1.5 배율, 1152px 스테퍼, 서랍 핀, 모달 키보드 포커스와 토스트 수명 |
| `tests/ui_kit_boundary_check.gd` | 기본 모드 종료 0, strict 종료 1. override 135건, 직접 스타일 생성 10건 |
| `tests/localization_check.gd` | 72,394개 통과 |
| `tests/workshop_emphasis_check.gd` | 8,496개 통과. 패널 제목은 Section 17px, Window 제목은 Title 20px로 기댓값 갱신 |
| `tests/interface_preferences_check.gd` | 93개 통과. Body 15px와 Code 14px의 독립 배율 사용 |
| `tools/ci/build.py --platforms Web` | clean 소스에서 무스레드 export. `index.pck` 16,995,304바이트, 팩 감사 1,227개 리소스 및 오류 0건 |
| `tools/ci/browser_smoke.py` | 로컬 WebGL에서 첫 화면 → 깃발 스테이지 → 확인 → 실행 결과 → 재시도, 브라우저 오류 0건 |
| `tools/ci/browser_settings.py` | 15개 통과. 한글 200%에서 배율, 테마, 키보드 입력, 편집 데이터와 브라우저 다시 열기 확인 |
| `tools/docs/maintain.py --check` 및 문서 도구 단위 검사 | 문서·파일 지도 검사 통과, 단위 검사 10개 통과 |

Windows에서 Web 레이아웃을 반복 생성할 때는 새 `APPDATA`를 사용했어요. 동일 프로필을 다시 쓰면 이전 검사가 저장한 예제 프로젝트 때문에 격리 검사가 실패해요. 로컬 Web 원본 로그는 `build/wave1-web-final/`에 있어요.

## 전체 헤드리스 스위트

**119/119 통과.** 저장소의 실행 경로는 `tools/ci/verify.py --headless-only`예요. 최종 앱 소스에서 import를 한 번 실행하고, 나머지는 `--match`를 사용한 세 그룹으로 실행했어요. 결과의 이름을 전체 목록과 비교해 중복이나 누락이 없음을 확인했어요. Windows에서 화면 렌더가 필요한 17개는 헤드리스 목록에서 제외돼요.

기본 Python에서 `mcp`와 `mujoco`를 찾지 못해 첫 실행은 117/119였어요. 분리한 가상환경에 저장소 고정 버전 `mcp==2.2.0`, `mujoco==3.13.0` 및 명시된 의존성을 설치해 두 검사를 같은 러너로 다시 실행했고 모두 통과했어요. 원본 결과와 재검사 결과는 각각 `build/wave1-shards/results.json`, `build/wave1-dependency-recheck/results.json`에 남겼어요. 배포 문서의 UI 키트 소스 링크와 새 OFL 라이선스는 증거 커밋의 패키지 문서 검사로 검증했어요.

| 검사 | 결과 |
| --- | --- |
| `import` | PASS |
| `scene-load` | PASS |
| `agent_camera_hold_check` | PASS |
| `agent_camera_kit_check` | PASS |
| `agent_camera_loop_check` | PASS |
| `agent_goal_ui_check` | PASS |
| `app_controller_check` | PASS |
| `assembly_snap_check` | PASS |
| `authoring_ui_check` | PASS |
| `beginner_course_check` | PASS |
| `biped_app_check` | PASS |
| `biped_board_clearance_check` | PASS |
| `biped_motion_check` | PASS |
| `blender_camera_check` | PASS |
| `blender_edit_check` | PASS |
| `block_program_check` | PASS |
| `browser_evidence_check` | PASS |
| `construction_kit_check` | PASS |
| `construction_kit_motion_check` | PASS |
| `construction_kit_store_check` | PASS |
| `construction_kit_ui_check` | PASS |
| `control_flow_check` | PASS |
| `core_authoring_check` | PASS |
| `device_kit_ports_check` | PASS |
| `font_coverage_check` | PASS |
| `game_flow_check` | PASS |
| `generic_gripper_check` | PASS |
| `humanoid_contract_check` | PASS |
| `humanoid_motion_check-walk` | PASS |
| `humanoid_motion_check-backward` | PASS |
| `humanoid_motion_check-pick` | PASS |
| `humanoid_motion_check-run` | PASS |
| `humanoid_motion_check-walk-reverse-links` | PASS |
| `humanoid_motion_check-run-reverse-links` | PASS |
| `humanoid_motion_check-run-settle-frames=181` | PASS |
| `humanoid_ui_check` | PASS |
| `humanoid_ui_check-modular` | PASS |
| `interface_preferences_check` | PASS |
| `keyboard_navigation_check` | PASS |
| `kit_robot_runtime_check` | PASS |
| `learned_app_check` | PASS |
| `learned_policy_check` | PASS |
| `learned_tracking_check` | PASS |
| `learner_language_check` | PASS |
| `library_check` | PASS |
| `library_ui_check` | PASS |
| `lineup_refit_check` | PASS |
| `localization_check` | PASS |
| `manual_control_check` | PASS |
| `material_assets_check` | PASS |
| `mesh_assets_check` | PASS |
| `modular_humanoid_check-walk` | PASS |
| `modular_humanoid_check-pick` | PASS |
| `modular_humanoid_check-pick-reverse-links` | PASS |
| `modular_pickup_parallel_check` | PASS |
| `motion_lab_check` | PASS |
| `motion_lab_ui_check` | PASS |
| `parts_freedom_blocks_check` | PASS |
| `parts_freedom_mechanics_check` | PASS |
| `parts_freedom_runtime_check` | PASS |
| `parts_freedom_workshop_check` | PASS |
| `parts_pack_button_check` | PASS |
| `parts_pack_environment_check` | PASS |
| `parts_pack_gears_check` | PASS |
| `parts_pack_inventory_check` | PASS |
| `parts_pack_led_check` | PASS |
| `parts_pack_line_check` | PASS |
| `parts_tray_check` | PASS |
| `pickup_bridge_ui_check` | PASS |
| `pickup_lab_ui_check` | PASS |
| `pickup_store_check` | PASS |
| `pickup_trial_check` | PASS |
| `port_indicators_check` | PASS |
| `power_net_check` | PASS |
| `project_store_check` | PASS |
| `quadruped_gait_check` | PASS |
| `relative_code_check` | PASS |
| `robot_car_check` | PASS |
| `robot_lineup_presets_check` | PASS |
| `run_mode_check` | PASS |
| `scene_workshop_ui_check` | PASS |
| `servo_torque_budget_check` | PASS |
| `snap_build_check` | PASS |
| `snap_build_input_check` | PASS |
| `sonar_stage_check` | PASS |
| `stage_authoring_check` | PASS |
| `stage_coach_check` | PASS |
| `stage_contract_check` | PASS |
| `stage_own_build_check` | PASS |
| `stage_ui_check` | PASS |
| `tutorial_ui_check` | PASS |
| `ui_kit_boundary_check` | PASS |
| `ui_kit_components_check` | PASS |
| `viewport_framing_check` | PASS |
| `wire_visuals_check` | PASS |
| `workshop_compact_check` | PASS |
| `workshop_emphasis_check` | PASS |
| `workshop_goal_observation_check` | PASS |
| `workshop_goal_space_check` | PASS |
| `workshop_look_check` | PASS |
| `workshop_presentation_check` | PASS |
| `workshop_road_check` | PASS |
| `workshop_run_label_check` | PASS |
| `workshop_ui_check` | PASS |
| `yaw_biped_check` | PASS |
| `tests-camera_experiment_check.py` | PASS |
| `tests-desktop_client_check.py` | PASS |
| `tests-desktop_session_check.py` | PASS |
| `tests-motion_mcp_check.py` | PASS (고정 의존성 설치 후 재검사) |
| `tests-test_ci_verify.py` | PASS |
| `tests-test_desktop_package.py` | PASS |
| `tests-test_operator_doctor.py` | PASS |
| `tests-test_operator_release.py` | PASS |
| `tests-test_pickup_bridge.py` | PASS |
| `tests-test_release_documents.py` | PASS |
| `tools-docs-test_maintain.py` | PASS |
| `tools-motion_lab-test_races.py` | PASS |
| `tools-motion_lab-test_service.py` | PASS |
| `tools-rl_lab-test_rl_lab.py` | PASS (고정 의존성 설치 후 재검사) |
