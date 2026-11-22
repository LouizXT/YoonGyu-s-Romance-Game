extends Node
## [#22 비교용] Dialogic 2 공용 시작기. Scene 1 과 Scene 4 가 같이 쓴다.
## 대사·배경·음악·선택지·변수는 모두 .dtl 타임라인에 있고, 화면은 Dialogic 기본 스타일이 그린다.
## 이 스크립트는 타임라인을 시작하고 끝나면 다음 씬으로 넘기는 일만 한다.

@export_file("*.dtl") var timeline_path: String = "res://poc/dialogic/scene1.dtl"
@export_file("*.tscn") var next_scene_path: String = "res://scenes/scene2.tscn"

var lines_shown := 0


func _ready() -> void:
	Dialogic.event_handled.connect(_on_event_handled)
	Dialogic.timeline_ended.connect(_on_timeline_ended)
	Dialogic.start(timeline_path)


func _on_event_handled(event: Resource) -> void:
	if event is DialogicTextEvent:
		lines_shown += 1
		var who: String = event.character.display_name if event.character else ""
		print("[DLG] line ", lines_shown, ": ", who, " | ", event.text)
	elif event is DialogicChoiceEvent:
		print("[DLG] choice option: ", event.text)


func _on_timeline_ended() -> void:
	print("[DLG] timeline end. lines=", lines_shown,
		" scene1_done=", Dialogic.VAR.get_variable("{scene1_done}"),
		" club_guess=", Dialogic.VAR.get_variable("{club_guess}"))
	if next_scene_path != "":
		get_tree().change_scene_to_file(next_scene_path)
