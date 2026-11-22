extends Control
## [#22 비교용] Scene 1 을 Dialogue Manager 로 옮긴 버전.
## 대사·화자·조건은 scene1.dialogue 에 있고, 이 스크립트는 "화면에 보여 주는 일"만 한다.
## 연출(페이드, 알람, BGM, 타이핑)은 원래 scene1 dialouge.gd 와 같게 맞췄다.
## 이 스크립트는 씬마다 복사하지 않고 모든 씬이 같이 쓰는 재생기가 될 수 있다.

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var character_name_label: Label = $CharacterNameLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen

@export var dialogue_resource: DialogueResource
@export var start_title: String = "start"
@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
@export_file("*.tscn") var next_scene_path: String
@export var start_sfx: AudioStream

## 대사 파일의 `do set_flag(...)` 가 여기로 들어온다.
## 실제 게임에서는 GameState autoload 가 이 자리를 맡는다(호감도·플래그의 유일한 출처).
var flags: Dictionary = {}

var current_line: DialogueLine
var is_animating := false
var is_active := false
var is_transitioning := false
var type_tween: Tween
var lines_shown := 0


func set_flag(flag_name: String) -> void:
	flags[flag_name] = true
	print("[DM] flag set: ", flag_name)


func _ready() -> void:
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	text_label.bbcode_enabled = true
	text_label.visible_characters = 0

	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 1)
	var tween := create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, 1.5)
	await tween.finished
	black_screen.visible = false

	# 원본 scene1 과 같이: 알람 효과음 길이만큼 기다린 뒤 대사 시작 (BGM 은 루트의 scene_1.gd 가 재생)
	if start_sfx:
		SoundManager.play_sfx(start_sfx)
		await get_tree().create_timer(start_sfx.get_length()).timeout

	is_active = true
	_advance(start_title)


func _advance(key: String) -> void:
	is_transitioning = true
	# extra_game_states 에 self 를 넘겨서 대사 파일의 `do set_flag()` 가 이 노드를 찾게 한다.
	current_line = await DialogueManager.get_next_dialogue_line(dialogue_resource, key, [self])
	if current_line == null:
		_play_final_sequence()
		return

	if lines_shown > 0:
		var out := create_tween()
		out.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration * 0.5)
		out.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration * 0.5)
		out.tween_interval(0.2)
		await out.finished
	_display_line()


func _display_line() -> void:
	is_transitioning = false
	is_animating = true
	lines_shown += 1
	character_name_label.text = current_line.character
	text_label.text = current_line.text
	text_label.visible_characters = 0
	print("[DM] line ", lines_shown, ": ", current_line.character, " | ", current_line.text)

	var tween := create_tween()
	type_tween = tween
	if dialogue_box.modulate.a < 0.1:
		tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 1.0, fade_duration)
	var char_count := text_label.get_total_character_count()
	tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
	tween.finished.connect(func(): is_animating = false)


func _input(event: InputEvent) -> void:
	if not is_active or is_transitioning:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if is_animating:
			if type_tween and type_tween.is_valid():
				type_tween.custom_step(9999.0)
			text_label.visible_characters = -1
			is_animating = false
		else:
			_advance(current_line.next_id)


func _play_final_sequence() -> void:
	is_active = false
	print("[DM] timeline end. lines=", lines_shown, " flags=", flags)
	var tween := create_tween()
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	tween.tween_interval(1.5)
	tween.tween_callback(func(): black_screen.visible = true)
	tween.tween_property(black_screen, "color:a", 1.0, 1.0)
	tween.tween_interval(0.5)
	tween.tween_callback(func():
		if next_scene_path != "":
			get_tree().change_scene_to_file(next_scene_path))
