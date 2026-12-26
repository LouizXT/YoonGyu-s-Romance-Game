# 엔딩 판정 최소판 (#55)

주말(#54)의 일요일 밤 정리 뒤에 이어지는 마지막 단계다. 방안 B(#56)의 4단계이며, 이것으로 첫 플레이 가능 빌드(은별 1명 · 1주)가 완성된다. 설계는 #20 「해피엔딩 클리어 장치 — 1. 엔딩 조건, 3. 단서 수집과 결정적 순간」을 따른다. 수치와 대사는 모두 임시값·자리표시다.

## 파일

| 파일 | 역할 |
|---|---|
| `scenes/ending.tscn`, `scripts/ending.gd` | 결정적 순간 → 판정 → 엔딩 장면 → 엔딩 카드 → 타이틀 |
| `scripts/stage.gd` | 평일·주말·엔딩이 함께 쓰는 공통 동작 (JSON 읽기, 장면 재생, 페이드 인·아웃·씬 전환, #85) |
| `scenes/ending.tscn` 의 루트 `scene_music` | 엔딩 배경음악 (#87). 임시로 `프롤로그 BGM.mp3`. 곡을 바꾸려면 이 값을 바꾼다 |
| `data/ending_rules.json` | 판정 규칙: 기준 호감도, 단서 목록, 대본·제목, 엔딩 이름, 배드 힌트 문구, 학생증 관계 노트 문구(`name`·`note`) |
| `dialogue/ending/moment_eunbyeol.dialogue` | 은별 결정적 순간 (자리표시 대사) |
| `dialogue/ending/endings_eunbyeol.dialogue` | 엔딩 3종 `happy` / `normal` / `bad` (자리표시 대사) |
| `dialogue/weekend/activities.dialogue` | `friends` 장면에서 단서 `clue_eunbyeol_volunteer` 를 얻는다 |
| `scripts/dialogue_player.gd`, `scripts/choice_button.gd` | 잠긴 선택지(`[#show_locked]`) 표시 |
| `scripts/GameState.gd` | 시작 호감도 `INITIAL_AFFECTION`, `start_new_game()` |

## 흐름

```
(Scene 11) → 평일 루프 → 주말(금요일 밤 DM → 주말 4칸 → 일요일 밤 정리)
  → 1. 결정적 순간: 선택지 3개. 단서가 있으면 1번이 열리고, 없으면 회색으로 잠긴 채 보인다
  → 2. 판정 (ending.gd 의 judge → decide)
  → 3. 엔딩 장면 (happy / normal / bad)
  → 4. 엔딩 카드: 엔딩 이름, 은별 최종 호감도, 배드면 "어디서 갈렸는지" 힌트 한 줄 + "타이틀로" 버튼
  → GameState.start_new_game() → 타이틀
```

본편과 이어지는 지점:

- 타이틀의 "게임 시작" 버튼(`scripts/button.gd`)이 `GameState.start_new_game()` 을 불러 새 게임 상태로 시작한다.
- `scenes/scene11.tscn` 의 `next_scene_path` 가 `res://scenes/weekday_loop.tscn` 이다. 제작진은 타이틀의 "제작진" 버튼으로 계속 볼 수 있다.
- 주말의 `NEXT_STAGE_SCENE_PATH`(= `weekend.gd`) 가 `res://scenes/ending.tscn` 이다.

## 시작 호감도

`GameState.INITIAL_AFFECTION = {EUNBYEOL: 30}` (설계 문서 값). 이전에는 0 이라 평일 최선(+42)으로도 약속 기준 60 에 닿지 못했다.

- `start_new_game()`: `reset()` 으로 모두 비운 뒤 시작 호감도를 넣고 `start_week()` 를 부른다. 타이틀 게임 시작과 엔딩 뒤 타이틀 복귀 때 쓴다.
- `GameState._ready()` 도 `start_new_game()` 을 부른다. 타이틀을 거치지 않고 씬만 실행(F6)해도 시작 호감도가 들어 있다.
- `reset()` 은 시작 호감도를 넣지 않고 모두 비우는 함수 그대로다.

## 판정 규칙 (`data/ending_rules.json`)

판정은 `ending.gd` 의 `decide()` 한 함수에서만 한다. 수치는 임시값이다.

| 조건 | 엔딩 |
|---|---|
| 호감도가 `min_affection`(85) 미만 | 배드 |
| 85 이상 + `clues` 단서 플래그를 모두 가짐 + 결정적 순간에서 열린 선택지를 고름 | 해피 |
| 85 이상이지만 위 해피 조건을 채우지 못함 | 노멀 |

- 단서 플래그: `clue_eunbyeol_volunteer`. 주말 칸에서 "범서·승호와 놀기"(`activities.dialogue` 의 `friends`)를 하면 얻는다. 승호가 은별이 주말마다 봉사 다닌다고 말하는 장면이다. 처음 얻을 때만 안내문이 나온다.
- 열린 선택지를 골랐는지는 플래그 `moment_eunbyeol_opened`(`choice_flag`)로 본다. 결정적 순간 대본의 1번 선택지가 남긴다.
- 은별이 사라졌던 이유 같은 실제 단서 내용과 결정적 순간의 정답은 작가진이 정한다. 지금은 자리표시다.

### 배드 힌트

배드 엔딩 카드에 한 줄이 나온다. 위에서부터 처음 맞는 것이다.

| 키 | 조건 |
|---|---|
| `no_appointment` | 은별과 주말 약속이 없음 |
| `appointment_skipped` | 약속은 했지만 데이트를 하지 않음 |
| `date_failed` | 데이트 결과 플래그 `date_result_eunbyeol` 이 `fail` |
| `low_affection` | 그 밖 (데이트까지 했지만 호감도 부족) |

### 관계 노트 (`name`, `note`, #116)

학생증 화면(`scripts/student_card.gd`)의 관계 노트가 읽는 키다. 판정(`decide()`·`judge()`)은 읽지 않는다. `ending.gd` 는 고치지 않았다.

- `name`: 노트에 보일 이름.
- `note`: 조건 목록. `note` 가 있는 캐릭터만 학생증에 나오므로, 다른 캐릭터는 데이터만 더하면 늘어난다. 값 계산은 `scripts/relation_note.gd` 의 `build(id, rule)`.

| `kind` | 이룸 | 놓침 | 문구 |
|---|---|---|---|
| `date` | `date_result_<id>` = `success` | 같은 플래그 = `fail` | `text`. `{appointment_min}` 은 `GameState.APPOINTMENT_MIN_AFFECTION` |
| `affection` | 호감도 ≥ `min_affection` | 없음 | `text`. `{min_affection}` 은 `min_affection` |
| `clue` | `clues[index]` 플래그가 있음 | 없음 | 모를 때 `hidden`, 알 때 `shown` |
| `moment` | `choice_flag` 가 true | 없음 | 전 `hidden`, 후 `shown` |

- 기준 호감도(85)·단서 플래그·결정적 순간 플래그는 `note` 에 다시 적지 않고 `min_affection`, `clues`, `choice_flag` 를 읽는다. 값을 바꾸면 노트와 판정이 함께 바뀐다. 약속 기준(60)은 `GameState` 상수를 쓴다.
- 얻지 않은 단서·결정적 순간은 `hidden` 문구("???")만 화면에 올라간다. `shown` 문구는 얻은 뒤에만 노드에 들어간다.
- 모든 조건을 이룬 상태는 `judge()` 의 happy 와 같다(`tests/test_student_card.gd` 가 확인).
- 관계 단계는 호감도 0~29 아는 사이, 30~59 친구, 60~79 썸, 80 이상 특별한 사이(설계 문서 「호감도 단계」).
- 문구는 임시값이고, 학생증의 반·번호·동아리와 실제 단서 내용은 작가진이 정한다. 학생 정보는 `data/student_card.json`.

## 잠긴 선택지

대본의 선택지 기본 동작은 그대로다. 조건 `[if ...]` 이 맞지 않으면 숨는다. 선택지에 `[#show_locked]` 태그를 붙이면 조건이 맞지 않을 때 숨기지 않고 회색으로 잠가 보여 준다.

```
- 선택지 문구 [#show_locked] [if GameState.has_flag("clue_eunbyeol_volunteer")]
```

- **태그를 조건보다 앞에 쓴다.** Dialogue Manager 3.10.5 는 `[if ` 부터 줄 끝의 마지막 `]` 까지를 조건식으로 읽으므로, 조건이 앞에 오면 뒤의 태그까지 조건식이 된다.
- 잠긴 버튼은 `disabled` 이고 글씨·번호가 회색이며, 마우스를 올려도 분홍 선이 나오지 않는다. 눌러도 진행되지 않는다. `_on_choice_pressed` 에서도 `is_allowed` 가 아니면 무시한다.
- 버튼은 재사용되므로 `dialogue_player.gd` 가 선택지를 띄울 때마다 `choice_button.gd` 의 `set_locked()` 로 잠김을 새로 정한다. 행동 메뉴(`action_menu.gd`)의 버튼은 잠그지 않으므로 모습이 그대로다.

## 테스트

```
godot --headless --path . --script tests/test_ending.gd      # 판정 경계, 힌트 4가지, 단서, 잠금, 엔딩 씬 4번 진행
godot --headless --path . --script tests/test_student_card.gd # 학생증 관계 노트 값, 판정과의 일치, 화면, 일시정지 메뉴
godot --headless --path . --script tests/test_full_loop.gd   # 타이틀 → Scene 1, Scene 11 → … → 엔딩 → 타이틀, 해피/노멀/배드 3경로
```

`test_full_loop.gd` 는 호감도를 직접 넣지 않고 선택만으로 세 엔딩이 나오는지 확인한다. 기대 호감도(해피·노멀 100, 배드 35)는 대본의 임시 수치를 따르므로, 대본 수치를 바꾸면 테스트의 `PATHS` 도 함께 바꾼다.

## 아직 없는 것 (이슈 #55 Non-goals)

기한(마감) 시스템(관계 노트와 학생증 화면은 #116), 여러 주 진행, 은우·윤서 루트, 실제 대사와 실제 단서 내용.
