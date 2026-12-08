# 데이터 관계와 저장 계약

기준: [STATUS](STATUS.md)의 통합 소스. 아래는 현재 Godot 리소스와 JSON의 논리 관계예요. 서버 관계형 DB를 구현했다는 뜻은 아니에요. `PartInstance`, `Link`, `ProjectDocument`, `GraphSnapshot`은 설명용 이름이며 실제 `class_name`이 있는 클래스는 아니에요.

## 현재 논리 ERD

```mermaid
erDiagram
    PartDef ||--o{ Port : defines
    PartDef ||--o{ PartInstance : reused_by
    ConnectionGraph ||--o{ PartInstance : parts
    ConnectionGraph ||--o{ Link : links
    PartInstance ||--o{ Link : endpoint_a
    PartInstance ||--o{ Link : endpoint_b
    PartInstance {
        int array_index "identity inside this graph"
        PartDef part_def "resource reference"
        Transform3D transform "assembly pose"
    }
    Link {
        int a_part "parts array index"
        StringName a_port "port id on a_part"
        int b_part "parts array index"
        StringName b_port "port id on b_part"
    }
```

## 저장 JSON의 관계

같은 카탈로그를 아래 JSON에서 ID로 참조해요. 런타임 리소스 참조와 저장 데이터를 나눠 표시해요.

```mermaid
erDiagram
    ProjectDocument ||--|| GraphSnapshot : graph
    GraphSnapshot ||--o{ SavedPart : parts
    GraphSnapshot ||--o{ SavedLink : links
    PartDef ||--o{ SavedPart : catalog_id
    SavedPart ||--o{ SavedLink : endpoint_a
    SavedPart ||--o{ SavedLink : endpoint_b
    ProjectDocument {
        string format "ssok-project"
        int version "1"
        string title
        string source "learner code"
        string saved_utc
    }
    SavedPart {
        string id "catalog PartDef id, not instance id"
        float_array transform "12 values"
    }
    SavedLink {
        int a_part
        string a_port
        int b_part
        string b_port
    }
```

Link의 각 끝점은 **부품 배열 인덱스 + 그 정의의 포트 ID**로 식별해요. 포트 하나는 최대 한 링크에 참여하고 양쪽 kind와 tag/accepts가 호환돼야 해요. 삭제 시 인덱스를 재정렬하므로 현재 배열 인덱스를 향후 커뮤니티의 영구 객체 ID로 사용하지 않아요. ERD의 SavedLink는 Link와 같은 네 필드를 JSON 숫자/문자열로 저장해요.

M2는 아홉 기존 장치에 20 mm 간격의 `kit_m4` 양면 포트를 추가해요. 장착 면의 앞뒤 표면에
위치하고 법선은 서로 반대예요. 기존 부품 ID·포트 ID·배선·질량·메쉬는 보존하므로 저장 형식은
바뀌지 않아요. 출력축의 `accepts` 확장은 기존 호환 태그를 보존하고 `rotates` 의미를 유지해요.
TT 모터 축과 100 mm 서보 링크의 끝 포트는 `snap_mount_face`를 선언해요. 맞물리는 부품의
배치를 검사할 때 선택한 포트의 접합면 뒤쪽 바운드만 사용해요. 충돌 검사와 실행용 형상은
그 밖의 부품에 원래 경계를 사용해요.
트레이의 `PartTray` 허용 목록은 UI 선택 범위이고 저장 카탈로그를 제한하지 않아요.
이전 차량과 서보 팔 프로젝트의 숨김 부품도 `MotionSnapshot`으로 왕복할 수 있어요.
추가 포트와 축 호환의 상세 표는 [M2 요약](WORK_SUMMARY_M2.md)에 있어요.

미니어처 공작실의 상세 메시는 같은 PartDef 경로에 연결돼요. 바운딩 박스를 쓰는 충돌체와
스테이지 계약을 위해 원본과 동일한 메시 AABB를 유지하며, 저장된 프로젝트는 기존 부품·포트 ID를 사용해요.
신규 외장 셸과 탁상 모듈은 `geometry.type`이 `lineup`인 카탈로그 항목이에요. `holes`가 M4 양면의 포트 위치와 법선을 정하고 `triangle_limit`이 메시 예산을 정해요. `visual_source`가 `lineup`인 구형 부품은 메시만 다시 베이크해요. 그리퍼 조의 `contact_tags`는 PartDef 리소스 메타데이터로 복사해요. 수동 피벗은 `passive_hinge`로 회전해요. 전동 집게에는 고정 조의 피벗과 서보 출력축에 연결되는 반대 면의 고정 포트를 사용해요. [ADR 0047](adr/0047-robot-lineup-shells-and-desk-servos.md).

라인업 장착판의 절곡면과 배선 창도 카탈로그에서 생성해요. 각 셸과 전자부품은 독립 인스턴스예요. 저상형 반사광 센서는 기존 센서와 같은 `LineSensor` 장치로 배선되며, 설치 높이와 메시를 별도로 정의해요. 자유 회전 바퀴 베어링은 수동 힌지에 한 바퀴 이상의 가동 범위를 선언하고 전기 포트를 두지 않아요.

기능 부품 카탈로그의 `geometry.components`는 저작용 메시 입력이에요. 접촉 버튼의
`type: obj` 요소는 원본 `source`를 `size`와 `position`에 맞춰 최종 ArrayMesh에 구워요.
런타임은 별도로 선언된 `collision_boxes`에서 버튼 전면의 눌림을 감지해요.

마이크로비트는 로버 LED에 P13 신호를 배정해요. 16채널 키트 보드는 기존 가상 서보 프로파일을 사용하고 전원 입력과 장치별 전원 출력을 선언해요. 그래프 저장 형식과 링크의 수명은 그대로 적용돼요.

## 데이터의 정본과 파생값

| 소유자 | 보유하는 것 | 경계 |
|---|---|---|
| `PartDef` / `Port` | 카탈로그 부품, 질량, 메쉬, 포트와 관절 속성 | 프로젝트는 리소스 경로 대신 카탈로그 ID를 참조 |
| `ConnectionGraph` | 배치된 `parts`와 `links` | 편집 조립의 정본. 물리 결과로 자동 덮어쓰지 않음 |
| `AssemblyMode` | 그래프와 편집 노드, Undo/Redo 스냅샷 | 같은 조립을 편집하고 전기 연결은 위치 보존 |
| `RunMode` | 파생 강체, 관절, 그래프 배선의 서보·DC 모터·초음파·라인 센서·버튼·LED 매핑 | teardown으로 제거. 물리 노드는 저장하지 않음 |
| `BoardProfile` | ID, 명령/인자 API, 핀 상수와 sleep 단위 | 인터프리터를 포함하지 않음 |
| `LearnerProgram` / `BlockProgramPanel` | 지원 코드의 명령 표현과 미적용 초안 | 학습자 source와 충돌하면 양쪽 보존 |
| `ProjectStore` / `MotionSnapshot` | JSON 계약과 검증 | 불러오기에서 자동 코드 실행 금지 |

수동 힌지는 `PartDef.passive_hinge`로 구분해요. `actuator_min_deg/max_deg`는 이 경우
무동력 HingeJoint3D의 각도 제한이며 배선 가능한 ServoDrive를 만들지 않아요.
양수 방향은 베어링 출력 포트의 법선을 따르는 연결 부품의 상대 회전이고 링크 기록 순서와 무관해요.
한계는 카탈로그 정의이고 인스턴스별 편집/저장 값은 아직 없어요. 새 바퀴는 기존
`wheel_radius/width`, 추는 `mass_kg`를 사용하며 프로젝트 JSON 형식은 그대로예요.

B-2의 `gear_ratio`는 하우징과 두 회전자 사이의 수동 구속을 선언해요. 축 포트에 연결한
고정 부품은 해당 회전자 몸체를 공유하고, 조립 그래프의 부품 ID·질량·배선은 유지해요.
전원은 [ADR 0040](adr/0040-tier-1-electrical-power.md)을 따라요. `PartDef.power_source_voltage`가 0보다 크면 전원 부품이고,
`needs_power`가 참인 부품은 `power_in` 포트가 켜진 전원까지 이어져야 동작해요. 전원 케이블은 `power_source`
태그 포트와 `power_sink` 태그 포트를 잇는 ELEC 링크 하나이며 저장 형식은 기존 링크와 같아요. 보드와 드라이버는
`power_out` 포트로 전원을 넘겨요. 배터리 홀더 정의와 메시는 `assets/power/`에 있고 카탈로그 탐색 폴더에 포함돼요.
키트 부품의 `power_in`은 `assets/construction_kit/catalog.json`의 포트 목록에도 있어요. 스위치 상태는 저장하지 않아요.

`assets/part_specs.json`은 부품 id별 실제 제품명과 정격(인용한 페이지에서 읽은 값만)을 담고, `assets/part_thumbnails/<id>.png`는
`tools/godot/make_part_thumbnails.gd`가 메시에서 만든 생성 파일이에요. 둘 다 표시용이며 저장 형식과 그래프에는 들어가지 않아요.

`device_kind`는 한 신호선 장치의 종류(LineSensor/Button/LED)를 구분하며 기존 ELEC 포트를
사용해요. 잘못된 종류·중복 핀은 주소로 해석하지 않아요. `surface_marker`는 물리 장애물이
아닌 바닥 표시, `sphere_radius/collision_points`는 구·볼록 충돌을 선언해요.
`environment_role/cup_inner_bounds`는 컵 내부 관측의 기하 정보예요. 새 필드는 카탈로그
리소스에만 있고 프로젝트 v1 JSON은 바꾸지 않아요. [ADR 0037](adr/0037-functional-transmissions-and-devices.md).

## 프로젝트 v1의 실제 모양

```text
{ format: "ssok-project", version: 1, title, source, saved_utc,
  graph: { version: 1,
           parts: [{ id: <catalog-id>, transform: [<12 numbers>] }],
           links: [{ a_part, a_port, b_part, b_port }] } }
```

`transform`은 basis.x, basis.y, basis.z, origin 순서의 XYZ예요. 유한값, 회전 강체 basis와 좌표 범위를 검사해요. 프로젝트는 빈 그래프도 허용하지만 독립 물리 실험용 MotionSnapshot은 비어 있는 조립을 거부해요.

현재 한도는 프로젝트 JSON 512 KiB, source 64 KiB, 제목 80자, 저장 파일 128개, 부품 256개, 링크 1024개, 각 좌표 절댓값 100m예요. 디스크 파일 ID는 24자리 소문자 hex이며 JSON 내부의 학습자 객체 ID가 아니에요. 정확한 한도와 거부 정책은 아래 소스를 따르고 변경 때 이 설명도 검토해요.

구멍 끼우기의 고스트, 앵커, 회전 단계와 대상은 `AssemblyMode`의 임시 상태이며 프로젝트에
저장하지 않아요. 확정 시 부품과 겹친 모든 호환 구멍 링크를 한 Undo 스냅샷에 기록해요.
다시 끼우기는 기계 링크만 해제하고, 취소 시 시작 스냅샷을 복원해요. `PortIndicators`의
링/볼트와 `PartDef.collision_boxes` 기반 피킹도 그래프에서 파생해요. 저장 키·버전·한도와
실행 물리의 데이터 계약은 바뀌지 않아요. [ADR 0039](adr/0039-hole-targeted-snap-building.md).

`ProjectStore.save()`는 새 ID의 `.tmp` 파일을 쓴 뒤 rename해 독립 스냅샷을 만들어요. ProjectStore 자체는 기존 파일을 덮어쓰지 않아요. 스테이지별 작업 저장은 아래 StageProgress의 별도 계약이에요. 클라우드 병합은 없어요. Stage는 아래 별도 문서 형식으로 프로젝트 v1을 포함해요. 프로젝트 v1의 exact-key에 Stage 필드를 덧붙이지 않아요.

## Stage v2의 관계와 실행 증거

`ssok-stage` v2는 `id`, `title`, `scene`, `author_solution`, `rules`, `constraints`를 가져요. `scene`과 `author_solution`은 각각 프로젝트 v1 문서예요. v1 Stage도 읽으며 v2로 생성해요. 규칙은 metric, part_id, min/max, hold_seconds와 target_index를 포함해요. `target_index = -1`은 기존 지표에서는 일치하는 종류가 정확히 하나일 때만 허용해요. D-2의 `cup_count`는 v2/part_id="*"/target_index=-1로 컵 내부 자유 강체 수를 읽어요. E3의 `led_lit`도 같은 조건으로 전원이 들어온 LED 중 가장 밝은 값(0~1)을 읽어요([ADR 0044](adr/0044-beginner-course-progressive-unlocks.md)). v2 집합 지표는 [ADR 0036](adr/0036-own-build-stages-and-aggregate-goals.md)에 따라 전체 또는 종류별 집합을 관측해요. 직접 선택한 인덱스는 로딩 시 그래프 인스턴스 토큰에 묶이며 삭제·대체하면 재선택이 필요해요. 이 토큰은 저장하는 영구 객체 ID가 아니에요.

기본 스테이지는 StageLevels 항목이 레벨 씬 경로와 StageCatalog 정의를 묶어요. 새 진입은 빈 그래프/코드예요. 레벨 바닥·소품·목표와 물리 벽은 편집 그래프 밖에 있어요. 기존 답지의 그래프 벽은 Lab에서 유지하고 스테이지 로더에서는 중복을 제거해요. 레벨 자원과 실제 벽 경계도 실행 증거에 포함해요.

StageProgress는 user://progress.json의 ssok-progress v2에 cleared, solutions, workspaces를 저장해요. v1 cleared를 유지하며 workspaces의 stage:<id> 값은 project(검증한 ProjectStore 문서)와 used_solution(bool)이에요. Back/list/next 전에 블록 초안을 반영하고 임시 파일→rename으로 저장해요. 실패나 코드/블록 충돌이면 화면을 떠나지 않아요. 복원은 편집 그래프/코드만 불러오고 실행하지 않아요. 실행 물리 자세·개인 선호·AI 인증은 저장하지 않아요. 스테이지별 마지막 조립 하나를 보존하며 이전 조립 이력/크래시 복구는 제공하지 않아요. 답지로 통과한 기록은 카드에 표시하고, 이후 독립 통과가 있으면 독립 기록을 유지해요.

캠페인 `1-1`~`3-12`는 같은 v2 저장 형식을 쓰되 `stage:1-1`처럼 별개의 키를 써요. 기존 코스의 이름, 기록, 저장본을 고쳐 쓰거나 새 미션 성공으로 해석하지 않아요. 플레이 가능한 단계의 유효한 기존 작업본은 새 앞 단계가 열려도 계속 접근할 수 있어요. 지급 조립은 내장 레시피에서만 제공하고 편집 그래프와 코드는 기존 프로젝트 문서로 저장해요. 미션이 지급한 표본·컵 위치와 물리 상태는 편집본에 포함되지 않아요. [ADR 0054](adr/0054-mission-worlds-and-local-progress.md)

이동 과학관의 `gallery_steps`는 내장 지형에서 관측한 단계 수예요. 실행 중 반사도, 컵 포함, 접촉, 정지 등의 상세 측정을 결과에 덧붙이지만 저장 문서와 그래프에는 넣지 않아요. 2-6의 고정 컵과 자유 공은 동일 물리 월드 안의 별도 스테이지 소유 그래프이고, 2-12의 두 배치도 편집 그래프에는 들어가지 않아요.

현장 미션 `3-4`~`3-7`의 내장 `field_progress` 지표는 물리 관측 순서가 완성될 때만 1이에요. 부두 난간, 온실의 이동 표적, 자유 시편, 흑백 카드는 레벨 소유이며 프로젝트 v1과 진행도 v2에는 저장하지 않아요. 쌍으로 진행하는 음반 보존실 시험은 각 관측에 동일 작업본의 해시를 남기지만 중간 시험 결과를 진행도에 기록하지 않아요.

판정은 `StageEvaluator`가 실제 물리를 관측해요. 성공 증거는 과제 전체, 그래프/소스, 엔진·런타임·모델, 보드 API/시간 단위, 물리 설정, 센서 조건의 fingerprint에 묶여요. 파일에 신뢰할 인증서를 담지 않으며 가져온 과제는 다시 성공해야 해요. [Stage 계약](STAGE_CONTRACTS.md)과 [ADR 0025](adr/0025-stage-targets-proofs-and-outcomes.md)를 따라요.

보드 profile은 현재 그래프에서 파생하며 저장 문서에 별도 중복 필드를 넣지 않아요. 미적용 블록은 독립 초안으로 보존하고 과제 출제·내보내기에서 적용을 요구해요. 외관 색·데칼과 클라우드 진행 기록은 이 스키마에 없어요.

## 근거와 확장 지점

- [ConnectionGraph](../src/core/connection_graph.gd), [PartDef](../src/core/part_def.gd), [Port](../src/core/port.gd)
- [ProjectStore](../src/core/project_store.gd), [MotionSnapshot](../src/runtime/motion_snapshot.gd)
- [저작 검증](../tests/project_store_check.gd), [실행 흐름](FLOWS.md), [ADR 0002](adr/0002-connection-graph-single-source-of-truth.md), [ADR 0022](adr/0022-electrical-links-preserve-placement.md)

커뮤니티 ERD는 계정·권한·버전·리믹스 정책이 확정될 때 별도 문서로 추가해요. 현재 저장 계약의 ERD에 미구현 테이블을 섞지 않아요.

## 로컬 인터페이스 선호도

`Preferences` autoload는 `user://interface.cfg`의 `[interface]` 키 `appearance`, `text_scale`, `code_scale`, `muted`, `volume`을 검증해요. 언어는 기존 `language.cfg`에 유지해요. 그래프/프로젝트/Stage JSON에는 개인 선호를 넣지 않아요. 기본값·타입·한도·실패 계약은 [설정 문서](INTERFACE_PREFERENCES.md)를 따르세요.

## 공개 로봇 라이브러리 (ADR 0046)

서버의 `robots` 행은 변경하지 않은 `ssok-project` v1 문서(`project` jsonb)와 제목·닉네임·태그(`auto_tags`는 그래프 부품 id에서 파생,
`user_tags`는 고정 목록 1~3개)·썸네일 경로·`parent_id`(리믹스 원본)·좋아요/신고 수·숨김 여부를 가져요. 공유 코드와 소유자 id,
카운터는 서버 트리거가 정해요. `robot_likes`·`robot_reports`는 (robot, user)당 한 행이에요. 기기에는 `user://library_session.cfg`에
익명 ID 토큰·닉네임과 `origins`(로컬 프로젝트 id → 원본 robot id·코드·제목·닉네임)만 두고, 프로젝트 JSON에는 아무것도 더하지 않아요.
내려받은 문서는 `ProjectStore.parse`로 다시 검증한 뒤에만 사본으로 저장해요. 스키마는 [마이그레이션](../supabase/migrations/20261202000000_robot_library.sql)이 정본이에요.
