extends Control

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var character_name_label: Label = $CharacterNameLabel

@export var story_lines: Array = [
	"이런 멍청한 선택을 할 수는 없지... 다시 생각해보자.",
]

@export var character_names: Array = [
	"윤규",
]

@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
@export_file("*.tscn") var next_scene_path: String = "res://scenes/scene10.tscn"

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
		var type_tween = create_tween()
		type_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
		type_tween.finished.connect(func():
			is_animating = false
		)
	)

func show_next_line():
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
		if next_scene_path == "res://scenes/scene10.tscn":
			SoundManager.skip_to_scene10_choices = true
		var error = get_tree().change_scene_to_file(next_scene_path)
		if error != OK:
			print("? ?? ??: ", next_scene_path)
	else:
		SoundManager.skip_to_scene10_choices = true
		get_tree().change_scene_to_file("res://scenes/scene10.tscn")
