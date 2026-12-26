extends Control
## 휴대폰 DM 창 (#54). 어느 씬 위에나 올려 쓰는 재사용 부품이다 (scenes/phone_dm.tscn).
## 지금은 메신저 화면만 있다. 앨범·일정·학생증 메뉴, 단톡방, 상대가 먼저 보내는 DM은 5단계에서 붙인다.
##
## 쓰는 법:
##   var dm := preload("res://scenes/phone_dm.tscn").instantiate()
##   add_child(dm)
##   dm.open(load("res://dialogue/weekend/dm_eunbyeol.dialogue"), "friday_appointment", "은별")
##   await dm.finished
##
## DM 내용은 .dialogue 대본에 쓴다.
##   - "주인공: …" (PLAYER_NAME) 대사는 오른쪽 내 말풍선, 다른 화자 대사는 왼쪽 상대 말풍선이 된다.
##     상대 말풍선은 "입력 중…" 표시가 typing_time 초 떴다 사라진 뒤에 나온다.
##   - 화자가 없는 대사는 가운데 회색 안내문이 된다. 예: (읽음 표시만 뜨고 답이 없다.)
##   - 선택지(- 문구)는 답장 버튼(2~3개)이 되고, 고른 문구가 내 말풍선으로 나간다.
##   - 호감도는 대본 안 do GameState.add_affection(...) 으로 바꾼다.
##   태그:
##     [#read]       이 대사 전에 내 말풍선의 "1"(안 읽음)을 지운다. 상대 대사가 나올 때는 자동으로 지운다.
##     [#typing=초]   이 상대 대사의 "입력 중…" 시간을 바꾼다. 0 이면 바로 나온다.
## 대본이 끝나면 "닫기" 버튼이 나오고, 누르면 창이 닫히며 finished 를 낸다.

## 창이 다 열렸을 때 낸다.
signal opened
## 말풍선(또는 안내문)이 하나 추가될 때 낸다. kind 는 "mine" / "theirs" / "system".
signal message_shown(kind: String, text: String)
## "입력 중…" 표시가 켜지거나 꺼질 때 낸다.
signal typing_changed(on: bool)
## 답장 버튼을 띄웠을 때 낸다. labels 는 버튼 문구 목록.
signal replies_shown(labels: Array)
## 답장을 골랐을 때 낸다.
signal reply_chosen(index: int)
## 대본이 끝나 "닫기" 버튼을 띄웠을 때 낸다.
signal close_shown
## 창이 다 닫혔을 때 낸다.
signal finished

## 내 말풍선으로 보여 줄 화자 이름 (주인공)
const PLAYER_NAME: String = "주인공"
const BUBBLE_MAX_WIDTH: float = 380.0
const BUBBLE_FONT_SIZE: int = 30

## 상대가 답하기 전 "입력 중…"이 떠 있는 시간
@export var typing_time: float = 1.2
## 말풍선 사이 쉬는 시간
@export var message_gap: float = 0.5
@export var fade_duration: float = 0.4
@export var mine_color: Color = Color(1.0, 0.78, 0.85)
@export var theirs_color: Color = Color(1, 1, 1)
@export var text_color: Color = Color(0.12, 0.1, 0.15)

@onready var contact_label: Label = $Phone/Margin/VBox/Header/ContactLabel
@onready var scroll: ScrollContainer = $Phone/Margin/VBox/Scroll
@onready var messages: VBoxContainer = $Phone/Margin/VBox/Scroll/Messages
@onready var typing_label: Label = $Phone/Margin/VBox/TypingLabel
@onready var reply_list: VBoxContainer = $Phone/Margin/VBox/Replies
@onready var close_button: Button = $Phone/Margin/VBox/CloseButton

## 대본을 재생 중이다
var is_running: bool = false
## 지금 떠 있는 답장 버튼들 (테스트에서도 읽는다)
var reply_buttons: Array[Button] = []
## 지금까지 나온 말풍선 [kind, text] 목록 (테스트에서도 읽는다)
var history: Array = []
var _unread_marks: Array[Label] = []
var _offered: Array = []
var _chosen_index: int = -1


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	typing_label.modulate.a = 0.0
	close_button.visible = false
	close_button.pressed.connect(_on_close_pressed)
	# 말풍선이 늘거나 줄바꿈으로 높이가 늦게 정해져 스크롤 범위가 바뀔 때마다 끝으로 내린다
	scroll.get_v_scroll_bar().changed.connect(_scroll_to_bottom)


## DM 창을 열고 resource 대본의 title 제목부터 재생한다. 끝나면 finished.
## 이미 재생 중이면 무시하고 false 를 돌려준다.
func open(resource: DialogueResource, title: String, contact_name: String) -> bool:
	if is_running:
		push_warning("phone_dm: 이미 DM 을 재생 중입니다")
		return false
	if resource == null:
		push_error("phone_dm: 대본이 없습니다")
		return false
	is_running = true
	# DM 은 스킵하지 않는다 (#115)
	DialogueControl.stop_skip()
	_clear()
	contact_label.text = contact_name
	visible = true
	_run(resource, title)
	return true


func _clear() -> void:
	for child in messages.get_children():
		messages.remove_child(child)
		child.queue_free()
	_clear_replies()
	history.clear()
	_unread_marks.clear()
	close_button.visible = false


func _run(resource: DialogueResource, title: String) -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, fade_duration)
	await tween.finished
	opened.emit()

	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(resource, title, [self])
	while line != null:
		if line.has_tag("read"):
			_mark_read()
		if line.text.strip_edges() != "":
			if line.character == PLAYER_NAME:
				_add_message("mine", line.text)
			elif line.character == "":
				_add_message("system", line.text)
			else:
				_mark_read()
				var wait := typing_time
				if line.get_tag_value("typing") != "":
					wait = float(line.get_tag_value("typing"))
				if wait > 0.0:
					_set_typing(true)
					await get_tree().create_timer(wait, false).timeout
					_set_typing(false)
				_add_message("theirs", line.text)
			await get_tree().create_timer(message_gap, false).timeout

		var next_id: String = line.next_id
		var responses: Array = line.responses.filter(func(r): return r.is_allowed)
		if responses.size() > 0:
			var response: DialogueResponse = responses[await _choose_reply(responses)]
			_add_message("mine", response.text)
			await get_tree().create_timer(message_gap, false).timeout
			next_id = response.next_id
		line = await DialogueManager.get_next_dialogue_line(resource, next_id, [self])

	close_button.visible = true
	close_button.grab_focus()
	close_shown.emit()


func _on_close_pressed() -> void:
	if not close_button.visible:
		return
	close_button.visible = false
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	await tween.finished
	visible = false
	is_running = false
	finished.emit()


# --- 말풍선 ---

func _add_message(kind: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = {"mine": BoxContainer.ALIGNMENT_END, "theirs": BoxContainer.ALIGNMENT_BEGIN}.get(kind, BoxContainer.ALIGNMENT_CENTER)

	if kind == "system":
		var note := Label.new()
		note.text = text
		note.add_theme_font_size_override("font_size", 24)
		note.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(note)
	else:
		if kind == "mine":
			# 상대가 읽기 전까지 붙는 "1"
			var unread := Label.new()
			unread.text = "1"
			unread.add_theme_font_size_override("font_size", 22)
			unread.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
			unread.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(unread)
			_unread_marks.append(unread)
		row.add_child(_make_bubble(text, mine_color if kind == "mine" else theirs_color))

	messages.add_child(row)
	history.append([kind, text])
	message_shown.emit(kind, text)


func _make_bubble(text: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(22)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", BUBBLE_FONT_SIZE)
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_constant_override("shadow_outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	# 짧은 말은 글자 폭만큼, 긴 말은 BUBBLE_MAX_WIDTH 에서 줄바꿈
	var font: Font = get_theme_font("font", "Label")
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT_SIZE).x
	if width > BUBBLE_MAX_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = BUBBLE_MAX_WIDTH
	panel.add_child(label)
	return panel


## 내 말풍선의 "1"을 모두 지운다 (상대가 읽음).
func _mark_read() -> void:
	for mark in _unread_marks:
		if is_instance_valid(mark):
			mark.text = ""
	_unread_marks.clear()


func _set_typing(on: bool) -> void:
	typing_label.modulate.a = 1.0 if on else 0.0
	typing_changed.emit(on)


func _scroll_to_bottom() -> void:
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


# --- 답장 버튼 ---

func _choose_reply(responses: Array) -> int:
	_clear_replies()
	_offered = responses
	_chosen_index = -1
	var labels: Array = []
	for i in responses.size():
		var button := Button.new()
		button.text = responses[i].text
		button.add_theme_font_size_override("font_size", 28)
		button.custom_minimum_size = Vector2(0, 64)
		button.pressed.connect(_on_reply_pressed.bind(i))
		reply_list.add_child(button)
		reply_buttons.append(button)
		labels.append(button.text)
	reply_buttons[0].grab_focus()
	replies_shown.emit(labels)
	await reply_chosen
	var index := _chosen_index
	_clear_replies()
	return index


func _clear_replies() -> void:
	for button in reply_buttons:
		reply_list.remove_child(button)
		button.queue_free()
	reply_buttons.clear()


func _on_reply_pressed(index: int) -> void:
	# 고르는 즉시 막아, 같은 프레임의 두 번째 입력은 무시한다
	if _offered.is_empty() or index >= _offered.size():
		return
	_offered = []
	_chosen_index = index
	for button in reply_buttons:
		button.disabled = true
	reply_chosen.emit(index)
