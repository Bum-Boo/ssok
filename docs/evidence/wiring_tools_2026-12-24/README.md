# 배선 탭의 선택 부품 버튼 숨김 되살리기 · 2026-12-24

작업 서랍의 배선 탭이 열려 있는 동안 선택한 부품 옆의 이동·회전·삭제 버튼을 숨깁니다. 2026-12-24 22:04 KST에
주인 승인으로 [공식 웹에 반영](#공식-반영)했습니다. PR은 #55입니다.

## 문제

- 2026-12-08 14:51에 공식 웹에 올린 UI 개편판(`0.3.5-uiux`, 소스 `de17341`, PR #53)은 이 버튼을 배선 탭에서
  숨겼습니다(`6e7663c`).
- 같은 날 19:19에 공식 웹을 캠페인 계보(`73fca99`)로 바꿨는데 그 계보에는 `6e7663c`가 없었습니다. 이 동작을 보는
  검사가 없어서 드러나지 않았고, 2026-12-16에 PR #54를 #53과 `git cherry`로 대조하다가 찾았습니다.
- 그동안 공식 웹에서는 배선 탭을 연 채 부품을 고르면 버튼 카드(150×66)가 배선 화면 위에 떠 있었습니다.

## 바꾼 것

- `bd6f4ba`: `6e7663c`를 가져왔습니다. `scenes/main.gd`의 변경은 원본과 같고, `docs/context.json`의 검토 해시만 이
  계보의 `main.gd`에 맞춰 다시 기록했습니다.
- `93d3838`: #53에서 함께 빠져 있던 `de17341`의 시작 메뉴 대기 3줄을 가져왔습니다(브라우저 검사 스크립트).
  `ready()`를 바꾸는 부분은 캠페인 계보의 경로 대기가 대신하므로 가져오지 않았습니다.
- `c3f657c`: `workshop_drawer_modal_check`에 회귀 검사를 넣고 [FLOWS](../../FLOWS.md)에 규칙을 적었습니다. 검사는
  부품을 고르고 배선 탭을 열어 버튼이 숨고 선택이 유지되는지, 코드 탭에서 버튼이 돌아오는지 봅니다.

## 전후 화면

![배선 탭 전후](before-after.png)

1단계(`light-on`)에서 배터리 홀더를 고르고 배선 탭을 연 장면입니다. 왼쪽은 반영 전 Pages(`e91e46d`)의 파일을 로컬
서버로 연 것이고 오른쪽은 반영 뒤 공식 주소입니다. 1400×950, 헤드리스 Chromium 153(SwiftShader), `en-US`입니다.

| 상태 | 반영 전과 반영 뒤의 차이 |
|---|---|
| 스테이지 진입 | 픽셀이 모두 같음 |
| 부품 탭에서 부품 선택 | 픽셀이 모두 같음 |
| 배선 탭 | 화면의 0.740%가 다름. 다른 픽셀은 모두 버튼 자리(x 365–514, y 581–646) 안 |
| 다시 부품 탭 | 픽셀이 모두 같음 |

채널 차이가 8을 넘는 픽셀을 다르다고 셌습니다.

## 검증

소스는 `c3f657c203546be9bdb939a3689c7999682e3b57`이고 작업 트리는 깨끗했습니다. Godot 4.7.2, Windows입니다.

| 무엇을 | 결과 |
|---|---|
| 수정 없이(`d416a8a`에 새 검사만) `workshop_drawer_modal_check` | 의도한 실패 1건: `Wiring hides the selected-part tools` |
| 수정 뒤 `verify.py --headless-only --match`로 고른 30개, `import`, `scene-load`, 파이썬 테스트 5개 | 통과 |
| GitHub Actions [Verify and build ssok](https://github.com/Bum-Boo/ssok/actions/runs/51580648659), `c3f657c` | `verify`, `build`(브라우저 검사 7개 포함), `docs` 통과 |
| 로컬 웹 빌드의 브라우저 검사 8종: `browser_smoke`, `browser_workshop_pack`, `web_shader_warmup --check`, `browser_authoring`, `browser_settings`, `browser_campaign --high 3-1`, `browser_physics`, `browser_learning` | 통과, 콘솔 오류 0건 |
| 반영 뒤 공식 주소: 파일 17개의 SHA-256 대조, `browser_smoke.py --url`, 배선 탭 캡처 | 일치, 통과. 공식 주소의 네 캡처는 로컬 후보의 캡처와 픽셀이 같음 |

- 로컬 웹 빌드는 지난 반영과 같은 템플릿(`ssok_web_lean_ed1daf0bf`, SHA-256 `143426fa…`)으로 만들었습니다.
- `browser_learning.py`는 앞선 세 빌드에서 이 PC의 첫 Run 뒤 30초를 넘겨 실패했는데 이번에는 통과했습니다. 달라진
  이유는 확인하지 않았습니다.
- 돌리지 않은 것: 전체 `verify`의 로컬 실행(Actions가 돌렸습니다), 네 언어 화면 확인, 내장 그래픽·모바일·다른
  브라우저, 다른 세션의 독립 검수. PR의 Codex 자동 리뷰는 지적 없이 끝났습니다.
- 사용자 문구가 바뀌지 않아 언어팩 영향이 없습니다. AI 전송·비용 영향도 없습니다.

## 공식 반영

- Pages 커밋은 `b302d986e383f6c4e24d602b7d1eae04d5479083`, 이전 커밋은
  `e91e46dbc23151c024ed77edb338eb65aa9e1349`이고 Pages 빌드는 `built`입니다. ZIP(35,849,657 B) SHA-256은
  `46e670519616e48186b6b1259ec3e4bfd7ffb277fe89181d8442edfcb4310dd0`입니다.
- 바뀐 파일은 `index.html`(팩 목록 한 줄), 새 `content-b65251be3385dd29.pck`, `deploy.json`입니다. `index.wasm`,
  `index.js`, `index.pck`, `workshop-f55c757e7d31f225.pck`, `shaders-1c5214e2eadacdc0.json`과 아이콘·워클릿은 지난
  반영과 바이트가 같습니다. 이전 콘텐츠 팩 두 개는 지우지 않았습니다. `index.html`의 OG/Twitter 메타 9줄은 반영 전
  페이지와 같은 자리에 그대로 있습니다.
- 절차는 [12-11 기록](../web_load_perf_2026-12-11/README.md#공식-반영)과 같습니다. 이번에는 `deploy.json`의
  `ci_run`에 같은 커밋의 Actions 실행을 적었습니다.
- 로딩 시간(공식 URL, RTX 4060 Direct3D 11 헤드리스, 처음 방문, 타이틀 → Play → `1-1` 준비, 3회 중앙값
  [최소–최대] ms): 반영 전 1,926 [1,772–3,574], 반영 뒤 1,466 [1,446–1,598]. 엔진 파일이 같으므로 차이는 측정
  편차로 봅니다. 느려지지 않았다는 것만 확인했습니다.
- 되돌리기: `git commit-tree e91e46d^{tree} -p <현재 gh-pages 커밋> -m "<이유>"` 뒤
  `git push origin <새 커밋>:refs/heads/gh-pages`. 강제 푸시는 하지 않습니다.

## 같은 일을 막으려면

공식 웹의 소스를 다른 계보로 바꾸기 전에 지금 `deploy.json`의 `source_commit`이 새 소스의 조상인지 봅니다
(`git merge-base --is-ancestor <지금 소스> <새 소스>`). 조상이 아니면 `git cherry -v <새 소스> <지금 소스>`의 `+` 줄이
배포에서 사라질 커밋입니다. 이번 반영은 이 조건을 확인한 뒤 올렸습니다.

## 남은 일

PR #55의 병합은 사람이 합니다. 병합되면 #50~#53의 내용은 모두 `main`에 있으므로 닫을 수 있습니다.
