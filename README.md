# 단짠단짠 윤규의 학교생활

Godot로 만드는 한국어 미연시(연애 시뮬레이션) 게임입니다. 고등학생이 된 주인공이 어릴 적 단짝이었던 은별이와 다시 가까워지려는 학교생활을 대사와 선택지로 따라갑니다.

지금은 **은별 한 명, 한 주짜리 첫 플레이 가능 빌드**입니다. 인트로 영상 → 프롤로그(종료 영상 포함) → 타이틀 화면 → 본편 대사 씬 1~11 → 평일 루프(월~금) → 주말(금요일 밤 DM, 주말 4칸) → 엔딩(해피/노멀/배드) → 타이틀로 이어집니다. 본편은 대사 씬을 차례로 재생하고, 몇몇 씬에서 선택지에 따라 다른 씬으로 갈라집니다. 평일·주말·엔딩에서는 호감도와 사건 플래그가 쌓여 엔딩이 갈립니다. 제작진(스탭롤)은 타이틀의 버튼으로 볼 수 있습니다.

평일 루프·주말·엔딩의 대사와 수치는 아직 **자리표시(임시값)** 이고, 실제 대사는 작가진이 채웁니다. 자동 저장 1칸과 직접 저장 3칸, 게임 중 일시정지 메뉴(ESC), 타이틀의 "이어하기"가 있습니다([`docs/SAVE.md`](docs/SAVE.md)). 앞으로의 계획은 [로드맵](#개발-진행-상황--로드맵)을 보세요.

## 개발 환경 / 요구 사항

| 항목 | 내용 |
| --- | --- |
| 엔진 | **Godot 4.6** (`project.godot`의 `config/features`), 렌더러 Forward Plus |
| 스크립트 | GDScript (C# 스크립트 없음) |
| 애드온 | [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) **3.10.5** (Nathan Hoad, MIT) — `addons/dialogue_manager/`에 포함되어 있고 `project.godot`에서 플러그인이 켜져 있음 |
| Autoload | `Settings` (`scripts/Settings.gd`, 배경음악·효과음 음량과 전체 화면. `user://settings.cfg`에 저장하며 저장 칸과 별개, #114), `SoundManager` (`scripts/SoundManager.gd`, BGM·효과음·페이드 전환. 배경음악은 `BGM` 버스, 효과음은 `SFX` 버스로 나가며 버스는 `default_bus_layout.tres`, #87), `DialogueManager` (애드온), `GameState` (`scripts/GameState.gd`, 호감도·사건 플래그·날짜와 시간대·주말 약속), `SaveManager` (`scripts/SaveManager.gd`, 세이브·로드), `DialogueControl` (`scripts/DialogueControl.gd`, 스킵·자동 넘김 상태와 대화 기록. 저장 파일에는 넣지 않음, #115), `PauseMenu` (`scenes/pause_menu.tscn`, 일시정지 메뉴·저장 칸 화면·설정 화면·대화 기록 화면·학생증 화면·확인 창) |
| 화면 | 1920×1080, stretch mode `canvas_items` (창 크기에 맞춰 비율 유지) |
| Git LFS | 사용하지 않음. `.gitattributes`는 줄바꿈(LF) 정규화만 함 |

애드온은 저장소에 들어 있으므로 따로 설치할 필요가 없습니다.

## 실행 방법

1. 저장소를 클론합니다.
   ```bash
   git clone https://github.com/LouizXT/YoonGyu-s-Romance-Game.git
   ```
2. Godot 4.6 프로젝트 매니저에서 **가져오기(Import)** → 클론한 폴더의 `project.godot`을 선택합니다. 처음 열 때 에셋 임포트에 시간이 조금 걸립니다.
3. **F5(메인 씬 실행)** 를 누르면 메인 씬 `scenes/intro.tscn`부터 시작합니다. 특정 씬만 확인하려면 그 씬을 열고 **F6(현재 씬 실행)** 을 누릅니다.

조작: 클릭 또는 `ui_accept`(Enter/Space)로 대사를 넘기고, 타이핑 중에 누르면 대사 전체가 바로 표시됩니다. **ESC**로 일시정지 메뉴(계속하기·학생증·저장하기·불러오기·설정·타이틀로)를 열고, 타이틀의 "이어하기"에서 저장 칸을 골라 불러옵니다. "학생증"에서 학생 정보와 은별 관계 노트(호감도, 해피 엔딩 조건, 얻은 단서)를 봅니다. 메뉴와 타이틀의 "설정"에서 배경음악·효과음 음량과 전체 화면을 바꿉니다. 불러오면 저장할 때의 시간대(본편은 씬)의 처음부터 이어집니다.

대사 편의 기능(#115): 대화창 오른쪽 위의 **기록·자동·스킵** 버튼(단축키 **L·A·S**). 스킵은 대사를 빠르게 넘기며 씬이 바뀌어도 이어지고, 선택지·행동 메뉴·휴대폰 DM·주말 정리·엔딩 카드에서 꺼집니다(클릭·Enter로도 꺼지고 그 입력은 대사를 넘기지 않음). 자동은 타이핑이 끝나면 글 길이에 맞춰 기다렸다가 넘기고, 선택지에서는 기다립니다. 기록은 지나간 대사와 고른 선택지를 보여 주며(최대 200개) 보는 동안 게임이 멈추고, 타이틀로 가거나 불러오면 비워집니다. 지금은 안 읽은 대사도 스킵됩니다.

**내보내기:** `export_presets.cfg`에 `Windows Desktop` 프리셋(x86_64, PCK 내장)이 있습니다. 에디터의 **프로젝트 → 내보내기**에서 이 프리셋으로 내보내면 `단짠단짠 윤규의 학교생활.exe`가 만들어집니다. Godot 4.6 내보내기 템플릿이 설치되어 있어야 합니다. 게임이 쓰지 않는 소재와 `tests/`는 프리셋의 `exclude_filter`로 내보내기에서 제외됩니다(파일은 저장소에 그대로 있습니다). 제외한 소재를 게임에서 쓰기 시작하면 `exclude_filter`에서 해당 항목을 빼야 하며, 빼지 않으면 `test_export_filter.gd`가 실패하고 어떤 파일이 제외 대상을 참조하는지 알려 줍니다.

### 씬 흐름

```
intro.tscn (videos/intro.ogv)
 → game.tscn (프롤로그, videos/prologue_school.ogv)
 → title.tscn ─ [제작진] → 제작진.tscn → title.tscn
     └ [게임 시작] → scene1 → scene2 → scene3 → scene4
                ─ 선택 → scene4-1 / scene4-2 → scene5 → scene6 → scene7 → scene8
                ─ 선택 → scene8-1 / scene8-2 → scene9
                ─ 선택 → scene9-1 → scene10   /   scene9-2 → title.tscn
                scene10 ─ 선택 → scene10-1 → scene11
                                 scene10-2 → scene10의 선택지로 돌아감
                scene11 → weekday_loop.tscn (월~금) → weekend.tscn (금요일 밤 DM·주말 4칸)
                        → ending.tscn (해피/노멀/배드) → title.tscn
```

제작진은 타이틀의 "제작진" 버튼으로만 갑니다(엔딩 뒤에는 타이틀로 돌아갑니다). 평일 루프·주말·엔딩은 하나의 씬 안에서 대본을 골라 재생하는 방식이라 씬 파일은 각각 하나뿐입니다. 자세한 구조는 [`docs/WEEKDAY_LOOP.md`](docs/WEEKDAY_LOOP.md), [`docs/WEEKEND.md`](docs/WEEKEND.md), [`docs/ENDING.md`](docs/ENDING.md)를 보세요.

## 폴더 구조

| 경로 | 설명 |
| --- | --- |
| `scenes/` | 게임 씬(`.tscn`). 인트로·프롤로그(`game.tscn`)·타이틀·제작진·대사 씬 `scene1`~`scene11`(분기 씬 `scene4-1` 등 포함), 평일 루프 `weekday_loop.tscn`, 주말 `weekend.tscn`, 휴대폰 DM 창 `phone_dm.tscn`, 엔딩 `ending.tscn`, 대화창 `dialogue_player.tscn`(대사 재생기와 대화창 노드 묶음. 위 씬들이 인스턴스로 넣어 쓴다), 대화 기록 화면 `dialogue_log.tscn`·학생증 화면 `student_card.tscn`(일시정지 메뉴 안) |
| `scripts/` | GDScript. 공용 대사 재생기 `dialogue_player.gd`, autoload `Settings.gd`·`SoundManager.gd`·`GameState.gd`·`SaveManager.gd`·`DialogueControl.gd`, 일시정지 메뉴·저장 칸 화면·설정 화면·대화 기록 화면·학생증 화면·확인 창(`pause_menu.gd`·`save_slots.gd`·`settings_panel.gd`·`dialogue_log.gd`·`student_card.gd`·`confirm_dialog.gd`), 관계 노트 값 계산(`relation_note.gd`), 타이틀(`title.gd`, `button.gd`), 크레딧(`credits.gd`), 평일 루프(`weekday_loop.gd`)·주말(`weekend.gd`)·엔딩(`ending.gd`)과 이 셋의 공통 동작(`stage.gd`: JSON 읽기·장면 재생·페이드), 행동 메뉴(`action_menu.gd`)·휴대폰 DM(`phone_dm.gd`), 본편 씬 공용 BGM 스크립트(`scene_music.gd`) |
| `dialogue/` | Dialogue Manager 대본(`.dialogue`). 본편 대사 씬마다 하나씩 (`scene1.dialogue` ~ `scene11.dialogue`). 하위 폴더: `weekday/`(평일 이벤트·행동), `weekend/`(DM·데이트·주말 활동), `ending/`(결정적 순간·엔딩 3종) |
| `data/` | 게임 규칙 데이터(JSON). `weekday_schedule.json`(평일 일정), `weekend_schedule.json`(주말 칸·데이트), `ending_rules.json`(엔딩 판정 규칙, 학생증 관계 노트 문구), `student_card.json`(학생증 학생 정보) |
| `docs/` | 설계·구현 문서. `DESIGN.md`(게임 시스템 설계), `WEEKDAY_LOOP.md`, `WEEKEND.md`, `ENDING.md`, `SAVE.md`(세이브·로드), `DIALOGUE_DECISION.md`(대사 저장 방식 결정) |
| `tests/` | 헤드리스 테스트 스크립트. [테스트](#테스트) 참고 |
| `ui/` | 대화창 테마와 그라디언트(`dialogue_theme.tres`, `dialogue_box_gradient.tres`), 대사 폰트(`dialogue_font.tres`: 주아체 + 기호용 fallback 폰트 2개, 폰트 파일과 OFL 라이선스는 `fonts/`) |
| `videos/` | Ogg Theora 영상(`.ogv`). `intro.ogv`(인트로), `prologue_school.ogv`(프롤로그 종료 영상) |
| `미연시 게임 자료/` | 에셋. `배경/`(배경 이미지), `배경음악, 효과음/`(BGM·효과음 mp3), `Font/`(Paperlogy 폰트), 대화창 UI 이미지, 대사 폰트(`대사 텍스트.ttf`, `씬 대화창 라벨 폰트.ttf`는 주아체에 없는 기호용 fallback) 등 |
| `addons/dialogue_manager/` | Dialogue Manager 애드온 |
| `CLAUDE.md` | 작업 규칙(issue-first, 브랜치, PR, 머지 흐름) |

## 대사 작성 방법

대사·화자·선택지는 `dialogue/*.dialogue` 대본에 쓰고, 화면에 보여 주는 일은 모든 대사 씬이 함께 쓰는 `scripts/dialogue_player.gd`가 합니다. 대사를 고칠 때는 보통 대본만 수정하면 됩니다.

대본 형식 (`dialogue/scene4.dialogue` 일부):

```
~ start

주인공: 동아리 선택이 아직 남아있다.
범서: 야. 여자애들은 동아리 뭐 선택할 것 같냐? 난 무조건 여자 많은 곳 들어간다. [#box_fade=1.0]
주인공: 범서 형님 개나이스!!! [#sfx=nice]
=> choices

~ choices

- 춤 잘추는게 최고야! 댄스부를 선택한다. [#goto=res://scenes/scene4-1.tscn]
- 마음이 넓어야지! 봉사 동아리를 선택한다. [#goto=res://scenes/scene4-2.tscn]
```

- `~ 제목`: 대본 안의 구간. 씬은 기본으로 `start`부터 재생합니다.
- `화자: 대사`: 한 줄이 대사 하나입니다.
- `=> 제목`: 그 구간으로 이동합니다.
- `- 선택지 문구`: 선택지. 씬의 선택지 수만큼 버튼이 생겨 순서대로 채워집니다(화면에는 4개까지 맞습니다).

`dialogue_player.gd`가 지원하는 연출 태그 (그 대사를 보여 주기 직전에 적용):

| 태그 | 동작 |
| --- | --- |
| `[#sfx=이름]` | 씬의 `sfx_by_tag`에 등록한 효과음 재생 |
| `[#box_fade=초]` | 대화창을 내리고 그 시간만큼 쉬었다가 다시 올림 (장면 전환) |
| `[#blackout]` | 대화창을 내리고 화면을 검게 덮음 (회상) |
| `[#goto=res://scenes/씬.tscn]` | (선택지에 붙임) 고르면 그 씬으로 이동 |
| `[#show_locked]` | (선택지에 붙임) 조건 `[if ...]`이 맞지 않아도 숨기지 않고 회색으로 잠가 보여 줌. 조건보다 **앞에** 씀 |

대본이 끝나면 씬의 `next_scene_path`로 넘어갑니다. 연출 시간, 시작 효과음, 다음 씬 등 씬마다 다른 값은 씬 파일에서 `dialogue_player.tscn` 인스턴스 노드의 인스펙터(`@export` 값)로 설정합니다. 대화창 모양(대화창 이미지, 이름표, 선택지 위치 등)은 `scenes/dialogue_player.tscn` 한 곳에서 고치면 모든 씬에 적용됩니다. 문법 전체는 [Dialogue Manager 문서](https://github.com/nathanhoad/godot_dialogue_manager/tree/main/docs)를 참고하세요.

### 호감도·플래그

대본에서 `GameState` autoload를 직접 부를 수 있습니다. 평일·주말·엔딩 대본이 이 방식으로 호감도와 단서를 다룹니다.

```
do GameState.add_affection("eunbyeol", 3)
do GameState.set_flag("clue_eunbyeol_volunteer", true)
if not GameState.has_flag("clue_eunbyeol_volunteer")
- 봉사 얘기, 들었어 [#show_locked] [if GameState.has_flag("clue_eunbyeol_volunteer")]
```

호감도 수치와 대사는 모두 임시값입니다. 평일은 [`docs/WEEKDAY_LOOP.md`](docs/WEEKDAY_LOOP.md), 주말은 [`docs/WEEKEND.md`](docs/WEEKEND.md), 엔딩 판정은 [`docs/ENDING.md`](docs/ENDING.md)에 정리되어 있습니다.

## 테스트

`tests/`의 테스트는 헤드리스로 실행합니다. 새로 클론했다면 먼저 한 번 임포트를 해 둡니다.

```bash
godot --headless --path . --import
godot --headless --path . --script tests/test_game_state.gd     # GameState 단위 테스트
godot --headless --path . --script tests/test_export_filter.gd  # 내보내기 제외 목록이 쓰는 소재를 빼지 않았는지
godot --headless --path . --script tests/test_weekday_loop.gd   # 평일 월~금 자동 진행
godot --headless --path . --script tests/test_weekend.gd        # 주말 단계
godot --headless --path . --script tests/test_ending.gd         # 엔딩 판정
godot --headless --path . --script tests/test_full_loop.gd      # 타이틀 → 평일 → 주말 → 엔딩 → 타이틀
godot --headless --path . --script tests/test_save.gd           # 세이브·로드, 일시정지 메뉴
godot --headless --path . --script tests/test_dialogue_player.gd # 공용 대화창 씬, 선택지 4개
godot --headless --path . --script tests/test_scene_music.gd    # 본편 씬 배경음악·볼륨 복원·오디오 버스
godot --headless --path . --script tests/test_dialogue_font.gd  # 대사 폰트(주아체) 적용, 쓰는 모든 글자가 게임 폰트에 있는지
godot --headless --path . --script tests/test_settings.gd       # 설정(음량·전체 화면) 값·파일·버스, 설정 화면 조작
godot --headless --path . --script tests/test_dialogue_control.gd # 스킵·자동 넘김·대화 기록
godot --headless --path . --script tests/test_student_card.gd   # 학생증 화면·관계 노트, 엔딩 판정과의 일치
```

하나라도 실패하면 종료 코드 1로 끝납니다. 씬을 여는 테스트는 저장 폴더를 `user://test_saves_*`로 바꿔 쓰고 끝나면 지우므로, 플레이어의 실제 저장(`user://saves`)은 건드리지 않습니다. 테스트의 기대값은 대본(`.dialogue`)의 임시 수치를 따르므로, 대본의 호감도 수치나 일정을 바꾸면 테스트의 기대값도 함께 고쳐야 합니다.

## 개발 진행 상황 / 로드맵

제작 계획은 [#56](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/56)(한 주짜리 플레이 가능판을 먼저 만드는 순서)에 정리되어 있고, 게임 시스템 설계는 [`docs/DESIGN.md`](docs/DESIGN.md)에 있습니다. 4단계까지 끝나 **첫 플레이 가능 빌드(은별 1명 · 1주)** 가 완성되었습니다.

완료:

- [#51](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/51) 대사 데이터 분리 — 대본(`.dialogue`)과 공용 재생기
- [#52](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/52) GameState autoload — 호감도와 사건 플래그
- [#53](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/53) 평일 루프 최소판
- [#54](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/54) 주말 최소판 — 금요일 DM 약속, 주말 4칸, 은별 일반 데이트
- [#55](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/55) 엔딩 판정 최소판 — 해피/노멀/배드
- [#79](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/79) 세이브·로드 — 자동 저장, 저장 칸 3개, 일시정지 메뉴와 이어하기
- [#114](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/114) 설정 화면 — 배경음악·효과음 음량, 전체 화면
- [#115](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/115) 대사 편의 기능 — 스킵, 자동 넘김, 대화 기록
- [#116](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/116) 학생증 화면 — 학생 정보, 은별 관계 노트(호감도, 해피 엔딩 조건, 얻은 단서)

다음은 #56의 5단계 가운데 휴대폰 UI입니다. 그 뒤 은우·윤서, 동아리, 교내 장소 탐색, 행사·시험 같은 확장이 이어집니다.

관련 논의: 게임 시스템 설계 문서 [#20](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/20)(PR [#21](https://github.com/LouizXT/YoonGyu-s-Romance-Game/pull/21)), 대사 저장 방식 결정 [#22](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/22). 전체 목록은 [Issues](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues)에서 볼 수 있습니다.

## 기여 방식

자세한 규칙은 [`CLAUDE.md`](CLAUDE.md)를 따릅니다. 요약하면:

1. **이슈 먼저.** 기능·버그 수정·개선·리팩터링은 GitHub 이슈부터 만듭니다. 이슈에는 Summary, Motivation or Problem, Current/Expected Behavior, Scope, Acceptance Criteria, Verification Plan을 적습니다.
2. **이슈 하나에 브랜치 하나.** 이슈 번호를 넣어 `issue-<번호>-주제`, `fix-<번호>-주제`, `feat-<번호>-주제`처럼 짓습니다.
3. **커밋 메시지**에 이슈 번호를 넣습니다. 예: `fix: 씬 4 선택지에서 재생 중인 효과음도 BGM과 함께 페이드아웃 (#48)`
4. **검증 후 PR.** 바꾼 씬·스크립트를 Godot에서 직접 실행해 확인하고, 이슈 브랜치에서 `dev`로 PR을 엽니다. PR 본문에 `Closes #<번호>`, 요약, 실제로 확인한 검증 내용, 남은 위험을 적습니다.
5. `dev`에 머지한 뒤 같은 브랜치에서 `main`으로 PR을 열어 머지합니다.

줄바꿈은 LF, 들여쓰기는 탭입니다(`.editorconfig`).
