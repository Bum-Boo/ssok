# 인터페이스 언어

## 지속 갱신 규칙

사용자 지시(2026-09-15): **앞으로 모든 업데이트에서 언어팩 영향도 함께 확인한다.**
화면 문구를 추가·수정·삭제하면 영어 원문과 한국어·중국어 간체·일본어 번역을
같은 변경에 반영한다. 번역을 후속 작업으로 미루지 않는다.
부품명·도움말·툴팁·오류·AI 실험실의 안전/비용 경고도 포함한다.

완료 전에 새 문구의 세 언어 카탈로그 등록 여부, 자리표시자 일치, 실제 화면의
글자 깨짐·잘림을 확인하고 아래 검증 명령을 실행한다. 카탈로그 간 항목 수가 같다는
것만으로 새 UI 문구의 번역 누락이 없다고 판단하지 않는다.
UI나 문구가 바뀌지 않은 업데이트는 번역 수정이 불필요했음을 결과에 명시한다.
이 규칙은 프로젝트 `AGENTS.md`의 필수 작업/완료 기준에도 기록되어 있다.

모듈형 휴머노이드/집기 탐색에서도 18종 부품 이름, 실험 단계/출처/오류, 병렬·취소·비용 경고,
시나리오 저장/재실행, 집기 튜토리얼을 세 언어에 함께 반영했다. 해당 추가 문구 목록은
`tools/localization/pickup_messages.json`이며 PO가 번역 정본이다. 완료된 물리 평가의
실험 화면과 저장/연결 탭은 `tests/pickup_lab_ui_check.gd -- --screenshots`로 확인한다.

기본 부품 조립 키트는 24종 부품명·두 예제 버튼·필터·상태 안내와 새 첫 튜토리얼을 포함해
33개 영어 문구, 99개 번역을 함께 추가했다. 튜토리얼은 총 9단계다. 추가 문구 목록은
`tools/localization/construction_messages.json`이며 `tests/localization_check.gd`가 세 언어의
명시적 원문 커버리지를 검사한다. 새 작업실·다리·튜토리얼과 1152×648 화면은
`tests/construction_kit_ui_check.gd -- --screenshots`로 확인한다.

## 사용법과 구현

작업 서랍, 코치 개요와 피드백, 공용 파일 모달의 문구는 `tools/localization/uiux_wave2_m2_messages.json`과 세 PO에서 함께 관리해요.

학교급별 지도, 공개된 미션의 목표/힌트, 실행 관측과 복수 시험 문구는 `tools/localization/campaign_messages.json`과 세 PO에서 검사해요. 준비 중인 미션은 이름과 준비 상태만 표시해요.
현장 미션 3-4~3-7의 신규 목표·조립/배선 힌트·관측 단위·실패 이유는 `tools/localization/field_mission_messages.json`으로 같은 검사를 받아요.

상단 작업 표시줄 오른쪽에서 **한국어 / 简体中文 / 日本語 / English**를 선택한다.
톱니바퀴의 [설정 창](INTERFACE_PREFERENCES.md)에서도 선택하며 언어 전환 후 선택기에 포커스를 유지한다. 이미 만들어진 블록 제목과 raw 코드 블록 안내도 갱신하고 미적용 초안을 보존한다.
중국어는 간체이며 번체는 아직 별도 지원하지 않는다.
최초 실행은 OS 언어(ko/zh/ja, 그 외 영어)를 따르고, 선택한 언어는
`user://language.cfg`에 저장한다. `--language ko` 등 실행 인자는 저장값보다
우선하며 저장값을 바꾸지 않는다.

- 부품 목록, 편집/실행 조작 안내, 튜토리얼의 모든 단계, 상태 메시지, AI 실험실과 결제·취소 경고를 번역한다.
- 언어 전환으로 조립, 학습자 코드, 목표 입력, 연결 토큰, 동작 파라미터를 초기화하지 않는다.
- 모델 응답/원격 서비스가 보내는 자유 형식 오류, 코드 문법, 보드 핀/JSON 키는 번역하지 않는다.
- 기본 AI 목표는 창을 만들 때 번역한다. 이후에는 사용자 입력으로 취급하여 그대로 유지한다.
- UI는 Pretendard 기반 Ssok UI를 쓰고, 지역별 한자 자형과 가나는 Ssok CJK에서 가져와요.
  코드는 JetBrains Mono를 쓰며 한국어·일본어·중국어 주석에는 UI 글꼴로 대체해요.
  문자 범위와 재생성 방법은 [번들 글꼴](../assets/fonts/README.md)에 있어요.

번역 정본은 `assets/locales/{ko,zh_CN,ja}.po`다. 영어 원문을 msgid로 사용하고
Godot TranslationServer의 자동 번역을 사용한다. 변수 포함 문장은 반드시
번역 후 포맷하며, 갱신이 필요한 Label에는 `SsokLocale.bind()`로 원문과 인자를
보존한다. 사용자 데이터 인자는 기본적으로 번역하지 않으며, 부품명 등만 명시적으로 지정한다.
프로토콜의 ID·키·상태 enum을 번역된 문자열로 교체해서는 안 된다.

라이브러리, 배선 추천과 블록 편집의 원문 목록은 `tools/localization/uiux_wave2_m1_messages.json`에 있어요. 로봇 이름, 닉네임, 코드와 파일 데이터는 번역하지 않아요.

카메라 패드·배치 도구줄·3D 배선의 원문 목록은
`tools/localization/uiux_camera_wire_messages.json`에 있다. 글꼴에 회전 기호가 없으면
패드는 같은 동작의 아이콘을 쓰고 코치 팁은 해당 버튼의 이름을 표시한다.
배선 번호 ①·② 글리프가 없으면 `GuideHighlight`가 원과 숫자를 그린다.
기계 결합의 상태와 거부 이유는 `tools/localization/attachment_feedback_messages.json`에 있다.
`tests/snap_feedback_check.gd`는 Stage와 Lab에서 상태 문구와 연결부 표시를 확인한다.

검증: `godot --headless --path . --language en --script tests/localization_check.gd`.
화면 확인: 같은 명령에서 `--headless`를 빼고 `-- --screenshots`를 추가하면
`user://localization_previews/`에 언어별 작업실/실험실 이미지를 저장한다.

## 2026-10-22 장면 작업실 안내

`tools/localization/workshop_guide_messages.json`은 단계 칩·힌트·도움·목표값/유지시간·
난이도/Lab 카드와 새 튜토리얼 경로의 영어 원문 및 ko/ja/zh_CN 번역을 담아요.
`localization_check`와 `scene_workshop_ui_check`가 새 원문을 세 PO에서 명시적으로 확인해요.
장면 숫자는 원문 코드나 입력을 번역하지 않고 목표 표시에서만 번역 후 포맷해요.
현재 소스의 실제 GL 글리프/잘림 검수 제한은 [작업 요약](WORK_SUMMARY_A.md)에 적었어요.

A-3은 주요 행동에 기존 `Run`(실행/运行/実行)을 재사용하고 `Code` 탭과 구분해요.
안내·블록 피드백·튜토리얼·상태 메시지는 그 라벨을 그대로 인용하며 세 PO와 해당 inventory를
동시에 갱신했어요. 새 버튼 키는 없어요. 실제 네 언어 GL 검수 한계는 [A-3 인계](WORK_SUMMARY_A3.md)에 남겨요.

A-4는 관측 전 목표 한 줄의 `Target: %s (%s)`와 요약의 `%s / Target: %s`를 추가하고
세 PO와 workshop inventory를 함께 갱신했어요.
자리표시자는 목표 조건과 측정 항목 순서이며, 숨김 시 요약은 기존 현재 값/목표 번역을 재사용해요.
현재 검사와 실제 렌더 미검증 범위는 [A-4 인계](WORK_SUMMARY_A4.md)에 구분해요.

A-5는 글꼴 크기·굵기·색 역할만 고치며 원문·번역 키·PO·inventory는 바꾸지 않아요.
공유 굵은 글꼴도 기존 CJK 파일과 지역별 face를 사용하며 언어 전환에 함께 갱신돼요.
두 테마·네 언어·두 해상도·세 배율의 현재 검사와 실제 GL 미검증 범위는 [A-5 인계](WORK_SUMMARY_A5.md)에 있어요.

D는 조립→배선→코드→실행 안내, 과제 깃발 이름, 답지/초기화 확인·답지 통과 배지·저장 실패 안내를
tools/localization/own_build_messages.json과 세 PO에 함께 추가해요. localization_check에서
inventory 전체를 명시적으로 검사해요. 네 언어·두 테마·확대/작은 창의 headless 기하 검사는
실제 GL 글리프/클리핑 검수와 구분하며 [작업 D](WORK_SUMMARY_D.md)에 남겨요.

D-2는 Environment(환경/环境/環境) 항목을 functional_messages inventory와 세 PO에 함께 추가해요.

## M1 구멍 끼우기 안내

`tools/localization/modular_build_messages.json`은 구멍 끼우기 상태, 트레이 안내와
기본 조작 튜토리얼의 영어 원문 및 ko/ja/zh_CN 번역을 담아요. G 이동 안내를 끼우기 안내로 바꾸고,
`localization_check`에서 새 inventory의 원문과 자리표시자를 명시적으로 확인해요.
G를 이용한 기존 수치 편집은 [고급 조작](CONTROLS.md)에 남겨요.
실제 화면의 글리프와 잘림 검수 결과는 [M1 작업 요약](WORK_SUMMARY_M1.md)에 기록해요.

## M2 부품 트레이

`modular_build_messages.json`의 All/Motion/Sensors와 `construction_messages.json`의
Beam/Plate 크기 이름을 영어·한국어·일본어·중국어 간체와 세 PO에서 함께 맞췄어요.
`parts_tray_check`는 명세 탭/순서와 실제 언어별 렌더 캡처를 지원해요.
짧은 이름으로 고정 폭에서 치수를 보여 주며 M1 트레이 안내는 유지해요.
네 언어·두 테마·두 크기의 실제 GL 결과는 [M2 작업 요약](WORK_SUMMARY_M2.md)에 있어요.

## 2026-11-26 두 갈래 타이틀

[ADR 0043](adr/0043-two-way-title-and-lab-owned-extras.md)에 따라 타이틀에서 빠진 예제·프로젝트 버튼과 예제 목록 화면의
원문 19개를 세 PO와 `game_flow_messages.json`에서 함께 지웠어요(`Construction-kit humanoid`는 도구가 써서 남겨요).
자유 제작 설명 한 줄과 실험 메뉴의 `AI camera`를 새로 넣었고, 한국어 버튼은 플레이·자유 제작으로 바꿨어요.
한국어·중국어 설명은 기본 크기 제목 화면에서 한 줄에 들어가게 줄였어요. 한글이 음절 사이에서 줄바꿈되어 단어가 끊기기 때문이에요.
`localization_check`와 네 언어의 실제 GL 제목·도움 메뉴 캡처(1440×900, 제목은 1152×648 포함)로 글리프와 잘림을 확인했어요.

초급 1~3단계 힌트의 새 문구 6개는 `workshop_guide_messages.json`과 세 PO에서 함께 관리해요.
배선 목록은 배선 탭과 같은 부품·포트 번역을 쓰고, 3단계 코드 미리보기는 원문을 보여줘요.

## 2026-12-02 공개 로봇 라이브러리

불러오기 창 이름(불러오기/载入/読み込み), 세 탭, 라이브러리 카드·상세·신고 사유, 공유 양식, 개인정보·익명 ID 안내,
서버 오류 안내, 태그 이름 15개와 Lab 실행 종료 카드 문구 98개를 `tools/localization/library_messages.json`과 세 PO에
함께 추가했어요. 제목·닉네임·공유 코드는 사용자 데이터라 번역하지 않아요(`AUTO_TRANSLATE_MODE_DISABLED`).
중국어 “닉네임”은 번들 글꼴(GB2312 1급)에 `昵`이 없어 `网名`으로 옮겼어요. 기존 “Projects”, “Saved projects”,
“Import / export” 항목은 이전 빌드 문서와의 대조를 위해 카탈로그에 남겨요. 실제 GL 글리프·잘림은
[캡처 기록](evidence/robot_library_2026-12-02/README.md)의 한국어·영어 화면에서만 확인했어요.


## 2026-12-03 로봇 라인업

`tools/localization/robot_lineup_messages.json`이 추천 로봇 설명, 연구 로봇 메뉴와 초급 로버·그리퍼 안내의 영어 원문과 세 번역을 관리해요.
브랜드 모델 이름은 네 언어에서 동일하고, 각 카드의 설명은 선택 언어로 표시돼요.
`localization_check`가 네 언어의 전환, 메시지, 자리표시자와 글꼴 글리프를 검사해요.
