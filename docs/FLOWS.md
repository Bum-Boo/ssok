# 실행과 저장 흐름

아래 도식은 [STATUS](STATUS.md)의 통합 소스에 있는 책임과 흐름을 요약해요.

## 구멍에 끼우는 조립

트레이의 `button_down`은 `AssemblyMode.begin_place()`를 불러요. `main.gd._process()`는
GUI가 버튼을 잡고 있는 동안에도 커서 레이를 갱신해요. 화면에서 24 px 안에 보이는 기계 포트가
비어 있고 호환되면 고스트 앵커를 반대 법선으로 정렬한 뒤 대상 법선 축으로 90도씩 돌려요.
가장 가까운 포트가 점유됐거나 호환되지 않으면 옆 구멍으로 바꾸지 않고 그 이유를 표시해요.
빈 곳에서는 부품 바닥을 작업대에 맞추고 10 mm 격자에 미고정 상태로 놓아요.

짧은 트레이 클릭은 다음 3D 클릭까지 고스트를 유지해요. 끌어서 3D 위에서 놓거나 다음
클릭을 하면 확정하고, 트레이로 끌어 놓거나 짧게 우클릭하거나 Esc를 누르면 취소해요. 놓인 부품을
4 px 넘게 끌면 `begin_move()`가 기계 링크만 풀어요. 배선은 유지하며 취소는 원래 배치와
링크를 복원해요. 새 부품과 0.5 mm 이내의 모든 빈 호환 반대 법선 포트 링크는 한 Undo로
묶어요. 확정할 때는 미리보기와 같은 화면 좌표에서 다시 검사해요. 충돌 상자 침범이나 링크 한도
초과 시 확정하지 않아요. 연결을 검사하고 그래프에 넣은 뒤에만 정렬된 부품을 실제로 배치해요.

`PortIndicators`는 그래프에서 빈 기계 구멍 링과 링크당 볼트 머리를 파생해요. 끼우기 중에는
호환되는 빈 구멍과 화면 크기 후광을, 평소에는 선택 부품의 빈 구멍만 보여요. `AttachmentFeedback`은
미리보기와 거부를 핀과 X로 구분하고, 실제 선택 부품의 기계 링크만 읽어 연결부 체크와 상대 부품을
보여 줘요. 새 기계 결합을 확정할 때만 확인음을 재생해요. Undo/Redo나 불러오기는 상태만 갱신해요.
실행 중에는 편집 표시를 숨기고 볼트는 실제 몸체 변환을 따라가요. 저장 전에 미확정 배치·변형은
취소해요. 기존 G/R/숫자 편집은 고급 조작 경로로 유지해요.
`BlenderCamera`는 화면에서 시작한 탐색 드래그의 이동과 놓기를 맡아요. 조립은 짧은
우클릭 신호로 취소하고, 빈 곳의 좌클릭은 4 px를 넘기면 궤도 회전으로 넘어가요.
`PortWireController`는 전기 포트 링의 3D 레이 판정, 들고 있는 선과 호환 표시를 맡아요.
두 번째 포트가 호환되면 배선 탭과 같은 `AssemblyMode.connect_wire()`를 불러요.
성공·취소·거부·호버 신호는 UI에서 구독할 수 있어요.
`WireVisuals`는 그래프의 ELEC 링크를 3D 케이블로 그려요. 전원선(`power_source`/`power_sink`
포트)은 굵은 주황, 신호선은 가는 파랑이에요. 배선 탭이 열려 있으면 `AssemblyMode.set_structure_xray()`가
ELEC 포트 없는 구조 부품을 반투명하게 해요. 토글을 끄거나 배선 패널을 닫으면 공작실 표면
셰이더가 다시 보여요. 같은 배선 탭으로 패널을 다시 열면 현재 토글 값을 적용해요. 탭 메뉴 선택·선 행 호버는
`WiringPanel.focus_changed`로 해당 포트와 선을 강조해요. 배선 탭·실행 중·전원 경고 표시 중에는
`PowerNet` 문제 부품의 `power_in` 포트를 빨간 표시로 깊이 테스트 없이 보여요. 모두 파생 표시이며 그래프를 바꾸지 않아요.
작업 서랍의 배선 탭이 열려 있는 동안에는 선택한 부품 옆의 이동·회전·삭제 버튼을 숨기고 선택은 그대로 둬요.
명세와 M2 제외 범위는 [모듈형 조립](design/modular-build.md), 결정은 [ADR 0039](adr/0039-hole-targeted-snap-building.md)예요.

## 코드 실행과 제어권

```mermaid
flowchart TD
    Click[Run code] --> Busy{이미 실행 중이거나 실험/안내 창 열림?}
    Busy -->|예| Ignore[새 요청 무시]
    Busy -->|아니오| Draft{미적용 블록 있음?}
    Draft -->|예| Apply[블록 적용과 충돌 검사]
    Apply -->|거부| Edit[초안 보존 / 편집]
    Apply -->|성공| Syntax[전체 문법과 이름 사전 검사]
    Draft -->|아니오| Syntax
    Syntax -->|오류| Edit
    Syntax -->|통과| Owner[수동 명령 해제 / 코드 제어 선택]
    Owner --> Build[필요하면 그래프에서 물리 생성]
    Build --> Validate[전체 배선까지 검사]
    Validate -->|오류| Error[failed 신호 / 모터 명령 미전송]
    Validate -->|통과| Power{전기 단계 1: 보드에 전원이 오는가?}
    Power -->|아니오| PowerError[전원 문제 표시 / 프로그램 미시작]
    Power -->|예 또는 단계 0| Goal[Stage 대상 검사와 실행 문맥 고정]
    Goal -->|거부| Error
    Goal -->|통과| Execute[bounded VM: 서보·모터·센서·조건·반복]
    Execute --> Complete[finished 신호]
    Execute --> Stop[사용자 Stop / 모드·제어권 변경]
    Stop --> Invalidate[execution_id 증가 / 대기·VM 무효화]
```

`scenes/main.gd`가 실행 버튼과 제어권을 조정하고 `MiniRuntime`이 명령을 해석해요. 코드 종료와 임무 성공은 다른 사건이에요. Stop은 VM을 중단하고 DC 모터를 정지하고 LED를 끄며 서보의 마지막 목표를 유지해요. 범용 그리퍼의 임시 구속과 닫힘 명령은 해제해요. 진행 중 Stage 시도는 cancelled로 기록해요. 물리 정지나 초기 자세 복원으로 해석하지 않아요. 편집 모드 복귀는 `RunMode.teardown()` 뒤 원본 그래프를 다시 보여줘요.

네 개의 배선된 2서보 다리 체인을 찾으면 수동 입력은 `QuadrupedGait`로 전달돼요. 범용 그리퍼는 배선된
서보의 목표각과 두 조의 접촉을 읽어요. 부품·보드의 연결 규약은 [로봇 라인업 런타임](ROBOT_LINEUP_RUNTIME.md)에 있어요.

전기 단계는 `RunMode.power_tier`예요([ADR 0040](adr/0040-tier-1-electrical-power.md)). 자유 제작은 단계 1이고,
스테이지는 레벨의 `power_tier`(기본 0), 배터리가 없는 예제·저장본은 전원 부품을 넣기 전까지 단계 0이에요.
실행 모드에 들어갈 때 `PowerNet`이 전원 케이블을 따라 각 부품에 전원이 오는지 계산해요. 전원이 없는
모터와 서보는 명령을 무시해요. Run을 누르면 고칠 순서대로 첫 문제(배터리 없음, 스위치 꺼짐, 전원 미연결,
앞 부품에 전원 없음)를 보여 주고, 보드에 전원이 없으면 프로그램을 시작하지 않아요. 배선 탭의 배터리
스위치를 실행 중에 끄면 프로그램을 멈추고 모터를 정지해요. 단계 0은 이전과 같이 항상 전원이 있는 것으로 봐요.

VM은 틱당 128개 연산과 실행 전체 10,000회 루프 진입, 시뮬레이션/실시간 각 60초를
제한해요. `for range`의 경계는 진입할 때 한 번만 계산하고 리스트를 만들지 않아요.
한계 초과는 실패로 전달하고 DC 모터를 제동하고 LED를 꺼요. 반복 중 Stop은 기존 실행 ID 규칙으로
취소해요. 수동 힌지는 그래프 회전 링크에서 제한 관절만 생성하며 서보 매핑에 넣지 않아요.


B-2에서 `LineSensor(pin).value()/is_dark()`는 아래 방향 실제 레이와 표면 재질의 밝기를
읽어요(0=검정, 1023=흰색, 경계 512; 보드 공통). `Button(pin).is_pressed()`는 버튼 전면
충돌만 읽고, 해제 디바운스는 50 ms예요. `LED(pin).on()/off()/set(0..1)`은 인스턴스별
발광 재질을 바꾸며 Stop 뒤 이전 VM 작업이 다시 켜지지 않아요. 켜진 LED는 렌즈 위 additive
후광을 함께 켜요(상세 메시에서는 `lens` 재질 표면과 `glass` 돔, 옛 메시는 마지막 표면). 학습 코드가 초음파를 읽으면(`distance_cm()`·`distance()`·`time_pulse_us`)
`RunMode.show_sonar_reading()`이 센서 레이와 같은 원점·축의 감지 콘(`SonarBeam`)을 측정 거리까지
그리고 읽기가 멈추면 사라져요. Stage 평가는 `measure_cm()`으로 같은 값을 재되 콘을 그리지 않고,
콘은 로봇 카메라가 렌더하지 않는 레이어 20에 있어요. 두 표시는 물리·관측·그래프에 되먹임하지 않아요
([ADR 0045](adr/0045-miniature-workshop-look.md)). 새 장치도 전체 소스의
그래프 배선 사전 검사와 기존 블록 왕복 경로를 써요. 기어는 API 없이 물리 구속으로 작동해요.
`cup_object_count()`는 컵 방향·내부 경계에 든 `environment_role="object"` 자유 환경 물체만 관측하는 런타임 함수이며
D-2의 Stage v2 `cup_count` 전체 대상 규칙이 같은 함수를 읽어요. 로봇/구조 부품·컵과 기계적으로 연결된 물체는 제외하고, 병합 몸체는 한 번만 세어요. [B-2 검증](evidence/parts_pack_v1_2026-10-22/README.md).

## 로컬 초안의 카메라·행동 제어권

`main.gd._build_agent_tools()`가 `AgentCameraLoop`, Claude 작성 `AgentTracePanel`, 선택적
`AgentDesktopBridge`를 연결해요. AI Enable은 그래프의 카메라 마운트와 구동 채널을 확인하고
기존 VM/수동/동작 프로그램을 멈춰요. 기존 차체 외에 같은 차체에 전방 센서나 마운트와 배선된
구동 바퀴가 두 개 이상인 키트도 지원해요. 물리 정지 확인 → 실제 렌더 캡처 → ready → 현재 프레임에
묶인 유한 행동 → 브레이크 → 실제 정지 확인 순서이며, 다음 행동 전에 다시 관측해요.
프레임은 episode/body instance/revision/generation과 PNG 해시에 묶여요. 에디터 카메라는 입력이 아니에요.
AI가 판단하는 동안에는 실제 바퀴 속도를 피드백한 제한 PI 브레이크가 기존 배선 모터로
느린 밀림을 억제해요. 바퀴 속도만으로는 축이 움직인 거리를 다 잡지 못해서, 정지가 확인된 순간의
바퀴 축 위치를 기준으로 굴러가는 방향의 이동량에 비례하는 항을 더해 밀림과 방향 틀어짐을 되돌려요.
정착 중에는 바퀴 속도 PI를 계속 적용해요. `ready`에서만 듀티가 0.6% 미만이면 기어박스 저항이 걸리는 일반 브레이크로 미세한 밀림을 억제해요.
기준은 forward 행동 뒤 다시 잡고 brake 행동 동안 유지하며, 듀티 상한 25%는 그대로예요.
모터 토크·몸체 위치·물리 시간은 바꾸지 않아요. 카메라 준비 조건은
12틱 연속 차체 속도≤0.001m/s·바퀴≤0.05rad/s로 강화했고, 독립 성공 판정 기준은 유지해요.
행동은 최대 30물리 틱, 정착은 최대 240물리 틱이에요. 각 틱이 진행될 때마다 10초 감시 기한을
갱신해요. 다음 물리 틱이나 캡처 프레임이 10초 동안 도착하지 않으면 제동해요. 준비 후 판단 기한은 60초예요.
Stop/문맥 변경은 이 브레이크 제어도 해제하고 기존 zero-duty 정지로 돌아가요.

로컬 Stop, 코드 실행, 그래프/소스/모드 변경, 주요 대화창 열기, 타임아웃과 pending 연결 끊김은
generation을 바꾸고 기존 명령을 폐기해요. Stop은 앱의 `_on_stop_pressed()`를 공유해요.
전체 물리 일시정지나 몸체 위치 덮어쓰기를 하지 않아요. 외부 CLI/MCP는 이 열린 데스크톱에만
접속하고 앱은 제공자 모델을 호출하지 않아요. 기존 코드 실행·저장·Stage 판정 도식의 책임은 유지해요.
계약과 검증은 [APP_CONTROL_API](APP_CONTROL_API.md), [ADR 0029](adr/0029-rendered-desktop-agent-camera-loop.md)예요.

외부 `run_goal.py`는 기존 Codex ChatGPT 로그인으로 요청 모델 Astra를 MCP에 직접 연결해요.
`observe(PNG) → decide(해시·공개 요약·유한 행동) → 실측 정지 → observe`를 한도 안에서 반복하고
마지막 재관측 뒤 Stop으로 끝내요. `DesktopGoalSession`이 episode/revision/generation을 고정하고
영상·행동·시간 한도를 검사하며 실행 오류/EOF는 닫힌 세션으로 끝내요. 실행기는 별도 읽기 전용
describe 연결로 사람 Stop을 감시해요. 감시 요청이 먼저 도착했을 때 작은 AI 요청 한 개를 최대5초
별도 대기시킨 뒤 일반 검증 경로에서 한 번 실행해요. 실행 중인 작업에는 busy로 응답하며,
대기 요청은 Stop 전용 통신 경로를 차지하지 않아요. Stop 뒤에는 이전 문맥 검사가 거절해요.
실행기·MCP 세션의 종료 정리는 같은 episode/revision/generation을 가진 제어권에만 Stop을 보내요.
앱이 이미 다른 문맥이면 새 실행을 그대로 두고 이전 제어권 해제를 확인해요. 첫 관측 요청 전에
문맥을 고정하며 아직 고정하지 않은 세션 종료는 앱을 중단하지 않아요. 수동 Stop은 전체 중단이에요.
이전 코드/저장/Stage 도식의 호출은 바뀌지 않았어요.

후속 로컬 초안에서는 명시적으로 켠 `run_operator.py`가 연결된 동안 AI 탭의 목표 Run 클릭을
`AgentGoalInbox`에 한 번 큐잉해요. 앱이 코드/수동 제어를 종료하고 새 카메라 episode를 만든 뒤
목표와 revision/generation을 고정해요. ready일 때 operator_poll이 한 번 claim하며 부모·실행기
사전 검사·첫 MCP 영상부터 같은 문맥을 검사해요. Stop→Enable 사이에 남은 목표가 새 실행으로
넘어가지 않아요. Stop/fault/문맥 변경은 즉시 큐를 지워요. 제공자 호출은 계속 외부 foreground이고
한 작업 뒤 종료해요. Web/Stage 도식과 프로젝트 저장에는 operator/목표/로그인을 넣지 않아요.

## 저장과 가져오기

```mermaid
sequenceDiagram
    participant User as 학습자
    participant Main as main.gd / ProjectPanel
    participant Blocks as BlockProgramPanel
    participant Store as ProjectStore
    participant Codec as MotionSnapshot
    participant Edit as AssemblyMode
    User->>Main: 저장 / 내보내기
    Main->>Blocks: 유효한 초안 반영
    Blocks-->>Main: source 또는 적용 거부
    alt 초안 적용 성공
        Main->>Store: document(title, graph, source)
        Store->>Codec: encode / decode로 구조 검증
        Codec-->>Store: 카탈로그·변환·포트 검증
        Store-->>Main: 유효 문서 또는 오류
        alt 유효 문서
            Main->>Store: 저장은 새 파일 / 내보내기는 JSON
        else 오류
            Main-->>User: 저장 거부 / 작업 유지
        end
    else 초안 충돌 / 거부
        Main-->>User: 초안 보존 / 수정 안내
    end
    User->>Main: 가져오기 / 저장본 열기
    Main->>Store: parse / load_project
    Store->>Codec: 교체 전 임시 그래프 검증
    Store-->>Main: 유효 문서 또는 거부
    alt 유효 문서
        Main->>User: 작업 교체 확인
        User->>Main: 교체 선택
        Main->>Edit: 편집 모드에서 그래프와 코드 복원
    else 손상 / 미지원 문서
        Main-->>User: 가져오기 거부 / 열린 작업 유지
    end
    Note over Main,Edit: 가져온 코드를 자동 실행하지 않음
```

각 화살표는 책임 간 논리 호출을 요약해요. 거부 경로에서는 이후 저장/교체 호출을 하지 않아요. 저장 중인 그래프는 편집 원본이며 현재 강체 위치가 아니에요.

## 공개 로봇 라이브러리 (ADR 0046)

[LibraryScreen](../src/screens/library_screen.gd)과 작업실의 [ProjectPanel](../src/ui/project_panel.gd)은 [LibraryBrowser](../src/ui/library_browser.gd)를 공용으로 써요. 모두의 로봇 · 추천 로봇 · 내 로봇을 구분하고 온라인 서비스가 꺼지거나 응답하지 않으면 추천 로봇을 열어요. 타이틀은 로컬 썸네일만 읽어요. 공개 목록 조회는 라이브러리의 커뮤니티 보기에서 시작해요.

```mermaid
sequenceDiagram
    participant User as 학습자
    participant Main as main.gd
    participant Panel as ProjectPanel / LibraryBrowser
    participant Client as SupabaseLibrary
    participant Server as Supabase REST·Storage·Auth
    User->>Main: 실행 (오류 없이 종료·1초 이상 실행 후 정지·목표 달성·수동 조종)
    Main->>Main: _clean_run_key = 실행 시작 작업 키, 뷰포트 썸네일 캡처
    User->>Panel: 공유 (내 로봇 탭 또는 실행 종료 카드)
    Panel->>Main: _share_state(): 현재 작업 키 일치 여부, 썸네일, 리믹스 원본
    Panel->>Client: upload(문서, 제목, 닉네임, 태그 1~3, 썸네일, parent_id)
    Client->>Server: 익명 가입 → 썸네일 업로드 → robots insert (트리거가 한도·금칙어·형식 검사)
    Server-->>Panel: 공유 코드 또는 오류 (거부되면 썸네일 삭제)
    User->>Panel: 카드 선택 / 코드로 불러오기 / ?r=코드 링크
    Panel->>Client: detail / find_code
    Client->>Server: robots 조회 (RLS: 숨김 제외)
    Panel->>Panel: ProjectStore.parse로 다시 검증
    opt 저장하지 않은 작업 또는 공유 링크
        Panel->>User: 작성자 표시 후 교체 확인
        User->>Panel: 확인
    end
    alt 로컬 사본 저장 성공
        Panel->>Main: 사본과 출처 전달 (스테이지에서는 저장 후 Lab으로 이동)
    else 로컬 사본 저장 실패
        Panel->>Panel: 오류 표시 후 현재 작업실 유지
    end
    Note over Main: 불러온 코드는 실행을 눌러야만 실행
```

웹 빌드는 부팅 때 `?r=코드`를 읽어 주소에서 지우고 Lab을 연 뒤 같은 확인 경로로 보여 줘요([app.gd](../scenes/app.gd)).
작업을 바꾸면 작업 키가 달라져 다시 실행해야 공유할 수 있어요. 실행 모드에서 코드를 고쳐 다시 실행해도 프로그램 시작마다 새 실행 기록을 만들어요. 익명 ID·닉네임·사본 출처는 `user://library_session.cfg`에 있고, 불러온 사본의 새 스냅숏도 출처를 이어받아 리믹스로 공유돼요.

## 화면 흐름과 스테이지 레벨

초급 과정([ADR 0044](adr/0044-beginner-course-progressive-unlocks.md), [ADR 0048](adr/0048-guided-beginner-stages.md)): `StageLevels.all()`이 다섯 레벨과 누적 `parts`를 만들어요. 저장본이 없고 `start == "partial"`이면 `_enter_stage`가 `practice_graph()`와 `starter_code`를 불러요. 연습 그래프는 전원선과 각 단계의 조립 연습 부품을 빼요. 힌트·정답 불러오기·답지 보기는 `starting_graph()`의 완성 조립을 사용해요. 탭은 `level.tabs`, 성공 시 `StageHud.show_success`가 다음 레벨의 `unlock_text`를 보여요.

캠페인([ADR 0054](adr/0054-mission-worlds-and-local-progress.md)): 지도는 학교급별 12개 ID와 준비 상태를 표시해요. `CampaignMissions`가 지급 그래프/코드와 힌트를, `CampaignField`가 고정 지형·표식을 결정해요. `StageEvaluator`가 물리 프레임을 읽고 `CampaignObservation`은 빛의 전이, 목표 구역, 위치·회전, 순서 등을 실행 단위로 누적해요. 두 배치가 있는 미션은 첫 통과 후 같은 작업본으로 런타임과 지형을 재생성하며 두 번째까지 통과해야 진행 기록을 남겨요. 처음 지급받은 버전으로만 되돌리는 확인과 현재 조립을 그대로 두는 재시도는 구별해요.

표본 들어 옮기기는 레벨이 소유한 실제 공과 컵을 사용해요. 조립 모드에는 고정된 지급 물체로 보이고 실행이 시작되면 공이 자유롭게 움직여요. 두 집게 끝의 접촉을 확인하는 기존 그리퍼는 그 공을 잡을 수 있지만, 공이나 컵을 사용자가 편집하거나 저장할 수는 없어요. 판정은 공의 상승 후 집게에서 풀려나 컵에 머무르는 시간을 측정해요. 입구 스위치 미션은 같은 버튼 전면이 지정 패널에 닿았는지 확인해요.

이동 과학관의 2-5·2-6·2-10·2-12는 `GalleryMissions`(지급품·참고 답안·배선 안내), `GalleryField`(반사면·천장·독립 물리 소품), `GalleryObservation`(순서·거리·접촉·유지 시간)으로 나뉘어요. 리본을 이탈하거나 천장에 닿거나 반대 통로로 가면 해당 실행에서 바로 미달이에요. 달 모형은 실행 때만 풀려나고 재시도하면 받침으로 돌아와요. 매표소 시험은 같은 그래프·코드 키를 두 실행에서 확인하고, 초안이 달라지면 두 시험을 다시 시작해요. [물리·Web 검증](evidence/gallery_missions_2026-12-08/README.md)

고등 마지막 실측 미션(3-9, 3-11, 3-12)은 `FinalMissionBuilds`, `FinalMissionField`, `FinalMissionObservation`에 각각 조립/배선/코드, 지형, 순서 판정을 분리해요. 3-12의 자유 공은 스테이지가 소유하며 Run에서만 굴러가고 편집으로 돌아오면 출발 자세를 복원해요. 지정한 포켓에 공 전체가 머물고, 도킹 버튼을 떼고, 몸통과 연결 부품 전체가 하역 구역 밖에서 정지해야 통과해요. 프로그램은 물리 프레임에서 새 반사면이 동기화된 뒤에 시작하며 그 사이 Stop은 대기 중인 실행을 취소해요. 지형 교체는 판정을 중단하는 `load_goal()`을 거치므로 이 세 미션은 매 물리 프레임에 편집 그래프와 소스만 대조해요. 판정은 기존 캠페인 `sequence`와 시도 ID를 사용하고 저장 형식이나 Classic 키는 바꾸지 않아요.

1~3단계의 [StageCoach](../src/ui/stage_coach.gd)는 3D 왼쪽 아래에서 동작과 원리를 안내해요. 위쪽 목표 카드에는 번호 스테퍼가 있고, 오른쪽 작업 서랍은 부품·배선·코드 중 하나를 보여 줘요.
[StageTutorials](../src/core/stage_tutorials.gd)는 기계 링크, 배선, 적용한 코드와 관측 결과를 읽어요.
[GuideHighlight](../src/ui/guide_highlight.gd)는 다음 컨트롤과 조립 포트 또는 배선할 포트 두 개를 투영해요.
건너뛰기·미리보기·접기는 방문 중에만 유지되고 재진입 시 저장된 조립과 코드에서 완료 상태를 다시 계산해요.
로버는 처음 카메라에서 보이는 축을 먼저 가리켜요. 반대편은 오른쪽 버튼으로 끌거나 카메라 패드로 화면을 돌려요.

```mermaid
flowchart LR
    Title[타이틀: 플레이 / 자유 제작] -->|플레이| Select[스테이지 선택]
    Title -->|자유 제작| Lab[자유 제작 작업실 lab 세션]
    Title -->|커뮤니티 로봇 구경하기| Library[로봇 라이브러리] -->|열어서 놀기| Lab
    Select -->|Lab 카드| Lab
    Lab --> Help[도움: 불러오기 / 예제 불러오기 / 실험]
    Help --> Experiments[실험: AI 카메라 / AI 동작 실험실]
    Select --> Loading[로딩] --> Stage[레벨 + 작업실 stage 세션]
    Stage --> Play[3D 작업실 / 번호 스테퍼 / 작업 서랍]
    Play --> Result{관측 결과}
    Result -->|성공| Clear[기록 저장 / 다음·다시]
    Result -->|미달성| Retry[다시 하기 / 힌트]
    Clear -->|다음| Loading
```

[app.gd](../scenes/app.gd)는 타이틀 → 스테이지 선택 → 로딩 → 새 작업실을 연결해요.
[StageLevels](../src/core/stage_levels.gd)의 `find_playable()`이 캠페인 해금 조건을 검사해요.
웹 배포본은 타이틀에 필요한 파일만 든 작은 팩으로 시작해요([ADR 0055](adr/0055-web-title-first-loading.md)).
엔진이 다 내려오면 페이지가 콘텐츠 팩과 작업실 팩을 뒤에서 받기 시작하고, [App](../scenes/app.gd)이
타이틀 첫 프레임 뒤에 차례로 마운트해요. 콘텐츠 팩이 마운트되면 [SsokLocale](../src/ui/ssok_locale.gd)의
`complete_content()`가 글꼴 핸들을 원본 글꼴로, 타이틀용 번역을 전체 번역으로 바꿔요.
플레이, 자유 제작 또는 커뮤니티 로봇을 팩이 다 오기 전에 열면 기존 로딩 화면에서 기다렸다가 넘어가요.
실패하면 타이틀로 돌아가 다시 시도할 수 있고, 실패한 팩만 다시 받아요.
타이틀의 설정 창은 처음 누를 때 만들어요.
[ADR 0050](adr/0050-robot-library-discovery.md)에 따라 타이틀에서는 플레이(첫 포커스), 자유 제작, 커뮤니티 로봇 구경하기를 골라요. 언어 선택과 설정은 아래에 있어요. 예제 목록 화면과 `example` 세션은 없어요.
자유 제작을 나가면 타이틀로, 스테이지를 나가면 스테이지 선택으로 돌아가요.
스테이지 선택에는 생성 이미지(`assets/stages/art`)·난이도·배우는 것을 담은 카드와 Lab 카드가 있어요. `stage`는 기존
[StageLevels](../src/core/stage_levels.gd)의 레벨 씬으로 기본 바닥을 바꿔요.
[StageHud](../src/ui/stage_hud.gd)는 중앙 진입 팝업 없이 목표·조립/배선/코드/실행 칩과
작업실 스트립에 목표와 현재 단계 안내를 보여줘요. 단계 칩은 부품 트레이와 프로그램 패널을 여닫아요.
폭 600px 미만의 스트립에서는 목표를 별도 줄에 두어 힌트와 실행 버튼의 이름을 읽을 수 있어요.
[ADR 0032](adr/0032-compact-workshop-presentation.md)에 따라 폭이 부족하면 한 줄 단계 안내를 먼저 숨기고,
칩은 아이콘/상태와 툴팁으로 줄여요. 도구 이름은 전체 표시 또는 아이콘으로 바뀌며, 주요 버튼은
코드 탭과 구분되는 기존 `Run` 번역을 써요. 편집 패널은 스트립 아래부터 창 아래까지 좌우 가장자리에 붙고 내부 스크롤로 접근해요.
[ADR 0041](adr/0041-docked-panels-and-picture-stage-cards.md)에 따라 폭 1280px부터 트레이와 프로그램 패널을 함께 열 수 있고,
단계가 바뀌어도 패널은 첫 화면 이후 스스로 열리거나 닫히지 않아요. `T`/`N`은 트레이/프로그램 패널, `H`는 패널을 모두 숨기는
감상 보기예요. 실행하면 패널이 숨고 멈추면 이전 상태로 돌아와요. 카메라는 불러오기·창 크기 변경·맞춤 버튼에서만 다시 잡고,
패널이 만들고 있는 로봇을 가릴 때만 예외로 다시 잡아요. 새로 놓는 납작한 부품은 작업대에 눕혀 놓여요.
자유 제작은 코드·블록·배선 탭만 보이고 조종 안내·스테이지·AI 카메라는 도움 메뉴에서 열어요.
부품 트레이는 종류별 제목 아래 그림 타일(한 줄 3개)로 나오고, 그림은 실제 메시에서 뽑아요. 블록 칩은 보드가 선언한 명령을 분류해요. 블록 편집은 300ms 후 코드에 반영되며, 직접 수정한 코드가 있으면 선택을 기다려요. 배선은 그래프에서 아직 연결하지 않은 포트와 추천 연결을 보여 줘요. [ADR 0053](adr/0053-block-auto-apply-and-checklist.md).
어두운 테마는 배경만 어둡게 그리고 금속 부품이 비추는 하늘은 밝게 유지해요.
가리키거나 초점을 둔 부품은 카드(그림·이름·실제 제품·정격·출처)가 트레이 아래에 나와요([ADR 0042](adr/0042-tray-pictures-and-part-cards.md)).
배선 탭의 첫 메뉴에는 아직 잇지 않은 포트만(신호 먼저, 전기 단계 1부터 전원 포함) 나오고 포트는 "전원", "핀 0"처럼 읽는 이름으로 보여요.
이은 선은 한 줄씩 끊기 버튼과 함께 나오며, 단계 1부터는 아직 전원이 없는 부품을 알려 줘요. 전원 문제 문구는 배선을 바꾸면 지워져요.
[ADR 0034](adr/0034-correct-workshop-type-roles.md)에 따라 목표 문장 28px·분류 태그 회색 14px, 칩/힌트 16/14px을 써요.
편집·도움 패널 제목은 16px 굵게, 결과 제목은 28px이며 공간이 부족한 목표는 축소 없이 생략/전체 툴팁을 유지해요.
[WorkshopGuide](../src/ui/workshop_guide.gd)가 그래프·실제 배선·코드/블록 유효성·실행 모드를
읽어 체크와 첫 진입 패널을 정해요. 초기 배치 이후 코치가 진행돼도 편집 도구는 사용자가 열고 닫아요.
[StageGoalDisplay](../src/ui/stage_goal_display.gd)는 목표선/결승선/정지 구역의 월드 앵커를 UI 라벨과 리더 선으로 투영해요.
[ADR 0033](adr/0033-goal-label-space-and-observation-states.md)에 따라 줄바꿈 없이 내용의 자연 폭과 배율별 최소 260px을 유지해요.
화면 밖 앵커는 가장자리에 고정하며, 패널·스트립을 뺀 영역의 폭이나 높이가 부족하면 라벨·리더 선을 숨겨요.
그동안 스트립 힌트 자리에 첫 규칙의 현재 값/목표 한 줄 요약과 전체 규칙 툴팁을 표시하며, 수정 가능한 오류를 우선해요.
요약에 폭이 더 필요하면 가이드 버튼을 아이콘으로 줄이고 단계 번호를 툴팁에 남겨요.
공간이 복구되면 라벨과 원래 힌트도 돌아와요. 관측 전에는 규칙당 목표 한 줄, 샘플이 들어온 뒤에는
현재 값·목표와 유지 시간 두 줄을 표시해요. 조립 자세는 관측으로 취급하지 않으며 결과는 기존 판정기에서만 와요.
[WorkshopFraming](../src/ui/workshop_framing.gd)은 그래프 메시와 레벨의 목표 표시 AABB를 합쳐 패널을 뺀 화면에 맞춰요.
진입/재시도/예제 불러오기에 적용하고, 사용자 카메라 조작 뒤에는 자동 프레이밍을 중단해요.
Lab 도움 메뉴는 불러오기(라이브러리·저장·열기·가져오기·JSON 내보내기)와 예제 불러오기가 맨 위에 있고, 그다음 튜토리얼·직접 팔 조립·
조종 안내·스테이지 출제·설정, 마지막에 실험 하위 메뉴(AI 카메라 탭, AI 동작 실험실. 사람형 로봇이면 집기 실험실)가 있어요.
예제 교체는 기존 확인 절차를 거쳐요. 스테이지의 도움 메뉴에는 예제와 실험이 없고, AI 탭과 동작 실험실 버튼도 숨겨요.
스테이지의 답지는 별도 목표 스트립 메뉴에서 확인 후 불러오고 목표를 유지해요. 초급 1~3단계에는
목표 줄의 `힌트` 버튼으로 비차단 카드를 열 수 있어요. 카드의 배선은 `StageLevels.starting_graph()`의
완성 그래프에서 파생하고, 배선 메뉴와 같은 부품 번호로 추가할 전원선과 미리 연결된 선을 보여줘요. 3단계에서는 실제 답지
코드도 읽을 수 있어요. 카드를 열어 둔 채 배선할 수 있고 Esc로 닫으면 포커스가 힌트 버튼으로
돌아가요. 카드의 `정답 불러오기`는 기존 답지 적용 경로에서 조립·배선·코드를 교체해요.
실행은 플레이어가 `실행`을 누르면 시작해요. Lab 출제는 남겨요.
세션 없는 직접 `main.tscn` 진입은 기존 도구 구성(머리줄의 프로젝트·AI 동작 실험실 버튼 포함)을 유지해요.
웹 검사의 `?ssok_workshop=1` / `?ssok_verify=1` 직접 진입도 유지해요.
레벨 씬 생성/에디터 조정은 [ADR 0028](adr/0028-game-screen-flow-and-stage-levels.md),
바뀐 표시 계약은 [ADR 0030](adr/0030-scene-first-workshop-guidance.md)과 [0031](adr/0031-workshop-presentation-corrections.md),
두 갈래 타이틀과 Lab 도움 메뉴는 [ADR 0043](adr/0043-two-way-title-and-lab-owned-extras.md)이에요.

## 로봇 예제와 추천 사본

자유 제작의 도움 메뉴에서 Arm, Rover, Pup, Claw Crane, Dash를 불러와요.
실험 아래 연구 로봇 메뉴에는 두 이족 로봇, 두 휴머노이드와 키트 다리가 있어요.
추천 로봇 카드는 이 예제와 같은 그래프 생성기를 쓰고, 앱에 포함된 이미지와 설명을 보여줘요.
사본을 확인하면 My robots에 로컬 스냅샷을 먼저 저장해요. 저장에 성공하면 작업실의 조립과 학습자 코드를 교체해요.
공개 라이브러리의 검색·좋아요·신고와 달리 추천 카드의 읽기와 복사에는 서버 호출이 없어요.
코드 실행과 수동 조종은 사용자가 각각 실행 또는 키보드 조종을 선택할 때 시작해요.

## Stage 판정과 공유

```mermaid
flowchart LR
    Task[Stage v2 / 환경 / 규칙] --> Preflight[인스턴스 대상과 부품 수 검사]
    Graph[편집 그래프와 코드] --> Preflight
    Preflight -->|유효| Run[배선 센서 준비 / 실행 문맥 fingerprint]
    Preflight -->|거부| Invalid[미달성 또는 판정 불가]
    Run --> Observe[실제 물리 관측 / 문맥 변경 검사]
    Observe --> Outcome[성공 / 미달성 / 중단 / 판정 불가]
    Outcome -->|성공| Proof[현재 실행 fingerprint 보존]
    Proof --> Verify[출제 상태 / 미적용 블록 / 문맥 재검사]
    Verify -->|유효| Export[JSON 내보내기 / Web 파일 다운로드]
    Export --> Import[가져올 때 구조 검사 / 성공 증거 초기화]
```

목표·그래프·코드·센서 조건 변경은 이전 성공 증거를 무효화해요. 편집 모드 복귀만으로 성공 증거를 지우지는 않아요. Stage의 센서는 학습 코드가 직접 읽지 않아도 그래프 배선에서 준비한 뒤 실행 문맥을 고정해요. 누락·중복·교체 대상, 센서/물리 오류는 판정 불가, 시간초과·프로그램 오류는 미달성, 사용자 중단은 cancelled예요. 종료한 시도의 늦은 결과는 적용하지 않아요. 범위 밖 초음파는 null 관측으로 계속 실행해요.

규칙은 선언형 수치이며 임의 판정 코드를 실행하지 않아요. 코드 종료 후에도 물리 목표 관측은 가장 긴 유지 시간 + 1.5초 동안 계속되고, 그때까지 목표에 닿지 않으면 `not_met`/`program_finished`로 끝나요(스테이지 세션, ADR 0028). 프로그램 오류/중단은 시도를 종료해요. 실패 이유와 복구 행동은 과제 패널과 공통 상태 표시줄에 나타나요. 서버 공유·계정·검증 서명은 미구현이에요. [계약 상세](STAGE_CONTRACTS.md)를 함께 읽어요.

## 소스와 확인할 검사

[main.gd](../scenes/main.gd), [MiniRuntime](../src/runtime/mini_runtime.gd), [RunMode](../src/runtime/run_mode.gd), [BlockProgramPanel](../src/ui/block_program_panel.gd), [ProjectPanel](../src/ui/project_panel.gd), [RobotLineup](../presets/robot_lineup.gd)가 근거예요. 검사는 [core_authoring](../tests/core_authoring_check.gd), [control_flow](../tests/control_flow_check.gd), [robot_lineup_presets](../tests/robot_lineup_presets_check.gd)를 작업 범위에 맞춰 실행해요. Stage 관련 검사는 `stage_contract_check`, `stage_authoring_check`, `stage_ui_check`, `sonar_stage_check`, 화면 흐름은 `game_flow_check`예요. 실제 통합 결과는 [증거](evidence/merge_2026-09-30/README.md)에 기록해요.

## 설정과 언어 전환

톱니바퀴 → 수동 입력 중립화·조립/카메라 입력 정지 → 설정 창 → 검증된 선호 변경 → 공유 Theme/기존 override 갱신 → 로컬 저장·결과 안내 → Esc/닫기 → 수동 입력 사용 가능 상태 복원·톱니바퀴 포커스 복귀예요. 실행 VM과 물리는 유지해요. 언어는 원문 키를 가진 기존 컨트롤을 다시 번역하며 블록 카드를 재생성하지 않아요. 화면 글자와 코드 글자 배율은 독립적이에요. [설정 계약](INTERFACE_PREFERENCES.md)과 ADR 0026을 함께 확인해요.

## 초급 과정과 저장 진행도

진입하면 레벨 환경을 설치하고 스테이지별 저장 작업을 복원해요. 저장 작업이 없으면 1~4단계는 전원선이 빠진 상태로,
5단계는 빈 작업대로 시작해요. 답지와 시작 자세는 같고 답지는 전원선과 예제 코드가 준비되어 있어요.
목표 ID 다섯 개와 진행 기록은 유지해요. 3단계의 `raise-flag`는 `kit_gripper_base`의 변환된 메시 상단이
0.155 m에 1초 동안 닿는지 봐요. 결승선은 모든 로봇 부품 경계의 최소 X가 0.5 m 이상인지 확인해요.
벽 앞 정지는 환경 벽과의 최소 경계 거리 0.05~0.10 m, 최대 선속도 0.015 m/s 이하 0.3초, 실제 접촉 이력 없음이에요.
4륜 로버는 뒤 TT 모터 두 개만 구동하고 앞바퀴는 수동 베어링에서 자유롭게 굴러요. 스테이지 카드용 자세는 헤드리스에서 답지를 실행하고 각 목표를 만족한 프레임에서 저장해요.

트레이는 `PartTray` 허용 목록의 전체·구조·구동·전자·센서·환경·외장 탭을 사용해요.
단계별 `level.parts` 제한과 검색을 같이 적용해요. 옛 프로젝트는 전체 정의를 읽는 카탈로그로 복원해요.
[ADR 0047](adr/0047-robot-lineup-shells-and-desk-servos.md).

## 현장 미션 3-4~3-7

[지급 작품과 기준 해법](../src/core/field_mission_recipes.gd)에서 편집 그래프를 열고, [레벨 소품](../src/core/field_mission_scenery.gd)은 별도로 설치해요. Run에서 출발 자세와 전원을 확인하고 [현장 판정기](../src/runtime/field_mission_observation.gd)가 실제 센서, 자세, 속도와 자유 시편을 관측해요. 사용자가 코드를 바꾸거나 다시 조립할 수 있으며, 준비물이나 답지 진입만으로 실행하지 않아요.

- 부두는 짧은 무반향 뒤 반향 회복과 끝의 지속 무반향을 구분해요. 안전선 넘기와 이른 점등은 실패예요.
- 온실은 실제 거리 표적을 28→16→21→19→23→28 cm로 옮겨요. 닫힘, 열림, 경계에서 열린 상태 유지, 다시 닫힘을 순서대로 봐요.
- 시편의 자유 강체는 재시도 시 시초 위치에서 다시 떨어져 트레이에 안착해요. 적재 상태로 건조대에서 정지해야 해요.
- 음반 시험은 어두운 카드와 밝은 카드를 위해 같은 작업본을 별개 물리 실행으로 초기화해요. 각 시험에서 바늘 끝의 해당 진열대와 원점 체류가 필요하며 첫 시험만 통과하면 저장·해금하지 않아요.

내보내기·통합 절차와 실제 관측은 [현장 미션 후보 인계](evidence/field_missions_2026-12-08/README.md)에 있어요.
