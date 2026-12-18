extends Control
## 엔딩 판정 단계 자리표시 씬 (#54).
## 주말 단계(weekend.gd)가 일요일 밤 정리 뒤 여기로 넘어온다.
## 엔딩 판정(#55)을 만들면 weekend.gd 의 NEXT_STAGE_SCENE_PATH 를 실제 씬으로 바꾸고 이 씬은 지운다.

@onready var info_label: Label = $InfoLabel


func _ready() -> void:
	var date_line := "주말 약속 없음"
	if GameState.has_appointment():
		date_line = "주말 약속: %s (데이트 %s, 결과 %s)" % [
			GameState.appointment,
			"함" if GameState.appointment_done else "안 함",
			GameState.get_flag("date_result_%s" % GameState.appointment, "-"),
		]
	info_label.text = "엔딩 판정 (#55에서 만들 예정)\n\n%s요일 %s까지 끝났습니다.\n은별 호감도: %d\n%s" % [
		GameState.get_weekday_name(),
		GameState.get_time_slot_name(),
		GameState.get_affection(GameState.EUNBYEOL),
		date_line,
	]
