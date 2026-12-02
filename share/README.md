# 공유 카드 페이지 (Vercel 함수)

앱의 "코드와 링크 복사"가 만드는 링크를 받는 작은 함수예요. 결정은
[ADR 0046](../docs/adr/0046-opt-in-public-robot-library.md)에 있어요.

- 브라우저: `https://<배포 주소>/r/K7Q-29M` → 302로 `https://bum-boo.github.io/ssok/?r=K7Q-29M`.
  웹 빌드가 그 로봇을 보여 주고, 사본으로 불러올지 물어요.
- 디스코드·X·슬랙·카카오톡 같은 미리보기 크롤러: 제목·닉네임·썸네일이 든 Open Graph/Twitter 카드 `text/html`.
- Supabase REST를 **publishable 키로만** 읽어요(RLS로 숨김 로봇 제외). 프로젝트 문서(코드)는 내려받지 않아요.
- Supabase Edge Function은 공용 `*.supabase.co` 도메인에서 HTML을 `text/plain`으로 바꾸기 때문에 이 함수로 옮겼어요.
  예전 `supabase/functions/robot`은 지웠어요.

| 경로 | 내용 |
|---|---|
| `api/robot.js` | Node.js 함수(의존성 없음). 환경 변수가 없으면 커밋된 공개값을 써요 |
| `lib/page.mjs` | 코드 정규화, 크롤러 판별, HTML 이스케이프, 카드 HTML |
| `vercel.json` | `/r/:code` → `/api/robot?c=:code`, `/` → 웹 빌드로 이동 |
| `test/` | 로컬 검사(배포 없음) |

## 현재 배포

2026-12-02 production: **https://ssok-share.vercel.app** (Vercel 팀 `hojunpots-projects`, 프로젝트 `ssok-share`,
환경 변수 `SUPABASE_URL`·`SUPABASE_PUBLISHABLE_KEY`만). 앱의 `library/share_link_base`는 `https://ssok-share.vercel.app/r/`.
배포 주소에서 Discordbot UA는 200 `text/html`과 실제 썸네일 `og:image`, 일반 브라우저는 302로 웹 빌드 `?r=코드`를 받는 것을
확인했어요(`tools/library/live_check.gd -- --live --card-url https://ssok-share.vercel.app`). 디스코드 앱 안의 실제 미리보기는 아직 붙여 보지 않았어요.

## 다시 배포할 때

1. Vercel 대시보드 → Add New… → Project → 이 GitHub 저장소를 가져와요.
2. **Root Directory**를 `share`로 지정해요. Framework Preset은 **Other**, Build/Output 설정은 비워 둬요.
3. (선택) Environment Variables. 없으면 아래 공개 기본값을 써요.
   - `SUPABASE_URL` = `https://eltoewnckjrdfqkqbgus.supabase.co`
   - `SUPABASE_PUBLISHABLE_KEY` = 공개용 publishable 키. **secret 키는 절대 넣지 마세요.**
   - `SSOK_APP_URL` = `https://bum-boo.github.io/ssok/`
4. Deploy 후 주소(예: `https://ssok-share.vercel.app`)를 확인해요. CLI라면 `cd share && npx vercel --prod`.
5. 앱이 그 주소로 링크를 만들게 `project.godot`에 넣고 웹·데스크톱을 다시 빌드해요.

   ```ini
   [ssok]
   library/share_link_base="https://<배포 주소>/r/"
   ```

   비워 두면 링크는 `https://bum-boo.github.io/ssok/?r=코드`가 돼요. 열리기는 하지만 카드 미리보기는 없어요.
6. 확인: `curl -A "Discordbot/2.0" https://<배포 주소>/r/<실제 코드>`가 `text/html`과 `og:image`를 돌려주는지,
   브라우저로 열면 웹 빌드로 넘어가는지 봐요. 디스코드 미리보기는 캐시가 있어 처음 붙여 넣은 링크로 확인해요.

## 로컬 검사

```sh
node share/test/page_check.mjs
node share/test/handler_check.mjs          # 모의 Supabase + 127.0.0.1 로컬 HTTP 서버
node share/test/handler_check.mjs --live   # 실제 프로젝트 읽기 1회(쓰기 없음)
```

`vercel dev`와 실제 배포, 디스코드 렌더링은 이 저장소 작업에서 실행하지 않았어요.
