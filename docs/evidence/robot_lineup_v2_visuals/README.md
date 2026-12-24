# SSOK 프리셋과 스테이지 카드 외형 검수

2026-12-03에 `feat/robot-lineup-v2`에서 다섯 프리셋의 실제 메시 배치와 네 장의 초급 스테이지 카드를 갱신했다. 부품 배치 기준은 [트랙 A 조립 비례 시트](../robot_lineup_parts_2026-12-03/assemblies.png)다.

- [프리셋 검수 시트](presets_review.png)는 2384×2376 px이다. 각 프리셋의 전면 사선·측면·후면 사선을 담았다. 추천 PNG 5장은 같은 중립 그래프를 사용한다.
- [스테이지 카드 검수 시트](stage_cards_review.png)는 1992×1255 px이다. 새 JPEG 4장은 각각 960×540 px이다. 2·5단계는 결승선 이미지를 공유한다.
- Godot 4.7.2에서 프로그램을 실행해 LED 밝기 1.0, 결승선 뒤쪽 경계 0.50680 m, 초급 그리퍼 상단 0.19116 m, 벽 정지 간격 0.07348 m를 관측한 프레임을 카드에 썼다. 벽 접촉은 없었다.

## 재현

Godot 4.7.2와 Blender 5.2.2의 CLI, Python Pillow가 필요하다. 저장소 루트에서 빈 임시 디렉터리를 준비하고 두 엔진에 절대 경로를 넘긴다.

```powershell
$review = (New-Item -ItemType Directory -Force build/lineup-visual-review).FullName
godot --headless --path . --fixed-fps 60 --script tools/godot/export_lineup_review.gd -- $review --visual-review
blender --background --factory-startup --python-exit-code 1 --python tools/blender/render_lineup.py -- $review visual-review
python tools/blender/compose_lineup_review.py $review
```

Godot은 `ConnectionGraph`에 있는 PartDef 메시와 포즈를 내보낸다. Blender는 포즈 행렬을 그대로 적용하고 스테이지 카드에 작업대·도로·목표선과 조명을 더한다. 정상 상태의 썸네일·시트용 PNG와 스테이지 JPEG는 위 합성 명령에서 저장한다.

## 헤드리스 관측

| 프리셋 | 부품 | 확인한 배치와 동작 |
|---|---:|---|
| SSOK Arm | 16 | 링과 턴테이블 동심. 뒤쪽에 보드·배터리·평형추를 장착했다. 그리퍼 원점 0.16887 → 0.25271 m, 초급 그리퍼 상단 0.19044 m. |
| SSOK Rover | 16 | 바퀴 4개와 전면 마스트가 좌우 대칭이다. 뒤 모터 2개와 앞 자유 회전 베어링 2개를 쓴다. 차체 1.69982 m 전진, 뒤쪽 경계 1.54381 m. 벽 간격 0.07316 m, 최대 선속도 0.00295 m/s, 벽 접촉 없음. |
| SSOK Pup | 26 | 머리를 앞단으로 옮기고 보드와 배터리를 몸통 밑에 넣었다. 10초간 0.20680 m 전진, 횡이동 −0.01588 m. 몸통 위쪽 축의 최소 수직 성분 0.97314, 전복 없음. |
| SSOK Claw Crane | 20 | 공·컵 포함. 링과 턴테이블을 동심으로 정렬하고 탑을 줄였다. 접촉으로 잡은 공 높이 0.07050 → 0.25566 m, `cup_count=1`. |
| SSOK Dash | 20 | 코스를 이루는 라인 조각 7개 포함. 노즈와 배터리는 중심선에, 센서 2개와 캐스터는 노즈 아래에 배치했다. 0.79150 m 전진, 끝점 Z −0.01073 m. 한쪽만 어둡게 읽은 횟수는 왼쪽과 오른쪽 각 34회다. |

전용 검사 770개에서 실패가 없었다. 실제 메시 AABB를 월드 좌표로 변환해 셸, 배터리, 컨트롤러와 바퀴의 간섭을 확인했다. 링과 턴테이블의 수평 축 오차는 0.01 mm 미만을 요구한다. 구형 팔·차량 저장 포맷 왕복과 기존 깃발 리소스도 검증했다.

4륜 로버는 제자리 회전에서 듀티 40%로는 타이어의 횡방향 마찰을 넘기 어려웠다. 뒤 좌우 모터에 반대 방향으로 100% 듀티를 1초 주면 0.754 rad 회전했다. 조향 회귀 검사는 이 조건에서 기존 최소 회전각과 모터 토크 상한을 확인한다.

Godot Web 팩은 1,156개 파일을 감사해 실패 0개였다. `index.pck`는 16,105,172 B, gzip -9는 11,704,346 B이다. 팩 SHA-256은 `7efb023fb575e3f4b66585a181d928436b2f0d539118afe8f2f8cb8654af1899`이다.

## 검증 범위

- `tools/ci/verify.py --headless-only` 대상 115개 모두 통과했다. 분할 실행과 수정한 픽스처 재실행을 합친 결과는 작업 디렉터리의 `build/lineup-layout/verification-final/combined-results.json`에 있다.
- Godot 임포트·씬 로드에서 오류 0개였다. 로컬라이즈 검사 단언 68,723개, 카탈로그 단언 17,692개, 초급 과정 단언 319개, 추천 라이브러리 단언 103개를 통과했다.
- Blender 소스 검사에서 부품 48개의 구멍 300개가 열려 있고 포트가 실제 장착면에 있음을 확인했다. 스테이지 지문 검사와 문서 검사도 통과했다.
- 브라우저 스크립트 `browser_smoke.py`, `browser_authoring.py`, `browser_learning.py`, `browser_physics.py`, `browser_settings.py`와 렌더링이 필요한 데스크톱 검사 17개는 실행하지 않았다.
