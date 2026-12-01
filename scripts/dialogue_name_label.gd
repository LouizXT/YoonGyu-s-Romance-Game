extends Label
## 대화창 이름표 (#62): 이름 아래에 글씨색 밑줄을 긋는다.
## 글씨색은 dialogue_player.gd 가 화자마다 바꾼다.

@export var underline_width: float = 3.0
## 글자 아래 끝에서 밑줄까지 거리
@export var underline_gap: float = 6.0


func _draw() -> void:
	if text.strip_edges() == "":
		return
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var color := get_theme_color("font_color")
	color.a *= 0.8
	var y := size.y + underline_gap
	draw_line(Vector2(0, y), Vector2(width, y), color, underline_width, true)
