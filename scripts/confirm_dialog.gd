extends Control
## 확인 창 (#79). ask() 로 문구를 띄우고 "확인"이면 true, "취소"(또는 ESC)면 false 를 돌려준다.
## 일시정지 메뉴(PauseMenu)와 타이틀이 함께 쓴다. 기본 포커스는 취소 쪽이라 실수로 Enter 를 쳐도 진행되지 않는다.

signal answered(yes: bool)

@onready var message_label: Label = $Panel/Margin/VBox/Message
@onready var yes_button: Button = $Panel/Margin/VBox/Buttons/YesButton
@onready var no_button: Button = $Panel/Margin/VBox/Buttons/NoButton

var _waiting: bool = false


func _ready() -> void:
	visible = false
	yes_button.pressed.connect(answer.bind(true))
	no_button.pressed.connect(answer.bind(false))
	MenuFocus.ring([no_button, yes_button], true)


## 확인 창을 띄우고 답을 기다린다. 이미 떠 있으면 바로 false.
func ask(message: String, yes_text: String = "확인", no_text: String = "취소") -> bool:
	if _waiting:
		return false
	_waiting = true
	message_label.text = message
	yes_button.text = yes_text
	no_button.text = no_text
	visible = true
	no_button.grab_focus()
	var yes: bool = await answered
	visible = false
	_waiting = false
	return yes


func is_asking() -> bool:
	return _waiting


## 답을 낸다. 한 번 낸 뒤의 같은 프레임 입력은 무시한다.
func answer(yes: bool) -> void:
	if not _waiting:
		return
	answered.emit(yes)
