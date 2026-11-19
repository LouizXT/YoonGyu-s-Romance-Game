extends Control

# 노드 참조 (씬 트리 이름과 정확히 일치해야 함)
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel

# 중간중간 효과음 삽입!
@export var story_lines: Array = [
    "둘만 있을 기회를 놓칠 수는 없지. 이번에야말로 내가 알던 은별이가 맞는지 물어보겠어.",
	"그 정도야 충분히 가능하지.",
	"보건실이면… 1층에 있나?",
	"(묵묵히 걸어가는 은별)",
	"보건실이 어디있는지는 몰라서 너만 따라간다?",
	"(묵묵히 앞서서 걸어가는 은별)",
	"보건실 들려본 적 있어?",
	"(묵묵히 걸어가는 은별)",
	"오늘이 첫시간이라 그런가 활동이 빡세지는 않았네.",
	"그건 우리가 쉬운 일들을 맡아서 그런거지. 원래 봉사 활동은 이렇게 쉽지는 않아.",
	"봉사 활동을 많이 했나봐?",
	"중학교 때부터 많이 했었지.",
	"대단하네. 봉사를 시작하게 된 계기 같은게 있는거야?",
	"그건 말 못해줘.",
	"아 글쿠나…",
	"그냥 물어보지 말까… 안 말해줄 거 같은데…",
	"아니야 오늘 물어보기로 마음 먹었잖아! 물어보는거야!",
	"은별아.",
	"왜?",
	"솔직하게 말해주라. 정말로 우리 예전에 만난 적 없어?",
	"(멈춰서서 고민하는 은별)",
	"(그런 은별을 바라보는 윤규)",
	"그래 맞아. 우리 전에 만난 적이 있어.",
	"만난 적 있는 정도가 아니지! 우리 엄청 친했었잖아... 왜 나를 모른 척 한거야?",
	"...그것도 말해줄 수 없어... 미안.",
	"(도망치는 은별)",
	"...........",
	"저 쪽 방향 아닌데...",
]

# 각 대사에 해당하는 인물 이름
@export var character_names: Array = [
    "윤규",
	"윤규",
	"윤규",
	"   ",
	"윤규",
	"   ",
	"윤규",
	"   ",
	"윤규",
	"은별",
	"윤규",
	"은별",
	"윤규",
	"은별",
	"윤규",
	"윤규",
	"윤규",
	"윤규",
	"은별",
	"윤규",
	"   ",
	"   ",
	"은별",
	"윤규",
	"은별",
	"   ",
	"윤규",
	"윤규",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

# [중요] 여기에 파일 경로가 반드시 지정되어야 오류가 안 납니다!
@export_group("Scene Settings")
@export_file("*.tscn") var next_scene_path: String 
@export_group("Audio Settings")
@export var bgm: AudioStream # 배경음악 파일 넣는 곳

var bgm_player: AudioStreamPlayer

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)
var has_mid_pause_played: bool = false
var has_mid_pause_played_2: bool = false
var has_mid_pause_played_3: bool = false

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
		
	# 배경음악 플레이어 생성 및 재생
	if bgm:
		bgm_player = AudioStreamPlayer.new()
		add_child(bgm_player)
		bgm_player.stream = bgm
		bgm_player.play()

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
		if (current_line_index == 1 and not has_mid_pause_played) \
			or (current_line_index == 14 and not has_mid_pause_played_2) \
			or (current_line_index == 7 and not has_mid_pause_played_3):
			if current_line_index == 1:
				has_mid_pause_played = true
			elif current_line_index == 14:
				has_mid_pause_played_2 = true
			else:
				has_mid_pause_played_3 = true
			play_mid_pause_then_resume()
			return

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

func play_mid_pause_then_resume():
	is_active = false
	is_animating = true

	var pause_tween = create_tween()
	pause_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	pause_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	pause_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	pause_tween.tween_interval(2.0)
	pause_tween.tween_callback(func():
		current_line_index += 1
		character_name_label.text = character_names[current_line_index]
		text_label.text = story_lines[current_line_index]
		text_label.visible_characters = 0
	)
	pause_tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	pause_tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	pause_tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	pause_tween.finished.connect(func():
		is_active = true
		var char_count = text_label.get_total_character_count()
		is_transitioning = false # 타이핑 시작: 다시 입력(스킵)을 받는다
		type_tween = create_tween()
		type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
		type_tween.finished.connect(func(): is_animating = false)
	)

func play_final_sequence():
	is_active = false
	is_animating = true
	
	var tween = create_tween()
	# 대화창, 텍스트, 이름표를 동시에 페이드아웃
	tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	
	if bgm_player:
		tween.parallel().tween_property(bgm_player, "volume_db", -80.0, fade_duration)
	
	tween.tween_interval(0.5)
	
	# 검은 화면 암전
	if black_screen:
		black_screen.visible = true
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)
	tween.tween_interval(1.5) # 1.5초 대기
	tween.tween_callback(func():
		# 경로가 비어있지 않은지만 확인합니다.
		if next_scene_path != "":
			get_tree().change_scene_to_file(next_scene_path)
		else:
			print("오류: 인스펙터에서 Next Scene Path를 지정해 주세요!")
	) # 이 괄호가 func() 블록을 닫아줍니다.
