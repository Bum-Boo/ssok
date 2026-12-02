# SSOK 로봇 라인업 통합 검증

기준은 `v0.3.2-library` (`9248d304`)이며 Track A `d834b6ea`와 Track B1 `14ca6388`을 `feat/robot-lineup-v2`에 병합했다.
같은 예제가 작업실 메뉴와 오프라인 추천에 표시된다. Windows Godot 4.7.2 stable과 기본 GodotPhysics3D, 60 Hz에서 측정했다.
[설계 결정](adr/0047-robot-lineup-shells-and-desk-servos.md) · [런타임 연결 규약](ROBOT_LINEUP_RUNTIME.md)

## 헤드리스 물리

| 프리셋 | 그래프 부품 | 관측 |
|---|---:|---|
| SSOK Arm | 15 | 그리퍼 원점 0.19453 → 0.22267 m. 초급형 그리퍼 메시 상단 0.19145 m. |
| SSOK Rover | 18 | 차체 1.67834 m 전진, 뒤쪽 부품 경계 1.56827 m. 벽 정지 간격 0.07811 m, 최대 부품 선속도 0.00340 m/s, 벽 접촉 0. |
| SSOK Pup | 27 | 10초 크롤 전진 0.24598 m, 횡이동 −0.08266 m. 몸통 위쪽 축의 최소 수직 성분 0.95847, 전복 없음. 초기 발 높이와 네 다리 메시 경계 분리를 검사했다. |
| SSOK Claw Crane | 21, 공·컵 포함 | 접촉으로 잡은 공 높이 0.07050 → 0.26181 m. 조를 열어 떨어뜨린 뒤 컵에 안착한 공 1개. |
| SSOK Dash | 23, 라인 조각 7개 포함 | 0.74935 m 전진, 끝점 Z −0.02002 m. 한쪽 센서만 어두운 상태가 왼쪽 170회, 오른쪽 130회 검출됐다. |

`tests/robot_lineup_presets_check.gd`는 연결 앵커와 법선, 양방향 포트 호환, 단일 포트 점유,
전원망, 예제 코드, 텍스처, 프로젝트 복사와 실제 물리를 검사한다. 숨김 레거시 차량·서보 팔 프로젝트의
조립과 소스는 직렬화해도 보존되며 기존 깃발 정의를 불러올 수 있다.

## 스테이지와 추천

스테이지 ID 다섯 개를 보존했다. 기존 완료 기록과 저장 작업은 계속 열리며, 옛 3단계 조립은
수정하거나 새 Arm 해답을 불러올 수 있다. 추천에는 실제 프리셋의 중립 조립을 Blender 백그라운드로
렌더한 384×216 PNG가 들어 있다. 로봇 상세와 사본 동작은 로컬 그래프에서 제공되며 공개 서버가
비었거나 미설정인 경우에도 추천 카드 다섯 개를 열 수 있다.

기존 스테이지 카드 사진 4장은 교체가 필요하다. `lab.jpg`는 로버 LED, `finish-line.jpg`는 그라우저
로버 주행, `raise-flag.jpg`는 그리퍼 상승, `wall-brake.jpg`는 마스트 센서로 정지하는 로버를 표시해야 한다.
결승선 이미지는 2·5단계가 공유한다.

## 실행 범위

- `tools/ci/verify.py --headless-only`의 Godot·Python 검사 115/115, 실패 0. 재실행 검사까지 반영한 합본은 `build/verification-lineup/combined-results.json`이다.
- 전용 물리 691개 단언, 초급 과정 5단계, 오프라인 추천과 공개 행 0개 조건을 검증했다. 네 언어의 번역·글리프 검사와 문서 도구 테스트, 스테이지 지문 확인도 통과했다.
- Web은 `--export-pack Web`으로 내보낸 팩을 별도 빈 프로젝트에서 `tools/ci/check_export.gd`로 감사한다.
- 데스크톱 카메라 렌더, Chromium WebGL과 실제 화면의 네 언어 글자 잘림 검사는 이 통합의 검증 범위에서 제외했다.

구현 소스 `39d77e2bf25280f1dfca8a3284d7065aa06f74b8`에서 headless import·scene load·Web pack export는 모두 종료 0이었다.
Web 감사 1,135개 파일 중 실패 0개. `index.pck`는 원본 16,379,132 B, gzip 레벨 9는 12,071,943 B이다.
팩 SHA-256은 `04b0a1887774cff0a8cd0983e62f1797a87cc6073b954628302595c29e6407fb`이다.
실행 로그는 이 작업 디렉터리의 `build/lineup-web-audit/`와 `build/verification-lineup/`에 남겼다.
