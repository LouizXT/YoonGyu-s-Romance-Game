extends Control
## 행동 메뉴 (#53에서 만들고 #54에서 평일 루프와 주말 단계가 함께 쓰도록 분리).
## choose(문구 목록, 안내 문구) 로 텍스트 버튼을 띄우고, 고른 번호를 돌려준다.
## 버튼 모양은 기존 선택지 버튼(choice_button.gd, ui/dialogue_theme.tres)을 그대로 쓴다.
##
## 입력: 마우스 클릭, 또는 키보드 Enter(위아래 화살표로 버튼 이동). 대화창과 같다.
##
## 씬 구조: 이 노드 밑에 Buttons(VBoxContainer)와 Prompt(Label)가 있어야 한다.

## 메뉴가 뜨기 시작할 때 낸다. labels 는 버튼 문구 목록.
signal shown(labels: Array)
## 버튼을 골랐을 때 낸다.
signal chosen(index: int)

@export var fade_duration: float = 0.6
@export var button_height: float = 110.0

@onready var button_list: VBoxContainer = $Buttons
@onready var prompt_label: Label = $Prompt

## 지금 메뉴에 떠 있는 버튼들 (테스트에서도 읽는다)
var buttons: Array[Button] = []
var _choosing: bool = false
var _chosen_index: int = -1


func _ready() -> void:
	visible = false
	modulate.a = 0.0


## 메뉴를 띄우고 고른 번호를 돌려준다. 메뉴가 다 사라진 뒤에 돌아온다.
func choose(labels: Array, prompt: String) -> int:
	# 플레이어가 골라야 하는 곳이라 스킵을 끈다 (#115)
	DialogueControl.stop_skip()
	for button in buttons:
		button_list.remove_child(button)
		button.queue_free()
	buttons.clear()
	_chosen_index = -1

	for i in labels.size():
		var button := Button.new()
		button.set_script(preload("res://scripts/choice_button.gd"))
		button.text = String(labels[i])
		button.custom_minimum_size = Vector2(0, button_height)
		button.pressed.connect(_on_button_pressed.bind(i))
		button_list.add_child(button)
		buttons.append(button)

	prompt_label.text = prompt
	visible = true
	_choosing = true
	var show_tween := create_tween()
	show_tween.tween_property(self, "modulate:a", 1.0, fade_duration)
	if not buttons.is_empty():
		buttons[0].grab_focus()
	shown.emit(labels.duplicate())

	await chosen
	var index := _chosen_index

	var hide_tween := create_tween()
	hide_tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	await hide_tween.finished
	visible = false
	return index


func _on_button_pressed(index: int) -> void:
	# 고르는 즉시 메뉴를 닫아, 같은 프레임의 두 번째 입력은 무시한다
	if not _choosing or index >= buttons.size():
		return
	_choosing = false
	_chosen_index = index
	for button in buttons:
		button.disabled = true
		button.release_focus()
	chosen.emit(index)
