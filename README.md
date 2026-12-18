# 단짠단짠 윤규의 학교생활

Godot로 만드는 한국어 미연시(연애 시뮬레이션) 게임입니다. 고등학생이 된 주인공이 어릴 적 단짝이었던 은별이와 다시 가까워지려는 학교생활을 대사와 선택지로 따라갑니다.

지금 구현된 부분은 인트로 영상 → 프롤로그(종료 영상 포함) → 타이틀 화면 → 본편 대사 씬 1~11 → 제작진(스탭롤)입니다. 본편은 대사 씬을 차례로 재생하고, 몇몇 씬에서 선택지에 따라 다른 씬으로 갈라집니다. 호감도·플래그·주말·엔딩 같은 게임 시스템은 아직 없고 [로드맵](#개발-진행-상황--로드맵)에 따라 만들고 있습니다.

## 개발 환경 / 요구 사항

| 항목 | 내용 |
| --- | --- |
| 엔진 | **Godot 4.6** (`project.godot`의 `config/features`), 렌더러 Forward Plus |
| 스크립트 | GDScript (C# 스크립트 없음) |
| 애드온 | [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) **3.10.5** (Nathan Hoad, MIT) — `addons/dialogue_manager/`에 포함되어 있고 `project.godot`에서 플러그인이 켜져 있음 |
| Autoload | `SoundManager` (`scripts/SoundManager.gd`, BGM·효과음·페이드 전환), `DialogueManager` (애드온) |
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

조작: 클릭 또는 `ui_accept`(Enter/Space)로 대사를 넘기고, 타이핑 중에 누르면 대사 전체가 바로 표시됩니다.

**내보내기:** `export_presets.cfg`에 `Windows Desktop` 프리셋(x86_64, PCK 내장)이 있습니다. 에디터의 **프로젝트 → 내보내기**에서 이 프리셋으로 내보내면 `단짠단짠 윤규의 학교생활.exe`가 만들어집니다. Godot 4.6 내보내기 템플릿이 설치되어 있어야 합니다.

### 씬 흐름

```
intro.tscn (videos/intro.ogv)
 → game.tscn (프롤로그, videos/prologue_school.ogv)
 → title.tscn ─ [제작진] → 제작진.tscn → title.tscn
     └ [게임 시작] → scene1 → scene2 → scene3 → scene4
                ─ 선택 → scene4-1 / scene4-2 → scene5 → scene6 → scene7 → scene8
                ─ 선택 → scene8-1 / scene8-2 → scene9
                ─ 선택 → scene9-1 → scene10   /   scene9-2 → title.tscn
                scene10 ─ 선택 → scene10-1 → scene11 → 제작진.tscn
                                 scene10-2 → scene10의 선택지로 돌아감
```

## 폴더 구조

| 경로 | 설명 |
| --- | --- |
| `scenes/` | 게임 씬(`.tscn`). 인트로·프롤로그(`game.tscn`)·타이틀·제작진·대사 씬 `scene1`~`scene11`(분기 씬 `scene4-1` 등 포함) |
| `scripts/` | GDScript. 공용 대사 재생기 `dialogue_player.gd`, autoload `SoundManager.gd`, 타이틀(`title.gd`, `button.gd`), 크레딧(`credits.gd`), 씬별 BGM 스크립트(`scene_1.gd` 등) |
| `dialogue/` | Dialogue Manager 대본(`.dialogue`). 대사 씬마다 하나씩 (`scene1.dialogue` ~ `scene11.dialogue`) |
| `videos/` | Ogg Theora 영상(`.ogv`). `intro.ogv`(인트로), `prologue_school.ogv`(프롤로그 종료 영상) |
| `미연시 게임 자료/` | 에셋. `배경/`(배경 이미지), `배경음악, 효과음/`(BGM·효과음 mp3), `Font/`(Paperlogy 폰트), 대화창 UI 이미지·대사 폰트 등 |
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
- `- 선택지 문구`: 선택지. 씬의 `ChoiceContainer` 버튼에 순서대로 채워집니다.

`dialogue_player.gd`가 지원하는 연출 태그 (그 대사를 보여 주기 직전에 적용):

| 태그 | 동작 |
| --- | --- |
| `[#sfx=이름]` | 씬의 `sfx_by_tag`에 등록한 효과음 재생 |
| `[#box_fade=초]` | 대화창을 내리고 그 시간만큼 쉬었다가 다시 올림 (장면 전환) |
| `[#blackout]` | 대화창을 내리고 화면을 검게 덮음 (회상) |
| `[#goto=res://scenes/씬.tscn]` | (선택지에 붙임) 고르면 그 씬으로 이동 |

대본이 끝나면 씬의 `next_scene_path`로 넘어갑니다. 연출 시간, 시작 효과음, 다음 씬 등 씬마다 다른 값은 씬 파일에서 `dialogue_player.gd`가 붙은 노드의 인스펙터(`@export` 값)로 설정합니다. 문법 전체는 [Dialogue Manager 문서](https://github.com/nathanhoad/godot_dialogue_manager/tree/main/docs)를 참고하세요.

## 개발 진행 상황 / 로드맵

제작 계획은 [#56](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/56)(한 주짜리 플레이 가능판을 먼저 만드는 순서)에 정리되어 있습니다. 대사 데이터 분리([#51](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/51))는 끝났고, 다음 단계는 아래 열린 이슈입니다.

- [#52](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/52) GameState autoload — 호감도와 사건 플래그를 한 곳에서 관리
- [#53](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/53) 평일 루프 최소판 — 시간대마다 행동을 골라 호감도가 바뀜
- [#54](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/54) 주말 최소판 — 금요일 DM 약속, 주말 4칸, 은별 일반 데이트
- [#55](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/55) 엔딩 판정 최소판 — 호감도와 단서로 해피/노멀/배드 → 첫 플레이 가능 빌드

관련 논의: 게임 시스템 설계 문서 [#20](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/20)(PR [#21](https://github.com/LouizXT/YoonGyu-s-Romance-Game/pull/21)), 대사 저장 방식 결정 [#22](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues/22). 전체 목록은 [Issues](https://github.com/LouizXT/YoonGyu-s-Romance-Game/issues)에서 볼 수 있습니다.

## 기여 방식

자세한 규칙은 [`CLAUDE.md`](CLAUDE.md)를 따릅니다. 요약하면:

1. **이슈 먼저.** 기능·버그 수정·개선·리팩터링은 GitHub 이슈부터 만듭니다. 이슈에는 Summary, Motivation or Problem, Current/Expected Behavior, Scope, Acceptance Criteria, Verification Plan을 적습니다.
2. **이슈 하나에 브랜치 하나.** 이슈 번호를 넣어 `issue-<번호>-주제`, `fix-<번호>-주제`, `feat-<번호>-주제`처럼 짓습니다.
3. **커밋 메시지**에 이슈 번호를 넣습니다. 예: `fix: 씬 4 선택지에서 재생 중인 효과음도 BGM과 함께 페이드아웃 (#48)`
4. **검증 후 PR.** 바꾼 씬·스크립트를 Godot에서 직접 실행해 확인하고, 이슈 브랜치에서 `dev`로 PR을 엽니다. PR 본문에 `Closes #<번호>`, 요약, 실제로 확인한 검증 내용, 남은 위험을 적습니다.
5. `dev`에 머지한 뒤 같은 브랜치에서 `main`으로 PR을 열어 머지합니다.

줄바꿈은 LF, 들여쓰기는 탭입니다(`.editorconfig`).
