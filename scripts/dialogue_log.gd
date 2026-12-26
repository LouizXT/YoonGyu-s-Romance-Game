extends Control
## 대화 기록(백로그) 화면 (#115). 일시정지 메뉴(PauseMenu)가 열고 닫는다. 게임은 PauseMenu 가 멈춰 둔다.
## DialogueControl.log 의 항목을 위에서 아래로 보여 준다: 화자 이름(화자 색)과 대사, 고른 선택지는 분홍색 "선택".
## 열면 맨 아래(가장 최근 대사)로 내려가고, 플레이어가 올려 본 뒤에는 끌어내리지 않는다.
##
## 스크롤: 마우스 휠, 위아래 키, PageUp·PageDown. 닫기는 "닫기" 버튼, ESC, L (ESC·L 은 PauseMenu 가 받는다).

## "닫기"를 눌렀을 때 낸다.
signal back_requested

const NAME_WIDTH: float = 170.0
const NAME_FONT_SIZE: int = 32
const TEXT_FONT_SIZE: int = 34
## 위아래 키 한 번에 움직이는 거리
const LINE_STEP: int = 90

@onready var scroll: ScrollContainer = $Panel/Margin/VBox/Scroll
@onready var entries: VBoxContainer = $Panel/Margin/VBox/Scroll/Entries
@onready var empty_label: Label = $Panel/Margin/VBox/EmptyLabel
@onready var close_button: Button = $Panel/Margin/VBox/CloseButton

## true 면 레이아웃이 늦게 정해져 스크롤 범위가 바뀔 때마다 맨 아래로 내린다
var _stick_to_bottom: bool = true
var _programmatic: bool = false


func _ready() -> void:
	visible = false
	close_button.pressed.connect(func(): back_requested.emit())
	MenuFocus.ring([close_button])
	var bar := scroll.get_v_scroll_bar()
	# 줄바꿈 등으로 높이가 늦게 정해지므로 phone_dm.gd 처럼 범위가 바뀔 때 끝으로 내린다
	bar.changed.connect(_on_range_changed)
	bar.value_changed.connect(_on_value_changed)


## 기록을 채우고 연다.
func open(log: Array) -> void:
	_clear()
	empty_label.visible = log.is_empty()
	scroll.visible = not log.is_empty()
	for entry in log:
		entries.add_child(_make_row(entry))
	_stick_to_bottom = true
	visible = true
	close_button.grab_focus()
	_scroll_to_bottom()


func close() -> void:
	visible = false
	_clear()


func _clear() -> void:
	for child in entries.get_children():
		entries.remove_child(child)
		child.queue_free()


func _make_row(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var name_label := Label.new()
	name_label.text = String(entry.get("character", ""))
	name_label.custom_minimum_size.x = NAME_WIDTH
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	name_label.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	name_label.add_theme_color_override("font_color", entry.get("color", Color.WHITE))
	row.add_child(name_label)
	# 대사에는 bbcode 가 들어 있을 수 있어 RichTextLabel 로 보여 준다
	var text_label := RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.fit_content = true
	text_label.scroll_active = false
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 글자 위에서도 마우스 휠이 스크롤 영역에 닿도록 입력을 통과시킨다
	text_label.mouse_filter = Control.MOUSE_FILTER_PASS
	text_label.add_theme_font_size_override("normal_font_size", TEXT_FONT_SIZE)
	text_label.text = String(entry.get("text", ""))
	row.add_child(text_label)
	return row


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed:
		return
	var bar := scroll.get_v_scroll_bar()
	var handled := true
	if event.is_action("ui_up"):
		scroll.scroll_vertical -= LINE_STEP
	elif event.is_action("ui_down"):
		scroll.scroll_vertical += LINE_STEP
	elif event.is_action("ui_page_up"):
		scroll.scroll_vertical -= int(bar.page)
	elif event.is_action("ui_page_down"):
		scroll.scroll_vertical += int(bar.page)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _scroll_to_bottom() -> void:
	_programmatic = true
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	_programmatic = false


func _on_range_changed() -> void:
	if _stick_to_bottom:
		_scroll_to_bottom()


## 플레이어가 스크롤을 움직였으면 맨 아래에 있을 때만 다시 따라 내려간다
func _on_value_changed(value: float) -> void:
	if _programmatic:
		return
	var bar := scroll.get_v_scroll_bar()
	_stick_to_bottom = value + bar.page >= bar.max_value - 2.0
