# 평일 루프 최소판 (#53)

월요일 등교부터 금요일 하교까지 시간대를 하나씩 진행하는 씬이다. 방안 B(#56)의 2단계이며, 공략 대상은 은별 한 명, 기간은 한 주다.

## 파일

| 파일 | 역할 |
|---|---|
| `scenes/weekday_loop.tscn`, `scripts/weekday_loop.gd` | 시간대 진행, 행동 메뉴, 구석 표시(요일·시간대·D-day) |
| `scripts/action_menu.gd` | 행동 메뉴(텍스트 버튼). #54 에서 주말 단계와 함께 쓰도록 분리 |
| `scripts/stage.gd` | 평일·주말·엔딩이 함께 쓰는 공통 동작 (JSON 읽기, 장면 재생, 페이드 인·아웃·씬 전환, #85) |
| `scenes/weekday_loop.tscn` 의 루트 `scene_music` | 평일 배경음악 (#87). 임시로 `씬3,6 BGM.mp3`. 곡을 바꾸려면 이 값을 바꾼다 |
| `data/weekday_schedule.json` | 요일 × 시간대별 일정 (고정 이벤트 또는 행동 목록) |
| `dialogue/weekday/events.dialogue` | 고정 이벤트 장면 (자리표시 대사) |
| `dialogue/weekday/actions.dialogue` | 행동 장면 (자리표시 대사) |
| `scripts/GameState.gd` | `day`, `time_slot` 상태 추가 |
| `scripts/dialogue_player.gd` | `embedded` 옵션 추가 (기본값 false, 기존 씬은 그대로) |

## 흐름

```
GameState 의 지금 시간(처음엔 월요일 등교)
  → 시간대 시작: 구석 표시 갱신
  → 일정이 event 면 그 장면 재생 / actions 면 메뉴에서 골라 그 장면 재생
  → 금요일 하교가 아니면 GameState.advance_time_slot() 후 반복
  → 금요일 하교가 끝나면 week_finished 시그널 → next_scene_path 로 이동
```

행동 장면은 루프 씬 안의 대사 재생기(`DialoguePlayer`, `embedded = true`)가 재생한다. 대본이 끝나면 씬을 바꾸지 않고 `finished` 시그널을 내고, 루프가 다음 시간대로 넘어간다.

입력은 기존 대화창과 같다. 대사는 마우스 클릭 또는 Enter로 넘기고, 메뉴는 버튼 클릭 또는 Enter로 고른다(위아래 화살표로 버튼 이동).

## 일정 데이터 (`data/weekday_schedule.json`)

- `days.<요일>.<시간대>` 에 둘 중 하나를 적는다.
  - `"event": {"dialogue": 대본 경로, "title": 제목}`: 메뉴 없이 바로 재생
  - `"actions": [ {"label": 버튼 문구, "dialogue": 대본 경로, "title": 제목}, ... ]`: 행동 메뉴
  - `"actions": "이름"`: `action_sets` 에 적어 둔 목록을 그대로 쓴다
- 요일 키: `mon` `tue` `wed` `thu` `fri`
- 시간대 키: `arrive`(등교) `class`(수업) `lunch`(점심) `after_school`(방과후) `leave`(하교)
- `d_day`: 구석에 표시할 행사 이름과 날짜(`GameState.day` 기준, 0 = 첫 주 월요일). 지금 값 "해솔제, 21일"은 설계 문서의 "3주"에 맞춘 임시값이다.

호감도는 대본 안에서만 바꾼다. 예: `do GameState.add_affection("eunbyeol", 3)`. 지금 수치는 모두 임시값이다.

## 주말 단계로 넘기는 지점 (#54)

- `scripts/weekday_loop.gd` 의 `WEEKEND_SCENE_PATH` 상수(= 씬의 `next_scene_path` 기본값)가 주말 단계 씬 경로다. 지금은 `scenes/weekend.tscn` 이다. 주말 단계는 [WEEKEND.md](WEEKEND.md) 참고.
- 월요일 등교부터 시작하면 루프가 `GameState.start_week()` 로 이번 주 시작 호감도를 기록한다. 일요일 밤 정리가 이 값과 비교해 이번 주 변화를 보여 준다.
- 넘어가기 직전에 `week_finished` 시그널이 나온다.
- 넘어갈 때 `GameState` 는 금요일 하교(`day = 4`, `time_slot = 4`)에 멈춰 있다. 주말 칸(토 오전 등)과 다음 주 월요일로 넘기는 일은 주말 단계가 맡는다. 다음 주 월요일은 `GameState.set_time(7, 0)` 이다.

## 테스트

```
godot --headless --path . --script tests/test_weekday_loop.gd   # 월~금 자동 진행
godot --headless --path . --script tests/test_game_state.gd     # GameState 단위 테스트
```

`test_weekday_loop.gd` 의 기대 호감도는 대본의 임시 수치를 따른다. 대본 수치나 일정을 바꾸면 테스트의 `CHOICES`, `EXPECTED_DELTAS`, `EXPECTED_FINAL_AFFECTION` 도 함께 바꾼다.

## 아직 없는 것 (이슈 #53 Non-goals)

교내 장소 지도, 동아리, 체력·시간 자원, 은우·윤서, 기존 Scene 1~11 재배치, 실제 대사.

## 본편과의 연결 (#55)

타이틀의 "게임 시작" → Scene 1 → … → Scene 11 → 이 평일 루프 → 주말 → 엔딩 → 타이틀로 이어진다. `scenes/scene11.tscn` 의 `next_scene_path` 가 `res://scenes/weekday_loop.tscn` 이다. 제작진 화면은 타이틀의 "제작진" 버튼으로 계속 볼 수 있다. 에디터에서 이 씬만 "현재 씬 실행"(F6)으로 열어도 `GameState` 가 시작될 때 은별 시작 호감도 30 이 들어 있다.

시작 호감도는 `GameState.INITIAL_AFFECTION`(은별 30, 설계 문서 값)이고, 새 게임은 `GameState.start_new_game()` 이 만든다. 평일 최선(+42)이면 72 라서 약속 기준 60 에 닿는다.
