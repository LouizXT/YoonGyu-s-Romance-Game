extends Node
## [#22 비교용] Scene 1 을 Dialogic 2 로 옮긴 버전.
## 대사·배경·음악·변수는 모두 scene1.dtl 타임라인에 있고, 화면은 Dialogic 기본 스타일이 그린다.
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


func _on_timeline_ended() -> void:
	print("[DLG] timeline end. lines=", lines_shown, " scene1_done=", Dialogic.VAR.get_variable("{scene1_done}"))
	if next_scene_path != "":
		get_tree().change_scene_to_file(next_scene_path)
