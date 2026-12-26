# 세이브·로드 (#79)

진행 상황을 저장하고 이어서 할 수 있다. 자동 저장 1칸, 직접 저장 3칸, 게임 중 일시정지 메뉴(ESC), 타이틀의 "이어하기".

## 한눈에

| 조각 | 파일 | 하는 일 |
| --- | --- | --- |
| `SaveManager` (autoload) | `scripts/SaveManager.gd` | 체크포인트 보관, 저장·불러오기, 파일 검증 |
| `PauseMenu` (autoload) | `scenes/pause_menu.tscn`, `scripts/pause_menu.gd` | ESC 메뉴, 저장 칸 화면·설정 화면·학생증 화면·확인 창의 주인 |
| 저장 칸 화면 | `scenes/save_slots.tscn`, `scripts/save_slots.gd` | 타이틀(불러오기)과 메뉴(저장·불러오기)가 함께 씀 |
| 확인 창 | `scenes/confirm_dialog.tscn`, `scripts/confirm_dialog.gd` | `PauseMenu.confirm()` |
| 포커스 도우미 | `scripts/menu_focus.gd` | 키보드 포커스가 메뉴 밖으로 새지 않게 함 |

## 체크포인트

장면 도중의 `GameState`를 그대로 저장하면, 불러와서 장면을 다시 볼 때 호감도가 두 번 오른다. 그래서 **각 시간대·씬이 시작될 때 상태를 복사해 두고(`mark_checkpoint`), 저장은 언제 하든 그 체크포인트를 쓴다.** 체크포인트의 상태는 `GameState.to_dict()`의 깊은 복사라 이후 `GameState`가 바뀌어도 변하지 않는다.

| 곳 | 체크포인트 시점 | 자동 저장 | 위치 문구 |
| --- | --- | --- | --- |
| 본편 씬 (`dialogue_player.gd`, `embedded = false`) | 씬 시작 (시작 제목 포함) | 매번 | `본편 4-1` |
| 평일 루프 (`weekday_loop.gd`) | 시간대마다 메뉴·장면을 띄우기 전 | 하루의 첫 시간대(등교) | `화요일 점심` |
| 주말 (`weekend.gd`) | 금요일 밤 DM 전, 주말 칸마다 메뉴 전, 일요일 밤 정리 전 | 금요일 밤, 토·일 오전, 일요일 밤 | `금요일 밤 DM`, `토요일 오전` … |
| 엔딩 (`ending.gd`) | 결정적 순간 전 | 매번 | `엔딩 · 결정적 순간` |

타이틀·제작진·인트로·프롤로그는 `SaveManager.clear_checkpoint()`를 불러 체크포인트를 비운다. 체크포인트가 없으면 ESC 메뉴가 열리지 않는다.

### 새 씬에 붙이는 법

씬이 시작할 때 한 번 부른다.

```gdscript
SaveManager.mark_checkpoint(scene_file_path, "화면에 보일 위치", progress, start_title, auto_save)
```

- `scene_file_path`: 불러오면 열 씬 (`res://scenes/` 아래 `.tscn`).
- `progress`: 씬이 이어 하려면 필요한 정보 (주말은 `{"phase", "slot", "activity_log"}`). 없으면 `{}`. 불러오면 씬이 `_ready`에서 `SaveManager.take_progress(scene_file_path)`로 받는다. 한 번 받으면 비워지고, 불러오기가 아닌 일반 진행에서는 항상 비어 있다.
- **자식 노드의 `_ready`가 루트보다 먼저 실행된다.** 본편 씬은 루트 스크립트(`scene_music.gd`)가 음악을 틀고 `dialogue_player`는 그 자식이다. 그래서 `dialogue_player`는 `current_scene`이 아니라 `owner.scene_file_path`로 씬 경로를 얻는다. 대화창 노드 묶음은 `scenes/dialogue_player.tscn` 인스턴스(#84)이고 스크립트는 그 루트에 붙어 있으므로, 재생기 노드의 `owner`는 바깥 본편 씬의 루트다(그 자식의 `owner`는 공용 씬이라 쓸 수 없다). 체크포인트의 음악은 그 시점에 나오던 음악(이전 씬 것)이고, 씬이 자기 음악을 틀면 덮어쓴다.
- 시작 제목처럼 "한 번 쓰면 비워지는" 값(`SoundManager.next_start_title`)은 체크포인트를 남기는 시점에 먼저 꺼내 저장한다.
- 게임 진행 스크립트의 대기는 `get_tree().create_timer(초, false)`로 쓴다. 기본값(`process_always = true`)은 일시정지 중에도 흘러서 메뉴가 열린 동안 게임이 진행된다.

## 저장 파일

위치 `user://saves/<칸 id>.json`. 칸 id는 `auto`, `slot_1`~`slot_3`. 폴더는 `SaveManager.save_dir`로 바꿀 수 있다(테스트용).

```json
{ "version": 1, "saved_at": "2026-12-22 14:05", "checkpoint": { …Godot JSON 변환… } }
```

- `checkpoint`는 `JSON.from_native()`로 변환한 값이다. 플래그의 정수·실수·불리언 타입이 그대로 돌아온다(일반 JSON은 숫자를 모두 실수로 읽는다). 사람이 읽기는 불편하다.
- 체크포인트 내용: `scene`, `label`, `state`(`GameState.to_dict()`), `progress`, `start_title`, `music`(재생 중이던 BGM 리소스 경로).
- **버전은 변환 바깥에 둔다.** 더 새로운 버전(`version` > 1)의 파일은 내용을 해석하지 않고 "더 새로운 버전"으로 표시만 한다. 형식을 바꾸면 `FORMAT_VERSION`을 올린다.
- 쓰기는 임시 파일(`.tmp`)에 다 쓴 뒤 이름을 바꾼다. 실패하면 원래 파일이 남고, 직접 저장이면 화면에 알린다.

### 읽기 검증

다음 중 하나면 그 칸은 불러올 수 없다(`broken`/`newer`). 게임은 멈추지 않고, 화면의 그 칸만 "불러올 수 없음"으로 표시된다. **검증이 모두 끝난 뒤에만** `GameState`·음악·씬을 바꾼다.

JSON 오류, 버전 없음/더 새로운 버전, 필수 항목(`scene`, `label`, `state`, `progress`, `start_title`, `music`) 누락·형식 오류, 씬이 `res://scenes/` 밖이거나 `..`가 들어 있거나 없는 파일, 상태의 날짜·시간대·호감도·플래그 형식 오류, `progress` 형식 오류.

## 불러오기

`SaveManager.load_from_slot(id)`: 일시정지 해제 → `GameState.from_dict()` → 남은 효과음 정리·볼륨 기본값·음악 복원(`SoundManager.reset_audio`) → `next_start_title`을 저장된 값으로 덮어씀 → 진행 정보 전달 → 화면을 검게 덮고 씬 전환(`SoundManager.change_scene_instant`).

- **볼륨:** Scene 4 선택지는 BGM 볼륨을 0으로 줄인다(`choice_audio_fade`). 불러오기와 "타이틀로"는 볼륨을 기본값(0.5)으로 되돌려, 음악이 안 들리는 일이 없게 한다.
- **`next_start_title`:** 불러오기 직전에 남아 있던 값이 다른 씬에 새지 않도록, 불러오면 저장된 값으로 덮어쓴다.
- **페이드 중 불러오기:** `change_scene_with_fade`는 트윈 하나로 이어져 있고, 불러오기·타이틀로 가기는 `SoundManager.cancel_scene_change()`로 그것을 멈춘다. 씬이 두 번 바뀌거나 화면이 검게 남지 않는다.
- 불러오면 자동 저장도 그 씬의 시작 시점으로 갱신된다(씬이 시작하면서 자동 저장하므로). 더 진행한 자동 저장을 보존하려면 불러오기 전에 직접 저장 칸에 저장해 둔다.

### 이어서 시작하기

- 평일: `GameState`의 날짜·시간대에서 시작한다. 월요일 등교의 `start_week()`는 같은 호감도로 같은 값을 다시 쓰므로 망가지지 않는다.
- 주말: `progress`의 단계(`friday_dm` / `slots`의 칸 번호 / `sunday_night`)로 건너뛰고 `activity_log`를 복원한다. DM은 `friday_dm`일 때만 나온다. `progress`가 없으면 처음처럼 DM부터.
- 본편·엔딩: 씬 처음부터.

## 일시정지 메뉴

ESC(`ui_cancel`)로 열고 닫는다. 게임이 멈춘다(`get_tree().paused`). `PauseMenu`는 `process_mode = ALWAYS`이고, 배경음악 플레이어도 계속 흐른다.

- 씬 전환 페이드 중에는 열리지 않는다(`open_menu()`가 `SoundManager.is_changing_scene()`을 확인). 페이드 레이어가 메뉴보다 위라 열면 검은 화면 아래에서 게임만 멈추기 때문이다.
- 타이틀을 떠나는 중(게임 시작·제작진을 누른 뒤)에는 "이어하기"가 동작하지 않고, 확인 창·저장 칸 화면이 떠 있는 동안 뒤의 타이틀 버튼도 동작하지 않는다.
- 메뉴를 닫는 클릭·Enter는 뒤의 대사를 넘기지 않는다. 메뉴가 열린 동안 게임 노드는 일시정지라 입력을 받지 않기 때문이다.
- 저장 칸 화면: 칸마다 이름, 위치, 은별 호감도, 저장 시각. 빈 칸·깨진 칸·더 새로운 버전은 따로 표시하고 불러오기에서 고를 수 없다. 자동 칸에는 직접 저장할 수 없다.
- 덮어쓰기 확인 창은 그 칸의 기존 저장 내용(위치 · 은별 호감도 · 저장 시각, 호감도는 지금 값이 아니라 저장된 값)을 함께 보여 준다. 손상된 칸·더 새로운 버전의 칸은 "불러올 수 없음 · 사유"를 보여 준다. 저장 시각이 비어 있으면 그 부분을 뺀다.
- 확인을 받는 경우: 이미 있는 칸에 덮어쓰기, 게임 도중 불러오기, 타이틀로 가기, 자동 저장이 있는데 새로 시작하기(타이틀의 "게임 시작").
- 학생증(#116): 메뉴의 "학생증"(계속하기 바로 아래)이 학생증 화면(`scenes/student_card.tscn`)을 연다. 왼쪽은 학생 정보, 오른쪽은 은별 관계 노트(호감도, 관계 단계, 해피 엔딩 조건, 얻은 단서)다. `GameState`와 체크포인트는 읽기만 하고, 열 때마다 새로 그린다. ESC와 "돌아가기"는 메뉴로 돌아간다. 자세한 내용은 `docs/ENDING.md`의 「관계 노트」.
- 설정(#114): 메뉴의 "설정"(불러오기와 타이틀로 사이)과 타이틀의 "설정"이 같은 설정 화면(`scenes/settings_panel.tscn`)을 연다. 배경음악·효과음 음량(0~100, 5 단위)과 전체 화면이 있고, 바꾸는 즉시 `Settings` autoload가 적용하고 `user://settings.cfg`에 저장한다. 설정은 저장 칸과 별개라 칸을 불러와도 바뀌지 않는다. ESC와 "돌아가기"는 게임 중이면 메뉴로, 타이틀에서 열었으면 타이틀로 돌아간다.
- 키보드: 위아래 + Enter, ESC로 한 단계 뒤로. 포커스는 메뉴 밖으로 나가지 않는다(`MenuFocus.ring`). 확인 창의 기본 포커스는 취소다.

## 테스트

`tests/test_save.gd` (헤드리스, 설정 화면은 `tests/test_settings.gd`). 씬을 여는 테스트는 모두 `tests/save_sandbox.gd`로 저장 폴더를 `user://test_saves_*`로 바꿔 쓰고 끝나면 지운다.

```bash
godot --headless --path . --script tests/test_save.gd
```

## 하지 않는 것

대사 한 줄 단위 저장, 저장 화면 미리보기 그림, 클라우드 저장, 저장 삭제. (대화 기록과 스킵·자동 상태는 `DialogueControl`이 메모리에만 들고 있고 저장 파일에 넣지 않는다. 불러오면 비운다, #115)
