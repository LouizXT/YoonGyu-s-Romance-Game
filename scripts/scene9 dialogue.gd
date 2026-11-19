extends Control

# 노드 참조 (씬 트리 이름과 정확히 일치해야 함)
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel

# 선택지 버튼 참조 추가
@onready var choice_container: Control = $ChoiceContainer
@onready var choice_button_1: Button = $ChoiceContainer/ChoiceButton1
@onready var choice_button_2: Button = $ChoiceContainer/ChoiceButton2

@export var story_lines: Array = [
	"전에 말했다시피 오늘은 댄스부를 도우러 갈거야.",
	"윤규랑 은별이는 스테이지 쪽 보조를 부탁해.",
	"알았어~",
	"야 너 뭐야. 여기 구경하는 데 아니거든? 나가줄래?",
	"너 도와주러 온거야. 유엔아이 부원이야.",
	"아 그래? 그럼 저기 물 좀 가져다줘.",
]

# 각 대사에 해당하는 인물 이름
@export var character_names: Array = [
	"승호",
	"승호",
	"윤규",
    "은우",
	"윤규",
    "은우",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

# 선택지 클릭 시 이동할 씬 경로
@export_file("*.tscn") var choice_1_scene_path: String = "res://scenes/scene9-1.tscn"
@export_file("*.tscn") var choice_2_scene_path: String = "res://scenes/scene9-2.tscn"

# [중요] 여기에 파일 경로가 반드시 지정되어야 오류가 안 납니다!
@export_file("*.tscn") var next_scene_path: String 

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)

func _ready():
	# 1. 초기 상태: 대화창 요소들 투명하게
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	character_name_label.text = ""
	self.visible = true # 부모는 켜두되 자식들을 조절
	
	# 선택지 컨테이너 초기 숨김
	if choice_container:
		choice_container.visible = false
		choice_container.modulate.a = 0.0
	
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
	# 미리 화자 텍스트 설정 후 함께 페이드인
	character_name_label.text = character_names[current_line_index]
	var tween = create_tween()
	tween.tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	tween.finished.connect(func():
		is_active = true
		_display_current_line()
	)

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
	is_transitioning = true
	is_animating = true
	# 화자 텍스트와 대사 설정, 알파 초기화 후 페이드인
	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	character_name_label.modulate.a = 0.0
	text_label.modulate.a = 0.0
	var fade_tween = create_tween()
	fade_tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	fade_tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	fade_tween.finished.connect(func():
		var char_count = text_label.get_total_character_count()
		is_transitioning = false # 타이핑 시작: 다시 입력(스킵)을 받는다
		type_tween = create_tween()
		type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
		type_tween.finished.connect(func(): is_animating = false)
	)

func show_next_line():
	is_transitioning = true # 다음 대사가 타이핑을 시작할 때까지 입력 무시
	# 현재 라인을 페이드아웃한 뒤 다음 라인으로 전환
	if current_line_index + 1 < story_lines.size():
		var fade_tween = create_tween()
		fade_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
		fade_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
		fade_tween.tween_interval(0.2)
		fade_tween.finished.connect(func():
			current_line_index += 1
			_display_current_line()
		)
	else:
		show_choices()

func show_choices():
	if choice_container:
		# 대화창 UI 페이드아웃
		var fade_out_tween = create_tween()
		fade_out_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
		fade_out_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
		fade_out_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
		
		fade_out_tween.finished.connect(func():
			choice_container.visible = true
			var tween = create_tween()
			tween.tween_property(choice_container, "modulate:a", 1.0, fade_duration)
			
			# 버튼 연결
			if not choice_button_1.pressed.is_connected(_on_choice_1_pressed):
				choice_button_1.pressed.connect(_on_choice_1_pressed)
			if not choice_button_2.pressed.is_connected(_on_choice_2_pressed):
				choice_button_2.pressed.connect(_on_choice_2_pressed)
		)

func _on_choice_1_pressed():
	if choice_1_scene_path != "":
		get_tree().change_scene_to_file(choice_1_scene_path)

func _on_choice_2_pressed():
	if choice_2_scene_path != "":
		get_tree().change_scene_to_file(choice_2_scene_path)
