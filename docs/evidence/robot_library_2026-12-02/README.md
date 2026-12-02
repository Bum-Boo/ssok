# 공개 로봇 라이브러리 v1 — 로컬 검증 기록 (2026-12-02)

브랜치 `Aura-the-Guillotine/ssok-robot-library`, 기준 `6ab42eb`(= `ssok-integrate-v1`). 결정은
[ADR 0046](../../adr/0046-opt-in-public-robot-library.md), 서버 설정은 [supabase/README](../../../supabase/README.md).
Windows 11, Godot 4.7.2 콘솔 실행 파일, Node 22.15.0.

## 실행한 검사

| 검사 | 결과 |
|---|---|
| `tests/library_check.gd` (공유 코드·태그·규칙·설정·요청 조립·모의 HTTP 업로드/삭제/좋아요/신고) | 135/0 |
| `tests/library_ui_check.gd` (불러오기 창, 코드 조회, 확인 후 사본, 공유 조건, 업로드, 삭제 확인, 오프라인) | 75/0 |
| `tests/localization_check.gd` (새 문구 101개 세 카탈로그·자리표시자·글리프) | 68,938/0 |
| `supabase/tests/library_migration_check.mjs` (PGlite 0.2.17 + auth/storage 스텁: 마이그레이션, RLS, 한도, 금칙어, 신고 숨김, 좋아요, 리믹스) | 54/0 |
| `supabase/tests/share_page_check.mjs` (공유 링크 페이지·코드 정규화·크롤러 판별·HTML 이스케이프) | 22/0 |
| `tools/ci/verify.py`의 검사 목록 중 헤드리스 명령 전체 (창을 여는 17개 제외) | 108 PASS / 3 FAIL |
| 위 3 FAIL | `motion_mcp_check.py`(`mcp` 모듈 없음), `test_rl_lab.py`(`mujoco` 없음): 환경. `test_release_documents.py`: 새 문서 링크가 릴리스 번들 목록에 없어서 실패 → `tools/ci/build.py`에 추가 후 단독 재실행 OK |
| 하트 아이콘·링크 색·결과 카드 여백 수정 뒤 재실행 | library 2종, project_store, authoring_ui, keyboard_navigation, game_flow, beginner_course, stage_ui, scene_workshop_ui, stage_own_build, workshop_* 7종, localization 모두 0 실패 |
| `python tools/docs/maintain.py --check`, `python -m unittest tools.docs.test_maintain` | 통과, 10/10 |

창 모드 실행: 캡처 1회(`tools/godot/capture_library_ui.gd`). 그 전에 `verify.py`를 실수로 시작해 창 모드 검사
`agent_camera_loop_check-rendered` 1개가 잠깐 실행됐고 바로 중단했어요(결과 미사용).

## 실행하지 않은 것

- 실제 Supabase 프로젝트(아직 없음), `supabase db reset`(로컬에 Docker·Supabase CLI 없음), PostgREST·GoTrue·Storage 응답 형식.
- GitHub Pages에서의 CORS, Web export, 브라우저 `?r=` 딥링크 실제 동작, 클립보드(헤드리스는 클립보드 미지원).
- 디스코드 링크 미리보기. Supabase 기본 도메인은 HTML을 text/plain으로 바꾸므로 카드가 안 나올 가능성이 커요(README 참고).
- 다크 테마·확대 글자·작은 창에서의 새 창 화면, 일본어·중국어 실제 렌더 화면.

## 스크린샷 (1400×900, 라이트 테마, 모의 서버)

| 파일 | 내용 |
|---|---|
| `before-ko-projects.png`, `before-en-projects.png` | 기준 커밋의 Projects 창(같은 실행에서 이전 `project_panel.gd` 사본으로 띄움) |
| `after-offline-ko-mine.png`, `after-offline-ko-library.png` | 설정 없는 기본 빌드: 내 로봇 탭으로 열림, 라이브러리 탭은 "설정되지 않음" 안내 |
| `after-ko-library.png`, `after-en-library.png` | 설정된 빌드: 라이브러리 탭이 먼저, 카드·검색·정렬·태그·코드로 불러오기 |
| `after-ko-detail.png` | 상세: 사본 불러오기·좋아요·코드와 링크 복사·신고, 리믹스 원본·리믹스 목록 |
| `after-ko-mine.png` | 내 로봇: 공유 버튼, 익명 ID 안내, 내가 공유한 로봇 목록 |
| `after-ko-share-form.png` | 공유 양식: 실행 때 찍은 사진, 다시 찍기, 제목·닉네임, 개인정보 안내, 태그 1~3, 부품 자동 태그 |
| `after-ko-run-finished.png` | Lab 실행 종료 카드: 이 로봇 공유하기 / 계속 만들기 |

캡처의 알려진 한계(캡처 뒤 수정했지만 창 모드 재실행 1회 제한으로 다시 찍지 않음):

- 카드 네 장의 썸네일이 모두 같은 그림이에요. 캡처 스크립트의 모의 서버가 파일 번호를 잘못 읽은 탓이며(`robot-thumbnails`의 "thumb"), 스크립트를 고쳤어요. 앱 동작과는 무관해요.
- 상세 화면의 리믹스 링크 글자가 거의 보이지 않아요. 테마에 LinkButton 색이 없어서였고, 강조색으로 고쳤어요.
- 실행 종료 카드의 "계속 만들기"가 아래쪽 "패널 숨기기" 버튼에 가려요. 결과 카드 아래 여백을 64px로 늘려 스테이지 결과 카드도 함께 고쳤어요.
