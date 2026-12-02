# 변경 범위 headless 검증

로컬 Windows에서 Godot 4.7.2 콘솔 실행 파일로 아래 검사를 실행했다. 렌더 디스플레이를 여는 검사들은 범위 밖에 뒀다.

```sh
python tools/ci/verify.py --godot <godot-console> --match '^(lineup_refit_check|import|scene-load|construction_kit.*|device_kit_ports_check|mesh_assets_check|material_assets_check|parts_tray_check|parts_pack_.*|parts_freedom_.*|kit_robot_runtime_check|localization_check|library_check|library_ui_check|servo_torque_budget_check|assembly_snap_check|run_mode_check)$'
godot --headless --fixed-fps 60 --path . -s tests/construction_kit_check.gd
godot --headless --path . -s tests/lineup_refit_check.gd
python tools/blender/check_construction_kit.py
python tools/docs/maintain.py --check
python -m unittest tools.docs.test_maintain
```

스테이지 월 메시의 SHA-256을 기존 배포용 모델 식별 파일에도 반영했다. 그 뒤 `godot --headless --path . --language en --fixed-fps 60 -s tests/stage_contract_check.gd`에서 41개 검사, 실패 0을 확인했다. 최종 Web 팩 SHA-256은 `96dfba8ec6c35c81ce9d8403ae3ffd8c162ccfc84c2cb472b5632bde31b1a24f`이다.

아래는 verify.py의 항목별 결과다. 그리퍼 양면 피벗을 수동 힌지로 지정한 후 별도로 재실행한 construction_kit_check는 15,771개 검사 실패 0이었다. 전체 Blender 소스 검사는 42종·255개 구멍·43,971 tris를 확인했다. 스테이지 월은 별도 물리 스냅샷에 포함된다.

Godot `4.7.2.stable.official.ed1daf0bf` · 28 checks · 0 failures

Every failed check blocks this command. No expected-failure suppression.

| Check | Result | Seconds |
|---|---|---:|
| `import` | PASS | 3.5 |
| `scene-load` | PASS | 0.6 |
| `assembly_snap_check` | PASS | 0.5 |
| `construction_kit_check` | PASS | 1.7 |
| `construction_kit_motion_check` | PASS | 14.1 |
| `construction_kit_store_check` | PASS | 5.3 |
| `construction_kit_ui_check` | PASS | 12.6 |
| `device_kit_ports_check` | PASS | 0.5 |
| `kit_robot_runtime_check` | PASS | 46.4 |
| `library_check` | PASS | 5.7 |
| `library_ui_check` | PASS | 20.8 |
| `lineup_refit_check` | PASS | 0.3 |
| `localization_check` | PASS | 10.5 |
| `material_assets_check` | PASS | 0.7 |
| `mesh_assets_check` | PASS | 0.7 |
| `parts_freedom_blocks_check` | PASS | 0.3 |
| `parts_freedom_mechanics_check` | PASS | 9.0 |
| `parts_freedom_runtime_check` | PASS | 0.5 |
| `parts_freedom_workshop_check` | PASS | 11.6 |
| `parts_pack_button_check` | PASS | 0.5 |
| `parts_pack_environment_check` | PASS | 2.1 |
| `parts_pack_gears_check` | PASS | 2.6 |
| `parts_pack_inventory_check` | PASS | 10.0 |
| `parts_pack_led_check` | PASS | 0.4 |
| `parts_pack_line_check` | PASS | 0.8 |
| `parts_tray_check` | PASS | 9.9 |
| `run_mode_check` | PASS | 0.4 |
| `servo_torque_budget_check` | PASS | 0.3 |
