extends Control
## 주말 단계 자리표시 씬 (#53).
## 평일 루프(weekday_loop.gd)가 금요일 하교 뒤 여기로 넘어온다.
## 주말 단계(#54)를 만들면 weekday_loop.gd 의 WEEKEND_SCENE_PATH 를 실제 주말 씬으로 바꾸고 이 씬은 지운다.

@onready var info_label: Label = $InfoLabel


func _ready() -> void:
	info_label.text = "주말 단계 (#54에서 만들 예정)\n\n%s요일 %s까지 끝났습니다.\n은별 호감도: %d" % [
		GameState.get_weekday_name(),
		GameState.get_time_slot_name(),
		GameState.get_affection(GameState.EUNBYEOL),
	]
