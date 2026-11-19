extends Control

# 노드 참조 (씬 트리 이름과 정확히 일치해야 함)
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var character_name_label: Label = $CharacterNameLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen

@export var story_lines: Array = [
	"처음 보지만 학교 참 작다",
	"위험해!!",
	"괜찮아?? 다친 덴 없어??",
	"아, 예.. 괜찮아요",
	"너..혹시 나은별??",
	"아뇨 사람 잘못 보셨어요. 구해주셔서 감사합니다.",
	"은별이는 나는 어릴 적에 둘도 없는 사이였다.",
	"우리는 놀이터에서 만나 하루종일 함께 놀았었다.",
	"함께하는 시간이 늘어날수록 우리 사이는 돈독해졌다.",
	"그러다 어느날, 은별이는 놀이터에 나오지 않았다.",
	"다음날도 다다음날도...",
	"은별이는 그렇게 내 곁에서 갑자기 사라졌다.",
	"아무 말 없이.",
]

# 각 대사에 해당하는 인물 이름 (순서: 윤규 -> 윤규 -> 윤규 -> 은별 -> 윤규 -> 윤규 -> 윤규(회상))
@export var character_names: Array = [
	"윤규",
	"윤규",
	"윤규",
	"은별",
	"윤규",
	"은별",
	"윤규",
	"윤규",
	"윤규",
	"윤규",
	"윤규",
	"윤규",
	"윤규",
]
@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
@export_group("Scene Settings")
# [중요] 여기에 파일 경로가 반드시 지정되어야 오류가 안 납니다!
@export_file("*.tscn") var next_scene_path: String = "res://scenes/scene3.tscn"
@export var danger_sfx: AudioStream  # "위험해!!" 대사 때 나올 효과음

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 페이드인+타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)

func _ready():
	# 1. 초기 상태: 대화창과 텍스트는 투명하게
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	self.visible = true
	
	if text_label:
		text_label.bbcode_enabled = true
		text_label.visible_characters = 0

	# 검은 화면 페이드인 처리
	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1) # 완전한 검은색으로 시작
		
		var tween = get_tree().create_tween()
		# 1.5초에 걸쳐 투명하게 만듦 (알파값을 0으로)
		tween.tween_property(black_screen, "color:a", 0.0, 1.5)
		
		# 페이드인이 끝날 때까지 대기
		await tween.finished
		
		# 페이드인 완료 후 black_screen을 비활성화하여 마우스 입력을 막지 않도록 함
		black_screen.visible = false
		black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		# black_screen이 없는 경우를 대비한 기존 대기 시간
		await get_tree().create_timer(1.5).timeout

	start_story()

func start_story():
	is_active = true
	_display_current_line()

func _input(event):
	if not is_active or is_transitioning: return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if is_animating:
			_skip_typing()
		else:
			show_next_line()

# 타이핑 중 입력: 타이핑 트윈을 끝까지 즉시 진행시켜 대사 전체를 보여준다.
# finished 콜백은 여기서 한 번만 실행되고, 끝난 트윈이 나중에 값을 다시 덮어쓰지 않는다.
func _skip_typing():
	if type_tween and type_tween.is_valid():
		type_tween.custom_step(9999.0)
	text_label.visible_characters = -1
	is_animating = false

func _display_current_line():
	is_transitioning = false # 새 대사 시작: 다시 입력(스킵)을 받는다
	is_animating = true
	
	# 두 번째 대사(인덱스 1)일 때 효과음 재생
	if current_line_index == 1:
		if danger_sfx:
			SoundManager.play_sfx(danger_sfx, 1.0)

	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	
	var tween = create_tween()
	type_tween = tween
	
	# 대화창 및 텍스트 페이드 연출 로직
	if current_line_index == 0 or current_line_index >= 6:
		tween.tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
		tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
		tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	else:
		tween.tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
		tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	
	# 글자 타이핑 효과
	tween.tween_property(text_label, "visible_characters", text_label.get_total_character_count(), text_label.get_total_character_count() * typing_speed)
	tween.finished.connect(func(): is_animating = false)

func show_next_line():
	is_transitioning = true # 다음 대사가 시작될 때까지 입력 무시
	current_line_index += 1
	if current_line_index == 6:
		# 6번째 대사(인덱스 6)로 넘어가는 시점에 암전
		play_fade_to_black_sequence()
	elif current_line_index < story_lines.size():
		# 일반적인 대사 전환 (텍스트와 인물 라벨만 페이드 아웃/인, 대화창은 유지)
		var tween = create_tween()
		tween.tween_property(text_label, "modulate:a", 0.0, fade_duration)
		tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
		
		# 0.5초 대기
		tween.tween_interval(0.5)
		
		# 다음 대사 표시 (페이드 인 포함)
		tween.finished.connect(func(): _display_current_line())
	else:
		play_final_sequence()


func play_fade_to_black_sequence():
	is_active = false
	is_animating = true
	
	var tween = create_tween()
	# 대화창 사라짐
	tween.tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	
	tween.tween_interval(0.5)
	
	# 검은 화면 암전 (검은 화면을 대화창 뒤로 보냄)
	if black_screen:
		black_screen.visible = true
		var _p = black_screen.get_parent()
		if _p:
			_p.move_child(black_screen, 0)
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)
	
	tween.tween_interval(1.5) # 1.5초 대기
	
	# 1.5초 후 대화창과 텍스트 나타나기
	tween.tween_callback(func():
		is_active = true
		_display_current_line()
	)

func play_final_sequence():
	is_active = false
	is_animating = true
	
	var tween = create_tween()
	# 대화창 먼저 사라짐
	tween.tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	
	tween.tween_interval(0.5)
	
	# 검은 화면 암전 (검은 화면을 대화창 뒤로 보냄)
	if black_screen:
		black_screen.visible = true
		var _p = black_screen.get_parent()
		if _p:
			_p.move_child(black_screen, 0)
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)
	
	tween.tween_interval(1.5) # 1.5초 대기

	# 1.5초 후 다음 씬으로 전환
	tween.tween_callback(func():
		if next_scene_path != "":
			get_tree().change_scene_to_file(next_scene_path)
		else:
			print("오류: 인스펙터에서 Next Scene Path를 지정해 주세요!")
	)
