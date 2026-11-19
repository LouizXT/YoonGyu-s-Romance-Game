extends Control

# 1. 노드 참조
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var character_name_label: Label = $CharacterNameLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen

# 2. 대사 데이터 (복구 완료)
@export_group("Dialogue Data")
@export var story_lines: Array = [
    "아 시발 꿈",
    "윤규야 언제까지 잘거야! 이제 고등학생도 됐는데 부지런하..",
    "아 알았어요!! 일어날게요",
    "오랜만에 꾸는 꿈이었는데..",
    "다녀오겠습니다.",
]

@export var character_names: Array = [
    "윤규",
    "엄마",
    "윤규",
    "윤규",
    "윤규",
]

# 3. 연출 및 사운드 설정
@export_group("Scene Settings")
@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
@export_file("*.tscn") var next_scene_path: String 
@export var start_sfx: AudioStream       # 효과음 (한 번 재생)
@export var background_music: AudioStream # 배경음악 (페이드인 예정)

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 페이드인+타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)

# 4. 메인 실행 로직
func _ready():
    # [초기화] 모든 UI 요소를 투명하게 설정
    dialogue_box.modulate.a = 0.0
    text_label.modulate.a = 0.0
    character_name_label.modulate.a = 0.0
    self.visible = true
    
    if text_label:
        text_label.bbcode_enabled = true
        text_label.visible_characters = 0

    if black_screen:
        black_screen.visible = true
        black_screen.color = Color(0, 0, 0, 1)
        var tween = create_tween()
        tween.tween_property(black_screen, "color:a", 0.0, 1.5)
        await tween.finished
        black_screen.visible = false

    # [중요] 배경음악을 먼저 '재생'만 시켜두고, 볼륨은 즉시 0%로!
    if background_music:
        SoundManager.play_music(background_music)
        SoundManager.set_bgm_volume(0.0) # 여기서 0%로 확 줄여버립니다.

    # 그 다음에 효과음을 재생합니다.
    if start_sfx:
        SoundManager.play_sfx(start_sfx)
        # 효과음 길이만큼 '기다리는' 동안 BGM은 0% 상태를 유지하게 됩니다.
        await get_tree().create_timer(start_sfx.get_length()).timeout

    # 효과음이 끝나면 다시 BGM 볼륨을 50%로 서서히 키웁니다.
    if background_music:
        SoundManager.set_bgm_volume(0.5, 1.0) # 1초 동안 스윽~
    
    start_story()

# --- 대화 시스템 함수들 ---

func start_story():
    is_active = true
    _display_current_line()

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
    
    # 대화창 페이드인 (첫 번째 라인에서만 실행)
    if dialogue_box.modulate.a < 0.1: 
        tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
    
    tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
    tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
    
    # 타이핑 효과
    var total_chars = text_label.get_total_character_count()
    if total_chars == 0: total_chars = text_label.text.length()
    
    tween.tween_property(text_label, "visible_characters", total_chars, total_chars * typing_speed)
    tween.finished.connect(func(): is_animating = false)

func _input(event):
    if not is_active or is_transitioning: return
    # 클릭이나 스페이스바 입력 시
    if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
        if is_animating:
            # 애니메이션 중이면 즉시 전체 글자 표시
            _skip_typing()
        else:
            # 애니메이션 끝났으면 다음 라인으로
            show_next_line()

func show_next_line():
    is_transitioning = true # 다음 대사가 시작될 때까지 입력 무시
    current_line_index += 1
    if current_line_index < story_lines.size():
        var tween = create_tween()
        # 이전 텍스트 페이드아웃 후 다음 라인 표시
        tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration * 0.5)
        tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration * 0.5)
        tween.tween_interval(0.2)
        tween.finished.connect(func(): _display_current_line())
    else:
        play_final_sequence()

func play_final_sequence():
    is_active = false
    is_animating = true
    var tween = create_tween()
    tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
    tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
    tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
    tween.tween_interval(1.5)
    tween.tween_callback(func(): if black_screen: black_screen.visible = true)
    tween.tween_property(black_screen, "color:a", 1.0, 1.0)
    tween.tween_interval(0.5)
    tween.tween_callback(_change_scene_safely)

func _change_scene_safely():
    if next_scene_path != "":
        get_tree().change_scene_to_file(next_scene_path)
    else:
        # 예비 경로
        get_tree().change_scene_to_file("res://scenes/scene2.tscn")