# Item 97 · 접촉 버튼과 작업대 소품

로컬 브랜치 `Aura-the-Guillotine/ssok-hf-3d-assets`의 구현은 `be776aff1dd39f609aac9fcc9841b70c0fdc83d7`, 비교 기준은 `f9275d1b77ff10d8e55f5b9b49ba4d1c859d13a4`예요. 조립하는 사람이 누르는 면을 구별할 수 있도록 접촉 버튼을 교체하고, 커팅매트 뒤 여백에 공구와 체결 부품을 놓았어요. [모델별 원본 파일·저작자·라이선스·수정 내용](../../../THIRD_PARTY_NOTICES.md)

## 부품 선별과 장착

Godot에서 저장 카탈로그 94종의 메시 삼각형 수·표면 수·AABB를 읽고 현재 부품명, 정격과 생성기를 대조했어요. 교체 전 13종이 12개 이하, 13종이 13~200개, 21종이 201~1,000개, 47종이 1,000개 초과였어요. `kit_contact_button`이 단순 박스로 표현된 디지털 접촉 입력이었어요. Atech 거리 센서는 VL53L5CX ToF 모듈이어서 HC-SR04에 쓸 수 없고, NeoPixel과 N20 구동기도 기존 단색 5 mm LED와 TT 기어 모터의 정체성·인터페이스에 맞지 않아요. 일반 광학 모듈에는 카메라 모델이나 거리 측정 방식이 지정돼 있지 않아요.

| 변경 대상 | 원본 HF 파일 | 삼각형 | 인터페이스 확인 |
|---|---|---:|---|
| `kit_contact_button` | `15_atech_button/gltf/atech_button.glb` | 120 → 1,186 | AABB 위치 (−20, −10, −6) mm, 크기 40 × 36 × 23 mm가 교체 전과 비트 단위로 동일. M4 피치 20 mm, +Z 접점, 6개 포트, 10개 충돌 상자, 질량 35 g 유지 |

버튼 정의의 Git blob은 전후 모두 `b4364a8b14e69cd7aeddd1169b99bb1c723cddfc`예요. Blender 5.2.2로 원본에서 시각 메시를 재생성한 뒤 Godot으로 버튼을 다시 구워 OBJ·MTL·최종 메시의 Git 차이가 0인지 확인했어요. 장착판의 열린 구멍, 접점의 최전면, 재질 변환과 X-ray 복원을 검사했어요. 트레이 PNG는 같은 최종 ArrayMesh·받침 자세·카메라 구도로 Blender CPU에서 베이크했어요.

## 작업대 배치

좌표는 책상 중심을 기준으로 한 로컬 X/Z 미터예요. 소품의 아랫면은 책상 윗면에 놓여요.

| 소품 | 원본 HF 파일 | 원본 → 소품 삼각형 | X/Z 위치 |
|---|---|---:|---|
| 조절 렌치 1개 | `engine/handTool_wrench_adjustable_a01/handTool_wrench_adjustable_a01.glb` | 99,646 → 2,187 | (−0.380, −0.785) |
| M4 너트 2개 | `engine/factory_nut_m4_loose/factory_nut_m4_loose.glb` | 9,524 → 618, 메시 공유 | (−0.254, −0.764), (−0.237, −0.776) |

세 소품은 충돌체 없는 MeshInstance3D이고, 로봇 카메라가 제외하는 20번 레이어에 있어요. 다섯 스테이지의 매트 테두리·도로·표식과 벽 앞 정지 장애물에서 떨어져 있고, 배치 전후 충돌체 수와 카메라 관심 영역 AABB가 일치했어요. 밝은 테마와 어두운 테마에서 공유 강철 셰이더의 환경값을 확인했어요.

## 라이선스와 재현

- Atech ApS, `atechdev/simready-assets` 리비전 `3404e3eb601f188a64147f826cecf0ccb921e5c6`. [Atech 데이터셋](https://huggingface.co/datasets/atechdev/simready-assets/tree/3404e3eb601f188a64147f826cecf0ccb921e5c6)
- NVIDIA SimReady 원작, CodePawl 변환, `codepawl/simready-glb` 리비전 `d529a9403ea062d57b3c0c5d7c01473b0db0beef`. 두 파일의 메타데이터에서 각각 CC BY 4.0을 확인했어요. [CodePawl 데이터셋](https://huggingface.co/datasets/codepawl/simready-glb/tree/d529a9403ea062d57b3c0c5d7c01473b0db0beef)
- 세 파일 모두 CC BY 4.0이에요. Web ZIP을 열어 `THIRD_PARTY_NOTICES.md`와 `licenses/CC-BY-4.0.txt`의 내용을 확인했어요. [메시 재생성 절차](../../../tools/blender/README.md)

## Windows 검증

Godot `4.7.2.stable.official.ed1daf0bf` 콘솔 실행 파일을 격리된 APPDATA·LOCALAPPDATA에서 `--headless`로 실행했어요. UI 문구, 번역, 프로젝트 저장 형식과 초보자 과정은 변경 범위 밖이며 소품은 카탈로그에 추가하지 않았어요. [작업실 시각·물리 경계 ADR 0045](../../adr/0045-miniature-workshop-look.md)

| 검사 | 결과 |
|---|---|
| `tools/ci/verify.py`에서 헤드리스 Godot 명령과 Python 모듈 선택 | 109/109 통과. import·메인 씬 로드 2개, Godot 스위트 93개, Python 스위트 14개. POSIX 파일 모드 하위 사례 1개는 Windows에서 조건부 건너뜀. GUI가 필요한 별도 17개 검사는 실행하지 않았어요. |
| 구현 커밋의 독립 체크아웃 | import, 메인 씬 로드, construction_kit, parts_tray, wire_visuals, workshop_look 6/6 통과. 키트 검사 13,732개, 작업실 룩 검사 75개 통과. |
| 문서 | `tools/docs/maintain.py --check --base f9275d1b`, `tools.docs.test_maintain` 10개, `tests.test_release_documents` 1개 통과 |
| `tools/ci/build.py --platforms Web` | 종료 0, 최종 빌드 로그 오류 0·경고 0. 무스레드 Web 팩 감사 1,025개 항목, 실패 0. 레이아웃 앵커 106개. |
| 소스 폴더 없이 Web PCK 읽기 | 버튼·렌치·너트의 삼각형 수와 버튼의 AABB, 128 × 128 트레이 이미지 확인. 패키지 시작 종료 0. |

같은 Windows 호스트에서 두 커밋을 각각 내보내고 Python 3.14.7 gzip 레벨 6, `mtime=0`으로 압축했어요.

| `index.pck` | 베이스 | 구현 | 증가 |
|---|---:|---:|---:|
| 원본 (바이트) | 14,927,440 | 15,046,308 | +118,868 |
| gzip (바이트) | 10,882,562 | 10,967,733 | **+85,171** |

추가 팩 항목 4개는 소품 2종의 임포트 메시·매핑이에요. 원본 GLB와 버튼용 저작 OBJ는 팩에서 제외됐어요. 빈 캐시 최초 임포트에서 기존 OBJ의 `Ka` 경고가 전후 똑같이 90건 발생했고 오류는 0건이었어요. 비교 빌드 첫 시도에서 기준 빌드의 임시 사용자 폴더를 재사용해 레이아웃의 단일 저장본 검사가 실패했어요. 새 임시 폴더에서 빌드 전 과정을 다시 실행해 통과했어요.

실제 Godot 렌더 화면, Linux CI와 WebGL2 브라우저의 외관·프레임 시간은 미검증이에요. 로컬 측정 파일은 `build/item97/pack-comparison.json`, 팩 목록은 `build/item97/export/export-logs/web-resources.json`, 전체 헤드리스 결과는 `build/item97/verification/results.json`에 있어요.
