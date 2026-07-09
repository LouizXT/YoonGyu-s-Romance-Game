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
	if not is_active:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
		if is_animating:
			text_label.visible_characters = -1
			is_animating = false
		else:
			show_next_line()

func _display_current_line():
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
	var type_tween = create_tween()
	type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
	type_tween.finished.connect(func():
		is_animating = false
	)

func show_next_line():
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
