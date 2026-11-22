extends Control
## [#22 비교용] Dialogue Manager 공용 재생기.
## 대사·화자·선택지·조건은 .dialogue 파일에 있고, 이 스크립트는 "화면에 보여 주는 일"만 한다.
## Scene 1 과 Scene 4 가 같은 스크립트를 쓴다. 연출은 원본 씬 스크립트와 같게 맞췄다.
##
## 대사 파일에서 쓸 수 있는 연출 태그:
##   [#sfx=이름]   이 줄을 보여 줄 때 sfx_by_tag[이름] 효과음 재생
##   [#box_fade]   이 줄 앞에서 대화창을 내렸다가 다시 올림 (장면 전환)

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var character_name_label: Label = $CharacterNameLabel
@onready var dialogue_box: TextureRect = $DialogueBox
@onready var black_screen: ColorRect = $BlackScreen
@onready var choice_container: Control = get_node_or_null("ChoiceContainer")

@export var dialogue_resource: DialogueResource
@export var start_title: String = "start"
@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
@export_file("*.tscn") var next_scene_path: String
## 대사 시작 전에 한 번 재생하고 그 길이만큼 기다리는 효과음 (Scene 1 알람)
@export var start_sfx: AudioStream
## [#sfx=이름] 태그로 재생할 효과음
@export var sfx_by_tag: Dictionary = {}

## 대사 파일의 `do set_flag()`, `do set_choice()`, `if get_choice()` 가 여기로 들어온다.
## 실제 게임에서는 GameState autoload 가 이 자리를 맡는다(호감도·플래그의 유일한 출처).
var flags: Dictionary = {}
var choices: Dictionary = {}

var current_line: DialogueLine
var is_animating := false
var is_active := false
var is_transitioning := false
var is_choosing := false
var type_tween: Tween
var lines_shown := 0


func set_flag(flag_name: String) -> void:
	flags[flag_name] = true
	print("[DM] flag set: ", flag_name)


func set_choice(key: String, value: String) -> void:
	choices[key] = value
	print("[DM] choice set: ", key, " = ", value)


func get_choice(key: String) -> String:
	return choices.get(key, "")


func _ready() -> void:
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	text_label.bbcode_enabled = true
	text_label.visible_characters = 0
	if choice_container:
		choice_container.visible = false
		choice_container.modulate.a = 0.0

	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 1)
	var tween := create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, 1.5)
	await tween.finished
	black_screen.visible = false
	black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 원본 scene1 과 같이: 알람 효과음 길이만큼 기다린 뒤 대사 시작 (BGM 은 루트 스크립트가 재생)
	if start_sfx:
		SoundManager.play_sfx(start_sfx)
		await get_tree().create_timer(start_sfx.get_length()).timeout

	is_active = true
	_advance(start_title)


func _advance(key: String) -> void:
	is_transitioning = true
	# extra_game_states 에 self 를 넘겨서 대사 파일의 do/if 가 이 노드의 함수를 찾게 한다.
	var next_line: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue_resource, key, [self])
	if next_line == null:
		_play_final_sequence()
		return

	if lines_shown > 0:
		var out := create_tween()
		out.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration * 0.5)
		out.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration * 0.5)
		if next_line.has_tag("box_fade"):
			out.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
			out.tween_interval(1.0)
		else:
			out.tween_interval(0.2)
		await out.finished
	current_line = next_line
	_display_line()


func _display_line() -> void:
	is_transitioning = false
	is_animating = true
	lines_shown += 1
	character_name_label.text = current_line.character
	text_label.text = current_line.text
	text_label.visible_characters = 0
	print("[DM] line ", lines_shown, ": ", current_line.character, " | ", current_line.text)

	var sfx_key := current_line.get_tag_value("sfx")
	if sfx_key != "" and sfx_by_tag.has(sfx_key):
		SoundManager.play_sfx(sfx_by_tag[sfx_key], 1.0, 0.3)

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
	if not is_active or is_transitioning or is_choosing:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if is_animating:
			if type_tween and type_tween.is_valid():
				type_tween.custom_step(9999.0)
			text_label.visible_characters = -1
			is_animating = false
		elif current_line.responses.size() > 0:
			_show_choices()
		else:
			_advance(current_line.next_id)


## 선택지: 씬에 있는 ChoiceContainer 의 버튼에 대사 파일의 응답 문구를 채운다.
func _show_choices() -> void:
	is_choosing = true
	var buttons: Array = choice_container.get_children().filter(func(n): return n is Button)
	var responses: Array = current_line.responses.filter(func(r): return r.is_allowed)
	print("[DM] choices: ", responses.map(func(r): return r.text))

	var out := create_tween()
	out.parallel().tween_property(dialogue_box, "modulate:a", 0.0, fade_duration)
	out.parallel().tween_property(text_label, "modulate:a", 0.0, fade_duration)
	out.parallel().tween_property(character_name_label, "modulate:a", 0.0, fade_duration)
	await out.finished

	for i in buttons.size():
		var button: Button = buttons[i]
		for c in button.pressed.get_connections():
			button.pressed.disconnect(c.callable)
		button.visible = i < responses.size()
		if button.visible:
			button.text = responses[i].text
			button.pressed.connect(_on_choice_selected.bind(responses[i]))
	choice_container.visible = true
	create_tween().tween_property(choice_container, "modulate:a", 1.0, fade_duration)


func _on_choice_selected(response: DialogueResponse) -> void:
	if not is_choosing:
		return
	print("[DM] selected: ", response.text)
	var out := create_tween()
	out.tween_property(choice_container, "modulate:a", 0.0, fade_duration)
	await out.finished
	choice_container.visible = false
	is_choosing = false
	_advance(response.next_id)


func _play_final_sequence() -> void:
	is_active = false
	print("[DM] timeline end. lines=", lines_shown, " flags=", flags, " choices=", choices)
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
