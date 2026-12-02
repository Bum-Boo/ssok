# 로봇 공유 라이브러리 서버 (Supabase)

ssok 앱의 **불러오기 → 라이브러리** 탭이 쓰는 서버예요. 결정과 범위는
[ADR 0046](../docs/adr/0046-opt-in-public-robot-library.md)에 있어요. 앱은 기본적으로
오프라인이며, 아래 URL과 공개(anon) 키를 넣기 전에는 서버에 연결하지 않아요.

| 경로 | 내용 |
|---|---|
| `migrations/20261202000000_robot_library.sql` | 테이블, RLS, 썸네일 버킷 정책, 업로드 제한·금칙어·신고 자동 숨김·공유 코드 트리거 |
| `functions/robot/` | 공유 링크 Edge Function: 브라우저는 웹 빌드 `?r=코드`로 302, 미리보기 크롤러에는 OG 카드 HTML |
| `config.toml` | `supabase start` 로컬 개발 설정 |
| `tests/` | Docker 없이 돌리는 SQL 검사(PGlite)와 공유 페이지 검사 |

## 주인이 할 일 (처음 한 번)

1. **프로젝트 만들기**: [supabase.com](https://supabase.com) 개인 계정 → New project
   (Free plan, 지역은 Seoul `ap-northeast-2` 권장). 데이터베이스 비밀번호는 보관만 하고 앱에 넣지 않아요.
2. **익명 로그인 켜기**: Authentication → Sign In / Providers → **Allow anonymous sign-ins** 켜기.
   이메일·소셜 로그인은 켤 필요가 없어요. v1 앱은 CAPTCHA 토큰을 보내지 않으므로 Auth CAPTCHA는 켜지 마세요.
   한 교실이 같은 공인 IP를 쓰면 익명 가입 속도 제한(Authentication → Rate Limits)에 걸릴 수 있어요. 수업 규모에 맞게 올려 주세요.
3. **마이그레이션 적용** (둘 중 하나):
   - 대시보드 SQL Editor에 `migrations/20261202000000_robot_library.sql` 전체를 붙여 넣고 Run.
   - 또는 CLI: `supabase link --project-ref <프로젝트-ref>` 후 `supabase db push`.
   적용 뒤 Storage에 `robot-thumbnails` 공개 버킷(256 KB, PNG/WebP)이 생겼는지 확인해요.
4. **공유 링크 함수 배포**: `supabase functions deploy robot --no-verify-jwt`
   (CLI 로그인과 `supabase link` 필요). 웹 빌드 주소가 바뀌면
   `supabase secrets set SSOK_APP_URL=https://<새 주소>/` 로 알려 줘요. 기본값은 `https://bum-boo.github.io/ssok/`.
5. **앱에 URL과 anon 키 넣기**: Project Settings → API에서 **Project URL**과 **anon / publishable** 키를 복사해
   `project.godot`의 `[ssok]` 구역에 넣어요(에디터: 프로젝트 설정 → 고급 설정 → `ssok/library`).

   ```ini
   [ssok]
   library/supabase_url="https://<프로젝트-ref>.supabase.co"
   library/anon_key="<anon 또는 sb_publishable_ 키>"
   ```

   **service_role / `sb_secret_` 키는 절대 넣지 마세요.** 앱은 그런 키를 감지하면 라이브러리를 끄지만,
   커밋된 비밀 키는 이미 유출된 것으로 봐야 해요. anon 키는 공개용이며 RLS가 권한을 막아요.
6. 평소처럼 웹·데스크톱을 빌드해 배포해요. 첫 배포 뒤 GitHub Pages에서 라이브러리 탭이 목록을 불러오는지,
   브라우저 개발자 도구에 CORS 오류가 없는지 확인해 주세요(Supabase REST·Auth·Storage는 모든 출처를 허용해요).

## 운영

- **삭제·숨김**: Table Editor → `robots`. 행을 지우면 좋아요·신고도 함께 지워져요. 썸네일은 Storage →
  `robot-thumbnails/<owner_id>/`에서 지워요. 신고로 숨겨진 로봇은 `hidden = true`이며 `false`로 바꾸면 다시 보여요.
- **설정값**: `library_settings` 표 — `report_hide_threshold`(기본 3), `daily_upload_limit`(기본 10, uid당 24시간),
  `title_max_length`(40), `nickname_max_length`(20). 앱의 즉시 검사 한도(40/20자)는 `src/library/library_rules.gd`에 있어요.
- **금칙어**: `banned_words` 표. 앱 쪽 목록 `assets/policies/library_banned_words.json`과 마이그레이션의
  목록을 함께 바꾸면 `tests/library_check.gd`가 일치를 검사해요. 서버 표만 바꿔도 업로드 차단은 바로 적용돼요.
- 무료 플랜은 오래 쓰지 않으면 프로젝트가 일시 중지될 수 있어요. 그동안 앱은 "연결하지 못했어요"를 보여 주고
  로컬 기능은 그대로예요. 대시보드에서 재개해요.

## 디스코드 미리보기 제한 (확인 필요)

Supabase는 공용 `*.supabase.co` 도메인에서 Edge Function의 `text/html` 응답을 `text/plain`으로 바꿔요
([Supabase 문서](https://supabase.com/docs/guides/functions/http-methods),
[2024-10 변경 공지](https://supabase.com/changelog/29633-xhtml-responses-are-only-allowed-with-a-custom-domain-enabled)).
그래서 브라우저 리다이렉트(302)는 지금 주소로도 동작하지만, **썸네일 카드 미리보기는 기본 도메인에서 나오지 않을 가능성이 커요.**
실제 디스코드에서는 아직 확인하지 않았어요. 카드가 필요하면 둘 중 하나를 정해 주세요.

1. Supabase Custom Domain 애드온(유료)을 켜고 `ssok/library/share_link_base`를 `https://<도메인>/functions/v1/robot?c=`로 설정.
2. HTML을 그대로 내보내는 다른 호스트(예: Cloudflare Workers 무료)에 같은 `functions/robot/page.ts`를 올리고
   `share_link_base`를 그 주소로 설정. 함수 코드는 Deno·Node 공통이라 옮길 수 있어요.

`share_link_base`에 `{code}`가 있으면 그 자리에, 없으면 끝에 코드를 붙여요.

## 검사

Docker와 Supabase CLI가 있으면 `supabase start` 후 `supabase db reset`으로 실제 스택에 적용해 보세요.
없을 때는 PGlite(WASM PostgreSQL)에 auth/storage 스텁을 깔아 SQL과 RLS만 검사해요.

```sh
npm install --prefix build/pglite @electric-sql/pglite@0.2.17
node supabase/tests/library_migration_check.mjs build/pglite/node_modules/@electric-sql/pglite/dist/index.js
node --experimental-strip-types supabase/tests/share_page_check.mjs
```

PGlite 검사는 PostgREST·GoTrue·Storage API 자체(헤더, CORS, 익명 가입 응답 형식)를 검사하지 않아요.
