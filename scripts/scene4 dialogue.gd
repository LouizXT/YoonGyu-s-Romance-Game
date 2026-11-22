extends Control

# 노드 참조
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel

# 선택지 버튼 참조
@onready var choice_container: Control = $ChoiceContainer
@onready var choice_button_1: Button = $ChoiceContainer/ChoiceButton1
@onready var choice_button_2: Button = $ChoiceContainer/ChoiceButton2

@export var story_lines: Array = [
	"그렇게 은별이와 대화를 못한지 2주 가까이 지나버렸다.",
	"나를 모른다는데 내가 뭘 할 수 있는데.",
	"물론 노력은 안 한 건 아니다.",
	"대화를 해보려고 여러번 시도를 해봤지만, 내가 말을 걸 때마다 뭔가 바빠 보이거나 교실에 없는 걸 어떻게 하냐고.",
	"하지만 하늘은 나를 아직 버리지 않았나 보다.",
	"동아리 선택이 아직 남아있다.",
	"야. 여자애들은 동아리 뭐 선택할 것 같냐? 난 무조건 여자 많은 곳 들어간다.",
	"그건 내가 더 궁금해. 연애 경험 7번, 여자친구는 4명이었던 너가 그건 더 잘알지 않냐?",
	"반대야 병신아. 아 됐고 그냥 형이 시원하게 물어보고 올게.",
	"올~~ 씹테토남 범서 렛츠기릿~",
	"형이 딱 보여줄게",
	"역시 애가 좀 똘추처럼 보여도 착하긴혀~",
	"야 유승호!",
	"아니... ㄴ너희들 뭐해...?",
	"아니 저 똘추 새1끼가",
	"우리 지금 동아리 정하고 있었어.",
	"그럼 다들 뭘로 정했어?",
	"민아와 나는 봉사 동아리에 들어갈 것 같아.",
	"너가 그걸 알아서 뭐하게?",
	"...",
	"은우야 나랑 아까 봉사 동아리나 댄스부 둘 중에 뭘로 할까 고민하고 있었잖아.",
	"아 그걸 왜 말해줘...",
	"범서 형님 개나이스!!!", # 22
	"좋아 봉사 동아리나 댄스부 중에 하나라... 은별이는 어디로 갈까?",
]

@export var character_names: Array = [
	"윤규", "윤규", "윤규", "윤규", "윤규", "윤규",
	"범서", "윤규", "범서", "윤규", "범서", "윤규",
	"범서", "범서", "윤규", "승호", "범서", "승호",
	"은우", "범서", "은별", "은우", "윤규", "윤규",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

@export_file("*.tscn") var choice_1_scene_path: String = "res://scenes/scene4-1.tscn"
@export_file("*.tscn") var choice_2_scene_path: String = "res://scenes/scene4-1.tscn"
@export_file("*.tscn") var next_scene_path: String 

# 효과음 변수
@export var nice_sfx: AudioStream 

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false # 대사 전환(페이드) 중에는 false라서 입력을 무시한다
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)

func _ready():
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	character_name_label.text = ""
	self.visible = true 
	
	if choice_container:
		choice_container.visible = false
		choice_container.modulate.a = 0.0
	
	if text_label:
		text_label.bbcode_enabled = true
		text_label.visible_characters = 0

	dialogue_box.z_index = 1
	text_label.z_index = 1
	character_name_label.z_index = 1
	
	if black_screen:
		black_screen.z_index = 0 
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1) 
		var tween = get_tree().create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.5)
		await tween.finished
		black_screen.visible = false
		black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		await get_tree().create_timer(1.5).timeout

	start_story()
	SoundManager.play_music(load("res://미연시 게임 자료/배경음악, 효과음/씬4 BGM.mp3"))

func start_story():
	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	
	var tween = create_tween()
	tween.tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	tween.finished.connect(func():
		var char_count = text_label.get_total_character_count()
		is_animating = true
		is_active = true # 타이핑이 시작되면 입력(스킵)을 받는다
		type_tween = create_tween()
		type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
		type_tween.finished.connect(func(): _on_line_typed())
	)

func _input(event):
	if not is_active: return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if is_animating:
			_skip_typing()
		else:
			show_next_line()

# 타이핑 중 입력: 타이핑 트윈을 끝까지 즉시 진행시켜 대사 전체를 보여준다.
# finished 콜백(_on_line_typed 등)은 여기서 한 번만 실행되고, 끝난 트윈이 나중에 값을 다시 덮어쓰지 않는다.
func _skip_typing():
	if type_tween and type_tween.is_valid():
		type_tween.custom_step(9999.0)
	text_label.visible_characters = -1
	is_animating = false

func _display_current_line():
	is_animating = true
	
	# [수정됨] 22번째 대사일 때 효과음 재생
	if current_line_index == 22:
		if nice_sfx:
			# play_sfx(소리파일, 페이드시간, 음량)
			# 페이드시간: 1.0초 / 음량: 0.3 (30%)
			SoundManager.play_sfx(nice_sfx, 1.0, 0.3)

	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	
	character_name_label.modulate.a = 0.0
	text_label.modulate.a = 0.0
	
	var fade_tween = create_tween()
	fade_tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	fade_tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	
	if current_line_index == 6:
		dialogue_box.modulate.a = 0.0
		fade_tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	
	fade_tween.finished.connect(func():
		var char_count = text_label.get_total_character_count()
		is_animating = true
		is_active = true # 타이핑이 시작되면 입력(스킵)을 받는다
		type_tween = create_tween()
		type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
		type_tween.finished.connect(func(): _on_line_typed())
	)

func _on_line_typed():
	is_animating = false
	is_active = true

func show_next_line():
	is_active = false
	is_animating = true
	
	var fade_tween = create_tween()
	fade_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	fade_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	
	if current_line_index == 5:
		fade_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
		if black_screen:
			fade_tween.parallel().tween_property(black_screen, "color:a", 0.0, fade_duration)
		fade_tween.tween_interval(1.0)
	else:
		fade_tween.tween_interval(0.2)
	
	fade_tween.finished.connect(func():
		if current_line_index + 1 < story_lines.size():
			current_line_index += 1
			_display_current_line()
		else:
			show_choices()
	)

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
			
			# [추가] 선택지가 페이드인 될 때 배경음악 페이드아웃 (0%로 2초 동안)
			tween.parallel().tween_property(choice_container, "modulate:a", 1.0, fade_duration)
			
			# SoundManager의 set_bgm_volume 사용 (0.0은 0%, 2.0은 2초 동안)
			SoundManager.set_bgm_volume(0.0, 2.0)
			# 22번째 대사의 효과음이 아직 나오고 있으면 BGM과 함께 줄인다 (#48)
			SoundManager.fade_out_sfx(2.0)
			
			if not choice_button_1.pressed.is_connected(_on_choice_1_pressed):
				choice_button_1.pressed.connect(_on_choice_1_pressed)
			if not choice_button_2.pressed.is_connected(_on_choice_2_pressed):
				choice_button_2.pressed.connect(_on_choice_2_pressed)
		)

func _on_choice_1_pressed():
	if choice_1_scene_path != "":
		SoundManager.change_scene_with_fade(choice_1_scene_path)

func _on_choice_2_pressed():
	if choice_2_scene_path != "":
		SoundManager.change_scene_with_fade(choice_2_scene_path)