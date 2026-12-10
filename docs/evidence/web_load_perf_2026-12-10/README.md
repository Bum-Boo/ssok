# SSOK 웹 콜드 로딩 검증

2026-12-10, Windows 힘멜 PC. 공식 웹을 변경하지 않은 로컬 후보입니다.

## 소스와 재현

공식 Pages 배포 `45c5d9e3bc867f254c910c0a0ad8521c327b6439`의 캠페인 패키지 소스는
`73fca9963c8f82ee854d7496329733204cbac537`입니다. 작업 브랜치는 캠페인 후속 검증
기록 두 건이 들어간 `9381422eee7a130987bc969c8a905f12c75e2807`에서 갈라졌습니다.
원격에 해당 계보가 없어 푸시나 PR을 하지 않았습니다.

공식 Godot 4.7.2 Web 내보내기로 다시 만든 `index.wasm`은 라이브 파일과 SHA-256이
같았습니다. `index.pck`는 둘 다 17,285,988바이트, 엔트리 1,281개입니다. 내용 해시가
다른 11개 파일은 같은 길이의 Godot 생성 씬·클래스/UID 데이터입니다. 라이브 HTML에는
로컬 export 이후 OG/Twitter 메타 태그가 추가되었습니다. 측정용 전 빌드는 `73fca99`에
`006909d`의 관찰용 프레임 마커만 적용했습니다. 후 빌드에도 같은 마커를 사용했습니다.

```sh
python tools/ci/browser_web_load.py --official https://bum-boo.github.io/ssok/ --runs 5 --output build/web-load-perf/official.json
python tools/ci/browser_web_load.py --before build/web-load-perf/before-marked --after build/web-load-perf/after/web --profiles build/web-load-perf/official.json --runs 5 --output build/web-load-perf/final.json
```

## 측정과 변경

로컬 전후 원본은 `build/web-load-perf/final.json`에 저장합니다. 각 관측은 캐시와 저장소가
없는 새 Chromium 프로세스에서 시작합니다. 정적 서버는 gzip과 `Cache-Control: max-age=600`을
사용합니다. 실사이트는 HTTP/2, 로컬은 HTTP/1.1이므로 두 결과의 절댓값은 직접 비교하지 않습니다.

타이틀에서 작업실 코드를 지연 로드하고, 메쉬와 재질을 첫 작업 경로에서만 받도록 분리했습니다.
두 팩의 원본과 분리 결과를 엔트리 바이트 단위로 검사합니다. 시각 자산을 재압축하지 않았습니다.
같은 Godot 커밋, GL Compatibility, GodotPhysics3D 및 싱글스레드 설정에서 미사용 모듈을 빼고
크기 최적화로 WebAssembly를 빌드했습니다. 로딩 중인 최초의 작업실 경로에는 기존 로딩 화면을
사용하며 받아오지 못하면 안내와 뒤로 가기 버튼을 표시합니다. 타이틀 모양과 메뉴 행동은 유지합니다.

## 공식 반영과 되돌리기

이 작업에서는 아래 절차를 실행하지 않았습니다. 캠페인 계보 반영과 웹 공개는 주인이 결정합니다.

1. 승인된 소스의 전체 SHA에서 [정식 빌드와 브라우저 검사](../../BUILD.md)를 실행합니다.
   `release.json`의 `commit`, `dirty_worktree`, ZIP 및 개별 WASM/작업실 팩 SHA를 기록합니다.
   릴리스에는 `build/web/` 전체가 필요하며 `index.html`만 교체해서는 안 됩니다.
2. `gh api repos/Bum-Boo/ssok/pages`에서 `legacy` 및 `gh-pages`의 `/`가 맞는지 확인합니다.
   깨끗한 배포 체크아웃에서 `git fetch origin gh-pages` 후 `git rev-parse origin/gh-pages`를
   되돌릴 기준으로 기록합니다. 배포 준비 커밋에서 새 내보내기로 루트의 Godot 생성 파일만 교체하고
   기존 `.nojekyll`, 정적 OG/SEO 페이지와 `preview/`를 보존합니다. 라이브 HTML에서 사용하던
   OG/Twitter 메타는 새 HTML에 옮기되 `GODOT_CONFIG` 및 작업실 팩 경로는 새 빌드 그대로 둡니다.
   이전 HTML이 짧게 캐시될 수 있으므로 기존 해시 작업실 팩은 그 배포에서 제거하지 않습니다.
3. `git diff --cached --stat`과 실제 파일 목록을 확인한 뒤 배포 커밋을 하나 만듭니다.
   `git push origin HEAD:refs/heads/gh-pages`로 fast-forward만 허용합니다. 빌드 목록에서 커밋과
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
