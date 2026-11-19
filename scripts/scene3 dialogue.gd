extends Control

# 노드 참조 (씬 트리 이름과 정확히 일치해야 함)
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var character_name_label: Label = $CharacterNameLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen

# 대사 내용 (인스펙터에서 수정 가능)
@export var story_lines: Array = [
	"만나서 반가워요. 여러분의 담임을 맡은 고다솜 선생님이에요. 올 한해 잘 부탁드려요.",
	"그럼 출석 먼저 불러볼까요?",
	"아까 그 애 분명 은별이가 맞는 것 같은데...",
	"7번 나은별~",
	"ㄴ넵!",
	"뭐야 귀여워",
	"예??? ㅇㄱ ㅈㅉㅇㅇ?? 은별이? 방금 나은별이라고 하셨지?? 은별이 맞잖아!",
	"왜 모른 척 한거지? 그냥 나를 잊은 건가? 진짜 나를 잊은 거라면...",
	"19번 이윤규.",
	"그건 좀 충격인데...",
	"저기 윤규야? 뭐가 그렇게 충격인거니?",
	"저를 모른다니 그건 좀 충격이지 않나요?",
	"너 윤규 아니야?",
	"저 윤규 맞아요.",
	"뭐야 저새기",
]

# 각 대사에 해당하는 인물 이름
@export var character_names: Array = [
	"선생님",
	"선생님",
	"윤규",
	"선생님",
	"윤규",
	"반 친구들",
	"윤규",
	"윤규",
	"선생님",
	"윤규",
	"선생님",
	"윤규",
	"선생님",
	"윤규",
	"반 친구들",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

@export_group("Scene Settings")
# [중요] 여기에 파일 경로가 반드시 지정되어야 오류가 안 납니다!
@export_file("*.tscn") var next_scene_path: String 
@export_group("Audio Settings")
@export var bgm: AudioStream

var bgm_player: AudioStreamPlayer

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

	# 검은 화면 페이드인 처리 (씬 시작 시 밝아짐)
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

	# 배경음악 플레이어 생성 및 재생
	if bgm:
		bgm_player = AudioStreamPlayer.new()
		add_child(bgm_player)
		bgm_player.stream = bgm
		bgm_player.play()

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
	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	
	var tween = create_tween()
	type_tween = tween
	
	# 대화창 페이드인 (처음에만 혹은 필요시)
	if dialogue_box.modulate.a < 0.9:
		tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	
	tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	
	# 글자 타이핑 효과
	tween.tween_property(text_label, "visible_characters", text_label.get_total_character_count(), text_label.get_total_character_count() * typing_speed)
	tween.finished.connect(func(): is_animating = false)

func show_next_line():
	is_transitioning = true # 다음 대사가 시작될 때까지 입력 무시
	current_line_index += 1
	if current_line_index < story_lines.size():
		var tween = create_tween()
		# 텍스트와 이름만 살짝 페이드아웃 후 다음 대사
		tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration * 0.5)
		tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration * 0.5)
		
		tween.tween_interval(0.2)
		tween.finished.connect(func(): _display_current_line())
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
	
	# 배경음악 페이드아웃
	if bgm_player:
		tween.parallel().tween_property(bgm_player, "volume_db", -80.0, fade_duration)
	
	tween.tween_interval(0.5)
	
	# 검은 화면 암전 (씬 종료)
	if black_screen:
		black_screen.visible = true
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)
	
	tween.tween_interval(1.5)

	# 씬 전환
	tween.tween_callback(func():
		if next_scene_path != "":
			get_tree().change_scene_to_file(next_scene_path)
		else:
			print("오류: 인스펙터에서 Next Scene Path를 지정해 주세요!")
	) 