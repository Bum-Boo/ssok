# 로봇 라인업 런타임 연결 규약

2026-12-03 B1. 기준 소스는 `v0.3.2-library` (`9248d30`)예요. 이 문서는 신규 부품과 프리셋을 연결하는 B2의 입력이에요.
B2는 아래 계약을 사용해 다섯 프리셋을 연결했어요. [ADR 0047](adr/0047-robot-lineup-shells-and-desk-servos.md)에 조립과 화면 결정을 기록했어요.
런타임은 [ADR 0009](adr/0009-humanoid-actuation-and-contact-grasps.md)의 접촉 구속,
[ADR 0011](adr/0011-elementary-construction-kit.md)의 그래프 체인과
[ADR 0029](adr/0029-rendered-desktop-agent-camera-loop.md)의 카메라 제어권을 사용해요.

## 팔과 크레인의 그리퍼

[`ContactGripper`](../src/runtime/contact_gripper.gd)는 `RunMode.build()`에서 조립 그래프를 읽어요.

- 베이스는 부품 ID가 `kit_gripper_base`로 시작하거나 `PartDef`에 `metadata/gripper_base = true`를 둬요.
- 조는 ID가 `kit_gripper_finger`로 시작하거나, `metadata/grip_surface = true`를 두거나,
  포트 태그 `grip_surface` / `gripper_finger`를 써요. 조로 지정한 부품의 충돌 형상이 접촉면이에요.
- 베이스 고정 그룹과 그 그룹에서 바로 나가는 서보 축의 출력 고정 그룹에 조를 두 개 둬요.
  한 조를 베이스에 고정할 수 있고, 움직이는 조마다 그래프에서 주소가 확정되는 서보가 하나 필요해요.
  두 조는 서로 다른 런타임 강체여야 해요.
- 서보의 `metadata/grip_closed_angle_deg`는 닫힘으로 판정할 부호 있는 각도예요. 생략하면 `+25°`예요.
  예를 들어 `-30°`이면 실효 목표각이 `-30°` 이하일 때 닫힘이고, `0°` 명령은 열림이에요.
  조 형상과 축 방향을 함께 맞추고 실제로 양쪽에서 닿는지 확인해요.
- 대상은 기계 연결이 없는 움직이는 강체예요. `metadata/graspable = true`, `environment_role = "object"` /
  `"cup"`, 또는 기존 `cargo_box` ID로 지정돼요. 스테이지용 고정 컵에는 별도의 움직이는 부품 정의를 사용해요.

코드는 `jaw = Servo(pin)`과 `jaw.write_relative(angle)`을 써요. 같은 명령을 보드의
`Connect servo` / `Set relative angle` 블록으로 작성할 수 있어요. 두 조가 같은 대상에 실제로 닿고
움직이는 조 모두 닫힘 명령을 받은 경우에만 임시 핀 조인트 두 개가 생겨요. 열림, Stop, 전원 해제,
Run 종료에서 구속을 지워요. 완료된 학습자 코드의 마지막 닫힘 명령은 Stop까지 유효해요.
기존 휴머노이드의 양손 접촉과 집기 상태 전이는 기존 모션 프로그램이 담당하고 구속 생성·해제만 공유해요.

## Pup 수동 보행과 학습자 코드

[`QuadrupedGait`](../src/runtime/quadruped_gait.gd)의 `discover(graph)` / `recognizes(graph)`는
고정 링크를 그룹화해 몸통에서 갈라지는 네 개의 **고관절 → 무릎** 체인을 찾아요. 각 체인의 무릎은
고관절보다 아래에 있고 말단에는 추가 회전 관절이 없어야 해요. 관절부를 특정 부품 ID나 핀에 의존하지 않아요.

- 몸통 기준은 로컬 `+Y` 위, `+Z` 전방, `+X` 우측이에요. 몸통 고정 그룹의 기준 부품에
  `metadata/quadruped_body = true`를 둘 수 있어요. 생략하면 네 고관절 중심에 가장 가까운 고정 부품의 좌표계를 써요.
- 네 고관절은 몸통 좌표계에서 전좌·전우·후좌·후우 한 곳씩에 있고, 회전축은 몸통 `±X`에 가까워야 해요.
  힘 제한 서보는 `actuator_drives_connected_body = true`를 쓰면 하우징 기준 출력축 부호를 따라요.
  런타임은 거울 조립과 기존 서보 방향 규약을 반영하므로 좌우를 같은 각도로 구동한다면 부호가 달라질 수 있어요.
- `configure(run_mode, graph)`가 고관절·무릎 각각의 배선을 확인해요. 수동 조종의 W/S 또는 위/아래는
  전진·후진, A/D 또는 좌/우는 회전이에요. 기본 모드는 크롤이고 Shift나 패드 B를 누르는 동안 트롯이에요.
- `set_gait(QuadrupedGait.Gait.CRAWL | TROT)`로 모드를 지정할 수 있어요.
  `phase_targets(cycle, Vector2(right_turn, forward), mode)`는 0~1 주기의 네 다리별 `hip`, `knee`, `swing`을 반환해요.
  크롤은 한 번에 한 다리만, 트롯은 대각선 다리를 함께 들어요.
  `servo_targets(cycle, movement)`가 반환하는 `{핀: 몸통 기준 각도를 변환한 서보 각도}`는 학습자 코드에 그대로 쓸 수 있어요.
  조립 자세는 상대각 0°이므로 각 발이 지면에 닿는 중립 자세부터 맞춰요.

다음은 가상 보드에서 거울 축의 전좌·후우 고관절을 한 단계씩 옮기는 예예요. 핀·부호는 실제 배선과
`servo_targets()` 출력으로 바꾸고, 나머지 관절에도 같은 방식으로 다음 위상의 목표를 써요.

```python
front_left = Servo(2)
rear_right = Servo(8)
front_left.write_relative(-12)
rear_right.write_relative(12)
sleep(0.20)
front_left.write_relative(12)
rear_right.write_relative(-12)
sleep(0.20)
```

micro:bit 프로파일에서는 동일 시간에 `sleep(200)`을 써요.
보행 위상, 배선과 목표각 전달은 합성 그래프로 검증해요. 기본 엉덩이 스윕은 20°예요. 프리셋의 작업대 크롤 보행은 `robot_lineup_presets_check`에서 10초 동안 0.20 m 이상 전진하고 전복하지 않는지 실제 물리로 측정해요.

## Rover와 Dash의 AI 카메라

[`AgentCameraLoop.robot_configuration(graph)`](../src/runtime/agent_camera_loop.gd)는 편집·실행
공통 자격 검사예요. 기존의 배선된 `car_chassis`는 원래 카메라 위치와 구동 방법을 써요.
키트 로버는 다음 조건을 만족하면 카메라 파트, 설치 변환, 차체 파트와 구동 핀/방향을 반환해요.

- 고정 링크로 연결된 같은 차체 위에 보드→드라이버 입력 쌍→모터가 배선된 DC 구동부를 둬요.
  모터의 각 회전 출력에는 `PartDef.wheel_radius > 0`인 바퀴가 있는 별도 그룹이 필요하고,
  구동 바퀴가 최소 두 개여야 해요.
- 같은 차체에 전방을 향한 HC-SR04를 고정하고 `trig_pin` / `echo_pin`을 배선하거나,
  카메라를 붙일 부품에 스케일 없는 로컬 `Transform3D`인 `metadata/camera_mount`를 둬요.
  명시한 카메라 변환이 초음파보다 우선하며 카메라 로컬 `-Z`가 바라보는 방향이에요.
  초음파 마운트는 초음파의 `+Z` 축을 바라봐요. 바퀴의 구름 방향과 카메라 전방 축을
  비교해 모터의 `forward` / `reverse` 부호를 고릅니다.

프레임의 `part_id`는 카메라 설치 부품이며, `robot_instance_id`는 고정 차체 그룹의 런타임 강체를 식별해요.
실제 PNG와 AI 행동 루프는 렌더링 가능한 데스크톱에서만 작동해요.
