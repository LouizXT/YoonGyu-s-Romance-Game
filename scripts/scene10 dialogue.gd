extends Control

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel

@onready var choice_container: Control = $ChoiceContainer
@onready var choice_button_1: Button = $ChoiceContainer/ChoiceButton1
@onready var choice_button_2: Button = $ChoiceContainer/ChoiceButton2

@export var story_lines: Array = [
	"다들 수고했어. 이제 가도 좋아. 그리고 윤규랑 은별이는 잠깐 나 좀 볼 수 있을까?",
	"왜 불렀어?",
	"이 서류 좀 담임 선생님께 전달해 줄 수 있을까?",
]

@export var character_names: Array = [
	"승호",
	"윤규",
	"승호",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

@export_file("*.tscn") var choice_1_scene_path: String = "res://scenes/scene10-1.tscn"
@export_file("*.tscn") var choice_2_scene_path: String = "res://scenes/scene10-2.tscn"
@export_file("*.tscn") var next_scene_path: String

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)
var waiting_choice_input: bool = false
var choices_shown: bool = false
const CHOICE_TRIGGER_LINE_INDEX: int = 2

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

	if black_screen:
		black_screen.visible = true
		black_screen.color = Color(0, 0, 0, 1)
		var tween = get_tree().create_tween()
		tween.tween_property(black_screen, "color:a", 0.0, 1.5)
		await tween.finished
		black_screen.visible = false
		black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		await get_tree().create_timer(1.5).timeout

	var skip_to_choices = SoundManager.skip_to_scene10_choices
	SoundManager.skip_to_scene10_choices = false

	if skip_to_choices:
		show_choices()
	else:
		start_story()

func start_story():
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
	if not is_active or is_transitioning:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if is_animating:
			_skip_typing()
			if current_line_index == CHOICE_TRIGGER_LINE_INDEX:
				waiting_choice_input = true
		else:
			if waiting_choice_input:
				show_choices()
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
		type_tween.finished.connect(func():
			is_animating = false
			waiting_choice_input = (current_line_index == CHOICE_TRIGGER_LINE_INDEX)
		)
	)

func show_next_line():
	is_transitioning = true # 다음 대사가 타이핑을 시작할 때까지 입력 무시
	waiting_choice_input = false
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
	if choices_shown:
		return
	choices_shown = true
	waiting_choice_input = false
	is_active = false
	is_animating = true

	if choice_container:
		# Keep choices hidden until the 3rd line fade-out is fully finished.
		choice_container.visible = true
		choice_container.modulate.a = 0.0
		if not choice_button_1.pressed.is_connected(_on_choice_1_pressed):
			choice_button_1.pressed.connect(_on_choice_1_pressed)
		if not choice_button_2.pressed.is_connected(_on_choice_2_pressed):
			choice_button_2.pressed.connect(_on_choice_2_pressed)

		var fade_out_tween = create_tween()
		fade_out_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
		fade_out_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
		fade_out_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
		fade_out_tween.finished.connect(func():
			var tween = create_tween()
			tween.tween_property(choice_container, "modulate:a", 1.0, fade_duration)
			tween.finished.connect(func():
				is_animating = false
			)
		)

func _on_choice_1_pressed():
	if choice_1_scene_path != "":
		get_tree().change_scene_to_file(choice_1_scene_path)

func _on_choice_2_pressed():
	if choice_2_scene_path != "":
		get_tree().change_scene_to_file(choice_2_scene_path)
