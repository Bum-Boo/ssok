# 로봇 공유 라이브러리 서버 (Supabase)

ssok 앱의 **불러오기 → 라이브러리** 탭이 쓰는 서버예요. 결정과 범위는
[ADR 0046](../docs/adr/0046-opt-in-public-robot-library.md)에 있어요. 앱은 기본적으로
오프라인이며, 아래 URL과 공개(anon) 키를 넣기 전에는 서버에 연결하지 않아요.

| 경로 | 내용 |
|---|---|
| `migrations/20261202000000_robot_library.sql` | 테이블, RLS, 썸네일 버킷 정책, 업로드 제한·금칙어·신고 자동 숨김·공유 코드 트리거 |
| `config.toml` | `supabase start` 로컬 개발 설정 |
| `tests/` | Docker 없이 돌리는 SQL 검사(PGlite) |

공유 링크 카드 페이지는 Supabase가 아니라 [Vercel 함수](../share/README.md)예요.

## 주인이 할 일

2026-12-02 기준 주인이 끝낸 것: 서울 리전 무료 프로젝트 `eltoewnckjrdfqkqbgus`, 마이그레이션 실행, 익명 로그인 켜기.
앱 설정(`project.godot`의 `[ssok]`)에는 Project URL과 **publishable** 키가 들어 있어요. 이 키는 공개용이며
RLS가 권한을 막아요. **secret / service_role 키는 앱·저장소·공유 함수 어디에도 넣지 마세요**(앱은 감지하면 라이브러리를 꺼요).

새 프로젝트로 다시 만들 때의 순서:

1. **프로젝트 만들기**: Free plan, 지역 Seoul `ap-northeast-2`. 데이터베이스 비밀번호는 앱에 넣지 않아요.
2. **익명 로그인 켜기**: Authentication → Sign In / Providers → **Allow anonymous sign-ins**. v1 앱은 CAPTCHA 토큰을
   보내지 않으므로 Auth CAPTCHA는 켜지 마세요. 한 교실이 같은 공인 IP를 쓰면 익명 가입 속도 제한
   (Authentication → Rate Limits)을 수업 규모에 맞게 올려 주세요.
3. **마이그레이션 적용**: SQL Editor에 `migrations/20261202000000_robot_library.sql` 전체를 붙여 넣고 Run
   (또는 `supabase link` 후 `supabase db push`). Storage에 `robot-thumbnails` 공개 버킷이 생겼는지 확인해요.
4. **앱 설정**: Project Settings → API의 Project URL과 publishable 키를 `project.godot`에 넣어요.

   ```ini
   [ssok]
   library/supabase_url="https://<프로젝트-ref>.supabase.co"
   library/anon_key="sb_publishable_..."
   ```

5. **공유 카드 함수**: [share/README.md](../share/README.md)대로 Vercel에 배포하고 `library/share_link_base`를 넣어요.

### 테스트와 CI는 서버에 연결하지 않아요

설정이 들어 있어도 다음 경우에는 라이브러리가 꺼져요(`LibraryConfig.offline_requested()`).

- 데스크톱/헤드리스에서 `--script`로 실행할 때(모든 `tests/*_check.gd`, `tools/ci/browser_layout.gd`).
- 웹 주소에 `ssok_verify`, `ssok_workshop`, `ssok_library=0` 쿼리가 있을 때(모든 CI 브라우저 게이트가 사용).
- 환경 변수 `SSOK_LIBRARY=off`.

실제 프로젝트 연결 검사는 따로, 명시적으로만 돌려요. 테스트로 만든 로봇과 사진은 끝에 소유자 삭제 경로로 지워요.
익명 사용자 행(`auth.users`)은 secret 키 없이는 지울 수 없어 남아요(대시보드 Authentication → Users에서 정리).

```sh
godot --headless --path . --script tools/library/live_check.gd -- --live
```

## 운영

- **삭제·숨김**: Table Editor → `robots`. 행을 지우면 좋아요·신고도 함께 지워져요. 썸네일은 Storage →
  `robot-thumbnails/<owner_id>/`에서 지워요. 신고로 숨겨진 로봇은 `hidden = true`이며 `false`로 바꾸면 다시 보여요.
- **설정값**: `library_settings` 표 — `report_hide_threshold`(기본 3), `daily_upload_limit`(기본 10, uid당 24시간),
  `title_max_length`(40), `nickname_max_length`(20). 앱의 즉시 검사 한도(40/20자)는 `src/library/library_rules.gd`에 있어요.
- **금칙어**: `banned_words` 표. 앱 쪽 목록 `assets/policies/library_banned_words.json`과 마이그레이션의
  목록을 함께 바꾸면 `tests/library_check.gd`가 일치를 검사해요. 서버 표만 바꿔도 업로드 차단은 바로 적용돼요.
- 무료 플랜은 오래 쓰지 않으면 프로젝트가 일시 중지될 수 있어요. 그동안 앱은 "연결하지 못했어요"를 보여 주고
  로컬 기능은 그대로예요. 대시보드에서 재개해요.

## 검사

Docker와 Supabase CLI가 있으면 `supabase start` 후 `supabase db reset`으로 실제 스택에 적용해 보세요.
없을 때는 PGlite(WASM PostgreSQL)에 auth/storage 스텁을 깔아 SQL과 RLS만 검사해요.

```sh
npm install --prefix build/pglite @electric-sql/pglite@0.2.17
node supabase/tests/library_migration_check.mjs build/pglite/node_modules/@electric-sql/pglite/dist/index.js
```

PGlite 검사는 PostgREST·GoTrue·Storage API 자체(헤더, CORS, 익명 가입 응답 형식)를 검사하지 않아요.
