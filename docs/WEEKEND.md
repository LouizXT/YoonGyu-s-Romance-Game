# 주말 최소판 (#54)

평일 루프(#53)의 금요일 하교 뒤에 이어지는 주말 단계다. 방안 B(#56)의 3단계이며, 공략 대상은 은별 한 명, 데이트는 은별 일반 데이트 1종이다. 설계는 #20 「주말 콘텐츠와 데이트」, 「DM 메신저」를 따른다.

## 파일

| 파일 | 역할 |
|---|---|
| `scenes/weekend.tscn`, `scripts/weekend.gd` | 금요일 밤 DM → 주말 4칸 → 일요일 밤 정리 → 다음 단계로 넘김 |
| `scenes/phone_dm.tscn`, `scripts/phone_dm.gd` | 휴대폰 DM 창 (재사용 부품, 어느 씬 위에나 올려 씀) |
| `scripts/action_menu.gd` | 행동 메뉴. 평일 루프와 함께 쓴다 |
| `scripts/stage.gd` | 평일·주말·엔딩이 함께 쓰는 공통 동작 (JSON 읽기, 장면 재생, 페이드 인·아웃·씬 전환, #85) |
| `scenes/weekend.tscn` 의 루트 `scene_music` | 주말 배경음악 (#87). 임시로 `씬1 BGM.mp3`. 곡을 바꾸려면 이 값을 바꾼다 |
| `data/weekend_schedule.json` | DM 대본, 약속 상대별 데이트 장면, 주말 칸 활동 목록 |
| `dialogue/weekend/dm_eunbyeol.dialogue` | 금요일 밤 은별 DM (자리표시 대사) |
| `dialogue/weekend/date_eunbyeol.dialogue` | 은별 일반 데이트 (자리표시 대사) |
| `dialogue/weekend/activities.dialogue` | 집에서 공부, 범서·승호와 놀기 (자리표시 대사) |
| `scenes/ending.tscn`, `scripts/ending.gd` | 엔딩 판정 씬 (#55, 자세한 내용은 `docs/ENDING.md`) |
| `scripts/GameState.gd` | 주말 시간대, 이번 주 시작 호감도, 약속 상태·약속 규칙 추가 |
| `scripts/dialogue_player.gd` | `extra_game_states` 추가 (기본값 비어 있음, 기존 씬은 그대로) |

`scenes/weekend_placeholder.tscn` 은 지웠다.

## 흐름

```
평일 루프 금요일 하교 (GameState day 4, time_slot 4)
  → 1. 금요일 밤 DM: 휴대폰 창에서 은별에게 주말 약속을 건다 (구석 표시 "금요일 · 밤")
  → 2. 주말 4칸: 토 오전 → 토 오후 → 일 오전 → 일 오후
        칸마다 메뉴에서 하나를 골라 그 장면을 재생한다
        (아직 하지 않은 약속이 있으면) 은별과 데이트 / 집에서 공부 / 범서·승호와 놀기
  → 3. 일요일 밤 정리 (GameState day 6, time_slot 2): 이번 주 호감도 변화와 주말 결과
  → "다음" 버튼 → weekend_finished 시그널 → next_scene_path 로 이동
```

장면은 주말 씬 안의 대사 재생기(`DialoguePlayer`, `embedded = true`)가 재생한다. 평일 루프와 같은 방식이다. 데이트 선택지는 이 재생기의 선택지 버튼으로 나온다. 버튼은 대본의 선택지 수만큼 만들어진다(#84).

입력은 기존 대화창과 같다. 대사는 마우스 클릭 또는 Enter, 메뉴·답장·닫기·다음 버튼은 클릭 또는 Enter(위아래 화살표로 이동).

## 주말 시간 (`GameState`)

- 토·일요일의 `time_slot` 은 `WEEKEND_SLOT_IDS` = `morning`(오전), `afternoon`(오후), `night`(밤)의 번호다. 평일은 그대로 `TIME_SLOT_IDS`(등교~하교).
- 주말 칸은 오전·오후 2칸 × 이틀 = 4칸이다. 밤은 고르는 칸이 아니라 일요일 밤 정리에 쓴다.
- 금요일 밤 DM 동안 `GameState` 는 금요일 하교에 그대로 있고, 구석 표시만 "금요일 · 밤"으로 바꾼다.
- `set_time()` 으로 월요일 등교가 되면 `start_week()` 가 이번 주 시작 호감도(`week_start_affection`)를 기록한다. 평일 루프도 월요일 등교에서 시작할 때 이 함수를 부른다. `get_week_affection_change(id)` 가 이번 주 변화량이다.

## 휴대폰 DM (`scenes/phone_dm.tscn`)

다른 씬에 인스턴스로 넣고 `open(대본, 제목, 상대 이름)` 을 부른 뒤 `finished` 를 기다린다. 창이 열리면 뒤 화면이 흐려지고 어두워진다.

```gdscript
phone_dm.open(load("res://dialogue/weekend/dm_eunbyeol.dialogue"), "friday_appointment", "은별")
await phone_dm.finished
```

대본(`.dialogue`)이 DM 창에 보이는 방식:

| 대본 | DM 창 |
|---|---|
| `주인공: …` | 오른쪽 내 말풍선. 상대가 읽기 전까지 옆에 "1" |
| `은별: …` (다른 화자) | "입력 중…"이 `typing_time`(1.2초) 동안 떴다가 사라진 뒤 왼쪽 상대 말풍선. 이때 내 말풍선의 "1"이 사라진다 |
| 화자 없는 줄 `(…)` | 가운데 회색 안내문. 괄호 안에 쌍점(`:`)을 쓰면 화자로 읽히므로 쓰지 않는다 |
| `- 선택지` | 답장 버튼(2~3개). 고른 문구가 내 말풍선으로 나간다 |
| `[#typing=초]` | 그 상대 대사의 "입력 중…" 시간. 0 이면 바로 나온다 |
| `[#read]` | 이 줄 전에 내 말풍선의 "1"을 지운다 (읽고 답 없음 등) |
| `do GameState.add_affection(...)` | 호감도 증감 |

대본이 끝나면 "닫기" 버튼이 나오고, 누르면 창이 닫힌다.

나중에(5단계) 다른 연락처나 상대가 먼저 보내는 DM을 붙일 때는 새 대본을 만들고 `open()` 에 다른 제목·상대 이름을 넘기면 된다. 메뉴(앨범·일정·학생증), 단톡방, 답장 속도 연출은 아직 없다.

## 약속 규칙 (`GameState`)

약속 성사 여부는 `GameState.get_appointment_result(id)` 한 곳에서 정한다. 설계 문서 값이다.

| 호감도 | 결과 | DM |
|---|---|---|
| 60 이상 (`APPOINTMENT_MIN_AFFECTION`) | `"accepted"` 성사 | 대본이 `GameState.set_appointment("eunbyeol")` 을 부른다 |
| 30~59 (`FRIEND_MIN_AFFECTION` 이상) | `"refused"` 친구 단계 거절 | 거절 대사 + 답장 버튼 |
| 0~29 | `"no_reply"` 읽고 답 없음 | 안내문만, 답장 버튼 없음 |

DM 대본은 약속을 건 직후 이 결과로만 분기한다. 답장 버튼의 호감도 변화는 결과가 정해진 뒤에 일어나므로 성사 여부에 영향을 주지 않는다.

약속 상태:

- `appointment`: 이번 주말 약속 상대 id (`""` = 없음). 한 주에 한 명이라 `set_appointment()` 는 이전 약속을 덮어쓴다.
- `appointment_done`: 약속한 데이트를 했는지. 주말 씬이 데이트를 고르는 순간 `mark_appointment_done()` 을 부른다. 그래서 데이트는 한 주말에 한 번만 메뉴에 나온다.
- `has_appointment(id)`, `has_pending_date()`, `clear_appointment()`, `appointment_changed(id, done)` 시그널.
- `reset()` / `to_dict()` / `from_dict()` 가 약속 상태와 이번 주 시작 호감도를 함께 다룬다. 예전 데이터는 약속 없음으로 읽는다.
- 다음 주로 넘어갈 때 약속을 지우는(`clear_appointment()`) 일은 여러 주 진행을 만들 때 붙인다.

## 주말 데이터 (`data/weekend_schedule.json`)

- `dm`: 금요일 밤 DM 대본 경로, 제목, 상대 이름
- `dates.<캐릭터 id>`: 그 캐릭터와 약속했을 때 메뉴 맨 앞에 나오는 데이트 (`label`, `dialogue`, `title`)
- `actions`: 주말 칸마다 늘 나오는 활동 목록

## 은별 일반 데이트 (`dialogue/weekend/date_eunbyeol.dialogue`)

장소 선택 → 대화 선택지 2번 → 결과. 장소는 설계 문서 예시인 주말 봉사·도서관(좋아하는 곳)과 오락실(싫어하는 곳)이다.

- 주말 씬의 `date_score` 를 대본이 `set date_score += 1` 로 쓴다 (데이트마다 0 에서 시작). 좋은 선택 +1, 나쁜 선택 -1.
- 결과: `date_score >= 2` 면 성공(호감도 +15), 아니면 실패. `GameState` 플래그 `date_result_eunbyeol` 에 `"success"` / `"fail"` 을 남긴다.
- 호감도 수치는 모두 임시값이다 (60 기준만 설계 문서 값).

## 일요일 밤 정리

`weekend.gd` 의 `build_summary_text()` 가 만든다.

- 은별 호감도 `이번 주 시작 → 지금 (변화량)`
- 주말 데이트: 상대와 결과(성공 / 어색하게 끝남 / 약속만 하고 만나지 않음) 또는 약속 없음
- 칸마다 한 일

## 다음 단계(엔딩 판정, #55)로 넘기는 지점

- `scripts/weekend.gd` 의 `NEXT_STAGE_SCENE_PATH` 상수(= 씬의 `next_scene_path` 기본값)가 다음 단계 씬 경로다. 엔딩 판정 씬 `scenes/ending.tscn` 이다 (#55, `docs/ENDING.md`).
- 정리 화면에서 "다음"을 누르면, 씬을 바꾸기 직전에 `weekend_finished` 시그널이 나온다.
- 넘어갈 때 `GameState` 는 일요일 밤(`day = 6`, `time_slot = 2`)에 멈춰 있다. 판정에 쓰는 값: `get_affection("eunbyeol")`, `appointment` / `appointment_done`, 플래그 `date_result_eunbyeol`.

## 테스트

```
godot --headless --path . --script tests/test_weekend.gd       # 약속 규칙, DM, 주말 자동 진행
godot --headless --path . --script tests/test_weekday_loop.gd  # 월~금 자동 진행 (주말 씬 도착까지)
godot --headless --path . --script tests/test_game_state.gd    # GameState 단위 테스트
```

`test_weekend.gd` 는 다음을 확인한다.

- 호감도 0/29/30/59/60/80/100 에서 `get_appointment_result()` 결과
- 호감도 0/30/59/60/80 에서 DM 창을 실제로 재생: 약속 성사 여부, "입력 중…" 표시, 답장 버튼 수, 거절·답 없음 대사
- 약속 있음(이번 주 시작 40, 금요일 62): DM → 토 오전 데이트(첫 메뉴에만 데이트) → 나머지 칸 → 일요일 밤 정리 "40 → 90 (+50)", 데이트 성공 → 엔딩 판정 씬 도착
- 약속 없음(호감도 30): 4칸 모두 메뉴에 데이트가 없음, 정리 "30 → 30 (+0)", 약속 없음

대본 수치를 바꾸면 테스트의 기대 호감도도 함께 바꾼다.

## 아직 없는 것 (이슈 #54 Non-goals)

휴대폰의 앨범·일정·학생증 메뉴, 단톡방, 상대가 먼저 보내는 DM, 답장 속도 연출, 특별 데이트(80+), 우연한 만남(30+), 두 명 약속 겹침, 성장 활동, 용돈·체력. 실제 대사와 배경·소리도 아직 없다(배경은 `윤규 방 사진.png` 임시). 에디터에서 `scenes/weekend.tscn` 을 열고 F6으로 실행할 수 있고, 평일 루프(`scenes/weekday_loop.tscn`)를 실행하면 금요일 뒤에 이어진다.
