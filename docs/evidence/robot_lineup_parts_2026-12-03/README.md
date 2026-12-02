# SSOK 탁상 키트 부품 인계

기준 태그 `v0.3.2-library` (`9248d3048c28d9c22039ca29254bf145e4c260bd`), 로컬 브랜치 `feat/robot-lineup-parts`. Blender 5.2.2 LTS와 Godot 4.7.2 stable, Windows 헤드리스에서 제작·검증했다. 양면 조 하나를 뒤집어 사용하므로 신규 부품은 14종이다. 카탈로그와 저장된 그래프에서 불러올 수 있고 기본 트레이는 기존 허용 목록을 사용한다.

[신규 14종 양면 시트](modules.png) · [리스킨 6종 전후 시트](refits.png) · [5종 조립 비례](assemblies.png) · [배치 행렬과 연결 포트](assembly-ports.json) · [ADR 0047 초안](../../adr/0047-robot-lineup-shells-and-desk-servos.md)

## 트랙 B2 조립용 포트

좌표는 Godot 로컬 X/Y/Z 순서, 단위는 mm이다. 아래 M4 열의 이름에 `_front` 또는 `_back`을 붙이면 실제 포트 ID가 된다. 나열한 좌표는 구멍 중심이고 양면은 법선 축을 따라 두께의 절반만큼 떨어져 있다. 축·신호 열에는 완전한 포트 ID를 썼다. 정본은 [공유 카탈로그](../../../assets/construction_kit/catalog.json)이다.

| Part ID | 실측 tris / 상한 | 질량 | M4 이름과 중심 | 축·신호 포트 |
|---|---:|---:|---|---|
| `kit_servo_desk` | 1,996 / 2,500 | 55 g | `mount_0` (-20, 0, 0) · `mount_1` (20, 0, 0) · `base_0` (-10, -18, 0) · `base_1` (10, -18, 0) | `output` (0, 8, 18) · `idler` (0, 8, -14) · `signal` (-5, 20, -3) · `power_in` (5, 20, -3) |
| `kit_servo_link_80` | 1,188 / 1,200 | 16 g | `mount_0` (0, -10, 0) · `mount_1` (0, 10, 0) · `tip_a` (0, -30, 0) · `tip_b` (0, 30, 0) · `end` (0, 48, 6.5) | `horn_a` (0, -40, -2.5) · `horn_a_reverse` (0, -40, 2.5) · `horn_b` (0, 40, -2.5) · `horn_b_reverse` (0, 40, 2.5) |
| `kit_servo_link_100` | 1,190 / 1,200 | 19 g | `mount_0` (0, -10, 0) · `mount_1` (0, 10, 0) · `tip_a` (0, -30, 0) · `tip_b` (0, 30, 0) · `end` (0, 58, 6.5) | `horn_a` (0, -50, -2.5) · `horn_a_reverse` (0, -50, 2.5) · `horn_b` (0, 50, -2.5) · `horn_b_reverse` (0, 50, 2.5) |
| `kit_turntable_120` | 1,883 / 2,000 | 85 g | `mount_0` (-20, 6, -20) · `mount_1` (20, 6, -20) · `mount_2` (-20, 6, 20) · `mount_3` (20, 6, 20) · `mount_4` (-10, 6, 0) · `mount_5` (10, 6, 0) | `hub` (0, -9, 0) |
| `kit_gripper_base` | 1,578 / 1,800 | 24 g | `mount_0` (-10, -11, 0) · `mount_1` (10, -11, 0) | `pivot_left` (-17, 8, 9) · `pivot_right` (17, 8, 9) |
| `kit_gripper_finger` | 730 / 1,500 | 8 g | — | `pivot` (0, 0, -4) · `pivot_reverse` (0, 0, 4) |
| `kit_foot_tip` | 588 / 600 | 8 g | `mount` (0, 7, 0) | — |
| `kit_wheel_grouser_90` | 1,880 / 2,000 | 61 g | — | `hub` (0, 0, -10) · `kit_hub` (0, 0, 10) |
| `kit_sensor_mast` | 1,396 / 1,500 | 19 g | `base_0` (-10, -36, 0) · `base_1` (10, -36, 0) · `head_0` (-10, 29, 0) · `head_1` (10, 29, 0) · `head_2` (30, 29, 0) | — |
| `shell_rover_deck` | 1,358 / 3,500 | 15 g | `mount_0` (-50, 1.5, -40) · `mount_1` (50, 1.5, -40) · `mount_2` (-50, 1.5, 40) · `mount_3` (50, 1.5, 40) | — |
| `shell_pup_body` | 1,232 / 3,500 | 18 g | `mount_0` (-30, 1.5, -50) · `mount_1` (30, 1.5, -50) · `mount_2` (-30, 1.5, 50) · `mount_3` (30, 1.5, 50) | — |
| `shell_pup_head` | 1,826 / 3,000 | 10 g | `mount_0` (-30, 1.5, -10) · `mount_1` (30, 1.5, -10) · `mount_2` (-30, 1.5, 10) · `mount_3` (30, 1.5, 10) · `sensor_0` (-10, 17, -12) · `sensor_1` (10, 17, -12) | — |
| `shell_dash_nose` | 898 / 2,500 | 10 g | `mount_0` (-40, 1.5, -30) · `mount_1` (40, 1.5, -30) · `mount_2` (-40, 1.5, 30) · `mount_3` (40, 1.5, 30) | — |
| `shell_arm_base` | 2,408 / 2,500 | 20 g | `mount_0` (-50, 1.5, -30) · `mount_1` (50, 1.5, -30) · `mount_2` (-50, 1.5, 30) · `mount_3` (50, 1.5, 30) | — |

탁상 서보의 `output`은 +Z, `idler`는 −Z다. `signal`과 `power_in`을 배선한다. 링크의 `horn_a`, `horn_b`는 −Z이며 `_reverse`는 +Z다. `end_front`는 +Y여서 발끝 체결에 쓸 수 있다. 턴테이블 `hub`는 −Y이고, 그라우저 휠 `hub`는 기존 90 mm 휠의 −Z 모터축 규격을 그대로 쓴다.

그리퍼 본체의 `pivot_left`와 `pivot_right`는 +Z다. 왼쪽 조는 `pivot`, 오른쪽 조는 장축 Y로 180° 돌린 뒤 `pivot_reverse`를 사용한다. 선택한 피벗은 ±45°의 수동 힌지이고 조의 리소스 메타데이터 `get_meta(&"contact_tags")`에 `grip_surface`가 있다. 고무 접촉부는 로컬 Y 약 26~44 mm, Z ±4 mm에 있다. 접촉 판정·집게 구동·주행 및 걷기 성능은 런타임 트랙의 범위다.

## 리스킨과 물리 회귀

기준 태그의 실제 PartDef에서 메시 AABB, 질량, 충돌 박스·점, 바퀴·구 반경, 컵 내부 AABB, 순서가 있는 전체 포트 ID·좌표·법선·종류·태그·호환 목록·회전 여부를 직렬화했다. [회귀 검사](../../../tests/lineup_refit_check.gd)가 새 리소스의 바이너리 해시와 삼각형 상한을 확인한다. 구형 PartDef 6개는 기준 태그와 파일 내용도 동일하다.

| 부품 | 이전 → 이후 tris | 물리 스냅샷 |
|---|---:|---|
| `kit_motor_35` | 478 → 1,752 | 동일 |
| `kit_motor_12` | 478 → 1,740 | 동일 |
| `kit_weight_100` | 96 → 744 | 동일 |
| `kit_weight_300` | 96 → 780 | 동일 |
| `kit_env_cup` | 60 → 1,052 | 동일 |
| `stage_wall` | 12 → 728 | 동일 |

## 조립 프리뷰

Blender가 Godot에서 덤프한 베이크 메시를 개별 인스턴스로 배치했다. 연결마다 양쪽 태그가 서로 허용되는지, 같은 포트를 중복 사용했는지, 두 앵커가 1 µm 이내로 일치하고 법선이 마주 보는지 확인했다. 구성과 자세는 비례 검토용이다. 이미지는 로봇마다 독립적으로 프레임에 맞췄다. 런타임 프리셋이나 물리 성능 측정 결과는 포함하지 않는다.

| 모델 | 부품 | 확인한 기계 연결 |
|---|---:|---:|
| SSOK Arm | 13 | 12 |
| SSOK Rover | 17 | 16 |
| SSOK Pup | 25 | 24 |
| SSOK Claw Crane | 14 | 13 |
| SSOK Dash | 9 | 8 |

73개 연결의 최대 앵커 오차는 0.000017 mm였다.

## 로컬 검증

- `godot --headless --path . --import --quit` 및 `godot --headless --path . --quit` 종료 0. 마지막 임포트 로그 오류 0.
- `python tools/blender/check_construction_kit.py --lineup-only` 통과. 키트 내 Blender 소스 19개, 62개 관통홀을 검사했다. 무포트 `stage_wall`은 별도 팔레트에 있어 Godot 회귀 검사에서 확인했다.
- `godot --headless --path . --fixed-fps 60 -s tests/construction_kit_check.gd` 15,771개 검사, 실패 0. `lineup_refit_check` 6/6 통과.
- `verify.py` 변경 연관 headless 검사, 명령과 결과는 [검증 결과](verification.md). 전체 GUI·카메라 렌더 스위트는 실행하지 않았다.
- 새 부품 영문 이름 14개와 한국어·일본어·중국어 간체 번역을 확인했다. `localization_check` 및 기존 트레이 정책 검사 통과. 썸네일 20개 모두 알파 채널이 있는 128×128 PNG다.
- `python tools/docs/maintain.py --check` 및 `python -m unittest tools.docs.test_maintain` 문서 도구 검사.

## Web 팩

동일한 엔진과 Web 프리셋에서 기준 태그와 작업본을 각각 `godot --headless --path . --export-pack Web <index.pck>`로 내보냈다. gzip은 Python 레벨 9와 mtime 0으로 측정했다.

| 크기 | 기준 | 작업본 | 증분 |
|---|---:|---:|---:|
| raw | 15,100,808 B | 16,118,640 B | +1,017,832 B |
| gzip -9 | 10,921,533 B | 11,798,974 B | +877,441 B |

`tools/ci/check_export.gd`가 독립된 빈 프로젝트에서 1,114개 팩 파일을 감사해 실패 0건을 보고했다. 신규 14개 정의·메시와 전체 썸네일 20개가 포함됐고 이번 작업의 원본 OBJ와 가져오기 사본은 모두 제외됐다.
