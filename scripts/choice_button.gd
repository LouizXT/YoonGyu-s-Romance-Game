extends Button
## 선택지 버튼 (#62): 문구 앞 번호와, 마우스를 올렸을 때 문구 양옆의 분홍 선을 그린다.
## 띠 배경과 글씨 스타일은 ui/dialogue_theme.tres 의 Button 항목.

@export var number_color: Color = Color(1, 1, 1, 0.45)
@export var accent_color: Color = Color(1.0, 0.7, 0.8, 1)
@export var number_font_size: int = 30
## 번호와 문구 사이 거리
@export var number_gap: float = 28.0
## 문구(번호 포함) 끝과 분홍 선 사이 거리
@export var line_gap: float = 40.0
@export var line_length: float = 120.0
@export var line_width: float = 3.0
## 잠긴 선택지의 글씨·번호 색 (#55)
@export var locked_color: Color = Color(1, 1, 1, 0.3)

## 잠긴 선택지: 누를 수 없고(disabled), 글씨가 회색이며, 마우스를 올려도 분홍 선이 나오지 않는다.
## 대사 재생기가 선택지를 띄울 때마다 정하므로, 재사용되는 버튼이 이전 잠김을 물려받지 않는다.
var locked: bool = false:
	set = set_locked


func set_locked(value: bool) -> void:
	locked = value
	disabled = value
	if value:
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(color_name, locked_color)
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	else:
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			remove_theme_color_override(color_name)
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _draw() -> void:
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var center := size / 2.0
	var hot := not locked and (is_hovered() or button_pressed)

	var number_font := get_theme_default_font()
	var number := str(get_index() + 1)
	var number_width := number_font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_font_size).x
	var number_x := center.x - text_width / 2.0 - number_gap - number_width
	var baseline := center.y + (number_font.get_ascent(number_font_size) - number_font.get_descent(number_font_size)) / 2.0
	draw_string(number_font, Vector2(number_x, baseline), number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_font_size, accent_color if hot else (locked_color if locked else number_color))

	if hot:
		var left_end := number_x - line_gap
		var right_start := center.x + text_width / 2.0 + line_gap
		draw_line(Vector2(maxf(left_end - line_length, 0.0), center.y), Vector2(left_end, center.y), accent_color, line_width, true)
		draw_line(Vector2(right_start, center.y), Vector2(minf(right_start + line_length, size.x), center.y), accent_color, line_width, true)
