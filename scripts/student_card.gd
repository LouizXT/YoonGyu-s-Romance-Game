extends Control
## 학생증 화면 (#116). 일시정지 메뉴(PauseMenu)가 열고 닫는다. 게임은 PauseMenu 가 멈춰 둔다.
## 왼쪽은 학생 정보 카드(data/student_card.json), 오른쪽은 관계 노트(RelationNote.build)다.
## 이 화면은 값을 보여 주기만 한다. GameState 와 체크포인트를 바꾸지 않는다. 열 때마다 새로 그린다.
##
## 조건 표시: 이룸은 분홍으로 채운 사각형, 아직은 테두리만, 놓침은 회색 사각형에 흐린 글씨와 "(놓침)".
## 폰트에 없는 ✅·⬜ 대신 사각형을 그리고, 색만으로 구분하지 않도록 놓친 조건에는 글자도 붙인다.

## "돌아가기"를 눌렀을 때 낸다.
signal back_requested

const RelationNote = preload("res://scripts/relation_note.gd")

const CARD_PATH: String = "res://data/student_card.json"
const RULES_PATH: String = "res://data/ending_rules.json"
const ACCENT: Color = Color(1, 0.7, 0.8, 1)
const TEXT_COLOR: Color = Color(1, 1, 1, 1)
const DIM_COLOR: Color = Color(1, 1, 1, 0.55)
const MISSED_COLOR: Color = Color(1, 1, 1, 0.4)
const MARKER_SIZE: float = 30.0
const MIN_TEXT_WIDTH: float = 600.0
const MISSED_SUFFIX: String = " (놓침)"

@onready var fields_box: VBoxContainer = $Panel/Margin/VBox/Body/Card/CardMargin/Fields
@onready var notes_box: VBoxContainer = $Panel/Margin/VBox/Body/Notes
@onready var back_button: Button = $Panel/Margin/VBox/BackButton

## 조건 한 줄마다 {"state", "marker", "label"}. 테스트에서 읽는다.
var condition_rows: Array[Dictionary] = []


func _ready() -> void:
	visible = false
	back_button.pressed.connect(func(): back_requested.emit())
	MenuFocus.ring([back_button])


## 지금 상태로 다시 그리고 연다.
func open() -> void:
	_rebuild()
	visible = true
	back_button.grab_focus()


func close() -> void:
	visible = false


func _rebuild() -> void:
	condition_rows.clear()
	for box in [fields_box, notes_box]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var card: Dictionary = _load_json(CARD_PATH)
	for field in card.get("fields", []):
		fields_box.add_child(_make_field(String(field[0]), String(field[1])))
	var rules: Dictionary = _load_json(RULES_PATH)
	for id in rules:
		var rule: Variant = rules[id]
		# note 가 있는 캐릭터만 보여 준다 (_comment 같은 문자열 항목도 걸러진다)
		if rule is Dictionary and rule.has("note"):
			notes_box.add_child(_make_note(RelationNote.build(String(id), rule)))


func _load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func _make_field(field_name: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var name_label := _label(field_name, 32, DIM_COLOR)
	name_label.custom_minimum_size = Vector2(150, 0)
	row.add_child(name_label)
	var value_label := _label(value, 38, TEXT_COLOR)
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value_label)
	return row


func _make_note(note: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)

	var head := HBoxContainer.new()
	head.add_child(_label("%s 관계 노트" % note["name"], 44, ACCENT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(_label(String(note["stage"]), 40, TEXT_COLOR))
	box.add_child(head)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 24)
	bar_row.add_child(_label("호감도", 34, DIM_COLOR))
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = int(note["affection"])
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.2), Color(0, 0, 0, 0), 0, 13))
	bar.add_theme_stylebox_override("fill", _flat(ACCENT, Color(0, 0, 0, 0), 0, 13))
	bar_row.add_child(bar)
	var value := _label(str(note["affection"]), 40, TEXT_COLOR)
	value.custom_minimum_size = Vector2(80, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar_row.add_child(value)
	box.add_child(bar_row)

	var subhead := _label("해피 엔딩 조건", 34, DIM_COLOR)
	subhead.add_theme_constant_override("line_spacing", 0)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	box.add_child(subhead)
	for condition in note["conditions"]:
		box.add_child(_make_condition(condition))
	return box


func _make_condition(condition: Dictionary) -> Control:
	var state: String = String(condition["state"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var marker := Panel.new()
	marker.custom_minimum_size = Vector2(MARKER_SIZE, MARKER_SIZE)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.add_theme_stylebox_override("panel", _marker_style(state))
	row.add_child(marker)
	var text: String = String(condition["text"])
	var color: Color = TEXT_COLOR
	if state == RelationNote.STATE_MISSED:
		text += MISSED_SUFFIX
		color = MISSED_COLOR
	elif state == RelationNote.STATE_DONE:
		color = ACCENT
	var label := _label(text, 36, color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 너비 0 에서 줄바꿈을 계산하면 패널이 아주 길어지므로, 최소 너비를 줘서 한 줄이 되도록 둔다
	label.custom_minimum_size = Vector2(MIN_TEXT_WIDTH, 0)
	row.add_child(label)
	condition_rows.append({"state": state, "marker": marker, "label": label})
	return row


func _marker_style(state: String) -> StyleBoxFlat:
	match state:
		RelationNote.STATE_DONE:
			return _flat(ACCENT, ACCENT, 3, 6)
		RelationNote.STATE_MISSED:
			return _flat(Color(0.5, 0.5, 0.52, 0.7), Color(0.5, 0.5, 0.52, 0.7), 3, 6)
	return _flat(Color(0, 0, 0, 0), Color(1, 1, 1, 0.8), 3, 6)


func _flat(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
