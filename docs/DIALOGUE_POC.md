# 대사 저장 방식 비교 — Scene 1 시험 이식 (#22)

작성일: 2026-11-22 · Godot 4.6.2

Scene 1(윤규의 방, 대사 5줄)을 **Dialogue Manager**와 **Dialogic 2**로 각각 옮겨, 같은 조건에서 돌려 보고 비교했다. 두 방식 모두 끝까지 동작했다. 차이는 "화면을 누가 그리는가"와 "데이터를 누가 갖는가"에서 났다.

## 이식한 버전

| 항목 | Dialogue Manager | Dialogic 2 |
| --- | --- | --- |
| 플러그인 버전 | v3.10.4 (Godot 4.6용 마지막 버전. v4 이후는 Godot 4.7 필요) | 2.0 Alpha 20 (Godot 4.5 이상, 4.6 권장) |
| 대사 파일 | `poc/dialogue_manager/scene1.dialogue` (10줄) | `poc/dialogic/scene1.dtl` (10줄) |
| 재생 코드 | `poc/dialogue_manager/scene1_dm.gd` (122줄, **모든 씬이 같이 쓸 수 있는 재생기**) | `poc/dialogic/scene1_dialogic.gd` (28줄, 시작·종료만) |
| 그 밖의 파일 | 없음 (`scene1_dm.tscn` 은 기존 `scene1.tscn` 의 노드를 그대로 씀) | 캐릭터 파일 2개 (`characters/yungyu.dch`, `mom.dch`) |
| 플러그인 크기 | 119개 파일, 810KB | 962개 파일, 9.4MB |

참고로 원본 Scene 1은 대사와 재생 코드가 한 파일(`scripts/scene1 dialouge.gd`, 157줄)에 섞여 있고, 씬마다 이 파일이 복사되어 있다.

### 대사 파일 비교

Dialogue Manager (`scene1.dialogue`):

```
~ start

윤규: 아 시발 꿈
엄마: 윤규야 언제까지 잘거야! 이제 고등학생도 됐는데 부지런하..
윤규: 아 알았어요!! 일어날게요
윤규: 오랜만에 꾸는 꿈이었는데..
윤규: 다녀오겠습니다.
do set_flag("scene1_done")

=> END
```

Dialogic (`scene1.dtl`):

```
[background arg="res://미연시 게임 자료/배경/윤규 방 사진.png" fade="1.5"]
audio music "res://미연시 게임 자료/배경음악, 효과음/씬1 BGM.mp3" [fade="1.0" volume="-6.0"]
audio "res://미연시 게임 자료/배경음악, 효과음/씬1 알람 효과음.mp3" [volume="-14.0"]
[wait time="8.9"]
yungyu: 아 시발 꿈
mom: 윤규야 언제까지 잘거야! 이제 고등학생도 됐는데 부지런하..
yungyu: 아 알았어요!! 일어날게요
yungyu: 오랜만에 꾸는 꿈이었는데..
yungyu: 다녀오겠습니다.
set {scene1_done} = true
```

- Dialogue Manager는 대사만 담고, 배경·음악·알람은 씬과 재생기가 맡는다.
- Dialogic은 배경·음악·대기까지 **연출을 모두 대본 안에** 쓴다. 캐릭터는 영문 ID(`yungyu`)로 부르고, 화면에 나오는 이름("윤규")은 캐릭터 파일에 있다.

## 화면 비교 (1280×720 창, 첫 대사)

| 원본 Scene 1 | Dialogue Manager | Dialogic 2 (기본 스타일) |
| --- | --- | --- |
| ![원본](poc-22/scene1_orig.png) | ![Dialogue Manager](poc-22/scene1_dm.png) | ![Dialogic](poc-22/scene1_dlg.png) |

- **Dialogue Manager 화면은 원본과 픽셀 단위로 똑같다**(두 PNG 파일이 바이트까지 동일). 기존 대화창 이미지, 폰트, 노드 배치를 그대로 쓰기 때문이다.
- **Dialogic은 자체 기본 스타일**로 그린다. 작은 검은 대화창, 기본 글꼴, 이름표, 넘김 화살표가 나오고, 배경도 화면 크기에 맞춰 다르게 배치된다. 우리 대화창 이미지와 폰트로 맞추려면 Dialogic 스타일 편집기에서 레이아웃을 새로 만들어야 한다.

## 동작 검증

같은 자동 입력 스크립트(0.5초마다 클릭)로 세 버전을 끝까지 돌렸다. 검증 스크립트는 커밋하지 않았다.

| 항목 | 원본 | Dialogue Manager | Dialogic 2 |
| --- | --- | --- | --- |
| 대사 5줄 순서대로 표시 | ✅ | ✅ | ✅ |
| 타이핑 중 클릭 → 전체 표시, 다시 클릭 → 다음 줄 | ✅ | ✅ | ✅ |
| 알람 효과음 뒤에 첫 대사 | ✅ (효과음 길이 8.9초 대기) | ✅ (같은 방식) | ✅ (`[wait time="8.9"]`로 직접 지정) |
| 대본에서 변수 설정 | 없음 | ✅ `do set_flag("scene1_done")` → 우리 스크립트의 함수 호출 | ✅ `set {scene1_done} = true` → Dialogic 자체 변수 |
| 끝나면 Scene 2로 이동 | ✅ 21.7초 | ✅ 22.0초 | ✅ 18.5초 |
| 헤드리스 실행 에러 | 없음 | 없음 | 없음 |

- Dialogic이 3초 빠른 것은 마지막 페이드아웃 연출이 없기 때문이다. 원본의 "대화창 페이드아웃 → 1.5초 대기 → 검은 화면" 연출을 넣으려면 타임라인에 이벤트를 더 써야 한다.
- 이식 중 Dialogue Manager 쪽에서 BGM 볼륨 계산이 NaN이 되는 버그를 한 번 냈다가 고쳤다(제 이식 코드의 실수이며, 플러그인 문제는 아니다).

## 해 보고 알게 된 것

### Dialogue Manager
- **장점**
    - 기존 화면과 연출을 하나도 버리지 않고 대사만 파일로 뺄 수 있다. 원본 씬의 노드를 그대로 쓴다.
    - 대본의 `do`가 **우리 GDScript 함수를 바로 호출**한다. 호감도·플래그를 우리 GameState 한 곳에 두는 설계와 맞는다.
    - 대본 문법이 시나리오 원고(`윤규: …`)와 거의 같아서 한국어 이름을 그대로 쓸 수 있다.
    - 재생기 `scene1_dm.gd` 하나로 모든 씬을 돌릴 수 있다. 지금처럼 씬마다 157줄씩 복사할 필요가 없어진다.
    - 플러그인이 작다(810KB).
- **단점**
    - 최신 v4는 Godot 4.7이 필요하다. 4.6.2에 머무는 동안은 v3.10.4로 고정해야 하고, 엔진을 올릴 때 플러그인도 함께 올려야 한다.
    - 백로그, 스킵, 자동 넘김, 세이브, 캐릭터 일러스트는 직접 만들어야 한다. 재생기 122줄도 우리가 관리하는 코드다.

### Dialogic 2
- **장점**
    - 배경·음악·대기·변수까지 대본 한 파일에 있어서, **작가진이 연출까지 직접** 쓸 수 있다.
    - 재생 코드가 28줄뿐이다. 대화창, 타이핑, 입력, 넘김 화살표를 Dialogic이 모두 처리한다.
    - 백로그, 자동 넘김, 세이브, 캐릭터 일러스트가 이미 들어 있다(이번 이식에서는 쓰지 않았다).
- **단점**
    - 기본 화면이 우리 게임과 전혀 다르다. 우리 대화창 디자인으로 맞추려면 스타일·레이아웃 작업이 따로 필요하다.
    - 캐릭터를 영문 ID로 쓰고 캐릭터 파일을 따로 만들어야 한다. 원래는 에디터 GUI에서 만드는 것이고, 이번에는 직접 작성했다.
    - 변수가 Dialogic 안(`{scene1_done}`)에 생긴다. 호감도를 우리 GameState에 두려면 둘을 맞추는 규칙이 필요하다.
    - 알파 버전이다. Alpha 20 자체가 "세이브 형식이 깨짐", "커스텀 기능 재작성 필요"라고 공지했다.
    - 플러그인이 크다(9.4MB, 파일 962개). 저장소에 그대로 들어간다.

## 설치하면서 바뀐 프로젝트 설정

`project.godot`에 아래를 추가했다. 기존 항목은 지우지 않았다.

- autoload: `DialogueManager`, `Dialogic` (기존 `SoundManager` 뒤에 추가)
- `editor_plugins/enabled`: 두 플러그인
- `input/dialogic_default_action`: Enter, Space, X, 마우스 왼쪽 (Dialogic의 넘김 키)
- `dialogic/directories`, `dialogic/variables`: Dialogic 캐릭터·타임라인 목록과 변수 `scene1_done`

비교가 끝나면 고르지 않은 플러그인은 `addons/`와 위 설정에서 뺀다.

## 직접 해 보기

1. Godot 4.6.2로 이 브랜치(`issue-22-dialogue-poc`)의 프로젝트를 연다.
2. 아래 씬을 열고 F6(현재 씬 실행)으로 돌린다.
    - 원본: `scenes/scene1.tscn`
    - Dialogue Manager: `poc/dialogue_manager/scene1_dm.tscn`
    - Dialogic: `poc/dialogic/scene1_dialogic.tscn`
3. 대사 파일을 고쳐 본다. `scene1.dialogue`는 하단 "Dialogue" 탭, `scene1.dtl`은 상단 "Dialogic" 탭에서 열린다.

## 결론 (제안)

**Dialogue Manager를 권한다.** 이번 이식에서 기존 화면을 그대로 유지했고, 데이터를 우리 쪽에 두는 설계(DESIGN.md의 GameState)와 맞았다. 엔진 버전 고정이 필요하지만, 알파 버전의 호환성 문제보다 관리하기 쉽다.

Dialogic은 "작가진이 연출까지 GUI로 다 한다"가 가장 중요하다면 다시 검토할 만하다. 다만 이 경우 대화창 디자인을 Dialogic 스타일로 다시 만드는 작업을 먼저 일정에 넣어야 한다.

최종 결정은 팀이 위 씬을 직접 돌려 본 뒤 #22에서 한다.
