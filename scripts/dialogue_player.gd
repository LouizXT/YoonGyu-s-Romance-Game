extends Control
## 모든 대사 씬이 함께 쓰는 대사 재생기 (#51).
## 대사·화자·선택지는 dialogue/*.dialogue 대본에 있고, 이 스크립트는 화면에 보여 주는 일만 한다.
## 대화창 모양(노드 묶음)은 scenes/dialogue_player.tscn 한 곳에 있고, 각 씬은 이 씬을 인스턴스로 넣는다 (#84).
## 씬마다 다른 연출 시간은 아래 @export 값으로 씬 파일에서 맞춘다.
## 이 스크립트는 그 씬의 루트(DialoguePlayer)에 붙어 있어야 한다. 아래 자식 노드를 이름으로 찾는다.
##
## 대본에서 쓸 수 있는 연출 태그 (그 대사를 보여 주기 직전에 적용):
##   [#sfx=이름]        sfx_by_tag[이름] 효과음 재생
##   [#box_fade=초]     대화창을 내리고 '초'만큼 쉬었다가 다시 올림 (장면 전환)
##   [#blackout]        대화창을 내리고 화면을 검게 덮은 뒤(회상) 다시 올림. 검은 화면은 대화창 뒤에 남는다
## 선택지 태그:
##   - 선택지 문구 [#goto=res://scenes/씬.tscn]   고르면 그 씬으로 바로 이동
##   - 선택지 문구 [#show_locked] [if 조건]       조건이 안 맞아도 숨기지 않고 회색으로 잠가 보여 준다 (#55)
##       잠긴 선택지는 누를 수 없다. 태그가 없는 선택지는 조건이 안 맞으면 예전처럼 숨는다.
##       조건 [if ...] 은 태그 뒤에 쓴다. 앞에 쓰면 뒤의 태그까지 조건식으로 읽힌다.
##
## 다른 씬 안에 넣어 쓰기 (#53, embedded = true):
##   씬이 열려도 자동으로 시작하지 않는다. play(대본, 제목) 으로 원하는 장면을 재생하고,
##   대본이 끝나면 씬을 바꾸는 대신 대화창을 내리고 finished 시그널을 낸다.
##   평일 루프(scenes/weekday_loop.tscn)가 이 방식으로 행동 장면을 재생한다.
##   embedded = false(기본값)인 기존 대사 씬은 예전과 똑같이 동작한다.
##
## 대사 편의 기능 (#115): 대화창 오른쪽 위의 "기록"·"자동"·"스킵" 버튼과 단축키 L·A·S.
##   상태(스킵·자동·기록)는 DialogueControl autoload 가 들고 있고, 이 스크립트는 그 상태대로 대사를 대신 넘긴다.
##   둘 다 꺼져 있으면 예전과 똑같이 동작한다.

## embedded 일 때 play() 로 시작한 대본이 끝나면 낸다. (#53)
signal finished

@onready var text_label: RichTextLabel = $DialogueLabel
@onready var character_name_label: Label = $CharacterNameLabel
@onready var dialogue_box: TextureRect = $DialogueBox
## embedded 모드에서는 _ready 가 null 로 바꾼다 (검은 화면이 없는 것으로 다룬다)
@onready var black_screen: ColorRect = $BlackScreen
## 선택지 버튼은 비어 있다가 _show_choices 가 선택지 수만큼 만든다 (#84)
@onready var choice_container: Control = $ChoiceContainer
## 타이핑이 끝나면 깜박이는 ▼ 표시 (#62)
@onready var next_indicator: CanvasItem = $NextIndicator
## 기록·자동·스킵 버튼 줄 (#115)
@onready var control_bar: Control = $ControlBar
@onready var log_button: Button = $ControlBar/LogButton
@onready var auto_button: Button = $ControlBar/AutoButton
@onready var skip_button: Button = $ControlBar/SkipButton

## 화자별 이름 색 (#62). 여기에 없는 이름은 DEFAULT_NAME_COLOR
const NAME_COLORS := {
	"주인공": Color("9cc8f0"),
	"은별": Color("ffb3cb"),
	"은우": Color("9fe0c6"),
	"범서": Color("ffc48a"),
	"승호": Color("c5e88f"),
	"윤서": Color("cdb6f2"),
}
const DEFAULT_NAME_COLOR := Color("e6e1ea")
const ChoiceButtonScript := preload("res://scripts/choice_button.gd")
const CHOICE_BUTTON_HEIGHT := 110.0
## 스킵 중 연출 시간과 줄 사이 간격 (#115). Engine.time_scale 은 쓰지 않는다
const SKIP_DURATION := 0.02
const SKIP_DELAY := 0.05
## 자동 넘김: 타이핑이 끝난 뒤 기다리는 시간 = 기본 + 글자 수 × 글자당
const AUTO_BASE_DELAY := 1.2
const AUTO_PER_CHAR := 0.02
const BAR_OFF_COLOR := Color(1, 1, 1, 0.88)
const BAR_ON_COLOR := Color(1, 0.7, 0.8, 1)

@export var dialogue_resource: DialogueResource
@export var start_title: String = "start"
@export_file("*.tscn") var next_scene_path: String

@export_group("Timing")
@export var fade_duration: float = 0.6
@export var typing_speed: float = 0.05
## 대사가 바뀔 때 이전 대사를 지우는 시간
@export var line_fade_out: float = 0.6
## 이전 대사를 지운 뒤 다음 대사까지 쉬는 시간
@export var line_gap: float = 0.2
## true: 대화창이 먼저 올라온 뒤 첫 대사가 나온다. false: 대화창과 첫 대사가 함께 나온다
@export var intro_box_first: bool = true
## 마지막 대사 뒤: 대화창을 내리고 암전 전까지 쉬는 시간
@export var end_pause_before_black: float = 0.5
## 마지막 대사 뒤: 암전 시간
@export var end_black_duration: float = 1.0
## 마지막 대사 뒤: 암전 후 다음 씬까지 쉬는 시간
@export var end_pause_after_black: float = 1.5

@export_group("Audio")
## 대사 시작 전에 한 번 재생하고 그 길이만큼 기다리는 효과음 (Scene 1 알람)
@export var start_sfx: AudioStream
## [#sfx=이름] 태그로 재생할 효과음
@export var sfx_by_tag: Dictionary = {}
## [#sfx] 효과음 볼륨 (SoundManager.play_sfx 의 volume)
@export var sfx_volume: float = 0.3
## 0보다 크면 선택지가 나올 때 BGM·효과음을 이 시간 동안 줄인다 (Scene 4)
@export var choice_audio_fade: float = 0.0

@export_group("Scene Change")
## true: 다음 씬으로 갈 때 SoundManager.change_scene_with_fade 를 쓴다
@export var use_sound_manager_fade: bool = false
## 다음 씬을 이 대본 제목부터 시작시킨다 (예: 10-2 → 10 의 "choices")
@export var next_start_title: String = ""

@export_group("Embedded")
## true: 다른 씬 안에 넣어 쓰는 모드 (#53). 자동으로 시작하지 않고 play() 를 기다리며,
## 대본이 끝나면 씬을 바꾸지 않고 finished 시그널을 낸다. 이때 Scene Change 값과 끝 암전은 쓰지 않는다
@export var embedded: bool = false

## 대본의 set / if 가 읽고 쓸 수 있는 추가 상태 객체 (#54). 기본값은 비어 있어 기존 씬은 그대로다.
## 예: 주말 단계(weekend.gd)가 자신을 넣어 데이트 대본이 date_score 를 쓴다.
var extra_game_states: Array = []

var current_line: DialogueLine
var is_active := false
var is_animating := false
var is_transitioning := false
var is_choosing := false
var is_leaving := false
## 대본을 시작해서 아직 끝나지 않았다 (embedded 모드에서 play() 중복을 막는다)
var is_playing := false
var type_tween: Tween
## ChoiceContainer 의 버튼들. 선택지가 더 많아지면 _show_choices 가 만들어 붙이고, 만들 때 pressed 를 버튼 번호로 연결한다
var choice_buttons: Array[Button] = []
## 지금 버튼에 걸려 있는 선택지. 고르는 즉시 비워서 같은 프레임의 두 번째 입력을 무시한다
var offered_responses: Array = []
var indicator_tween: Tween
## 스킵·자동이 다음 줄로 넘기기까지 기다린 시간
var _auto_wait := 0.0


func _ready() -> void:
	dialogue_box.modulate.a = 0.0
	text_label.modulate.a = 0.0
	character_name_label.modulate.a = 0.0
	_set_character("")
	_set_next_indicator(false)
	text_label.bbcode_enabled = true
	text_label.visible_characters = 0
	choice_container.visible = false
	choice_container.modulate.a = 0.0
	_setup_control_bar()

	if embedded:
		# 씬 전환 연출(첫 암전 걷기)은 바깥 씬이 맡는다. play() 를 기다린다.
		# 예전에는 embedded 재생기 안에 BlackScreen 이 없어 [#blackout] 이 화면을 덮지 않았다.
		# 공용 씬에는 BlackScreen 이 항상 있으므로, 그 동작을 그대로 두려고 숨기고 없는 것으로 다룬다.
		black_screen.visible = false
		black_screen = null
		return

	# 세이브·로드 (#79): 씬이 시작되는 이 시점을 체크포인트로 남기고 자동 저장한다.
	# 시작 제목은 한 번 쓰면 비워지므로 여기서 미리 꺼내 저장하고, 아래에서 그대로 쓴다.
	var initial_title := SoundManager.take_start_title(start_title)
	_mark_story_checkpoint(initial_title)

	black_screen.visible = true
	black_screen.color = Color(0, 0, 0, 1)
	var tween := create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, _dur(1.5))
	await tween.finished
	black_screen.visible = false
	black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 스킵 중에는 시작 효과음을 틀지 않고, 기다리는 도중에 스킵을 켜면 기다림을 끝낸다
	if start_sfx and not DialogueControl.skip_on:
		SoundManager.play_sfx(start_sfx)
		await _wait_unless_skipped(start_sfx.get_length())
		# 기다리는 도중 씬이 사라졌으면(불러오기·타이틀로 가기) 대본을 시작하지 않는다
		if not is_inside_tree():
			return

	_start(initial_title)


## 본편 씬의 체크포인트 (#79). 자식 노드의 _ready 가 루트보다 먼저 실행되므로 이 시점에
## current_scene 은 이 씬이 아닐 수 있다. 이 씬을 담은 파일의 루트(owner)에서 경로를 얻는다.
func _mark_story_checkpoint(initial_title: String) -> void:
	var scene_path := ""
	if owner and owner.scene_file_path != "":
		scene_path = owner.scene_file_path
	elif get_tree().current_scene and get_tree().current_scene.scene_file_path != "":
		scene_path = get_tree().current_scene.scene_file_path
	if scene_path == "":
		return
	var label := scene_path.get_file().get_basename()
	if label.begins_with("scene"):
		label = "본편 " + label.trim_prefix("scene")
	SaveManager.mark_checkpoint(scene_path, label, {}, initial_title, true)


## embedded 모드에서 resource 대본의 title 제목부터 재생한다 (#53).
## 이미 재생 중이면 무시하고 false 를 돌려준다. 끝나면 finished 시그널.
func play(resource: DialogueResource, title: String = "start") -> bool:
	if not embedded:
		push_warning("dialogue_player: play() 는 embedded = true 일 때만 씁니다 (%s)" % name)
		return false
	if is_playing:
		push_warning("dialogue_player: 이미 대본을 재생 중입니다 (%s)" % name)
		return false
	dialogue_resource = resource
	is_leaving = false
	is_transitioning = false
	is_choosing = false
	_start(title)
	return true


## 대본의 첫 줄을 가져와 대화창을 올리고 재생을 시작한다.
func _start(title: String) -> void:
	is_playing = true
	var first_line: DialogueLine = await _get_line(title)
	if first_line == null:
		_play_final_sequence()
		return
	current_line = first_line
	if _is_choice_only(current_line):
		_show_choices()
		return

	if intro_box_first:
		_set_character(current_line.character)
		var intro := create_tween()
		intro.tween_property(dialogue_box, "modulate:a", 1.0, _dur(fade_duration))
		await intro.finished
	is_active = true
	_display_line()


func _get_line(key: String) -> DialogueLine:
	return await DialogueManager.get_next_dialogue_line(dialogue_resource, key, [self] + extra_game_states)


## 대사 없이 선택지만 있는 줄 (선택지 제목으로 바로 시작할 때)
func _is_choice_only(line: DialogueLine) -> bool:
	return line.responses.size() > 0 and line.text.strip_edges() == ""


func _input(event: InputEvent) -> void:
	# 1. 버튼 줄 위의 클릭은 대사 입력이 아니다. _input 은 GUI 버튼보다 먼저 불리므로 가장 먼저 걸러
	#    버튼이 눌리게 돌려보낸다. (스킵 중 클릭으로 끄는 처리보다도 앞이다: 스킵 버튼으로 끌 때 두 번 바뀌지 않게)
	if event is InputEventMouseButton and _is_on_control_bar(event.position):
		return
	# 2. 단축키 L·A·S. 한글 입력 상태에서도 되도록 physical_keycode 로 본다
	if is_playing and event is InputEventKey and event.pressed and not event.echo \
			and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		match event.physical_keycode:
			KEY_L:
				get_viewport().set_input_as_handled()
				PauseMenu.open_log()
				return
			KEY_A:
				get_viewport().set_input_as_handled()
				DialogueControl.toggle_auto()
				return
			KEY_S:
				get_viewport().set_input_as_handled()
				DialogueControl.toggle_skip()
				return
	var is_advance_input: bool = event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	# 3. 스킵 중 클릭·Enter 는 스킵만 끄고 끝낸다 (대사는 넘기지 않는다). 전환 중이어도 꺼져야 해서 아래 guard 보다 앞이다.
	#    선택지가 떠 있을 때는 스킵이 꺼져 있는 것이 정상이고, 켜져 있어도 선택 클릭을 가로채지 않는다
	if is_advance_input and DialogueControl.skip_on and (is_playing or not embedded) and not is_choosing:
		get_viewport().set_input_as_handled()
		DialogueControl.stop_skip()
		return
	# 4. 일반 진행
	if not is_active or is_transitioning or is_choosing or is_leaving:
		return
	if is_advance_input:
		_proceed()


## 한 번 진행한다: 타이핑 중이면 끝까지 보여 주고, 다 보였으면 선택지 또는 다음 줄로.
## 호출하는 쪽이 is_active 이고 is_transitioning·is_choosing·is_leaving 이 아닐 때만 부른다.
func _proceed() -> void:
	if is_animating:
		_skip_typing()
	elif current_line.responses.size() > 0:
		_show_choices()
	else:
		_advance(current_line.next_id)


## 스킵·자동이 켜져 있으면 플레이어 대신 대사를 넘긴다 (#115). 일시정지 중에는 _process 가 멈춘다.
func _process(delta: float) -> void:
	_update_control_bar()
	if not (DialogueControl.skip_on or DialogueControl.auto_on):
		return
	if not is_playing or not is_active or is_transitioning or is_choosing or is_leaving or current_line == null:
		return
	if is_animating:
		# 스킵은 타이핑을 바로 끝낸다. 자동은 타이핑이 끝난 뒤부터 기다린다
		if DialogueControl.skip_on:
			_skip_typing()
		_auto_wait = 0.0
		return
	_auto_wait += delta
	var needed := SKIP_DELAY
	if not DialogueControl.skip_on:
		needed = AUTO_BASE_DELAY + text_label.get_total_character_count() * AUTO_PER_CHAR
	if _auto_wait >= needed:
		_auto_wait = 0.0
		_proceed()


## 스킵 중이면 연출 시간을 거의 0으로 줄인다. 노드 상태 변화는 그대로 하고 기다리는 시간만 줄인다.
func _dur(seconds: float) -> float:
	return SKIP_DURATION if DialogueControl.skip_on else seconds


## seconds 만큼 기다린다. 기다리는 도중 스킵이 켜지면 바로 끝낸다. 일시정지 중에는 시간이 가지 않는다.
func _wait_unless_skipped(seconds: float) -> void:
	var waited := 0.0
	while waited < seconds and not DialogueControl.skip_on:
		await get_tree().process_frame
		# 기다리는 도중 씬이 사라졌으면(불러오기 등) 그만둔다
		if not is_inside_tree():
			return
		if not get_tree().paused:
			waited += get_process_delta_time()


# --- 기록·자동·스킵 버튼 줄 (#115) ---

func _setup_control_bar() -> void:
	log_button.pressed.connect(func(): PauseMenu.open_log())
	auto_button.pressed.connect(func(): DialogueControl.toggle_auto())
	skip_button.pressed.connect(func(): DialogueControl.toggle_skip())
	DialogueControl.mode_changed.connect(_on_mode_changed)
	control_bar.visible = false
	_refresh_control_bar()


func _on_mode_changed() -> void:
	_auto_wait = 0.0
	_refresh_control_bar()


## 켜진 버튼은 분홍, 꺼진 버튼은 반투명 흰색
func _refresh_control_bar() -> void:
	for pair in [[auto_button, DialogueControl.auto_on], [skip_button, DialogueControl.skip_on], [log_button, false]]:
		var button: Button = pair[0]
		var color: Color = BAR_ON_COLOR if pair[1] else BAR_OFF_COLOR
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(color_name, color)
		# 마우스를 올린 버튼은 꺼짐 상태여도 조금 밝게
		if not pair[1]:
			button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))


## 버튼 줄은 대화창을 따라 나타나고 사라진다. 대화창이 안 보이면 숨겨서 클릭도 막는다.
func _update_control_bar() -> void:
	var box_alpha := dialogue_box.modulate.a
	control_bar.visible = box_alpha > 0.05
	control_bar.modulate.a = box_alpha


func _is_on_control_bar(position: Vector2) -> bool:
	return control_bar != null and control_bar.is_visible_in_tree() and control_bar.get_global_rect().has_point(position)


## 타이핑 중 입력: 타이핑을 끝까지 즉시 진행시켜 대사 전체를 보여 준다.
func _skip_typing() -> void:
	if type_tween and type_tween.is_valid():
		type_tween.custom_step(9999.0)
	text_label.visible_characters = -1
	is_animating = false


func _advance(next_id: String) -> void:
	is_transitioning = true
	_set_next_indicator(false)
	var next_line: DialogueLine = await _get_line(next_id)
	if next_line == null:
		_play_final_sequence()
		return
	if _is_choice_only(next_line):
		current_line = next_line
		_show_choices()
		return

	var out := create_tween()
	if next_line.has_tag("blackout"):
		is_active = false
		out.parallel().tween_property(dialogue_box, "modulate:a", 0.0, _dur(fade_duration))
		out.parallel().tween_property(text_label, "modulate:a", 0.0, _dur(fade_duration))
		out.parallel().tween_property(character_name_label, "modulate:a", 0.0, _dur(fade_duration))
		out.tween_interval(_dur(0.5))
		if black_screen:
			# 검은 화면을 대화창 뒤로 보내 회상 동안 배경만 가린다
			black_screen.visible = true
			black_screen.get_parent().move_child(black_screen, 0)
			out.tween_property(black_screen, "color:a", 1.0, _dur(1.0))
		out.tween_interval(_dur(1.5))
	elif next_line.has_tag("box_fade"):
		is_active = false
		out.parallel().tween_property(dialogue_box, "modulate:a", 0.0, _dur(fade_duration))
		out.parallel().tween_property(text_label, "modulate:a", 0.0, _dur(fade_duration))
		out.parallel().tween_property(character_name_label, "modulate:a", 0.0, _dur(fade_duration))
		out.tween_interval(_dur(float(next_line.get_tag_value("box_fade"))))
	else:
		out.parallel().tween_property(text_label, "modulate:a", 0.0, _dur(line_fade_out))
		out.parallel().tween_property(character_name_label, "modulate:a", 0.0, _dur(line_fade_out))
		out.tween_interval(_dur(line_gap))
	await out.finished

	is_active = true
	current_line = next_line
	_display_line()


func _display_line() -> void:
	is_transitioning = true
	is_animating = true
	_auto_wait = 0.0
	_set_next_indicator(false)
	_set_character(current_line.character)
	text_label.text = current_line.text
	text_label.visible_characters = 0
	# 지나간 대사 기록 (#115). 글자 없는 줄(연출만 있는 줄)은 남기지 않는다
	if current_line.text.strip_edges() != "":
		DialogueControl.add_line(current_line.character, current_line.text, NAME_COLORS.get(current_line.character, DEFAULT_NAME_COLOR))

	# 스킵 중에는 효과음을 틀지 않는다
	var sfx_key := current_line.get_tag_value("sfx")
	if sfx_key != "" and sfx_by_tag.has(sfx_key) and not DialogueControl.skip_on:
		SoundManager.play_sfx(sfx_by_tag[sfx_key], 1.0, sfx_volume)

	var tween := create_tween()
	if dialogue_box.modulate.a < 0.1:
		tween.parallel().tween_property(dialogue_box, "modulate:a", 1.0, _dur(fade_duration))
	tween.parallel().tween_property(character_name_label, "modulate:a", 1.0, _dur(fade_duration))
	tween.parallel().tween_property(text_label, "modulate:a", 1.0, _dur(fade_duration))
	await tween.finished

	# 대사가 다 올라온 뒤 타이핑을 시작하고, 이때부터 입력(스킵)을 받는다
	is_transitioning = false
	var char_count := text_label.get_total_character_count()
	if type_tween and type_tween.is_valid():
		type_tween.kill()
	var this_tween := create_tween()
	type_tween = this_tween
	this_tween.tween_property(text_label, "visible_characters", char_count, char_count * typing_speed)
	this_tween.finished.connect(func():
		# 스킵으로 줄이 이미 넘어간 뒤에 늦게 불리면 다음 줄의 상태를 건드리지 않는다
		if type_tween != this_tween:
			return
		is_animating = false
		_auto_wait = 0.0
		_set_next_indicator(true)
	)


## 이름표 글자와 화자별 색 (#62)
func _set_character(character: String) -> void:
	character_name_label.text = character
	character_name_label.add_theme_color_override("font_color", NAME_COLORS.get(character, DEFAULT_NAME_COLOR))


## ▼ 표시를 켜면 0.55초 간격으로 깜박인다 (#62)
func _set_next_indicator(on: bool) -> void:
	if indicator_tween:
		indicator_tween.kill()
		indicator_tween = null
	next_indicator.visible = on
	next_indicator.modulate.a = 1.0
	if on:
		indicator_tween = create_tween().set_loops()
		indicator_tween.tween_interval(0.55)
		indicator_tween.tween_callback(func(): next_indicator.modulate.a = 0.0)
		indicator_tween.tween_interval(0.55)
		indicator_tween.tween_callback(func(): next_indicator.modulate.a = 1.0)


## 선택지: ChoiceContainer 에 선택지 수만큼 버튼을 두고 대본의 선택지 문구를 채운다 (#84).
## 버튼이 모자라면 만들어 붙이고, 이미 만든 버튼은 재사용하며 남는 버튼은 숨긴다.
## 질문 대사는 대화창에 그대로 남겨 두고 그 위에 선택지를 띄운다 (#62).
func _show_choices() -> void:
	is_choosing = true
	# 고르는 곳에서는 스킵이 꺼진다 (#115). 자동은 켜진 채로 기다린다
	DialogueControl.stop_skip()
	offered_responses = []
	_set_next_indicator(false)
	# 조건이 안 맞는 선택지는 숨긴다. 단, [#show_locked] 태그가 있으면 잠근 채로 보여 준다 (#55)
	var responses: Array = current_line.responses.filter(func(r): return r.is_allowed or r.tags.has("show_locked"))

	while choice_buttons.size() < responses.size():
		_add_choice_button()

	for i in choice_buttons.size():
		var button: Button = choice_buttons[i]
		button.visible = i < responses.size()
		# 버튼은 재사용되므로 잠김 상태를 매번 정한다 (보이지 않는 버튼은 풀어 둔다)
		button.set_locked(button.visible and not responses[i].is_allowed)
		if button.visible:
			button.text = responses[i].text
	offered_responses = responses
	choice_container.visible = true
	create_tween().tween_property(choice_container, "modulate:a", 1.0, _dur(fade_duration))

	if choice_audio_fade > 0.0:
		SoundManager.set_bgm_volume(0.0, choice_audio_fade)
		SoundManager.fade_out_sfx(choice_audio_fade)


## 선택지 버튼 하나를 만들어 붙인다. 모양은 action_menu.gd 의 버튼과 같다 (choice_button.gd, 높이 110).
func _add_choice_button() -> void:
	var button := Button.new()
	button.set_script(ChoiceButtonScript)
	button.name = "ChoiceButton%d" % (choice_buttons.size() + 1)
	button.custom_minimum_size = Vector2(0, CHOICE_BUTTON_HEIGHT)
	button.pressed.connect(_on_choice_pressed.bind(choice_buttons.size()))
	choice_container.add_child(button)
	choice_buttons.append(button)


func _on_choice_pressed(index: int) -> void:
	if not is_choosing or is_leaving or index >= offered_responses.size():
		return
	var response: DialogueResponse = offered_responses[index]
	# 잠긴 선택지는 고를 수 없다 (버튼도 disabled 지만 한 번 더 막는다, #55)
	if not response.is_allowed:
		return
	# 고른 선택지를 기록에 남긴다. [#goto] 선택지도 씬을 바꾸기 전에 넣는다 (#115)
	DialogueControl.add_choice(response.text)
	# await 전에 바로 선택을 끝내, 같은 프레임에 들어온 다른 버튼 입력은 무시한다.
	# 선택지가 사라지는 동안 클릭이 대사를 넘기지 않도록 is_transitioning 으로 막는다.
	offered_responses = []
	is_choosing = false
	is_transitioning = true
	var target := response.get_tag_value("goto")
	if target != "":
		_change_scene(target)
		return
	# 대본 안에서 이어지는 선택지
	var out := create_tween()
	out.tween_property(choice_container, "modulate:a", 0.0, _dur(fade_duration))
	await out.finished
	choice_container.visible = false
	is_active = true
	_advance(response.next_id)


func _play_final_sequence() -> void:
	is_active = false
	is_leaving = true
	_set_next_indicator(false)
	var tween := create_tween()
	tween.parallel().tween_property(dialogue_box, "modulate:a", 0.0, _dur(fade_duration))
	tween.parallel().tween_property(text_label, "modulate:a", 0.0, _dur(fade_duration))
	tween.parallel().tween_property(character_name_label, "modulate:a", 0.0, _dur(fade_duration))
	if embedded:
		# 씬을 바꾸지 않고 대화창만 내린 뒤 바깥 씬에 알린다 (#53)
		tween.tween_callback(_finish_embedded)
		return
	tween.tween_interval(_dur(end_pause_before_black))
	if black_screen:
		tween.tween_callback(func(): black_screen.visible = true)
		tween.tween_property(black_screen, "color:a", 1.0, _dur(end_black_duration))
	tween.tween_interval(_dur(end_pause_after_black))
	tween.tween_callback(func(): _change_scene(next_scene_path))


func _finish_embedded() -> void:
	is_leaving = false
	is_transitioning = false
	is_playing = false
	text_label.text = ""
	_set_character("")
	finished.emit()


func _change_scene(path: String) -> void:
	is_leaving = true
	if path == "":
		push_warning("dialogue_player: next_scene_path 가 비어 있습니다 (%s)" % name)
		return
	if next_start_title != "":
		SoundManager.next_start_title = next_start_title
	if use_sound_manager_fade:
		SoundManager.change_scene_with_fade(path)
	else:
		get_tree().change_scene_to_file(path)
