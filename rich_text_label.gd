extends RichTextLabel

signal story_finished # 모든 문장이 끝나면 발생하는 신호

@export var story_lines: Array = [
	"[center][프롤로그: 몇 년 전의 시간][/center]",
	"[center]벚꽃이 흩날리는 놀이터.[/center]",
	"[center]'윤규'와 '원준'이 즐겁게 뛰어놀고 있다.[/center]"
]
@export var fade_duration: float = 0.6

var current_line_index: int = 0
var is_animating: bool = false

func _ready():
	bbcode_enabled = true
	# 처음 시작 시 첫 문장을 보여줍니다.
	text = story_lines[current_line_index]
	modulate.a = 1.0

func _input(event):
	if is_animating: return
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
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	tween.finished.connect(func():
		story_finished.emit() # 다음 노드에게 신호 발송
		visible = false
	)
