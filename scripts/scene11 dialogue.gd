extends Control

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel


@export var story_lines: Array = [
	"하...하...하...",
	"콜록콜록",
	"괜히 뛰어버렸네.",
	"하...",
	"굳이 말할 필요는 없었으려나...",
	"하지만 다시 친하게 지내고 싶은걸...",
]

@export var character_names: Array = [
	"은별",
	"은별",
	"은별",
	"은별",
	"은별",
	"은별",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05

@export_file("*.tscn") var next_scene_path: String

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)
const SECOND_DIALOGUE_LINE_INDEX: int = 1
const SECOND_DIALOGUE_PAUSE: float = 0.5
const END_SCENE_DELAY: float = 1.0

var ending_transition_started: bool = false

func _ready():
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	character_name_label.text = ""
	self.visible = true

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
		else:
			show_next_line()

# 타이핑 중 입력: 타이핑 트윈을 끝까지 즉시 진행시켜 대사 전체를 보여준다.
# finished 콜백은 여기서 한 번만 실행되고, 끝난 트윈이 나중에 값을 다시 덮어쓰지 않는다.
func _skip_typing():
	if type_tween and type_tween.is_valid():
		type_tween.custom_step(9999.0)
	text_label.visible_characters = -1
	is_animating = false

func _display_current_line(include_dialogue_box_fade_in: bool = false):
	is_transitioning = true
	is_animating = true
	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	character_name_label.modulate.a = 0.0
	text_label.modulate.a = 0.0
	var fade_tween = create_tween()
	if include_dialogue_box_fade_in:
		dialogue_box.modulate.a = 0.0
		fade_tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	fade_tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	fade_tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	fade_tween.finished.connect(func():
		var char_count = text_label.get_total_character_count()
		is_transitioning = false # 타이핑 시작: 다시 입력(스킵)을 받는다
		type_tween = create_tween()
		type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
		type_tween.finished.connect(func():
			is_animating = false
		)
	)

func show_next_line():
	is_transitioning = true # 다음 대사가 타이핑을 시작할 때까지 입력 무시
	if current_line_index + 1 < story_lines.size():
		if current_line_index == SECOND_DIALOGUE_LINE_INDEX:
			is_active = false
			var second_line_tween = create_tween()
			second_line_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
			second_line_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
			second_line_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
			second_line_tween.tween_interval(SECOND_DIALOGUE_PAUSE)
			second_line_tween.finished.connect(func():
				current_line_index += 1
				is_active = true
				_display_current_line(true)
			)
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
		start_end_transition()

func start_end_transition():
	if ending_transition_started:
		return
	ending_transition_started = true
	is_active = false
	is_animating = true

	var fade_out_tween = create_tween()
	fade_out_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	fade_out_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	fade_out_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	await fade_out_tween.finished

	await get_tree().create_timer(END_SCENE_DELAY).timeout

	if black_screen:
		black_screen.visible = true
		black_screen.mouse_filter = Control.MOUSE_FILTER_STOP
		black_screen.color = Color(0, 0, 0, 0)
		var bg_fade_tween = create_tween()
		bg_fade_tween.tween_property(black_screen, "color:a", 1.0, fade_duration)
		await bg_fade_tween.finished

	if next_scene_path != "":
		get_tree().change_scene_to_file(next_scene_path)
	else:
		push_warning("next_scene_path is empty.")
		is_animating = false
