extends Control

# 노드 참조 (씬 트리 이름과 정확히 일치해야 함)
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen

@onready var character_name_label: Label = $CharacterNameLabel

@export var story_lines: Array = [
	"동아리 첫 시간이라 긴장되네... 은별이는 유엔아이를 골랐으려나?",
	"어서와 윤규야 유엔아이는 처음이지?",
	"너가 부장이었어?? 1학년이 부장이 될 수 있는거야??",
	"선배랑 부장 자리를 두고 주짓수로 내기를 했는데 내가 이겼어.",
	"역시 대 승 호",
	"아 그리고 은별이도 있길래 옆자리로 해놨어. 3반이 너희 두 명밖에 없더라고.",
	"아 그래? 고마워.",
	"(알파메일 유승호 쏴랑한다!!!)",
	"안녕?",
	"안녀... 아니야. 안녕 안해.",
	"안녕 안하는 건 또 뭐야. 앞으로 많이 볼텐데 인사 정도는 해주라.",
	"싫어.",
	"하... 언제쯤이야 물어볼 수 있으려나",
	"자 얘들아. 봉사 동아리 유엔아이에 온 걸 환영해.",
	"다들 잘 아시다시피 우리 동아리는 봉사를 하기 위해 만들어진 동아리이고 많은 봉사 활동을 하게 될거야.",
	"저기 질문이 있는데요, 그러면 오늘은 뭘 하나요?",
	"아 오늘은 봉사 활동을 나가지는 않을거야.",
	"다음 시간부터는 앞으로 있을 해솔제 준비를 위해 댄스부를 도와주러 갈거야.",
	"댄스부라... 은우가 있는 곳인가?",
	"OT는 여기까지.",
	"물어볼 거 있으면 따로 나한테 물어봐. 다들 가도 좋아.",
	"은별아 내일 봐.",
	"(무시하고 가방을 챙겨 나가는 은별)",
]

# 각 대사에 해당하는 인물 이름
@export var character_names: Array = [
	"윤규",
	"승호",
	"윤규",
	"승호",
	"윤규",
	"승호",
	"윤규",
	"윤규",
	"윤규",
	"은별",
	"윤규",
	"은별",
	"윤규",
	"승호",
	"승호",
	"부원1",
	"승호",
	"승호",
	"윤규",
	"승호",
	"승호",
	"윤규",
	"    ",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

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
		play_final_sequence()

func play_final_sequence():
	is_active = false
	is_animating = true
	
	var tween = create_tween()
	# 대화창, 텍스트, 이름표를 동시에 페이드아웃
	tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	
	tween.tween_interval(0.5)
	
	# 검은 화면 암전
	if black_screen:
		black_screen.visible = true
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)
# 97번 라인부터 시작
	tween.tween_interval(1.5) # 1.5초 대기
	tween.tween_callback(func():
		# 경로가 비어있지 않은지만 확인합니다.
		if next_scene_path != "res://scenes/scene4.tscn":
			var error = get_tree().change_scene_to_file(next_scene_path)
			if error != OK:
				print("씬 로드 실패: ", next_scene_path)
		else:
			print("오류: 인스펙터에서 Next Scene Path를 지정해 주세요!")
	) # 이 괄호가 func() 블록을 닫아줍니다.
