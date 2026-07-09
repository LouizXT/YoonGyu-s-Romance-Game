extends RichTextLabel

@export var story_lines: Array = [
	"[center]우리 나중에 커서도 꼭 같이 있자![/center]",
	"[center]웅, 약속해![/center]"
]
@export var fade_duration: float = 0.6
# 인스펙터 창에서 이동할 씬 파일(.tscn)을 선택할 수 있도록 변수 추가
@export_file("*.tscn") var next_scene_path: String 

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false

func _ready():
	bbcode_enabled = true
	# 초기 상태: 숨김
	modulate.a = 0.0
	visible = false

# 프롤로그가 끝나면 이 함수가 호출됩니다.
func start_story():
	text = story_lines[0]
	visible = true
	is_animating = true
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, fade_duration)
	tween.finished.connect(func():
		is_animating = false
		is_active = true # 이때부터 클릭 입력 허용
	)

func _input(event):
	if not is_active or is_animating: return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
		show_next_line()

func show_next_line():
	current_line_index += 1
	if current_line_index < story_lines.size():
		play_fade_transition(story_lines[current_line_index])
	else:
		play_final_fade_out()

func play_fade_transition(new_text: String):
	is_animating = true
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	tween.tween_callback(func(): text = new_text)
	tween.tween_property(self, "modulate:a", 1.0, fade_duration)
	tween.finished.connect(func(): is_animating = false)

func play_final_fade_out():
	is_animating = true
	is_active = false
	
	print("모든 대화가 종료되었습니다. 1.5초 후 씬을 이동합니다.")
	
	var tween = create_tween()
	# 1. 텍스트 페이드 아웃
	tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	
	# 2. 페이드 아웃이 끝난 후 1.5초 대기
	tween.tween_interval(1.5)
	
	# 3. 씬 전환 실행
	tween.tween_callback(func():
		if next_scene_path != "res://scenes/title.tscn":
			get_tree().change_scene_to_file(next_scene_path)
		else:
			print("오류: 이동할 씬 경로(Next Scene Path)가 설정되지 않았습니다.")
	)

func _on_prologue_label_story_finished() -> void:
	pass
