# 대사 저장 방식 비교 — Scene 1·4 시험 이식 (#22)

작성일: 2026-11-22 · Godot 4.6.2 · PR #47 리뷰 반영판

Scene 1(대사 5줄)과 **Scene 4(대사 24줄 + 선택지 + 분기 8줄/5줄)**를 **Dialogue Manager**와 **Dialogic 2**로 각각 옮겨, 원본과 같은 조건에서 돌려 비교했다. 두 방식 모두 대사, 선택지, 조건 분기, 변수 기록까지 원본과 같게 동작했다. 결정을 가르는 것은 기능 차이가 아니라 **"화면과 데이터를 누가 갖는가"**와 **"편의 기능을 직접 만들지, 화면을 다시 만들지"**이다.

## 비교한 후보와 뺀 후보

#22의 후보는 세 가지였다. 이 중 둘을 플러그인으로 시험했고, 하나는 빼고 하나는 대체됐다.

| 후보 | 처리 | 이유 |
| --- | --- | --- |
| Dialogue Manager | 시험 | 텍스트 대본 + 우리 재생기 구조 |
| Dialogic 2 | 시험 | 미연시 기능을 모두 갖춘 올인원 |
| JSON/CSV + 자체 엔진 | **Dialogue Manager로 대체** | Dialogue Manager가 사실상 "텍스트 파일 + 우리 재생기" 구조다. 자체 엔진을 만들면 선택지·조건·변수 호출 파서, 문법 오류 검사, 줄 ID 고정(세이브용), 번역 추출을 직접 만들어야 하는데, Dialogue Manager가 이것을 이미 갖고 있다. |
| Godot Resource (.tres) | **제외** | 대사 수백 줄과 분기를 인스펙터에서 편집하기 어렵고, 작가진이 원고처럼 읽고 쓸 수 없다. |

## 이식한 버전

| 항목 | Dialogue Manager | Dialogic 2 |
| --- | --- | --- |
| 플러그인 버전 | **v3.10.5** (아래 "버전" 참고) | 2.0 Alpha 20 (Godot 4.5 이상, 4.6 권장) |
| 대사 파일 | `scene1.dialogue` 10줄, `scene4.dialogue` 48줄 | `scene1.dtl` 10줄, `scene4.dtl` 47줄 + 캐릭터 파일 6개 |
| 재생 코드 | `dm_player.gd` 192줄 하나를 **두 씬이 같이 씀** (선택지, 효과음 태그 포함) | `dialogic_player.gd` 32줄 하나를 두 씬이 같이 씀 (시작·종료만) |
| 씬 파일 | 기존 `scene1.tscn`, `scene4.tscn` 의 노드를 그대로 쓰고 스크립트만 교체 | 노드 하나짜리 씬. 화면은 Dialogic이 만듦 |
| 플러그인 크기 | 약 120개 파일, 810KB | 962개 파일, 9.4MB |

참고로 원본은 Scene 1이 157줄, Scene 4가 세 파일 542줄(`scene4 dialogue.gd` + `scene4-1 dialogue.gd` + `stage4-2 dialogue.gd`)이고, 대사와 재생 코드가 섞인 채 씬마다 복사되어 있다.

### 대사 파일 비교 (Scene 4 선택지 부분)

Dialogue Manager (`scene4.dialogue`):

```
윤규: 범서 형님 개나이스!!! [#sfx=nice]
윤규: 좋아 봉사 동아리나 댄스부 중에 하나라... 은별이는 어디로 갈까?
- 춤 잘추는게 최고야! 댄스부를 선택한다.
	do set_choice("club_guess", "dance")
- 마음이 넓어야지! 봉사 동아리를 선택한다.
	do set_choice("club_guess", "volunteer")

if get_choice("club_guess") == "dance"
	윤규: 그래 은별이는 댄스부에 갈 것 같아.
	...
else
	윤규: 뭔가 은별이라면 봉사 동아리에 들어올 것 같아.
	...
```

Dialogic (`scene4.dtl`):

```
audio "res://미연시 게임 자료/배경음악, 효과음/씬4 효과음.mp3" [volume="-10.0"]
yungyu: 범서 형님 개나이스!!!
yungyu: 좋아 봉사 동아리나 댄스부 중에 하나라... 은별이는 어디로 갈까?
- 춤 잘추는게 최고야! 댄스부를 선택한다.
	set {club_guess} = "dance"
- 마음이 넓어야지! 봉사 동아리를 선택한다.
	set {club_guess} = "volunteer"
if {club_guess} == "dance":
	yungyu: 그래 은별이는 댄스부에 갈 것 같아.
	...
else:
	yungyu: 뭔가 은별이라면 봉사 동아리에 들어올 것 같아.
	...
```

- 선택지와 분기 문법은 거의 같다.
- 차이는 **변수가 어디에 사는가**다.
    - Dialogue Manager의 `do set_choice()`, `if get_choice()` 는 **우리 GDScript 함수를 부른다.** 그래서 값이 우리 쪽(나중에 GameState)에 있다.
    - Dialogic의 `{club_guess}` 는 **Dialogic 안의 변수**이고, `project.godot` 에 미리 선언해야 한다.
- 원본은 선택하면 `scene4-1`/`scene4-2` 씬으로 넘어가지만, 두 버전 모두 한 대본 안에서 분기했다. 선택 결과를 변수에 남기는 것까지 확인하려고 "선택 → 변수 기록 → 그 변수로 조건 분기" 순서로 만들었다.

## 동작 검증

임시 검증 씬(커밋하지 않음)으로 0.5초마다 넘김 입력을 넣고, 선택지가 뜨면 1번 또는 2번을 골라 끝까지 돌렸다. 원본 Scene 4도 같은 방식으로 돌려 기준으로 삼았다.

| 경우 | 원본 | Dialogue Manager | Dialogic 2 |
| --- | --- | --- | --- |
| Scene 1 | 5줄 → Scene 2 | 5줄 → Scene 2, `scene1_done` 기록 | 5줄 → Scene 2, `{scene1_done}` = true |
| Scene 4, 선택 1 (댄스부) | 32줄 → Scene 5 | 32줄 → Scene 5, `club_guess` = dance | 32줄 → Scene 5, `{club_guess}` = dance |
| Scene 4, 선택 2 (봉사) | 29줄 → Scene 5 | 29줄 → Scene 5, `club_guess` = volunteer | 29줄 → Scene 5, `{club_guess}` = volunteer |
| 대사·화자 원문 일치 | 기준 | ✅ 6가지 경우 모두 원본 배열과 한 글자도 다르지 않음 | ✅ 6가지 경우 모두 일치 |
| `SCRIPT ERROR` | 없음 | 없음 | 없음 |

### 화면 비교 (1280×720 창)

| | 원본 | Dialogue Manager | Dialogic 2 (기본 스타일) |
| --- | --- | --- | --- |
| Scene 1 첫 대사 | ![](poc-22/scene1_orig.png) | ![](poc-22/scene1_dm.png) | ![](poc-22/scene1_dlg.png) |
| Scene 4 선택지 | ![](poc-22/scene4_choice_orig.png) | ![](poc-22/scene4_choice_dm.png) | ![](poc-22/scene4_choice_dlg.png) |

- **Dialogue Manager 캡처는 두 장면 모두 원본과 바이트까지 동일하다.** 기존 대화창, 폰트, 선택지 버튼을 그대로 쓴다.
- Dialogic은 자체 기본 스타일로 그린다. 작은 검은 대화창, 기본 글꼴, 작은 선택지 버튼이 나오고, 질문 대사가 선택지와 함께 화면에 남는다.

### 검증하면서 알게 된 것

- **Dialogic 선택지와 넘김 키.** Dialogic은 선택지가 뜨면 1번에 포커스를 두고, 넘김 키(Enter/Space/X)가 포커스된 선택지를 바로 고른다. 대사를 넘기려고 키를 연타하던 플레이어가 의도치 않게 1번을 고를 수 있다. 첫 검증에서 실제로 2번을 고르기 전에 1번이 선택됐다. Dialogic 설정의 선택지 표시 지연으로 완화할 수 있다. Dialogue Manager 재생기는 선택지 중에는 넘김 입력을 무시한다.
- **플러그인이 `project.godot` 을 다시 쓴다.** import나 에디터 실행 때마다 플러그인이 `ProjectSettings.save()` 를 부른다. 이때 기본값과 같은 `window/stretch/aspect="keep"` 줄이 지워진다(동작은 같다). Dialogue Manager는 `.dialogue` 파일을 `[internationalization]` 번역 목록에 자동으로 추가한다. 첫 PR에서 aspect 줄이 사라진 것도 이 때문이다. 플러그인을 채택하면 이런 자동 변경이 PR마다 섞일 수 있으니 리뷰 때 걸러야 한다.
- **원본 Scene 4의 기존 버그.** 원본 Scene 4는 선택지에서 `SoundManager.set_bgm_volume(0.0, 2.0)` 을 부른다. 0의 데시벨 값(-inf)으로 트윈하면서 `Volume can't be set to NaN` 에러가 한 번 실행에 100번 넘게 난다. 이식 버전에는 이 BGM 페이드를 넣지 않았다. 별도 이슈로 고칠 일이다.

## 버전

- Dialogue Manager **v3.10.5**로 올려서 시험했다(PR 리뷰 지적 반영).
    - v3.10.5의 릴리스 제목은 "for Godot 4.7"이고, 저장소의 개발용 `project.godot` 도 4.7로 올라가 있다. 그래서 4.6에서 되는지 직접 확인했다.
    - Godot 4.6.2에서 import 에러가 없었고, 위 검증 6가지가 모두 v3.10.5로 통과했다.
    - 에디터 화면 스크립트 2개(`code_edit.gd`, `main_view.gd`)는 `--check-only` 단독 검사에서 에러가 나지만, v3.10.4에서도 똑같이 난다. 자기 씬을 서로 불러오는 구조 때문에 단독 검사에서만 나는 것이다.
- 채택한다면 **v3.10.5로 고정**하고, 에디터에서 대사 편집 화면이 열리는지 사람이 한 번 확인한다(이번에는 헤드리스로만 확인).
- v4.x는 Godot 4.7이 필요하다. 엔진을 4.7로 올릴 때 함께 올린다.

## 결정을 가르는 비용 (추정)

두 방식은 "무엇을 직접 만드느냐"가 정반대다. 아래는 이번 이식을 바탕으로 한 대략적인 규모이고, 1인 기준 추정치다.

### Dialogue Manager를 고르면 직접 만들 것

| 기능 | 만드는 방법 | 규모 (추정) |
| --- | --- | --- |
| 선택지·조건·연출 태그 | **이번에 이미 만듦** (`dm_player.gd`) | 완료 |
| 백로그 | 보여 준 줄을 배열에 쌓고 스크롤 패널로 표시 | 100줄 + UI 씬, 0.5~1일 |
| 자동 넘김 | 타이핑이 끝나면 일정 시간 뒤 다음 줄 | 20~30줄, 반나절 미만 |
| 스킵 (읽은 대사만) | 줄 ID로 읽음 여부를 기록하고 빠르게 넘김 | 40~60줄, 반나절 |
| 세이브·로드 | GameState(호감도·플래그) + 현재 대본과 줄 ID를 JSON으로 저장. Dialogue Manager의 "고정 줄 ID" 기능으로 대본을 고쳐도 위치가 유지되게 함 | 120~150줄 + 슬롯 UI, 1~2일 |
| 캐릭터 일러스트 | `[#portrait=...]` 태그 → 이미지 표시 | 50줄 안팎, 반나절 |
| **합계** | | **약 300~400줄, 3~5일** |

이 기능들은 **모두 우리 데이터(GameState)를 그대로 쓴다.** 그래서 DM 메신저, 주간 일정, 관계 노트 같은 미연시 바깥 UI와 상태가 엇갈릴 일이 없다.

### Dialogic을 고르면 직접 만들 것

| 작업 | 만드는 방법 | 규모 (추정) |
| --- | --- | --- |
| 대화창 스타일 | 스타일 편집기에서 레이아웃을 복제하고, 우리 대화창 이미지·폰트·위치·이름표로 맞춤 | 1~2일 |
| 선택지 스타일 | 선택지 버튼을 원본 위치·폰트로 맞춤 | 반나절 |
| 씬별 연출 맞추기 | 대화창 페이드, 마지막 암전처럼 원본 스크립트가 하던 연출을 타임라인 이벤트나 커스텀 이벤트로 옮김 | 씬마다 조금씩 |
| GameState 연동 | Dialogic 변수와 우리 GameState를 맞추는 규칙(어느 쪽이 주인인지 정하고 동기화) | 0.5~1일 |
| 미연시 바깥 UI | DM 메신저, 주간 일정은 Dialogic 바깥에서 만들고 Dialogic과 이어 붙임 | 시스템마다 |
| 알파 업그레이드 | Alpha 20도 "세이브 형식과 커스텀 기능이 깨진다"고 공지함. 업그레이드마다 커스텀 부분 재확인 | 버전마다 |
| **합계** | | **처음 2~4일 + 이후 업그레이드마다 추가** |

### 정리

- 처음 드는 비용은 비슷하다. Dialogue Manager는 편의 기능 3~5일, Dialogic은 스타일과 연동 2~4일이다.
- 차이는 그다음에 난다.
    - Dialogue Manager는 만든 기능이 우리 코드라서, 이후 시스템(DM 메신저, GameState, 세이브)이 같은 데이터 위에 쌓인다.
    - Dialogic은 상태가 두 곳(Dialogic 변수, GameState)에 생기고, 알파 업그레이드 위험이 계속 남는다.

## 설치하면서 바뀐 프로젝트 설정

`project.godot` 에 아래를 추가했다. 기존 항목은 지우지 않았다. aspect 줄은 플러그인이 지울 때마다 되살렸다.

- autoload: `DialogueManager`, `Dialogic` (기존 `SoundManager` 뒤)
- `editor_plugins/enabled`: 두 플러그인
- `input/dialogic_default_action`: Dialogic 넘김 키
- `[dialogic]`: 캐릭터 6명·타임라인 2개 목록, 변수 `scene1_done`, `club_guess`, 그리고 Dialogic이 자동으로 넣은 `layout/style_directory`
- `[internationalization]`: Dialogue Manager가 자동으로 넣은 `.dialogue` 번역 목록

`docs/.gdignore` 를 두어 Godot이 문서용 이미지를 리소스로 import하지 않게 했다.

## 직접 해 보기

1. Godot 4.6.2로 이 브랜치(`issue-22-dialogue-poc`)의 프로젝트를 연다.
2. 아래 씬을 열고 F6(현재 씬 실행)으로 돌린다.

| | 원본 | Dialogue Manager | Dialogic |
| --- | --- | --- | --- |
| Scene 1 | `scenes/scene1.tscn` | `poc/dialogue_manager/scene1_dm.tscn` | `poc/dialogic/scene1_dialogic.tscn` |
| Scene 4 | `scenes/scene4.tscn` | `poc/dialogue_manager/scene4_dm.tscn` | `poc/dialogic/scene4_dialogic.tscn` |

3. 대사 파일을 고쳐 본다. `.dialogue` 는 하단 "Dialogue" 탭, `.dtl` 은 상단 "Dialogic" 탭에서 열린다.

## 결론 (제안)

**Dialogue Manager v3.10.5를 권한다.**

- 선택지와 분기가 있는 Scene 4에서도 원본 화면과 원문을 그대로 유지했다.
- 변수가 우리 코드에 있어서, GameState를 호감도·플래그의 유일한 출처로 두는 설계(`DESIGN.md`)와 맞는다.
- 편의 기능을 직접 만드는 비용(3~5일)은 있지만, 그 결과가 이후 시스템의 바탕이 된다.

Dialogic은 "작가진이 연출까지 GUI로 다 한다"가 가장 중요할 때만 다시 검토할 만하다.

### 이 PR의 처리 (리뷰 제안에 동의)

1. #22에서 결정하고, 결정과 이유를 `docs/DESIGN.md` 에 기록한다.
2. 이 PR(#47)은 머지하지 않고 닫는다. 플러그인 두 개(약 10MB)를 git 기록에 남기지 않기 위해서다.
3. 고른 플러그인 하나만 설치하는 새 이슈와 PR을 연다.
4. 원본 Scene 4의 BGM NaN 버그는 별도 이슈로 낸다.
