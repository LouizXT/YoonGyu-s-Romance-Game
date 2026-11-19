extends Control

# 노드 참조 (씬 트리 이름과 정확히 일치해야 함)
@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var background_sprite: Sprite2D = $"../../ParallaxLayer/Sprite2D"
@onready var background_anim_sprite: Sprite2D = $"../../ParallaxLayer/BackgroundAnim"
@onready var background_anim_player: AnimationPlayer = $"../../ParallaxLayer/BackgroundAnim/AnimationPlayer"

@export var story_lines: Array = [
	"[center]우리 나중에 커서도 꼭 같이 있자![/center]",
	"[center]웅, 약속해![/center]"
]
@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

# [중요] 여기에 파일 경로가 반드시 지정되어야 오류가 안 납니다!
@export_group("Scene Settings")
@export_file("*.tscn") var next_scene_path: String 
@export_group("Audio Settings")
@export var bgm: AudioStream # 배경음악 파일 넣는 곳

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)
var is_final_sequence_running: bool = false

func _ready():
	# 1. 초기 상태: 대화창 요소들 투명하게
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	self.visible = true # 부모는 켜두되 자식들을 조절
	
	# 2. 검은 화면 완전 봉인
	if black_screen:
		black_screen.visible = false
		black_screen.color.a = 0.0 # 알파값 강제 0
		black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	if text_label:
		text_label.bbcode_enabled = true
		text_label.visible_characters = 0

	if background_sprite:
		background_sprite.modulate.a = 1.0
	if background_anim_sprite:
		background_anim_sprite.modulate.a = 0.0
		
	# SoundManager(오토로드)에서 재생해 씬 전환 후에도 유지
	if bgm:
		SoundManager.play_music(bgm)

	# 3. 씬 시작 후 1.5초 대기 후 대사 시작
	await get_tree().create_timer(1.5).timeout
	start_story()

func start_story():
	var tween = create_tween()
	tween.tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	tween.finished.connect(func():
		is_active = true
		_display_current_line()
	)

func _input(event):
	if not is_active: return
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
	is_animating = true
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	type_tween = create_tween()
	type_tween.tween_property(text_label, "visible_characters", text_label.get_total_character_count(), text_label.get_total_character_count() * typing_speed)
	type_tween.finished.connect(func(): is_animating = false)

func show_next_line():
	current_line_index += 1
	if current_line_index < story_lines.size():
		_display_current_line()
	else:
		play_final_sequence()

func play_final_sequence():
	if is_final_sequence_running:
		return
	is_final_sequence_running = true
	is_active = false
	is_animating = true
	
	var tween = create_tween()
	# 대화창 먼저 사라짐
	tween.tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.finished.connect(_on_dialogue_hidden)

func _on_dialogue_hidden():
	if background_sprite:
		var fade_tween = create_tween()
		fade_tween.tween_property(background_sprite, "modulate:a", 0.0, 1.0)
		fade_tween.tween_interval(1.0)
		fade_tween.finished.connect(_play_background_animation)
	else:
		var delay_tween = create_tween()
		delay_tween.tween_interval(1.0)
		delay_tween.finished.connect(_play_background_animation)

func _play_background_animation():
	if background_anim_sprite:
		var fade_in_tween = create_tween()
		fade_in_tween.tween_property(background_anim_sprite, "modulate:a", 1.0, fade_duration)
		fade_in_tween.finished.connect(_start_background_animation)
	else:
		_start_background_animation()

func _start_background_animation():
	if background_anim_player:
		if background_anim_player.has_animation("background_sfx"):
			background_anim_player.play("background_sfx")
		else:
			var names := background_anim_player.get_animation_list()
			if names.size() > 0:
				background_anim_player.play(names[0])
			else:
				_finish_scene_transition()
				return
		background_anim_player.animation_finished.connect(_on_background_animation_finished, CONNECT_ONE_SHOT)
	else:
		_finish_scene_transition()

func _on_background_animation_finished(_anim_name: StringName):
	_finish_scene_transition()

func _finish_scene_transition():
	# 경로가 정상적으로 설정되었을 때만 즉시 이동
	if next_scene_path != "" and next_scene_path != "res://":
		get_tree().change_scene_to_file(next_scene_path)
	else:
		print("오류: 인스펙터에서 Next Scene Path를 지정해 주세요!")
