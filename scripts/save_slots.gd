extends Control
## 저장 칸 화면 (#79). 타이틀의 "이어하기"(불러오기)와 일시정지 메뉴(저장하기·불러오기)가 함께 쓴다.
## open(mode) 로 열면 자동 1칸 + 직접 저장 3칸을 보여 주고, 칸을 고르면 slot_picked 를 낸다.
## 저장·불러오기 자체는 하지 않는다. 고른 칸으로 무엇을 할지는 부른 쪽(PauseMenu)이 정한다.
##
## 칸 표시: 이름, 위치(예: "화요일 점심"), 은별 호감도, 저장 시각. 빈 칸·깨진 칸·더 새로운 버전은 그렇게 표시하고
## 불러오기에서는 고를 수 없다. 저장하기에서는 자동 칸을 고를 수 없다 (직접 저장은 3칸).

## 칸을 골랐을 때 낸다.
signal slot_picked(slot_id: String)
## "돌아가기"를 눌렀을 때 낸다.
signal back_requested

const MODE_SAVE: String = "save"
const MODE_LOAD: String = "load"
const ROW_HEIGHT: float = 110.0
const MUTED: Color = Color(1, 1, 1, 0.5)
const WARN: Color = Color(1.0, 0.55, 0.6, 1)
const ACCENT: Color = Color(1, 0.7, 0.8, 1)

@onready var title_label: Label = $Panel/Margin/VBox/Title
@onready var rows: VBoxContainer = $Panel/Margin/VBox/Rows
@onready var guide_label: Label = $Panel/Margin/VBox/Guide
@onready var message_label: Label = $Panel/Margin/VBox/Message
@onready var back_button: Button = $Panel/Margin/VBox/BackButton

var mode: String = MODE_LOAD
## 지금 보이는 칸 버튼들 (칸 id → 버튼). 테스트에서도 읽는다.
var row_buttons: Dictionary = {}


func _ready() -> void:
	visible = false
	back_button.pressed.connect(func(): back_requested.emit())


## 저장 칸 화면을 연다. mode 는 MODE_SAVE / MODE_LOAD.
func open(new_mode: String) -> void:
	mode = new_mode
	visible = true
	message_label.text = ""
	refresh()


func close() -> void:
	visible = false


## 안내·결과 문구 (예: "저장했습니다", "불러올 수 없습니다"). is_error 면 붉은 색.
func show_message(text: String, is_error: bool = false) -> void:
	message_label.text = text
	message_label.add_theme_color_override("font_color", WARN if is_error else ACCENT)


## 칸 파일을 다시 읽어 목록을 새로 그린다.
func refresh() -> void:
	title_label.text = "저장하기" if mode == MODE_SAVE else "불러오기"
	guide_label.text = "저장하면 지금 시간대의 처음 상태가 저장됩니다" if mode == MODE_SAVE else "불러오면 저장한 시간대의 처음부터 시작합니다"
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	row_buttons.clear()

	var focusable: Array = []
	for slot_id in SaveManager.SLOT_IDS:
		var info: Dictionary = SaveManager.get_slot_info(slot_id)
		var button := _make_row(info)
		rows.add_child(button)
		row_buttons[slot_id] = button
		if not button.disabled:
			focusable.append(button)
	focusable.append(back_button)
	MenuFocus.ring(focusable)
	(focusable[0] as Control).grab_focus()


static func slot_name(slot_id: String) -> String:
	if slot_id == SaveManager.SLOT_AUTO:
		return "자동 저장"
	return "저장 %s" % slot_id.trim_prefix("slot_")


func _make_row(info: Dictionary) -> Button:
	var slot_id: String = info["id"]
	var status: String = info["status"]
	var selectable: bool
	if mode == MODE_SAVE:
		# 직접 저장은 3칸만. 비었거나 깨진 칸에도 덮어쓸 수 있다
		selectable = slot_id != SaveManager.SLOT_AUTO
	else:
		selectable = status == SaveManager.STATUS_OK

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	button.disabled = not selectable
	button.focus_mode = Control.FOCUS_NONE if not selectable else Control.FOCUS_ALL
	if not selectable:
		button.modulate.a = 0.55
	button.pressed.connect(func(): slot_picked.emit(slot_id))

	var box := HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40.0
	box.offset_right = -40.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 30)
	button.add_child(box)

	var name_label := _label(slot_name(slot_id), 38, Color.WHITE if status == SaveManager.STATUS_OK else MUTED)
	name_label.custom_minimum_size.x = 230.0
	box.add_child(name_label)

	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_theme_constant_override("separation", 0)
	box.add_child(middle)
	var right_text := ""
	match status:
		SaveManager.STATUS_OK:
			middle.add_child(_label(String(info["label"]), 36, Color.WHITE))
			middle.add_child(_label("은별 호감도  %d" % int(info["affection"]), 28, ACCENT))
			right_text = String(info["saved_at"])
		SaveManager.STATUS_BROKEN:
			middle.add_child(_label("불러올 수 없음", 36, WARN))
			middle.add_child(_label("파일이 손상되었습니다", 28, WARN))
		SaveManager.STATUS_NEWER:
			middle.add_child(_label("불러올 수 없음", 36, WARN))
			middle.add_child(_label("더 새로운 버전의 저장 파일입니다", 28, WARN))
		_:
			middle.add_child(_label("비어 있음", 36, MUTED))
	var time_label := _label(right_text, 30, MUTED)
	time_label.custom_minimum_size.x = 300.0
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(time_label)
	return button


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
