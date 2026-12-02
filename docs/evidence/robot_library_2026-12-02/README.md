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
| `supabase/tests/share_page_check.mjs` (공유 링크 페이지·코드 정규화·크롤러 판별·HTML 이스케이프; 뒤에 `share/test/page_check.mjs`로 옮김) | 22/0 |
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

## 실제 프로젝트 연결 (같은 날 후속)

주인이 서울 리전 무료 프로젝트를 만들고 마이그레이션을 실행한 뒤의 검사예요. 설정은 `project.godot`에 publishable 키로 들어가요.

| 검사 | 결과 |
|---|---|
| CORS preflight `Origin: https://bum-boo.github.io` (REST GET/DELETE, Auth signup POST, Storage 업로드 POST, 실제 GET) | 모두 200, 요청 헤더 허용, `Access-Control-Allow-Origin` 응답 |
| publishable 키를 `apikey`(+`Authorization: Bearer`) 헤더로 REST 읽기 | 200 |
| `tools/library/live_check.gd -- --live` (익명 로그인 2명, 서버 금칙어·개인정보·제목 거부, 썸네일 포함 업로드, 최신/인기·제목/닉네임 검색·태그, 코드로 불러오기·검증, 좋아요 1회·취소, 신고 1회·중복, 리믹스와 부모 링크, 남의 로봇·사진 삭제 거부, 본인 삭제) | 첫 실행 39/9 → 원인 두 가지 수정 → 최종 47/0 |
| 정리 | 최종 실행의 로봇 2개·사진 2개를 소유자 삭제로 지우고 행 없음, 저장소 목록에서 사라짐, 캐시 우회 URL 400 확인. `robots` 공개 행 0개 |
| `share/test/page_check.mjs`, `share/test/handler_check.mjs --live` (모의 Supabase, 127.0.0.1 로컬 HTTP 서버, 실제 프로젝트 읽기 1회) | 24/0, 16/0 |

발견해서 고친 것: (1) 호스트 PostgREST가 `robots!robots_parent_id_fkey` 힌트를 찾지 못해 상세·코드 조회가 전부 실패 → `parent:parent_id(...)`로 변경. (2) 내려받은 문서는 정수가 `1.0`으로 다시 직렬화돼 서버 형식 검사에 걸림 → 업로드 직전 그래프에서 문서를 다시 만듦. 썸네일 `Cache-Control`은 삭제 후 CDN 잔존을 줄이려 1시간으로 낮췄어요.

남은 것: 익명 테스트 사용자 8명(4회 실행 × 2)이 `auth.users`에 남아요. secret 키 없이는 못 지워서 대시보드에서 정리해야 해요. 첫 두 실행의 로봇 행은 지워졌고 공개 행 0개를 확인했지만, 첫 실행의 사진 1장은 같은 삭제 경로가 뒤 실행에서 검증된 것으로만 추정하고 개별 확인은 못 했어요(Storage → `robot-thumbnails`에서 빈 폴더 확인 권장). Vercel 배포는 아래에 있어요.

## Vercel 카드 페이지 배포

주인 승인(기기 로그인, 계정 `hojun-pot`)으로 `share/`만 `ssok-share` 프로젝트에 production 배포했어요: https://ssok-share.vercel.app .
환경 변수는 `SUPABASE_URL`·`SUPABASE_PUBLISHABLE_KEY`만이에요. `live_check.gd -- --live --card-url https://ssok-share.vercel.app` 51/0:
Discordbot UA → 200 `text/html`, `og:title`·실제 썸네일 `og:image`·닉네임 / 일반 UA → 302 `https://bum-boo.github.io/ssok/?r=코드`.
테스트 로봇 2개·사진 2개는 소유자 삭제로 지웠어요. CLI는 임시 폴더에 로컬 설치·임시 인증 폴더를 쓰고 끝에 지웠어요.
`vercel link`가 받아 온 `.env.local`(OIDC 토큰)은 즉시 지우고 업로드 제외(`.vercelignore`)했어요. 디스코드 앱 안의 실제 미리보기는 미확인이에요.
