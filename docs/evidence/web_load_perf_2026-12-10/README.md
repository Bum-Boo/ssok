# SSOK 웹 콜드 로딩 검증

> 이 후보는 [2026-12-11 기록](../web_load_perf_2026-12-11/README.md)의 후보로 이어졌습니다. 아래 수치는
> 12-10 후보의 것이고, 측정 조건과 공식 Pages 반영·되돌리기 절차는 여전히 이 문서가 기준입니다.

2026-12-10, Windows 힘멜 PC. 공식 웹을 변경하지 않은 로컬 후보입니다. 주 조건에서
첫 입력 가능 시점의 중앙값이 **1,755.6 ms → 1,246.7 ms**로 줄었습니다(29.0% 단축,
1.41배). 목표인 585.2 ms 이하는 달성하지 못했습니다. 두 보조 조건에서도 타이틀은 빨라졌지만,
Play를 누른 뒤 스테이지 목록을 열기까지는 더 오래 걸립니다.

## 소스와 재현

공식 Pages 배포 `45c5d9e3bc867f254c910c0a0ad8521c327b6439`의 [캠페인 패키지 매니페스트](https://bum-boo.github.io/ssok/deploy.json)가 기록한 소스는
`73fca9963c8f82ee854d7496329733204cbac537`입니다. 작업 브랜치는 캠페인 후속 검증
기록 두 건이 들어간 `9381422eee7a130987bc969c8a905f12c75e2807`에서 갈라졌습니다.
원격에 해당 계보가 없어 푸시나 PR을 하지 않았습니다.
기준 커밋을 포함하는 로컬 캠페인 브랜치는 `Aura-the-Guillotine/ssok-mission-worlds`입니다.
작업 브랜치 `Aura-the-Guillotine/ssok-web-load-perf`는 작업 시작 시 `b3570c6`에서 위 기준으로 맞췄습니다.

공식 Godot 4.7.2 Web 내보내기로 다시 만든 `index.wasm`은 라이브 파일과 SHA-256이
같았습니다(`fc74679e3b97f76878947fcd4fbe1268cbfa6188182a2e33bbc3f5dc9bfa57d0`).
`index.pck`는 둘 다 17,285,988바이트, 파일 경로가 같은 엔트리 1,281개입니다. 내용 해시가
다른 11개 파일은 같은 길이의 Godot 생성 씬·클래스/UID 데이터입니다. 실제 PCK의 SHA-256은
`1364ab1f616127c9ef45dff2ef7ddc4221ca90f10e406c41bd8fc7bb65976cf0`, 재현본은
`3ae9acad2886b04e99db80a2c5db3e19a27a3303d12f5ecc959f0d443620ae84`입니다. 라이브 HTML에는
로컬 export 이후 OG/Twitter 메타 태그가 추가되었습니다. 측정용 전 빌드는 `73fca99`에
`006909d`의 관찰용 프레임 마커만 적용했습니다. 후 빌드에도 같은 마커를 사용했습니다.
소스와 설치된 공식 템플릿으로 원본을 재현하려면 `git archive 73fca99`를 빈 디렉터리에 풀고
Godot `--headless --path <dir> --import --quit` 후 `--headless --path <dir> --export-release Web <out>/index.html`을
실행합니다. 측정 전 빌드는 그 소스의 `scenes/app.gd`만 `git show 006909d:scenes/app.gd` 결과로
바꿔 같은 절차로 export합니다. 네트워크의 현재 상태를 다시 보려면 아래 첫 명령을 쓰고, 이번
비교와 같은 조건은 [고정 프로필](profiles.json)을 재사용합니다.

```sh
python tools/ci/browser_web_load.py --official https://bum-boo.github.io/ssok/ --runs 5 --output build/web-load-perf/official.json
python tools/ci/browser_web_load.py --before build/web-load-perf/before-marked --after build/web-load-perf/after-stamped/web --profiles docs/evidence/web_load_perf_2026-12-10/profiles.json --runs 5 --output build/web-load-perf/stamped-timing.json
```

## 측정과 변경

로컬 전후 원본은 `build/web-load-perf/stamped-timing.json`에 있습니다. 각 관측은 캐시와 저장소가
없는 새 Chromium 프로세스에서 시작합니다. 정적 서버는 gzip과 `Cache-Control: max-age=600`을
사용합니다. Playwright 1.59.0의 헤드리스 Chromium과 SwiftShader, 1400×950, `en-US`로 각 5회씩
전후 순서를 교대했습니다. 주 조건은 라이브의 두 대형 응답 본문 집계 처리량(중앙값 241.1 Mbps,
범위 154.5–580.4)과 TCP 연결 지연(4.4 ms, 3.8–5.5) 기준입니다. 업로드는 100 Mbps로 고정했고
부팅에는 업로드 본문이 없습니다. 느린 망은 20/5 Mbps와 40 ms, 느린 기기는 주 조건에 CPU 4배
감속입니다. 실사이트는 HTTP/2, 로컬은 HTTP/1.1이므로 두 결과의 절댓값은 직접 비교하지 않습니다.

단위는 ms, 셀은 **중앙값 [최솟값–최댓값]**입니다. 다운로드는 탐색 시작부터 필수 파일 응답 완료까지입니다.
WASM 벽시계 시간은 네트워크 스트리밍과 겹치므로 더하지 않습니다. WASM 추가 시간은 다운로드 뒤
남은 컴파일·인스턴스화만 표시합니다. 엔진 부팅은 둘이 완료된 뒤 첫 엔진 프레임이 끝날 때까지입니다.
게임 추가 시간은 첫 엔진 프레임부터 활성 Play 버튼과 제거된 HTML 오버레이를 확인할 때까지로, 이
타이틀은 모두 같은 프레임에 준비됐습니다. 공식 URL에는 게임 마커를 삽입하지 않았습니다.

| 조건 | 파일 다운로드 | WASM 벽시계 | WASM 추가 | 엔진 부팅 | 게임 추가 | 최초 조작 가능 |
|---|---:|---:|---:|---:|---:|---:|
| 주 전 | 938.4 [933.2–953.5] | 743.7 [735.6–763.9] | 0 [0–0] | 807.7 [800.6–859.6] | 0 [0–0] | 1,755.6 [1,740.9–1,795.9] |
| 주 후 | 672.6 [665.4–687.0] | 590.6 [577.6–603.9] | 1.0 [0–4.8] | 570.6 [538.9–589.4] | 0 [0–0] | 1,246.7 [1,211.5–1,276.1] |
| 느린 망 전 | 9,554.4 [9,526.4–9,601.5] | 8,236.2 [8,215.7–8,275.5] | 0 [0–0] | 1,208.0 [995.3–1,290.1] | 0 [0–0] | 10,755.7 [10,521.7–10,872.6] |
| 느린 망 후 | 7,059.5 [7,050.6–7,077.4] | 6,663.6 [6,636.4–6,694.3] | 0 [0–0] | 695.0 [672.6–775.7] | 0 [0–0] | 7,745.6 [7,740.1–7,853.1] |
| 느린 기기 전 | 958.1 [950.7–1,094.3] | 770.1 [740.2–778.1] | 0 [0–0] | 4,254.0 [4,167.2–4,481.6] | 0 [0–0] | 5,267.2 [5,125.3–5,432.3] |
| 느린 기기 후 | 674.4 [668.6–675.5] | 673.4 [593.4–710.3] | 146.6 [50.5–196.7] | 2,162.8 [1,983.9–3,008.0] | 0 [0–0] | 2,984.1 [2,804.2–3,878.0] |
| 공식 URL 참고 | 840.5 [382.9–4,296.2] | 717.8 [269.6–851.1] | 0 [0–0] | 828.4 [785.6–1,234.0] | 미관측 | 미관측 |

공식 URL의 첫 엔진 프레임은 1,663.9 [1,168.5–5,530.2] ms였습니다. 보조 조건의 첫 조작 가능
시점은 각각 28.0%, 43.3% 단축됐습니다. 느린 기기에서는 PCK가 먼저 끝나면서 WASM의 겹침이
줄었지만, 엔진 부팅 절감이 이를 상쇄했습니다. 주 조건의 부팅 시간을 더 나누면, 파일과 WASM
준비 완료부터 앱의 `_ready()` 진입까지가 717.7 → 479.8 ms, 이후 첫 프레임까지가 94.0 → 87.5 ms였습니다.
다음 프로파일링은 첫 프레임 자체보다 앞 구간에 집중하는 편이 타당합니다.

| 파일 | 공식 전송 B | 로컬 전 원본 / 전송 B | 로컬 후 원본 / 전송 B |
|---|---:|---:|---:|
| `index.html` | 2,470 | 5,615 / 2,270 | 6,563 / 2,630 |
| `index.js` | 69,442 | 279,815 / 68,740 | 251,075 / 62,580 |
| `index.wasm` | 10,248,949 | 39,514,754 / 10,114,291 | 27,429,047 / 8,250,725 |
| `index.pck` | 12,822,159 | 17,286,404 / 12,799,456 | 14,873,828 / 8,725,229 |
| `index.png` | 8,383 | 8,383 / 8,383 | 8,383 / 8,383 |
| 첫 프레임까지 전송 본문 | 23,151,403 | 22,993,140 | 17,049,547 |
| `index.audio.position.worklet.js` | 1,173 | 2,973 / 1,167 | 2,973 / 1,167 |
| `index.audio.worklet.js` | 2,210 | 7,298 / 2,204 | 7,298 / 2,204 |
| `index.icon.png` | 3,975 | 3,975 / 3,975 | 3,975 / 3,975 |
| `index.apple-touch-icon.png` | 8,724 | 8,724 / 8,724 | 8,724 / 8,724 |
| 필요할 때만 `workshop-f55c757e7d31f225.pck` | — | — | 4,981,964 / 4,033,533 |

공식 크기는 일반 요청 헤더로 측정한 gzip/원본 전송 본문입니다. 로컬은 같은 키의 브라우저
`encodedBodySize`와 `decodedBodySize`이며 첫 프레임 뒤 또는 별도 아이콘은 서버 크기입니다.
시작 전송량은 **5,943,593 B(25.8%)** 줄었습니다. 후 빌드는 작업실 팩까지 받으면 기준 대비
전송 본문이 여전히 약 8.3% 줄지만, 4.03 MB가 최초 진입 동작으로 이동합니다. 20 Mbps에서는
이 팩 본문만의 이론적 전송 하한이 약 1.61초입니다. 실제 Play 직후 첫 스테이지 목록 버튼이
사용 가능한 때까지의 별도 측정(5회, `play-transition.json`)은 주 조건 199.4 [192.1–222.5]
→ 717.8 [599.2–743.4] ms, 느린 망 207.3 [200.9–215.0] → 2,232.8 [2,193.4–2,313.0] ms입니다.
Play를 곧바로 누르면 주 조건에서 타이틀 절감분이 거의 상쇄됩니다. 이 측정과 캐시 이득은
목표 수치에 합산하지 않았지만, 지도 진입 지연은 배포 여부를 결정할 때 고려해야 합니다.

타이틀에서 작업실 코드를 지연 로드하고, 메쉬와 재질을 첫 작업 경로에서만 받도록 분리했습니다.
두 팩의 원본과 분리 결과를 엔트리 바이트 단위로 검사합니다. 시각 자산을 재압축하지 않았습니다.
같은 Godot 커밋, GL Compatibility, GodotPhysics3D 및 싱글스레드 설정에서 미사용 모듈을 빼고
크기 최적화로 WebAssembly를 빌드했습니다. 별도 빌드 이름은 진단에 남기며, 이 핀의 Web
템플릿에 한해서만 공식 엔진과 같은 보행 정책 식별자로 매핑합니다. 그래프·토크·시간·생성된
물리 설정 검사는 그대로 뒀습니다. 로딩 중인 최초의 작업실 경로에는 기존 로딩 화면을
사용하며 받아오지 못하면 안내와 뒤로 가기 버튼을 표시합니다. 타이틀 모양과 메뉴 행동은 유지합니다.

| 적용 | 구분한 효과 |
|---|---|
| 타이틀과 Stage/Lab/Library 코드 의존 분리, Web 스크립트 토큰 중복 압축 제거 | 중간 빌드 비교의 주 조건 1,826.1 → 1,615.9 ms, 느린 기기 6,608.9 → 4,679.2 ms. 두 변경을 함께 비교한 값. |
| 크기 최적화 Web 템플릿 | WASM gzip 1.86 MB 감소, 원본 12.09 MB 감소. Godot 소스/EMSDK/컴파일 옵션과 템플릿 SHA는 `optimized-template-stamped.json`에 기록. |
| 3D 팩 지연 및 초기 필수 파일과 preload | 타이틀 PCK gzip 4.07 MB 감소. 실물 자산 바이트는 그대로이며 Play/제작/라이브러리의 첫 진입에서 다운로드. |

현재는 **파일 다운로드만 672.6 ms**로 585.2 ms 목표를 넘습니다. 다운 시간을 0으로 가정해도
현재 엔진 부팅 570.6 ms를 유지하면 약 15 ms만 남습니다. 현재 엔진의 WASM 파일 하나만 241.1 Mbps로
전송해도 약 274 ms이므로 한 구간의 작은 개선으로는 부족합니다. 다음 후보는 2D 스테이지 목록을
3D 카탈로그와 분리해 최초 Play의 지연을 줄인 뒤, 타이틀 초기화와 대형 데이터를 함께 줄이는 것입니다.
원본 PCK의 ICU 데이터가 gzip 약 2.91 MB라 최대 절감량도 주 조건의 순수 전송 약 97 ms입니다.
문자 데이터와 서체를 축소한다면 네 언어 및 학습자 글자 입력을 다시 검증해야 하며, 부팅 조사에서는
SwiftShader와 실제 저가 기기의 GPU를 구분해야 합니다. 경량 Web 타이틀은 3배에 접근할 여지가 있지만,
UI·언어·키보드·접근성 이중 유지보수와 게임 진입 지연을 수반합니다. 이번에는 구현하지 않았습니다.

## 빌드와 검증 근거

후 빌드 소스 `4ad05de0a63028b069331ec8b7e2725b7d24b00e`, clean export.
로컬 `build/web-load-perf/after-stamped/web/`과 상위 폴더의 `ssok-<소스 SHA>-web.zip`이 전달 산출물입니다.
ZIP SHA-256 `d279accc7d12887c5896868e3605d2c018f31e76cfae310c5a68e4e29991119e`.
`tools/ci/build.py --platforms Web --web-template …`의 리소스 감사와 브라우저 레이아웃 캡처가
통과했습니다. `release.json`과 127개 앵커를 포함한 `export-logs/`는 `after-stamped/` 아래 있습니다.
최종 검증 문서는 별도 커밋에 있으므로 실행 산출물은 위 코드 커밋에 귀속됩니다.

```sh
python -m pip install SCons==4.10.1
python tools/ci/build_web_template.py
python tools/ci/build.py --godot <Godot-4.7.2-console> --platforms Web --web-template build/web-toolchain/web_nothreads_release.zip --version 4ad05de0a63028b069331ec8b7e2725b7d24b00e --output build/web-load-perf/after-stamped
python tools/ci/verify.py --godot <Godot-4.7.2-console> --headless-only --output build/web-load-perf/stamped-native-verification
```

Windows 헤드리스 검사(`PYTHONUTF8=1`)는 **125/127**과 종료 코드 1을 기록했습니다. Godot
import, 메인 씬 로드, Python 검사 및 빌드/로컬라이제이션 검사가 통과했습니다. 실패 두 묶음은
공식 소스 `73fca99`에서도 같은 단언에서 재현됐습니다. `construction_kit_check`는 카탈로그
포트 호환성 1건, `port_click_wiring_check`는 세 Classic 코치의 두 포트 배선 안내 3건입니다.
`stamped-native-verification/SUMMARY.md`, `baseline-construction.log`, `baseline-port-click.log`를
보존했습니다. Windows에서 창을 띄우지 않았으므로 CI의 Linux/Xvfb 렌더 검사와 전체 플랫폼
빌드는 실행하지 않았습니다. 이 후보에는 녹색 GitHub Actions 실행 기록이 없습니다.

`browser_physics.py`에서 실제 12초간 720틱 보행한 뒤 Stop을 검증했습니다. 전진은 0.4251 m,
옆 이동은 0.0302 m, 방향 편차는 −4.448°이고 콘솔 오류는 없습니다. 공식 소스로 재현한 전 빌드도
같은 컷에서 전진 0.4181 m로 통과했습니다. `stamped-physics/result.json`과 `baseline-physics/result.json`.

프로젝트 잠금 파일의 Playwright 1.63.0에서 지연 팩 게이트가 통과했습니다. 제목 화면 요청 0회,
Play 후 팩 요청 1회, `1-1`(6부품/8연결), `2-1`(9/14), `3-1`(11/20) 각각 실행 전 상태로 진입하고
목록에 복귀했습니다. 콘솔 오류 0건입니다. 영어·한국어·간체 중국어·일본어에서 짧게 잘린 팩을
주입하고 오류 안내→뒤로→재시도 성공을 확인했습니다. `stamped-workshop_pack/recovery-*.png`에
520×720 캡처를 남겼습니다. `title-before.png`와 `title-after.png`는 1,400×950 영어 기본 타이틀의
캡처이며 PNG 바이트가 일치했습니다(SHA-256 `3e33101621fee27b990ac8e18ab1344a089fb1fb4031300c1895d6381a2379c4`).
눈에 보이는 새 상태는 초기 진입 대기와 실패 복구 안내입니다. 게시 전 최종 시각 승인은 주인에게 있습니다.

`browser_campaign.py --high 3-1`은 초등 두 미션의 판정과 재시도, `2-1`과 `3-1`의 실행,
기존 Classic과 Lab 조립까지 확인했습니다. 캠페인과 지연 팩 검사 모두 콘솔 오류 0건이며 각
`stamped-*/result.json`을 보존했습니다. 실기기 다른 브라우저, 모든 미션의 수동 완주 및 정식
GitHub Actions 기록은 없으므로 실행된 범위와 구분합니다.

## 공식 반영과 되돌리기

이 작업에서는 아래 절차를 실행하지 않았습니다. 캠페인 계보 반영과 웹 공개는 주인이 결정합니다.

1. 승인된 소스의 전체 SHA에서 [정식 빌드와 브라우저 검사](../../BUILD.md)를 실행합니다.
   `release.json`의 `commit`, `dirty_worktree`, ZIP 및 개별 WASM/작업실 팩 SHA를 기록합니다.
   릴리스에는 `build/web/` 전체가 필요하며 `index.html`만 교체해서는 안 됩니다.
2. `gh api repos/Bum-Boo/ssok/pages`에서 `legacy` 및 `gh-pages`의 `/`가 맞는지 확인합니다.
   깨끗한 배포 체크아웃에서 `git fetch origin gh-pages` 후 `git rev-parse origin/gh-pages`를
   되돌릴 기준으로 기록합니다. Windows에서는 `preview/`의 긴 경로 때문에 이 브랜치를 체크아웃할 수
   없으므로 [12-11 반영 기록](../web_load_perf_2026-12-11/README.md#공식-반영)처럼 별도 인덱스로 커밋을 만듭니다. 배포 준비 커밋에서 새 내보내기로 루트의 Godot 생성 파일만 교체하고
   기존 `.nojekyll`, 정적 OG/SEO 페이지와 `preview/`를 보존합니다. 라이브 HTML에서 사용하던
   OG/Twitter 메타는 새 HTML에 옮기되 `GODOT_CONFIG` 및 작업실 팩 경로는 새 빌드 그대로 둡니다.
   이전 HTML이 짧게 캐시될 수 있으므로 기존 해시 작업실 팩은 그 배포에서 제거하지 않습니다.
   `deploy.json`에는 검증한 `source_commit`, ZIP 이름·길이·SHA-256, `previous_pages_commit`,
   `ci_run`과 `verification_basis`를 갱신하고, HTML 메타 복원을 `post_export_edits`에 남깁니다.
   `artifact_web_files`에는 검증 ZIP의 체크섬을, `files`에는 HTML 메타 복원 후 배포할 실제
   파일 체크섬을 기록합니다. 기존 미리보기·공유·부속 문서의 출처를 바꾸지 않습니다.
3. `git diff --cached --stat`과 실제 파일 목록을 확인한 뒤 배포 커밋을 하나 만듭니다.
   `git push origin HEAD:refs/heads/gh-pages`로 fast-forward만 허용합니다. 인증된 push가
   Pages 빌드를 만들지 않은 경우, 승인된 자격으로 `gh api --method POST repos/Bum-Boo/ssok/pages/builds`를
   한 번 요청합니다(기존 프리뷰 워크플로와 같은 방식).
   `gh api repos/Bum-Boo/ssok/pages/builds/latest --jq '{status,commit}'`에서 커밋과
   `built`를 확인하고 `curl --compressed`로 공식 루트의 WASM·PCK SHA 및 새 해시 팩의 200을
   검증합니다. 새 Chromium 프로필에서 타이틀 → 스테이지 → 복귀 및 콜드 타이밍을 재확인합니다.
   Pages의 `max-age=600` 때문에 오래된 응답이 보이면 비교 결과를 보류하고 캐시 갱신 후 확인합니다.
4. 문제 시 최신 `origin/gh-pages`에서 `git revert <배포-커밋-SHA>` 후 같은 방식으로 푸시합니다.
   사이에 게시된 미리보기 변경은 보존합니다. Pages 빌드 커밋과 이전 WASM·PCK SHA로 되돌아왔는지
   확인하고 새 프로필에서 실제로 다시 엽니다. 강제 푸시나 Pages 소스 모드 변경은 하지 않습니다.

`Preview ssok on the web` 워크플로는 `feat/**` 또는 `ci/**`의 SHA를 `preview/<slug>/`에 배치합니다.
`slug` 링크는 워크플로 요약에 남으며 현재 로컬 브랜치는 트리거 대상이 아닙니다. 프리뷰 역시 Pages에
게시되므로 승인 전 실행하지 않습니다. `Verify and build ssok`를 수동 실행할 경우 현 브랜치 소스
모드에서 `deploy=true`를 사용하지 않습니다.

공개 없이 볼 때는 `python -m http.server 8060 --bind 127.0.0.1 --directory build/web-load-perf/after-stamped/web`을
실행한 뒤 `http://127.0.0.1:8060/`을 엽니다. 이 서버는 기능 미리보기용이며 gzip 성능 검증에는 위 하네스를 씁니다.
