extends Node
## 대사 편의 기능의 상태 (#115). autoload.
## 스킵·자동 넘김이 켜져 있는지와 지나간 대사 기록(백로그)을 들고 있다.
## 씬이 바뀌어도 남아야 하는 상태라 대사 재생기(씬마다 새로 만들어진다)가 아니라 여기에 둔다.
## 저장 파일에는 넣지 않는다. 타이틀로 가거나 저장을 불러오면 reset() 으로 비운다.
##
## 스킵과 자동은 둘 중 하나만 켜진다. 스킵은 플레이어가 골라야 하는 곳(선택지·행동 메뉴·DM·주말 정리·엔딩 카드)에서
## 각 화면이 stop_skip() 으로 끈다.

## 스킵·자동 중 어느 것이 켜지거나 꺼질 때 낸다.
signal mode_changed

## 기록이 이 수를 넘으면 오래된 것부터 버린다.
const MAX_LOG: int = 200
const CHOICE_NAME: String = "선택"
const CHOICE_COLOR: Color = Color(1.0, 0.7, 0.8)

var skip_on: bool = false
var auto_on: bool = false
## 기록 항목: {"kind": "line" / "choice", "character", "text", "color"}
var log: Array = []


func _ready() -> void:
	# 저장을 불러오면 그 시점 이전의 기록은 이어지지 않는다
	SaveManager.loaded.connect(func(_slot_id: String): reset())


func toggle_skip() -> void:
	skip_on = not skip_on
	if skip_on:
		auto_on = false
	mode_changed.emit()


func toggle_auto() -> void:
	auto_on = not auto_on
	if auto_on:
		skip_on = false
	mode_changed.emit()


## 스킵만 끈다. 꺼져 있으면 아무 일도 없다.
func stop_skip() -> void:
	if not skip_on:
		return
	skip_on = false
	mode_changed.emit()


func add_line(character: String, text: String, color: Color) -> void:
	_add({"kind": "line", "character": character, "text": text, "color": color})


func add_choice(text: String) -> void:
	_add({"kind": "choice", "character": CHOICE_NAME, "text": text, "color": CHOICE_COLOR})


## 스킵·자동을 끄고 기록을 비운다.
func reset() -> void:
	var changed := skip_on or auto_on
	skip_on = false
	auto_on = false
	log.clear()
	if changed:
		mode_changed.emit()


func _add(entry: Dictionary) -> void:
	log.append(entry)
	while log.size() > MAX_LOG:
		log.pop_front()
