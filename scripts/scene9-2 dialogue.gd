extends Control

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel

@export var story_lines: Array = [
	"야 듣고 있어? 물 좀 가져다 달라니까.",
	"아 알았어 가져다줄게... 기다려",
	"따줄까?",
	"아니 괜찮아. 내가 할 수 있어.",
	"내가 한다니까...",
	"어차피 못 딸 거였으면서...",
	"이 정도는 쉽게 할 수 있었거든?",
	"뭐래 누가 봐도 못 따고 있었거든?",
	"너가 뭘 아냐고 딸 수 있었거든?",
	"둘이 싸울 거면 저리 가서 싸워줄래?",
	"얘가 자꾸 내가 물병을 못 딴다고 하잖아",
	"예~예~ 물 잘 따실 것 같아요~",
	"아 이 새끼 짜증나",
	"둘이 대화한 적 별로 없는데 친한 것 같네. 잘 어울려.",
	"안 어울리거든?",
]

@export var character_names: Array = [
	"은우",
	"윤규",
	"윤규",
	"은우",
	"은우",
	"윤규",
	"은우",
	"윤규",
	"은우",
	"은별",
	"은우",
	"윤규",
	"은우",
	"은별",
	"윤규&은우",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
@export_file("*.tscn") var next_scene_path: String = "res://scenes/title.tscn"

var current_line_index: int = 0
var is_animating: bool = false
var is_active: bool = false
var is_transitioning: bool = false # 대사 전환(페이드) 중에는 입력을 무시한다
var type_tween: Tween # 진행 중인 타이핑 트윈 (스킵 시 즉시 끝내기 위해 보관)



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

func _display_current_line():
	is_transitioning = true
	character_name_label.text = character_names[current_line_index]
	text_label.text = story_lines[current_line_index]
	text_label.visible_characters = 0
	character_name_label.modulate.a = 0.0
	text_label.modulate.a = 0.0
	var fade_tween = create_tween()
	fade_tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	fade_tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	fade_tween.finished.connect(func():
		_start_typewriter()
	)

func _start_typewriter():
	is_animating = true
	var char_count = text_label.get_total_character_count()
	is_transitioning = false # 타이핑 시작: 다시 입력(스킵)을 받는다
	type_tween = create_tween()
	type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
	type_tween.finished.connect(func():
		is_animating = false
	)

func show_next_line():
	is_transitioning = true # 다음 대사가 타이핑을 시작할 때까지 입력 무시
	if current_line_index + 1 < story_lines.size():
		if current_line_index == 1 or current_line_index == 3:
			is_animating = true
			var transition_tween = create_tween()
			transition_tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
			transition_tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
			transition_tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
			transition_tween.tween_interval(1.0)
			transition_tween.finished.connect(func():
				current_line_index += 1
				character_name_label.text = character_names[current_line_index]
				text_label.text = story_lines[current_line_index]
				text_label.visible_characters = 0
				dialogue_box.modulate.a = 0.0
				text_label.modulate.a = 0.0
				character_name_label.modulate.a = 0.0

				var fade_in_tween = create_tween()
				fade_in_tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
				fade_in_tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
				fade_in_tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
				fade_in_tween.finished.connect(func():
					_start_typewriter()
				)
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
		play_final_sequence()

func play_final_sequence():
	is_active = false
	is_animating = true

	var tween = create_tween()
	tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	tween.tween_interval(0.5)

	if black_screen:
		black_screen.visible = true
		tween.tween_property(black_screen, "color:a", 1.0, 1.0)

	tween.tween_interval(1.5)
	tween.tween_callback(Callable(self, "_change_to_next_scene"))

func _change_to_next_scene():
	if next_scene_path != "":
		var error = get_tree().change_scene_to_file(next_scene_path)
		if error != OK:
			print("씬 로드 실패: ", next_scene_path)
	else:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
